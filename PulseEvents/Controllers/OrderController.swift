import FirebaseDatabase
import Foundation
import Observation

@Observable
final class OrderController {
    var buyerOrders: [OrderSummary] = []
    var sellerOrders: [OrderSummary] = []
    var isLoading = false
    var errorMessage: String?

    private let database: DatabaseReference
    private let minimumRefreshInterval: TimeInterval = 15
    private var lastBuyerOrdersFetchAtByUserId: [String: Date] = [:]
    private var lastSellerOrdersFetchAtBySellerId: [String: Date] = [:]

    init(database: DatabaseReference = Database.database().reference()) {
        self.database = database
    }

    func loadOrders(forUserId userId: String, force: Bool = false) async {
        if !force,
           let lastFetchAt = lastBuyerOrdersFetchAtByUserId[userId],
           Date().timeIntervalSince(lastFetchAt) < minimumRefreshInterval {
            return
        }
        isLoading = true
        defer { isLoading = false }
        do {
            let query = database.child("orders")
                .queryOrdered(byChild: "buyerId")
                .queryEqual(toValue: userId)
            let snapshot = try await getData(for: query)
            guard let payload = snapshot.value as? [String: Any] else {
                buyerOrders = []
                lastBuyerOrdersFetchAtByUserId[userId] = Date()
                return
            }

            buyerOrders = payload.compactMap { key, value in
                guard let data = value as? [String: Any] else { return nil }
                return OrderSummary.fromFirebase(id: key, data: data)
            }
            .sorted(by: { $0.createdAt > $1.createdAt })
            lastBuyerOrdersFetchAtByUserId[userId] = Date()
        } catch {
            errorMessage = error.localizedDescription
            buyerOrders = []
        }
    }

    func loadSellerOrders(forSellerId sellerId: String, force: Bool = false) async {
        if !force,
           let lastFetchAt = lastSellerOrdersFetchAtBySellerId[sellerId],
           Date().timeIntervalSince(lastFetchAt) < minimumRefreshInterval {
            return
        }
        isLoading = true
        defer { isLoading = false }
        do {
            let query = database.child("orders")
                .queryOrdered(byChild: "sellerId")
                .queryEqual(toValue: sellerId)
            let snapshot = try await getData(for: query)
            guard let payload = snapshot.value as? [String: Any] else {
                sellerOrders = []
                lastSellerOrdersFetchAtBySellerId[sellerId] = Date()
                return
            }

            sellerOrders = payload.compactMap { key, value in
                guard let data = value as? [String: Any] else { return nil }
                return OrderSummary.fromFirebase(id: key, data: data)
            }
            .sorted(by: { $0.createdAt > $1.createdAt })
            lastSellerOrdersFetchAtBySellerId[sellerId] = Date()
        } catch {
            errorMessage = error.localizedDescription
            sellerOrders = []
        }
    }

    func createPendingOrder(
        buyerId: String,
        event: EventSummary,
        selections: [TicketTypeSummary: Int]
    ) async throws -> OrderSummary {
        let normalizedSelections = selections
            .filter { $0.value > 0 }
            .map { (ticketType: $0.key, quantity: $0.value) }

        guard !normalizedSelections.isEmpty else {
            throw NSError(domain: "PulseEvents", code: -20, userInfo: [NSLocalizedDescriptionKey: "Select at least one ticket."])
        }

        let latestRemainingByTicketType = try await remainingInventoryByTicketType(eventId: event.id)
        for pair in normalizedSelections {
            let remaining = max(0, latestRemainingByTicketType[pair.ticketType.id] ?? 0)
            guard remaining > 0 else {
                throw NSError(
                    domain: "PulseEvents",
                    code: -23,
                    userInfo: [NSLocalizedDescriptionKey: "\(pair.ticketType.name) is sold out."]
                )
            }
            guard pair.quantity <= remaining else {
                throw NSError(
                    domain: "PulseEvents",
                    code: -24,
                    userInfo: [NSLocalizedDescriptionKey: "Only \(remaining) \(pair.ticketType.name) ticket(s) left."]
                )
            }
        }

        let totalCents = normalizedSelections.reduce(Int64(0)) { partial, pair in
            partial + (pair.ticketType.priceCents * Int64(pair.quantity))
        }

        let orderRef = database.child("orders").childByAutoId()
        guard let orderId = orderRef.key else {
            throw NSError(domain: "PulseEvents", code: -21, userInfo: [NSLocalizedDescriptionKey: "Could not create order id."])
        }

        let selectionsPayload: [[String: Any]] = normalizedSelections.map { pair in
            [
                "ticketTypeId": pair.ticketType.id,
                "ticketTypeName": pair.ticketType.name,
                "quantity": pair.quantity,
                "unitPriceCents": pair.ticketType.priceCents
            ]
        }

        let payload: [String: Any] = [
            "buyerId": buyerId,
            "sellerId": event.sellerId,
            "eventId": event.id,
            "eventTitle": event.title,
            "totalCents": totalCents,
            "currencyCode": "usd",
            "status": "pending",
            "ticketSelections": selectionsPayload,
            "createdAt": Date().timeIntervalSince1970,
            "updatedAt": Date().timeIntervalSince1970
        ]

        try await setValue(payload, at: "orders/\(orderId)")
        try await setValue(true, at: "ordersByUser/\(buyerId)/\(orderId)")
        try await setValue(true, at: "ordersBySeller/\(event.sellerId)/\(orderId)")
        invalidateOrderCaches(buyerId: buyerId, sellerId: event.sellerId)

        guard let order = OrderSummary.fromFirebase(id: orderId, data: payload) else {
            throw NSError(domain: "PulseEvents", code: -22, userInfo: [NSLocalizedDescriptionKey: "Could not decode created order."])
        }
        return order
    }

    func markOrderCanceled(orderId: String) async {
        do {
            let snapshot = try await getData(at: "orders/\(orderId)/status")
            let status = snapshot.value as? String ?? ""
            guard status == "pending" || status == "payment_pending" else { return }
            try await updateChildValues(["status": "canceled", "updatedAt": Date().timeIntervalSince1970], at: "orders/\(orderId)")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func markOrderNeedsReview(orderId: String, reason: String) async {
        do {
            let snapshot = try await getData(at: "orders/\(orderId)/status")
            let status = snapshot.value as? String ?? ""
            guard status != "confirmed" else { return }
            try await updateChildValues([
                "status": "fulfillment_error",
                "fulfillmentError": reason,
                "updatedAt": Date().timeIntervalSince1970
            ], at: "orders/\(orderId)")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func confirmOrderAndIssueTickets(order: OrderSummary) async throws {
        let currentStatusSnapshot = try await getData(at: "orders/\(order.id)/status")
        let currentStatus = currentStatusSnapshot.value as? String ?? ""
        if currentStatus == "confirmed" {
            return
        }

        let issuedCounts = try await issuedTicketCountsForOrder(orderId: order.id)
        let pendingSelections: [(selection: OrderTicketSelection, missingQuantity: Int)] = order.ticketSelections.compactMap { selection in
            let issued = issuedCounts[selection.ticketTypeId, default: 0]
            let missing = max(0, selection.quantity - issued)
            guard missing > 0 else { return nil }
            return (selection, missing)
        }

        if pendingSelections.isEmpty {
            try? await updateChildValues([
                "status": "confirmed",
                "updatedAt": Date().timeIntervalSince1970
            ], at: "orders/\(order.id)")
            invalidateOrderCaches(buyerId: order.buyerId, sellerId: order.sellerId)
            return
        }

        let ticketTypesSnapshot = try await getData(at: "events/\(order.eventId)/ticketTypes")
        let ticketTypesPayload = ticketTypesSnapshot.value as? [String: Any] ?? [:]

        var updates: [String: Any] = [
            "orders/\(order.id)/status": "confirmed",
            "orders/\(order.id)/updatedAt": Date().timeIntervalSince1970
        ]

        for item in pendingSelections {
            let selection = item.selection
            let ticketTypePayload = ticketTypesPayload[selection.ticketTypeId] as? [String: Any]
            let currentRemaining = max(0, intValue(ticketTypePayload?["remaining"]))
            guard currentRemaining >= item.missingQuantity else {
                let message = "Not enough remaining \(selection.ticketTypeName) tickets to fulfill this order."
                try? await updateChildValues([
                    "status": "fulfillment_error",
                    "fulfillmentError": message,
                    "updatedAt": Date().timeIntervalSince1970
                ], at: "orders/\(order.id)")
                throw NSError(domain: "PulseEvents", code: -25, userInfo: [NSLocalizedDescriptionKey: message])
            }
            let updatedRemaining = max(0, currentRemaining - item.missingQuantity)
            updates["events/\(order.eventId)/ticketTypes/\(selection.ticketTypeId)/remaining"] = updatedRemaining

            for _ in 0..<item.missingQuantity {
                let ticketId = UUID().uuidString
                let code = UUID().uuidString.replacingOccurrences(of: "-", with: "").uppercased()
                updates["tickets/\(ticketId)"] = [
                    "code": code,
                    "orderId": order.id,
                    "eventId": order.eventId,
                    "eventTitle": order.eventTitle,
                    "ticketTypeId": selection.ticketTypeId,
                    "ticketTypeName": selection.ticketTypeName,
                    "buyerId": order.buyerId,
                    "sellerId": order.sellerId,
                    "status": "active",
                    "issuedAt": Date().timeIntervalSince1970,
                    "updatedAt": Date().timeIntervalSince1970
                ]
                updates["ticketsByUser/\(order.buyerId)/\(ticketId)"] = true
                updates["ticketsBySeller/\(order.sellerId)/\(ticketId)"] = true
            }
        }

        try await updateRootChildValues(updates)
        invalidateOrderCaches(buyerId: order.buyerId, sellerId: order.sellerId)
    }

    private func issuedTicketCountsForOrder(orderId: String) async throws -> [String: Int] {
        let payload = try await issuedTicketsPayloadForOrder(orderId: orderId)
        return payload.values.reduce(into: [String: Int]()) { counts, value in
            guard let data = value as? [String: Any] else { return }
            let ticketTypeId = data["ticketTypeId"] as? String ?? ""
            guard !ticketTypeId.isEmpty else { return }
            counts[ticketTypeId, default: 0] += 1
        }
    }

    private func issuedTicketsPayloadForOrder(orderId: String) async throws -> [String: Any] {
        let query = database.child("tickets")
            .queryOrdered(byChild: "orderId")
            .queryEqual(toValue: orderId)

        let snapshot = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<DataSnapshot, Error>) in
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

        return snapshot.value as? [String: Any] ?? [:]
    }

    private func setValue(_ value: Any, at path: String) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            database.child(path).setValue(value) { error, _ in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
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

    private func updateRootChildValues(_ values: [String: Any]) async throws {
        let payload: [AnyHashable: Any] = values.reduce(into: [:]) { result, pair in
            result[pair.key] = pair.value
        }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            database.updateChildValues(payload) { error, _ in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            }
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

    private func intValue(_ value: Any?) -> Int {
        if let value = value as? Int { return value }
        if let value = value as? Int64 { return Int(value) }
        if let value = value as? Double { return Int(value) }
        if let value = value as? NSNumber { return value.intValue }
        if let value = value as? String, let int = Int(value) { return int }
        if let value = value as? String, let double = Double(value) { return Int(double) }
        return 0
    }

    private func remainingInventoryByTicketType(eventId: String) async throws -> [String: Int] {
        let snapshot = try await getData(at: "events/\(eventId)/ticketTypes")
        guard let payload = snapshot.value as? [String: Any] else {
            return [:]
        }

        return payload.reduce(into: [String: Int]()) { result, pair in
            guard let ticketTypeData = pair.value as? [String: Any] else { return }
            result[pair.key] = max(0, intValue(ticketTypeData["remaining"]))
        }
    }

    private func invalidateOrderCaches(buyerId: String?, sellerId: String?) {
        if let buyerId {
            lastBuyerOrdersFetchAtByUserId[buyerId] = nil
        }
        if let sellerId {
            lastSellerOrdersFetchAtBySellerId[sellerId] = nil
        }
    }
}
