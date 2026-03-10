import SwiftUI

struct SellerEventsView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(SessionController.self) private var sessionController
    @Environment(EventController.self) private var eventController
    @State private var showingCreate = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    if eventController.isLoading && eventController.sellerEvents.isEmpty {
                        PulseLoadingView(
                            title: "Loading events",
                            subtitle: "Syncing your published shows"
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.top, 12)
                    } else if eventController.sellerEvents.isEmpty {
                        EmptyStateView(
                            title: "No events yet",
                            message: "Create your first event and define ticket types."
                        )
                        .transition(.opacity.combined(with: .scale(scale: 0.98)))
                    } else {
                        ForEach(Array(eventController.sellerEvents.enumerated()), id: \.element.id) { index, event in
                            NavigationLink {
                                EventEditorView(editingEvent: event)
                            } label: {
                                EventCardView(event: event)
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button(role: .destructive) {
                                    deleteEvent(event)
                                } label: {
                                    Label("Delete Event", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingCreate = true
                    } label: {
                        Label("New Event", systemImage: "plus")
                    }
                    .font(AppTheme.bodyStrong(14))
                    .foregroundStyle(AppColors.primary)
                }
            }
            .sheet(isPresented: $showingCreate) {
                EventEditorView()
            }
            .navigationTitle("Events")
            .animation(reduceMotion ? nil : AppMotion.settle, value: eventController.sellerEvents.map(\.id))
            .task {
                if let userId = sessionController.userId {
                    await eventController.loadSellerEvents(forSellerId: userId)
                }
            }
        }
    }

    private func deleteEvent(_ event: EventSummary) {
        Task {
            guard let sellerId = sessionController.userId else { return }
            await eventController.deleteEvent(eventId: event.id, sellerId: sellerId)
            await eventController.loadSellerEvents(forSellerId: sellerId)
        }
    }
}
