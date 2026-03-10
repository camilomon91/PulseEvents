import SwiftUI

struct BuyerOrdersView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(SessionController.self) private var sessionController
    @Environment(OrderController.self) private var orderController
    @Environment(TicketController.self) private var ticketController
    @State private var retryingOrderId: String?
    @State private var retryError: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    if orderController.isLoading && orderController.buyerOrders.isEmpty {
                        PulseLoadingView(
                            title: "Loading orders",
                            subtitle: "Checking your recent purchases"
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.top, 12)
                    } else if orderController.buyerOrders.isEmpty {
                        EmptyStateView(
                            title: "No orders yet",
                            message: "Your completed purchases will appear here with downloadable tickets."
                        )
                        .transition(.opacity.combined(with: .scale(scale: 0.98)))
                    } else {
                        ForEach(Array(orderController.buyerOrders.enumerated()), id: \.element.id) { index, order in
                            GlassCard {
                                VStack(alignment: .leading, spacing: 9) {
                                    SectionEyebrow(text: "Order")

                                    Text(order.eventTitle)
                                        .font(AppTheme.condensedHeadline(27))
                                        .foregroundStyle(AppColors.text)

                                    HStack {
                                        Text(order.totalAmountText)
                                        Spacer()
                                        Text(order.status.capitalized)
                                            .foregroundStyle(statusColor(order.status))
                                    }
                                    .font(AppTheme.bodyStrong(15))

                                    Text("\(order.ticketCount) ticket(s) • \(order.createdAt.formatted(date: .abbreviated, time: .shortened))")
                                        .font(AppTheme.caption(13))
                                        .foregroundStyle(AppColors.textMuted)

                                    if order.status == "fulfillment_error" || order.status == "pending" || order.status == "payment_pending" {
                                        Button(retryingOrderId == order.id ? "Retrying..." : "Retry Ticket Delivery") {
                                            Task {
                                                await retryFulfillment(for: order)
                                            }
                                        }
                                        .disabled(retryingOrderId == order.id)
                                        .buttonStyle(.bordered)
                                        .tint(AppColors.primary)
                                        .padding(.top, 2)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            .safeAreaInset(edge: .bottom) {
                if let retryError {
                    Text(retryError)
                        .font(AppTheme.caption(13))
                        .foregroundStyle(AppColors.accent)
                        .padding(.horizontal, 20)
                        .padding(.bottom, 8)
                }
            }
            .navigationTitle("Orders")
            .animation(reduceMotion ? nil : AppMotion.settle, value: orderController.buyerOrders.map(\.id))
            .task {
                if let userId = sessionController.userId {
                    await orderController.loadOrders(forUserId: userId)
                }
            }
        }
    }

    private func retryFulfillment(for order: OrderSummary) async {
        guard let userId = sessionController.userId else { return }
        retryingOrderId = order.id
        retryError = nil
        defer { retryingOrderId = nil }
        do {
            try await orderController.confirmOrderAndIssueTickets(order: order)
            await orderController.loadOrders(forUserId: userId, force: true)
            await ticketController.loadBuyerTickets(userId: userId, force: true)
        } catch {
            retryError = error.localizedDescription
        }
    }

    private func statusColor(_ status: String) -> Color {
        switch status {
        case "confirmed":
            return AppColors.primary
        case "canceled", "failed":
            return AppColors.accent
        default:
            return AppColors.textMuted
        }
    }
}
