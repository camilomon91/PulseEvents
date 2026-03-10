import SwiftUI

struct BuyerHomeView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(EventController.self) private var eventController
    @State private var searchDraft = ""
    @State private var selectedCategory: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    searchBar
                    categoryBar

                    if eventController.isLoading && eventController.events.isEmpty {
                        PulseLoadingView(
                            title: "Loading events",
                            subtitle: "Scanning tonight's lineup"
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.top, 12)
                    } else if filteredEvents.isEmpty {
                        EmptyStateView(
                            title: emptyStateTitle,
                            message: emptyStateMessage
                        )
                        .transition(.opacity.combined(with: .scale(scale: 0.98)))
                    } else {
                        ForEach(Array(filteredEvents.enumerated()), id: \.element.id) { index, event in
                            NavigationLink {
                                EventDetailView(event: event)
                            } label: {
                                EventCardView(event: event)
                            }
                            .buttonStyle(.plain)
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 24)
            }
            .navigationTitle("Explore")
            .animation(reduceMotion ? nil : AppMotion.settle, value: filteredEvents.map(\.id))
            .animation(reduceMotion ? nil : AppMotion.feedback, value: selectedCategory)
            .task {
                await eventController.loadEvents()
            }
        }
    }

    private var header: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 9) {
                SectionEyebrow(text: "Curated Tonight")

                Text("Featured Events")
                    .font(AppTheme.condensedHeadline(36))
                    .foregroundStyle(AppColors.text)

                Text("Discover local experiences and secure your spot before doors close.")
                    .font(AppTheme.body(15))
                    .foregroundStyle(AppColors.textMuted)

                BrandStrip(label: "Live Performance")
                    .padding(.top, 4)
            }
        }
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(AppColors.textMuted)

            TextField("Search events...", text: $searchDraft)
                .font(AppTheme.body(15))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .foregroundStyle(AppColors.text)

            if !searchDraft.isEmpty {
                Button {
                    searchDraft = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(AppColors.textMuted)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(AppColors.elevatedSurface.opacity(0.90))
        )
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(AppColors.stroke.opacity(0.72), lineWidth: 1)
        }
        .animation(reduceMotion ? nil : AppMotion.feedback, value: searchDraft.isEmpty)
    }

    private var categoryBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                filterChip(title: "All", isSelected: selectedCategory == nil) {
                    selectedCategory = nil
                }

                ForEach(availableCategories, id: \.self) { category in
                    filterChip(title: category, isSelected: selectedCategory == category) {
                        selectedCategory = category
                    }
                }
            }
            .padding(.horizontal, 2)
        }
    }

    private var availableCategories: [String] {
        Array(Set(eventController.events.map(\.category)))
            .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    private var filteredEvents: [EventSummary] {
        eventController.events.filter { event in
            matchesCategory(event) && matchesSearch(event)
        }
    }

    private var emptyStateTitle: String {
        eventController.events.isEmpty ? "No events yet" : "No matches"
    }

    private var emptyStateMessage: String {
        if eventController.events.isEmpty {
            return "Sellers will appear here once they publish events."
        }
        return "Try a different search term or clear your filters."
    }

    private func matchesCategory(_ event: EventSummary) -> Bool {
        guard let selectedCategory else { return true }
        return event.category.localizedCaseInsensitiveCompare(selectedCategory) == .orderedSame
    }

    private func matchesSearch(_ event: EventSummary) -> Bool {
        let query = searchDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return true }

        let searchable = [
            event.title,
            event.details,
            event.category,
            event.locationName
        ]
        return searchable.contains { $0.localizedCaseInsensitiveContains(query) }
    }

    private func filterChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(AppTheme.caption(13))
                .foregroundStyle(isSelected ? AppColors.background : AppColors.text)
                .lineLimit(1)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    Capsule(style: .continuous)
                        .fill(isSelected ? AppColors.primary : AppColors.elevatedSurface.opacity(0.90))
                )
                .overlay {
                    Capsule(style: .continuous)
                        .stroke(AppColors.stroke.opacity(0.70), lineWidth: isSelected ? 0 : 1)
                }
                .scaleEffect(isSelected && !reduceMotion ? 1.03 : 1)
        }
        .buttonStyle(.plain)
        .animation(reduceMotion ? nil : AppMotion.feedback, value: isSelected)
    }
}
