import SwiftUI

struct BuyerTicketsView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(SessionController.self) private var sessionController
    @Environment(TicketController.self) private var ticketController

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    if ticketController.isLoading && ticketController.buyerTickets.isEmpty {
                        PulseLoadingView(
                            title: "Loading tickets",
                            subtitle: "Retrieving your QR passes"
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.top, 12)
                    } else if ticketController.buyerTickets.isEmpty {
                        EmptyStateView(
                            title: "Your tickets are ready",
                            message: "Once you purchase tickets, you can store and share them from here."
                        )
                        .transition(.opacity.combined(with: .scale(scale: 0.98)))
                    } else {
                        ForEach(Array(ticketController.buyerTickets.enumerated()), id: \.element.id) { index, ticket in
                            GlassCard {
                                HStack(alignment: .top, spacing: 14) {
                                    QRCodeImageView(code: ticket.code)
                                        .frame(width: 96, height: 96)
                                        .background(AppColors.text)
                                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                                    VStack(alignment: .leading, spacing: 6) {
                                        SectionEyebrow(text: "Issued")

                                        Text(ticket.eventTitle)
                                            .font(AppTheme.condensedHeadline(24))
                                            .foregroundStyle(AppColors.text)

                                        Text(ticket.ticketTypeName)
                                            .font(AppTheme.body(15))
                                            .foregroundStyle(AppColors.textMuted)

                                        Text("Code: \(ticket.code)")
                                            .font(AppTheme.bodyStrong(13))
                                            .foregroundStyle(AppColors.primary)

                                        Text(ticket.status.capitalized)
                                            .font(AppTheme.caption(12))
                                            .foregroundStyle(ticket.status == "active" ? AppColors.primary : AppColors.accent)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            .navigationTitle("Tickets")
            .animation(reduceMotion ? nil : AppMotion.settle, value: ticketController.buyerTickets.map(\.id))
            .task(id: sessionController.userId) {
                guard let userId = sessionController.userId else { return }
                await ticketController.loadBuyerTickets(userId: userId)
            }
        }
    }
}
