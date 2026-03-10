import SwiftUI

struct SellerDashboardView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(SessionController.self) private var sessionController
    @Environment(EventController.self) private var eventController
    @State private var expandedEventIDs: Set<String> = []

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    GlassCard {
                        VStack(alignment: .leading, spacing: 8) {
                            SectionEyebrow(text: "Operations")

                            Text("Sales Snapshot")
                                .font(AppTheme.condensedHeadline(34))
                                .foregroundStyle(AppColors.text)

                            Text("Track sales by event and expand to see ticket-level sold counts.")
                                .font(AppTheme.body(15))
                                .foregroundStyle(AppColors.textMuted)

                            HandwrittenAccent(text: "live tonight")
                        }
                    }

                    if eventController.isLoading && eventSalesSnapshots.isEmpty {
                        PulseLoadingView(
                            title: "Loading dashboard",
                            subtitle: "Crunching your sales metrics"
                        )
                        .frame(maxWidth: .infinity)
                    } else if eventSalesSnapshots.isEmpty {
                        EmptyStateView(
                            title: "No event sales yet",
                            message: "Create events and sell tickets to see sales performance here."
                        )
                        .transition(.opacity.combined(with: .scale(scale: 0.98)))
                    } else {
                        ForEach(Array(eventSalesSnapshots.enumerated()), id: \.element.id) { index, snapshot in
                            GlassCard {
                                VStack(alignment: .leading, spacing: 10) {
                                    SectionEyebrow(text: "Event Sales")

                                    Text(snapshot.title)
                                        .font(AppTheme.condensedHeadline(28))
                                        .foregroundStyle(AppColors.text)

                                    HStack(spacing: 10) {
                                        metricChip(
                                            label: "Tickets Sold",
                                            value: "\(snapshot.totalTicketsSold)"
                                        )
                                        metricChip(
                                            label: "Revenue",
                                            value: snapshot.totalRevenueText
                                        )
                                    }

                                    DisclosureGroup(
                                        isExpanded: expansionBinding(for: snapshot.id),
                                        content: {
                                            VStack(alignment: .leading, spacing: 8) {
                                                ForEach(snapshot.ticketDetails) { detail in
                                                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                                                        Text(detail.name)
                                                            .font(AppTheme.bodyStrong(14))
                                                            .foregroundStyle(AppColors.text)
                                                        Spacer()
                                                        Text("\(detail.soldCount) sold")
                                                            .font(AppTheme.caption(12))
                                                            .foregroundStyle(AppColors.textMuted)
                                                        Text(detail.revenueText)
                                                            .font(AppTheme.bodyStrong(14))
                                                            .foregroundStyle(AppColors.primary)
                                                    }
                                                }
                                            }
                                            .padding(.top, 8)
                                        },
                                        label: {
                                            Text("View Ticket Details")
                                                .font(AppTheme.bodyStrong(14))
                                                .foregroundStyle(AppColors.text)
                                        }
                                    )
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            .animation(reduceMotion ? nil : AppMotion.settle, value: eventSalesSnapshots.map(\.id))
            .navigationTitle("Dashboard")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Logout") {
                        sessionController.signOut()
                    }
                    .font(AppTheme.bodyStrong(14))
                    .foregroundStyle(AppColors.accent)
                }
            }
            .task {
                if let userId = sessionController.userId {
                    await eventController.loadSellerEvents(forSellerId: userId)
                }
            }
        }
    }

    private var eventSalesSnapshots: [EventSalesSnapshot] {
        eventController.sellerEvents.map(EventSalesSnapshot.init(event:))
    }

    private func expansionBinding(for eventId: String) -> Binding<Bool> {
        Binding(
            get: { expandedEventIDs.contains(eventId) },
            set: { isExpanded in
                if isExpanded {
                    expandedEventIDs.insert(eventId)
                } else {
                    expandedEventIDs.remove(eventId)
                }
            }
        )
    }

    private func metricChip(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label.uppercased())
                .font(AppTheme.caption(11))
                .tracking(1.0)
                .foregroundStyle(AppColors.textMuted)
            Text(value)
                .font(AppTheme.bodyStrong(14))
                .foregroundStyle(AppColors.text)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(AppColors.elevatedSurface.opacity(0.88))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(AppColors.stroke.opacity(0.6), lineWidth: 1)
        }
    }
}
