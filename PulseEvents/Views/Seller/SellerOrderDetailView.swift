import SwiftUI

struct SellerOrderDetailView: View {
    let order: OrderSummary

    @Environment(SessionController.self) private var sessionController
    @Environment(TicketController.self) private var ticketController

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                GlassCard {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionEyebrow(text: "Order Detail")

                        Text(order.eventTitle)
                            .font(AppTheme.condensedHeadline(32))
                            .foregroundStyle(AppColors.text)
                        Text(order.totalAmountText)
                            .font(AppTheme.condensedHeadline(22))
                            .foregroundStyle(AppColors.primary)
                        Text("Status: \(order.status.capitalized)")
                            .font(AppTheme.body(15))
                            .foregroundStyle(AppColors.textMuted)
                    }
                }

                if ticketController.orderTickets.isEmpty {
                    EmptyStateView(
                        title: "No issued tickets",
                        message: "Tickets will appear here once the order is fulfilled."
                    )
                } else {
                    ForEach(ticketController.orderTickets) { ticket in
                        GlassCard {
                            VStack(alignment: .leading, spacing: 7) {
                                SectionEyebrow(text: "Ticket")

                                Text(ticket.ticketTypeName)
                                    .font(AppTheme.condensedHeadline(24))
                                    .foregroundStyle(AppColors.text)

                                Text("Code: \(ticket.code)")
                                    .font(AppTheme.bodyStrong(13))
                                    .foregroundStyle(AppColors.primary)

                                Text("Status: \(ticket.status.capitalized)")
                                    .font(AppTheme.caption(12))
                                    .foregroundStyle(ticket.status == "active" ? AppColors.primary : AppColors.accent)

                                if ticket.status == "active" {
                                    Button("Disable Ticket") {
                                        Task {
                                            guard let sellerId = sessionController.userId else { return }
                                            await ticketController.disableTicket(ticketId: ticket.id, sellerId: sellerId)
                                            await ticketController.loadTicketsForOrder(orderId: order.id, sellerId: sellerId, force: true)
                                        }
                                    }
                                    .buttonStyle(.bordered)
                                    .tint(AppColors.primary)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .navigationTitle("Order Detail")
        .task {
            if let sellerId = sessionController.userId {
                await ticketController.loadTicketsForOrder(orderId: order.id, sellerId: sellerId)
            }
        }
    }
}
