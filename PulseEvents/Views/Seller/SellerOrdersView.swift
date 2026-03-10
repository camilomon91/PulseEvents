import SwiftUI

struct SellerOrdersView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(SessionController.self) private var sessionController
    @Environment(OrderController.self) private var orderController

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    if orderController.isLoading && orderController.sellerOrders.isEmpty {
                        PulseLoadingView(
                            title: "Loading orders",
                            subtitle: "Bringing in buyer purchases"
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.top, 12)
                    } else if orderController.sellerOrders.isEmpty {
                        EmptyStateView(
                            title: "Orders will appear here",
                            message: "Once buyers purchase tickets, you can manage and disable them here."
                        )
                        .transition(.opacity.combined(with: .scale(scale: 0.98)))
                    } else {
                        ForEach(Array(orderController.sellerOrders.enumerated()), id: \.element.id) { index, order in
                            NavigationLink {
                                SellerOrderDetailView(order: order)
                            } label: {
                                GlassCard {
                                    VStack(alignment: .leading, spacing: 8) {
                                        SectionEyebrow(text: "Order")

                                        Text(order.eventTitle)
                                            .font(AppTheme.condensedHeadline(28))
                                            .foregroundStyle(AppColors.text)
                                        Text(order.totalAmountText)
                                            .font(AppTheme.condensedHeadline(22))
                                            .foregroundStyle(AppColors.primary)
                                        Text("\(order.ticketCount) ticket(s) • \(order.status.capitalized)")
                                            .font(AppTheme.caption(13))
                                            .foregroundStyle(AppColors.textMuted)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            .navigationTitle("Orders")
            .animation(reduceMotion ? nil : AppMotion.settle, value: orderController.sellerOrders.map(\.id))
            .task {
                if let userId = sessionController.userId {
                    await orderController.loadSellerOrders(forSellerId: userId)
                }
            }
        }
    }
}
