import Foundation

struct OrderSummary: Identifiable {
    let id: String
    let buyerId: String
    let sellerId: String
    let eventId: String
    let eventTitle: String
    let totalCents: Int64
    let currencyCode: String
    let status: String
    let paymentIntentId: String?
    let createdAt: Date
    let ticketCount: Int
    let ticketSelections: [OrderTicketSelection]

    static func fromFirebase(id: String, data: [String: Any]) -> OrderSummary? {
        guard
            let buyerId = data["buyerId"] as? String,
            let sellerId = data["sellerId"] as? String,
            let eventId = data["eventId"] as? String
        else {
            return nil
        }

        let selectionsPayload = data["ticketSelections"] as? [[String: Any]] ?? []
        let selections = selectionsPayload.compactMap(OrderTicketSelection.fromFirebase)
        let totalTickets = selections.reduce(0) { $0 + $1.quantity }
        let createdTimestamp = data["createdAt"] as? TimeInterval ?? Date().timeIntervalSince1970

        return OrderSummary(
            id: id,
            buyerId: buyerId,
            sellerId: sellerId,
            eventId: eventId,
            eventTitle: data["eventTitle"] as? String ?? "Event",
            totalCents: data["totalCents"] as? Int64 ?? Int64(data["totalCents"] as? Int ?? 0),
            currencyCode: (data["currencyCode"] as? String ?? "usd").lowercased(),
            status: data["status"] as? String ?? "pending",
            paymentIntentId: data["paymentIntentId"] as? String,
            createdAt: Date(timeIntervalSince1970: createdTimestamp),
            ticketCount: totalTickets,
            ticketSelections: selections
        )
    }
}

struct OrderTicketSelection: Hashable {
    let ticketTypeId: String
    let ticketTypeName: String
    let quantity: Int
    let unitPriceCents: Int64

    static func fromFirebase(_ data: [String: Any]) -> OrderTicketSelection? {
        guard
            let ticketTypeId = data["ticketTypeId"] as? String,
            let ticketTypeName = data["ticketTypeName"] as? String,
            let quantity = data["quantity"] as? Int
        else {
            return nil
        }
        let unitPriceCents = data["unitPriceCents"] as? Int64 ?? Int64(data["unitPriceCents"] as? Int ?? 0)
        return OrderTicketSelection(
            ticketTypeId: ticketTypeId,
            ticketTypeName: ticketTypeName,
            quantity: quantity,
            unitPriceCents: unitPriceCents
        )
    }
}

extension OrderSummary {
    var totalAmountText: String {
        CurrencyFormatter.string(cents: totalCents, currencyCode: currencyCode)
    }
}
