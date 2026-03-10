import StripePaymentSheet
import SwiftUI

struct EventDetailView: View {
    let event: EventSummary

    @Environment(\.dismiss) private var dismiss
    @Environment(SessionController.self) private var sessionController
    @Environment(OrderController.self) private var orderController
    @Environment(TicketController.self) private var ticketController
    @Environment(PaymentController.self) private var paymentController

    @State private var quantities: [String: Int] = [:]
    @State private var pendingOrder: OrderSummary?
    @State private var isCreatingOrder = false
    @State private var localError: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                eventHeader
                ticketSelector

                HStack(spacing: 8) {
                    Text("Total")
                        .font(AppTheme.caption(13))
                        .foregroundStyle(AppColors.textMuted)
                    Text(totalText)
                        .font(AppTheme.condensedHeadline(28))
                        .foregroundStyle(AppColors.primary)
                }

                Button(isCreatingOrder ? "Preparing..." : "Prepare Checkout") {
                    Task { await prepareCheckout() }
                }
                .disabled(isCreatingOrder || totalCents == 0 || sessionController.userId == nil)
                .buttonStyle(.bordered)
                .tint(AppColors.primary)

                if let paymentSheet = paymentController.paymentSheet,
                   pendingOrder?.id == paymentController.preparedOrderId {
                    PaymentSheet.PaymentButton(paymentSheet: paymentSheet, onCompletion: handlePaymentResult) {
                        Text("Complete Payment")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(AppColors.primary)
                }

                if let localError {
                    Text(localError)
                        .font(AppTheme.caption(13))
                        .foregroundStyle(AppColors.accent)
                } else if let paymentError = paymentController.errorMessage {
                    Text(paymentError)
                        .font(AppTheme.caption(13))
                        .foregroundStyle(AppColors.accent)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .navigationTitle("Event")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear {
            paymentController.clear()
        }
    }

    private var eventHeader: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 9) {
                EventHeroImageView(
                    imageURL: event.heroImageURL,
                    storagePath: event.heroImageStoragePath,
                    height: 210,
                    cornerRadius: 12
                )

                SectionEyebrow(text: event.category)

                Text(event.title)
                    .font(AppTheme.condensedHeadline(36))
                    .foregroundStyle(AppColors.text)

                Text(event.details.isEmpty ? "No description provided." : event.details)
                    .font(AppTheme.body(15))
                    .foregroundStyle(AppColors.textMuted)

                Divider()
                    .overlay(AppColors.stroke)

                HStack {
                    Label(event.locationName, systemImage: "mappin.and.ellipse")
                    Spacer()
                    Label(event.startDate.formatted(date: .abbreviated, time: .shortened), systemImage: "calendar")
                }
                .font(AppTheme.caption(12))
                .foregroundStyle(AppColors.textMuted)

                if let latitude = event.latitude, let longitude = event.longitude {
                    EventLocationMapView(
                        locationName: event.locationName,
                        latitude: latitude,
                        longitude: longitude
                    )
                }

                HandwrittenAccent(text: "doors open \(event.doorsOpenText)")
            }
        }
    }

    private var ticketSelector: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                SectionEyebrow(text: "Ticket Selection")

                Text("Choose your access")
                    .font(AppTheme.condensedHeadline(28))
                    .foregroundStyle(AppColors.text)

                if event.ticketTypes.isEmpty {
                    Text("No ticket types available.")
                        .font(AppTheme.body(15))
                        .foregroundStyle(AppColors.textMuted)
                } else {
                    ForEach(event.ticketTypes) { ticketType in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(ticketType.name)
                                    .font(AppTheme.bodyStrong(16))
                                    .foregroundStyle(AppColors.text)

                                Spacer()

                                Text(priceText(for: ticketType.priceCents, currency: ticketType.currencyCode))
                                    .font(AppTheme.condensedHeadline(20))
                                    .foregroundStyle(AppColors.primary)
                            }

                            Stepper(
                                "Qty: \(quantities[ticketType.id, default: 0])",
                                value: binding(for: ticketType),
                                in: 0...maxQuantity(for: ticketType)
                            )
                            .tint(AppColors.primary)
                            .foregroundStyle(AppColors.textMuted)

                            if ticketType.remaining <= 0 {
                                Text("Sold out")
                                    .font(AppTheme.caption(12))
                                    .foregroundStyle(AppColors.accent)
                            }
                        }
                        if ticketType.id != event.ticketTypes.last?.id {
                            Divider().overlay(AppColors.stroke.opacity(0.6))
                        }
                    }
                }
            }
        }
    }

    private var totalCents: Int64 {
        event.ticketTypes.reduce(Int64(0)) { partial, type in
            let quantity = quantities[type.id, default: 0]
            return partial + (type.priceCents * Int64(quantity))
        }
    }

    private var totalText: String {
        priceText(for: totalCents, currency: "usd")
    }

    private func binding(for ticketType: TicketTypeSummary) -> Binding<Int> {
        Binding(
            get: { quantities[ticketType.id, default: 0] },
            set: { quantities[ticketType.id] = min($0, maxQuantity(for: ticketType)) }
        )
    }

    private func maxQuantity(for ticketType: TicketTypeSummary) -> Int {
        min(10, max(0, ticketType.remaining))
    }

    private func prepareCheckout() async {
        guard let userId = sessionController.userId else { return }
        localError = nil
        isCreatingOrder = true
        defer { isCreatingOrder = false }
        do {
            let selected: [TicketTypeSummary: Int] = Dictionary(uniqueKeysWithValues: event.ticketTypes.map { ($0, quantities[$0.id, default: 0]) })
            let order = try await orderController.createPendingOrder(
                buyerId: userId,
                event: event,
                selections: selected
            )
            pendingOrder = order
            await paymentController.preparePaymentSheet(
                orderId: order.id,
                amountCents: order.totalCents,
                currency: order.currencyCode
            )
        } catch {
            localError = error.localizedDescription
        }
    }

    private func handlePaymentResult(_ result: PaymentSheetResult) {
        paymentController.paymentResult = result
        guard let pendingOrder else { return }
        Task {
            switch result {
            case .completed:
                do {
                    try await orderController.confirmOrderAndIssueTickets(order: pendingOrder)
                    if let userId = sessionController.userId {
                        await orderController.loadOrders(forUserId: userId, force: true)
                        await ticketController.loadBuyerTickets(userId: userId, force: true)
                    }
                    dismiss()
                } catch {
                    localError = error.localizedDescription
                }
            case .canceled:
                await orderController.markOrderCanceled(orderId: pendingOrder.id)
            case .failed(let error):
                localError = error.localizedDescription
                await orderController.markOrderCanceled(orderId: pendingOrder.id)
            }
            paymentController.clear()
        }
    }

    private func priceText(for cents: Int64, currency: String) -> String {
        CurrencyFormatter.string(cents: cents, currencyCode: currency)
    }
}
