import FirebaseDatabase
import FirebaseStorage
import Foundation
import Observation

@Observable
final class EventController {
    var events: [EventSummary] = []
    var sellerEvents: [EventSummary] = []
    var isLoading = false
    var errorMessage: String?

    private let database: DatabaseReference
    private let storage: StorageReference
    private let minimumRefreshInterval: TimeInterval = 20
    private var lastEventsFetchAt: Date?
    private var lastSellerEventsFetchAtBySellerId: [String: Date] = [:]

    init(
        database: DatabaseReference = Database.database().reference(),
        storage: StorageReference = Storage.storage().reference()
    ) {
        self.database = database
        self.storage = storage
    }

    func loadEvents(force: Bool = false) async {
        if !force,
           let lastEventsFetchAt,
           Date().timeIntervalSince(lastEventsFetchAt) < minimumRefreshInterval {
            return
        }
        errorMessage = nil
        isLoading = true
        defer { isLoading = false }
        do {
            let query = database.child("events")
                .queryOrdered(byChild: "isActive")
                .queryEqual(toValue: true)
            let snapshot = try await getData(for: query)
            guard let payload = snapshot.value as? [String: Any] else {
                events = []
                lastEventsFetchAt = Date()
                return
            }
            events = payload.compactMap { key, value in
                guard let data = value as? [String: Any] else { return nil }
                return EventSummary.fromFirebase(id: key, data: data)
            }
            .filter(\.isActive)
            .sorted(by: { $0.startDate < $1.startDate })
            lastEventsFetchAt = Date()
        } catch {
            errorMessage = error.localizedDescription
            events = []
        }
    }

    func loadSellerEvents(forSellerId sellerId: String, force: Bool = false) async {
        if !force,
           let lastFetchAt = lastSellerEventsFetchAtBySellerId[sellerId],
           Date().timeIntervalSince(lastFetchAt) < minimumRefreshInterval {
            return
        }
        errorMessage = nil
        isLoading = true
        defer { isLoading = false }
        do {
            let query = database.child("events")
                .queryOrdered(byChild: "sellerId")
                .queryEqual(toValue: sellerId)
            let snapshot = try await getData(for: query)
            guard let payload = snapshot.value as? [String: Any] else {
                sellerEvents = []
                lastSellerEventsFetchAtBySellerId[sellerId] = Date()
                return
            }
            sellerEvents = payload.compactMap { key, value in
                guard
                    let data = value as? [String: Any],
                    let summary = EventSummary.fromFirebase(id: key, data: data)
                else {
                    return nil
                }
                return summary
            }
            .sorted(by: { $0.startDate < $1.startDate })
            lastSellerEventsFetchAtBySellerId[sellerId] = Date()
        } catch {
            errorMessage = error.localizedDescription
            sellerEvents = []
        }
    }

    func createEvent(
        title: String,
        details: String,
        category: String,
        locationName: String,
        latitude: Double?,
        longitude: Double?,
        startDate: Date,
        endDate: Date,
        doorsOpenDate: Date,
        sellerId: String,
        ticketTypes: [TicketTypeDraft],
        heroImageData: Data?
    ) async {
        errorMessage = nil
        do {
            let ref = database.child("events").childByAutoId()
            guard let key = ref.key else {
                throw NSError(domain: "PulseEvents", code: -1)
            }
            let resolvedTicketTypes = try buildTicketTypesPayload(from: ticketTypes)
            let heroImageURL = try await uploadEventImageIfNeeded(
                heroImageData,
                eventId: key,
                sellerId: sellerId
            )
            var payload: [String: Any] = [
                "title": title,
                "details": details,
                "category": category,
                "locationName": locationName,
                "heroImageURL": heroImageURL as Any,
                "startDate": startDate.timeIntervalSince1970,
                "endDate": endDate.timeIntervalSince1970,
                "doorsOpenDate": doorsOpenDate.timeIntervalSince1970,
                "sellerId": sellerId,
                "createdAt": Date().timeIntervalSince1970,
                "updatedAt": Date().timeIntervalSince1970,
                "isActive": true,
                "ticketTypes": resolvedTicketTypes
            ]
            if let latitude, let longitude {
                payload["latitude"] = latitude
                payload["longitude"] = longitude
            }
            try await setValue(payload, at: "events/\(key)")
            invalidateEventCaches(for: sellerId)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func updateEvent(
        eventId: String,
        title: String,
        details: String,
        category: String,
        locationName: String,
        latitude: Double?,
        longitude: Double?,
        startDate: Date,
        endDate: Date,
        doorsOpenDate: Date,
        heroImageData: Data?,
        removeHeroImage: Bool,
        additionalTicketTypes: [TicketTypeDraft] = []
    ) async {
        errorMessage = nil
        do {
            let eventSnapshot = try await getData(at: "events/\(eventId)")
            let existingPayload = eventSnapshot.value as? [String: Any]
            let existingHeroImageURL = existingPayload?["heroImageURL"] as? String
            guard let existingSellerId = existingPayload?["sellerId"] as? String else {
                throw NSError(domain: "PulseEvents", code: -3, userInfo: [NSLocalizedDescriptionKey: "Unable to resolve event owner."])
            }

            var updates: [String: Any?] = [
                "title": title,
                "details": details,
                "category": category,
                "locationName": locationName,
                "latitude": latitude,
                "longitude": longitude,
                "startDate": startDate.timeIntervalSince1970,
                "endDate": endDate.timeIntervalSince1970,
                "doorsOpenDate": doorsOpenDate.timeIntervalSince1970,
                "updatedAt": Date().timeIntervalSince1970
            ]

            if let heroImageData {
                let newImageURL = try await uploadEventImage(
                    heroImageData,
                    eventId: eventId,
                    sellerId: existingSellerId
                )
                updates["heroImageURL"] = newImageURL
                if let existingHeroImageURL, existingHeroImageURL != newImageURL {
                    await deleteStorageFile(at: existingHeroImageURL)
                }
            } else if removeHeroImage {
                updates["heroImageURL"] = nil
                if let existingHeroImageURL {
                    await deleteStorageFile(at: existingHeroImageURL)
                }
            }

            try await updateChildValuesAllowingNil(updates, at: "events/\(eventId)")
            let additionalTicketUpdates = try buildAdditionalTicketTypeUpdates(from: additionalTicketTypes, eventId: eventId)
            if !additionalTicketUpdates.isEmpty {
                try await updateChildValuesAllowingNil(additionalTicketUpdates)
            }
            invalidateEventCaches(for: existingSellerId)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func deleteEvent(eventId: String, sellerId: String) async {
        errorMessage = nil
        do {
            let eventSnapshot = try await getData(at: "events/\(eventId)")
            let ordersSnapshot = try await getData(at: "orders")
            let ticketsSnapshot = try await getData(at: "tickets")
            var updates: [String: Any?] = [
                "events/\(eventId)": nil
            ]

            if let orders = ordersSnapshot.value as? [String: Any] {
                for (orderId, orderValue) in orders {
                    guard let order = orderValue as? [String: Any] else { continue }
                    guard order["eventId"] as? String == eventId else { continue }
                    let buyerId = order["buyerId"] as? String ?? ""
                    updates["orders/\(orderId)"] = nil
                    updates["ordersByUser/\(buyerId)/\(orderId)"] = nil
                    updates["ordersBySeller/\(sellerId)/\(orderId)"] = nil
                }
            }

            if let tickets = ticketsSnapshot.value as? [String: Any] {
                for (ticketId, ticketValue) in tickets {
                    guard let ticket = ticketValue as? [String: Any] else { continue }
                    guard ticket["eventId"] as? String == eventId else { continue }
                    let buyerId = ticket["buyerId"] as? String ?? ""
                    updates["tickets/\(ticketId)"] = nil
                    updates["ticketsByUser/\(buyerId)/\(ticketId)"] = nil
                    updates["ticketsBySeller/\(sellerId)/\(ticketId)"] = nil
                }
            }

            try await updateChildValuesAllowingNil(updates)
            if let eventPayload = eventSnapshot.value as? [String: Any],
               let heroImageURL = eventPayload["heroImageURL"] as? String {
                await deleteStorageFile(at: heroImageURL)
            }
            invalidateEventCaches(for: sellerId)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func buildTicketTypesPayload(from drafts: [TicketTypeDraft]) throws -> [String: Any] {
        let validDrafts = try validatedTicketDrafts(from: drafts)
        guard !validDrafts.isEmpty else {
            throw NSError(domain: "PulseEvents", code: -2, userInfo: [NSLocalizedDescriptionKey: "At least one valid ticket type is required."])
        }

        var payload: [String: Any] = [:]
        for draft in validDrafts {
            let key = UUID().uuidString
            payload[key] = payloadForTicketType(draft)
        }
        return payload
    }

    private func buildAdditionalTicketTypeUpdates(from drafts: [TicketTypeDraft], eventId: String) throws -> [String: Any?] {
        let validDrafts = try validatedTicketDrafts(from: drafts)
        guard !validDrafts.isEmpty else { return [:] }

        var payload: [String: Any?] = [:]
        for draft in validDrafts {
            let key = UUID().uuidString
            payload["events/\(eventId)/ticketTypes/\(key)"] = payloadForTicketType(draft)
        }
        return payload
    }

    private func payloadForTicketType(_ draft: TicketTypeDraft) -> [String: Any] {
        [
            "name": draft.name.trimmingCharacters(in: .whitespacesAndNewlines),
            "priceCents": draft.priceCents ?? 0,
            "capacity": draft.capacity ?? 0,
            "remaining": draft.capacity ?? 0,
            "currencyCode": "usd"
        ]
    }

    private func validatedTicketDrafts(from drafts: [TicketTypeDraft]) throws -> [TicketTypeDraft] {
        let nonBlankDrafts = drafts.filter { !isDraftBlank($0) }
        guard !nonBlankDrafts.isEmpty else { return [] }

        for draft in nonBlankDrafts {
            let hasValidName = !draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            let hasValidPrice = draft.priceCents != nil
            let hasValidCapacity = draft.capacity != nil
            guard hasValidName && hasValidPrice && hasValidCapacity else {
                throw NSError(
                    domain: "PulseEvents",
                    code: -26,
                    userInfo: [NSLocalizedDescriptionKey: "Each ticket type must include name, price, and capacity."]
                )
            }
        }
        return nonBlankDrafts
    }

    private func isDraftBlank(_ draft: TicketTypeDraft) -> Bool {
        draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            draft.priceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            draft.capacityText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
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

    private func updateChildValuesAllowingNil(_ values: [String: Any?], at path: String) async throws {
        let payload: [AnyHashable: Any] = values.reduce(into: [:]) { result, pair in
            result[pair.key] = pair.value ?? NSNull()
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

    private func uploadEventImageIfNeeded(
        _ imageData: Data?,
        eventId: String,
        sellerId: String
    ) async throws -> String? {
        guard let imageData else { return nil }
        return try await uploadEventImage(imageData, eventId: eventId, sellerId: sellerId)
    }

    private func uploadEventImage(_ imageData: Data, eventId: String, sellerId: String) async throws -> String {
        let path = "eventImages/\(sellerId)/\(eventId)/hero.jpg"
        let metadata = StorageMetadata()
        metadata.contentType = "image/jpeg"

        let imageRef = storage.child(path)
        _ = try await imageRef.putDataAsync(imageData, metadata: metadata)
        let downloadURL = try await imageRef.downloadURL()
        return downloadURL.absoluteString
    }

    private func deleteStorageFile(at urlString: String) async {
        guard let url = URL(string: urlString) else { return }
        do {
            let reference = Storage.storage().reference(forURL: url.absoluteString)
            try await reference.delete()
        } catch { }
    }

    private func updateChildValuesAllowingNil(_ values: [String: Any?]) async throws {
        let payload: [AnyHashable: Any] = values.reduce(into: [:]) { result, pair in
            result[pair.key] = pair.value ?? NSNull()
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

    private func invalidateEventCaches(for sellerId: String?) {
        lastEventsFetchAt = nil
        if let sellerId {
            lastSellerEventsFetchAtBySellerId[sellerId] = nil
        } else {
            lastSellerEventsFetchAtBySellerId.removeAll()
        }
    }
}
