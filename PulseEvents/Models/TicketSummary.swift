import Foundation

struct TicketSummary: Identifiable, Codable {
    let id: String
    let code: String
    let buyerId: String
    let sellerId: String
    let orderId: String
    let eventId: String
    let eventTitle: String
    let ticketTypeId: String
    let ticketTypeName: String
    let status: String
    let issuedAt: Date
    let disabledAt: Date?

    static func fromFirebase(id: String, data: [String: Any]) -> TicketSummary? {
        guard
            let code = data["code"] as? String,
            let buyerId = data["buyerId"] as? String,
            let sellerId = data["sellerId"] as? String,
            let orderId = data["orderId"] as? String,
            let eventId = data["eventId"] as? String
        else {
            return nil
        }

        let issuedAt = Date(timeIntervalSince1970: data["issuedAt"] as? TimeInterval ?? Date().timeIntervalSince1970)
        let disabledTimestamp = data["disabledAt"] as? TimeInterval

        return TicketSummary(
            id: id,
            code: code,
            buyerId: buyerId,
            sellerId: sellerId,
            orderId: orderId,
            eventId: eventId,
            eventTitle: data["eventTitle"] as? String ?? "Event",
            ticketTypeId: data["ticketTypeId"] as? String ?? "",
            ticketTypeName: data["ticketTypeName"] as? String ?? "Ticket",
            status: data["status"] as? String ?? "active",
            issuedAt: issuedAt,
            disabledAt: disabledTimestamp.map { Date(timeIntervalSince1970: $0) }
        )
    }
}
