internal import CoreData
import FirebaseDatabase
import Foundation
import Observation

@MainActor
@Observable
final class TicketController {
    var buyerTickets: [TicketSummary] = []
    var orderTickets: [TicketSummary] = []
    var isLoading = false
    var scannerMessage: String?
    var errorMessage: String?

    private let database: DatabaseReference
    private let viewContext: NSManagedObjectContext
    private let defaults: UserDefaults
    private let minimumRefreshInterval: TimeInterval = 15
    private var lastBuyerTicketsFetchAtByUserId: [String: Date] = [:]
    private var lastOrderTicketsFetchAtByOrderId: [String: Date] = [:]

    init(
        database: DatabaseReference = Database.database().reference(),
        viewContext: NSManagedObjectContext = PersistenceController.shared.container.viewContext,
        defaults: UserDefaults = .standard
    ) {
        self.database = database
        self.viewContext = viewContext
        self.defaults = defaults
    }

    func loadBuyerTickets(userId: String, force: Bool = false) async {
        if !force,
           let lastFetchAt = lastBuyerTicketsFetchAtByUserId[userId],
           Date().timeIntervalSince(lastFetchAt) < minimumRefreshInterval {
            return
        }
        isLoading = true
        defer { isLoading = false }
        let cachedTickets = cachedBuyerTickets(userId: userId)
        if !cachedTickets.isEmpty {
            buyerTickets = cachedTickets
        }

        do {
            let query = database.child("tickets")
                .queryOrdered(byChild: "buyerId")
                .queryEqual(toValue: userId)
            let snapshot = try await getData(for: query)
            guard let payload = snapshot.value as? [String: Any] else {
                if cachedTickets.isEmpty {
                    buyerTickets = []
                    errorMessage = "Unable to load tickets."
                } else {
                    buyerTickets = cachedTickets
                    errorMessage = "Showing saved tickets offline."
                }
                lastBuyerTicketsFetchAtByUserId[userId] = Date()
                return
            }

            let remoteTickets: [TicketSummary] = payload.compactMap { (entry: Dictionary<String, Any>.Element) -> TicketSummary? in
                let key = entry.key
                let value = entry.value
                guard let data = value as? [String: Any] else { return nil }
                return TicketSummary.fromFirebase(id: key, data: data)
            }
            .sorted(by: { (lhs: TicketSummary, rhs: TicketSummary) in lhs.issuedAt > rhs.issuedAt })

            buyerTickets = remoteTickets
            errorMessage = nil
            replaceCachedBuyerTickets(remoteTickets, userId: userId)
            lastBuyerTicketsFetchAtByUserId[userId] = Date()
        } catch {
            errorMessage = cachedTickets.isEmpty
                ? error.localizedDescription
                : "Showing saved tickets offline."
            if buyerTickets.isEmpty {
                buyerTickets = cachedTickets
            }
        }
    }

    func loadTicketsForOrder(orderId: String, sellerId: String, force: Bool = false) async {
        if !force,
           let lastFetchAt = lastOrderTicketsFetchAtByOrderId[orderId],
           Date().timeIntervalSince(lastFetchAt) < minimumRefreshInterval {
            return
        }
        isLoading = true
        defer { isLoading = false }
        do {
            let query = database.child("tickets")
                .queryOrdered(byChild: "orderId")
                .queryEqual(toValue: orderId)
            let snapshot = try await getData(for: query)
            guard let payload = snapshot.value as? [String: Any] else {
                orderTickets = []
                lastOrderTicketsFetchAtByOrderId[orderId] = Date()
                return
            }

            orderTickets = payload.compactMap { (entry: Dictionary<String, Any>.Element) -> TicketSummary? in
                let key = entry.key
                let value = entry.value
                guard let data = value as? [String: Any] else { return nil }
                guard data["sellerId"] as? String == sellerId else { return nil }
                return TicketSummary.fromFirebase(id: key, data: data)
            }
            .sorted(by: { (lhs: TicketSummary, rhs: TicketSummary) in lhs.issuedAt > rhs.issuedAt })
            lastOrderTicketsFetchAtByOrderId[orderId] = Date()
        } catch {
            errorMessage = error.localizedDescription
            orderTickets = []
        }
    }

    func disableTicket(ticketId: String, sellerId: String) async {
        do {
            let snapshot = try await getData(at: "tickets/\(ticketId)")
            guard let ticket = snapshot.value as? [String: Any] else {
                throw NSError(domain: "PulseEvents", code: -30, userInfo: [NSLocalizedDescriptionKey: "Ticket not found."])
            }
            guard ticket["sellerId"] as? String == sellerId else {
                throw NSError(domain: "PulseEvents", code: -31, userInfo: [NSLocalizedDescriptionKey: "Ticket belongs to another seller."])
            }
            guard ticket["status"] as? String == "active" else {
                throw NSError(domain: "PulseEvents", code: -32, userInfo: [NSLocalizedDescriptionKey: "Ticket already disabled."])
            }
            try await updateChildValues([
                "status": "disabled",
                "disabledAt": Date().timeIntervalSince1970,
                "updatedAt": Date().timeIntervalSince1970
            ], at: "tickets/\(ticketId)")
            lastOrderTicketsFetchAtByOrderId.removeAll()
            lastBuyerTicketsFetchAtByUserId.removeAll()
            scannerMessage = "Ticket \(ticketId.prefix(6)) disabled."
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func validateAndDisableTicket(withCode code: String, sellerId: String) async {
        do {
            let snapshot = try await queryByCode(code)
            guard let payload = snapshot.value as? [String: Any], let (ticketId, value) = payload.first else {
                throw NSError(domain: "PulseEvents", code: -33, userInfo: [NSLocalizedDescriptionKey: "Ticket code not found."])
            }
            guard let ticket = value as? [String: Any] else {
                throw NSError(domain: "PulseEvents", code: -34, userInfo: [NSLocalizedDescriptionKey: "Invalid ticket payload."])
            }
            guard ticket["sellerId"] as? String == sellerId else {
                throw NSError(domain: "PulseEvents", code: -35, userInfo: [NSLocalizedDescriptionKey: "This ticket belongs to another seller."])
            }
            guard ticket["status"] as? String == "active" else {
                throw NSError(domain: "PulseEvents", code: -36, userInfo: [NSLocalizedDescriptionKey: "Ticket already used or disabled."])
            }
            try await updateChildValues([
                "status": "disabled",
                "disabledAt": Date().timeIntervalSince1970,
                "updatedAt": Date().timeIntervalSince1970
            ], at: "tickets/\(ticketId)")
            lastOrderTicketsFetchAtByOrderId.removeAll()
            lastBuyerTicketsFetchAtByUserId.removeAll()
            scannerMessage = "Valid ticket. Access granted."
        } catch {
            scannerMessage = nil
            errorMessage = error.localizedDescription
        }
    }

    private func getData(at path: String) async throws -> DataSnapshot {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<DataSnapshot, Error>) in
            database.child(path).getData { error, snapshot in
                if let error {
                    continuation.resume(throwing: error)
                } else if let snapshot {
                    continuation.resume(returning: snapshot)
                } else {
                    continuation.resume(throwing: NSError(domain: "PulseEvents", code: -1))
                }
            }
        }
    }

    private func queryByCode(_ code: String) async throws -> DataSnapshot {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<DataSnapshot, Error>) in
            database.child("tickets")
                .queryOrdered(byChild: "code")
                .queryEqual(toValue: code)
                .getData { error, snapshot in
                    if let error {
                        continuation.resume(throwing: error)
                    } else if let snapshot {
                        continuation.resume(returning: snapshot)
                    } else {
                        continuation.resume(throwing: NSError(domain: "PulseEvents", code: -1))
                    }
                }
        }
    }

    private func getData(for query: DatabaseQuery) async throws -> DataSnapshot {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<DataSnapshot, Error>) in
            query.getData { error, snapshot in
                if let error {
                    continuation.resume(throwing: error)
                } else if let snapshot {
                    continuation.resume(returning: snapshot)
                } else {
                    continuation.resume(throwing: NSError(domain: "PulseEvents", code: -1))
                }
            }
        }
    }

    private func updateChildValues(_ values: [String: Any], at path: String) async throws {
        let payload: [AnyHashable: Any] = values.reduce(into: [:]) { result, pair in
            result[pair.key] = pair.value
        }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            database.child(path).updateChildValues(payload) { error, _ in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            }
        }
    }

    private func cachedBuyerTickets(userId: String) -> [TicketSummary] {
        do {
            let request = NSFetchRequest<NSManagedObject>(entityName: "Ticket")
            request.predicate = NSPredicate(format: "buyerId == %@", userId)
            request.sortDescriptors = [NSSortDescriptor(key: "issuedAt", ascending: false)]
            let objects = try viewContext.fetch(request)
            let tickets = objects.compactMap { self.cachedTicketSummary(from: $0) }
            if !tickets.isEmpty {
                return tickets
            }
        } catch { }
        return cachedBuyerTicketsFromDefaults(userId: userId)
    }

    private func replaceCachedBuyerTickets(_ tickets: [TicketSummary], userId: String) {
        cacheBuyerTicketsInDefaults(tickets, userId: userId)

        do {
            let request = NSFetchRequest<NSManagedObject>(entityName: "Ticket")
            request.predicate = NSPredicate(format: "buyerId == %@", userId)
            let existing = try viewContext.fetch(request)
            existing.forEach { viewContext.delete($0) }

            for ticket in tickets {
                let object = NSEntityDescription.insertNewObject(forEntityName: "Ticket", into: viewContext)
                object.setValue(ticket.id, forKey: "id")
                object.setValue(ticket.code, forKey: "code")
                object.setValue(ticket.buyerId, forKey: "buyerId")
                object.setValue(ticket.sellerId, forKey: "sellerId")
                object.setValue(ticket.orderId, forKey: "orderIdRaw")
                object.setValue(ticket.eventId, forKey: "eventIdRaw")
                object.setValue(ticket.eventTitle, forKey: "eventTitle")
                object.setValue(ticket.ticketTypeId, forKey: "ticketTypeIdRaw")
                object.setValue(ticket.ticketTypeName, forKey: "ticketTypeName")
                object.setValue(ticket.status, forKey: "statusRaw")
                object.setValue(ticket.issuedAt, forKey: "issuedAt")
                object.setValue(ticket.disabledAt, forKey: "disabledAt")
            }

            if viewContext.hasChanges {
                try viewContext.save()
            }
        } catch { }
    }

    private func cachedTicketSummary(from object: NSManagedObject) -> TicketSummary? {
        guard
            let id = object.value(forKey: "id") as? String,
            let code = object.value(forKey: "code") as? String,
            let buyerId = object.value(forKey: "buyerId") as? String,
            let sellerId = object.value(forKey: "sellerId") as? String,
            let orderId = object.value(forKey: "orderIdRaw") as? String,
            let eventId = object.value(forKey: "eventIdRaw") as? String,
            let eventTitle = object.value(forKey: "eventTitle") as? String,
            let issuedAt = object.value(forKey: "issuedAt") as? Date
        else {
            return nil
        }

        return TicketSummary(
            id: id,
            code: code,
            buyerId: buyerId,
            sellerId: sellerId,
            orderId: orderId,
            eventId: eventId,
            eventTitle: eventTitle,
            ticketTypeId: object.value(forKey: "ticketTypeIdRaw") as? String ?? "",
            ticketTypeName: object.value(forKey: "ticketTypeName") as? String ?? "Ticket",
            status: object.value(forKey: "statusRaw") as? String ?? "active",
            issuedAt: issuedAt,
            disabledAt: object.value(forKey: "disabledAt") as? Date
        )
    }

    private func cacheBuyerTicketsInDefaults(_ tickets: [TicketSummary], userId: String) {
        do {
            let payload = try JSONEncoder().encode(tickets)
            defaults.set(payload, forKey: defaultsTicketCacheKey(for: userId))
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func cachedBuyerTicketsFromDefaults(userId: String) -> [TicketSummary] {
        guard let payload = defaults.data(forKey: defaultsTicketCacheKey(for: userId)) else {
            return []
        }
        return (try? JSONDecoder().decode([TicketSummary].self, from: payload)) ?? []
    }

    private func defaultsTicketCacheKey(for userId: String) -> String {
        "tickets.cache.\(userId)"
    }
}
