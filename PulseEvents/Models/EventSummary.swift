import Foundation

struct EventSummary: Identifiable {
    let id: String
    let sellerId: String
    let title: String
    let details: String
    let category: String
    let locationName: String
    let latitude: Double?
    let longitude: Double?
    let heroImageURL: URL?
    let startDate: Date
    let endDate: Date
    let doorsOpenDate: Date?
    let isActive: Bool
    let ticketTypes: [TicketTypeSummary]

    static func fromFirebase(id: String, data: [String: Any]) -> EventSummary? {
        guard
            let title = data["title"] as? String,
            let sellerId = data["sellerId"] as? String
        else {
            return nil
        }

        let startTimestamp = data["startDate"] as? TimeInterval ?? Date().timeIntervalSince1970
        let endTimestamp = data["endDate"] as? TimeInterval ?? startTimestamp
        let doorsOpenTimestamp = data["doorsOpenDate"] as? TimeInterval
        let ticketTypesPayload = data["ticketTypes"] as? [String: Any] ?? [:]
        let coordinatePair = Self.coordinatePair(from: data)
        let ticketTypes: [TicketTypeSummary] = ticketTypesPayload
            .compactMap { (entry: Dictionary<String, Any>.Element) -> TicketTypeSummary? in
                let (key, value) = entry
                guard let payload = value as? [String: Any] else { return nil }
                return TicketTypeSummary.fromFirebase(id: key, data: payload)
            }
            .sorted { (lhs: TicketTypeSummary, rhs: TicketTypeSummary) in
                lhs.priceCents < rhs.priceCents
            }

        return EventSummary(
            id: id,
            sellerId: sellerId,
            title: title,
            details: data["details"] as? String ?? "",
            category: data["category"] as? String ?? "Event",
            locationName: data["locationName"] as? String ?? "TBA",
            latitude: coordinatePair?.latitude,
            longitude: coordinatePair?.longitude,
            heroImageURL: URL(string: data["heroImageURL"] as? String ?? ""),
            startDate: Date(timeIntervalSince1970: startTimestamp),
            endDate: Date(timeIntervalSince1970: endTimestamp),
            doorsOpenDate: doorsOpenTimestamp.map { Date(timeIntervalSince1970: $0) },
            isActive: data["isActive"] as? Bool ?? true,
            ticketTypes: ticketTypes
        )
    }

    var subtitle: String { category }
    var locationText: String { locationName }
    var dateText: String { DateFormatter.shortMonthDay.string(from: startDate) }
    var heroImageStoragePath: String { "eventImages/\(sellerId)/\(id)/hero.jpg" }
    var doorsOpenText: String {
        let doorDate = doorsOpenDate ?? startDate
        return doorDate.formatted(date: .omitted, time: .shortened)
    }

    var hasLocationCoordinates: Bool {
        latitude != nil && longitude != nil
    }

    private static func coordinatePair(from data: [String: Any]) -> (latitude: Double, longitude: Double)? {
        let directLatitude = doubleValue(data["latitude"])
        let directLongitude = doubleValue(data["longitude"])
        if let pair = validatedCoordinate(latitude: directLatitude, longitude: directLongitude) {
            return pair
        }

        if let location = data["location"] as? [String: Any] {
            let nestedLatitude = doubleValue(location["latitude"])
            let nestedLongitude = doubleValue(location["longitude"]) ?? doubleValue(location["lng"])
            return validatedCoordinate(latitude: nestedLatitude, longitude: nestedLongitude)
        }

        return nil
    }

    private static func validatedCoordinate(latitude: Double?, longitude: Double?) -> (latitude: Double, longitude: Double)? {
        guard let latitude, let longitude else { return nil }
        guard (-90...90).contains(latitude), (-180...180).contains(longitude) else { return nil }
        return (latitude, longitude)
    }
}

struct TicketTypeSummary: Identifiable, Hashable {
    let id: String
    let name: String
    let priceCents: Int64
    let capacity: Int
    let remaining: Int
    let currencyCode: String

    static func fromFirebase(id: String, data: [String: Any]) -> TicketTypeSummary? {
        guard let name = data["name"] as? String else { return nil }
        return TicketTypeSummary(
            id: id,
            name: name,
            priceCents: int64Value(data["priceCents"]),
            capacity: intValue(data["capacity"]),
            remaining: intValue(data["remaining"]),
            currencyCode: (data["currencyCode"] as? String ?? "usd").lowercased()
        )
    }
}

private func intValue(_ value: Any?) -> Int {
    if let value = value as? Int { return value }
    if let value = value as? Int64 { return Int(value) }
    if let value = value as? Double { return Int(value) }
    if let value = value as? String, let int = Int(value) { return int }
    if let value = value as? String, let double = Double(value) { return Int(double) }
    if let value = value as? NSNumber { return value.intValue }
    return 0
}

private func int64Value(_ value: Any?) -> Int64 {
    if let value = value as? Int64 { return value }
    if let value = value as? Int { return Int64(value) }
    if let value = value as? Double { return Int64(value) }
    if let value = value as? String, let int = Int64(value) { return int }
    if let value = value as? String, let double = Double(value) { return Int64(double) }
    if let value = value as? NSNumber { return value.int64Value }
    return 0
}

private func doubleValue(_ value: Any?) -> Double? {
    if let value = value as? Double { return value }
    if let value = value as? Float { return Double(value) }
    if let value = value as? Int { return Double(value) }
    if let value = value as? Int64 { return Double(value) }
    if let value = value as? NSNumber { return value.doubleValue }
    if let value = value as? String { return Double(value) }
    return nil
}

struct TicketTypeDraft: Identifiable, Hashable {
    let id: String
    var name: String
    var priceText: String
    var capacityText: String

    init(id: String = UUID().uuidString, name: String = "", priceText: String = "", capacityText: String = "") {
        self.id = id
        self.name = name
        self.priceText = priceText
        self.capacityText = capacityText
    }

    var priceCents: Int64? {
        guard let value = Double(priceText), value > 0 else { return nil }
        return Int64((value * 100.0).rounded())
    }

    var capacity: Int? {
        guard let value = Int(capacityText), value > 0 else { return nil }
        return value
    }
}

private extension DateFormatter {
    static let shortMonthDay: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter
    }()
}
