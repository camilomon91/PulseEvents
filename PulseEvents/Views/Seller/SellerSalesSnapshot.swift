import Foundation

struct EventSalesSnapshot: Identifiable {
    let id: String
    let title: String
    let totalTicketsSold: Int
    let totalRevenueCents: Int64
    let ticketDetails: [TicketSalesDetail]

    init(event: EventSummary) {
        id = event.id
        title = event.title
        ticketDetails = event.ticketTypes.map(TicketSalesDetail.init(ticketType:))
        totalTicketsSold = ticketDetails.reduce(0) { $0 + $1.soldCount }
        totalRevenueCents = ticketDetails.reduce(0) { $0 + $1.revenueCents }
    }

    var totalRevenueText: String {
        currencyText(for: totalRevenueCents, currencyCode: "usd")
    }
}

struct TicketSalesDetail: Identifiable {
    let id: String
    let name: String
    let soldCount: Int
    let revenueCents: Int64
    let currencyCode: String

    init(ticketType: TicketTypeSummary) {
        id = ticketType.id
        name = ticketType.name
        soldCount = max(0, ticketType.capacity - ticketType.remaining)
        revenueCents = ticketType.priceCents * Int64(soldCount)
        currencyCode = ticketType.currencyCode
    }

    var revenueText: String {
        currencyText(for: revenueCents, currencyCode: currencyCode)
    }
}

private func currencyText(for cents: Int64, currencyCode: String) -> String {
    CurrencyFormatter.string(cents: cents, currencyCode: currencyCode)
}
