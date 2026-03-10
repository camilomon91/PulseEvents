import SwiftUI

struct SellerRootView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedTab: AppSection = .dashboard

    var body: some View {
        TabView(selection: $selectedTab) {
            SellerDashboardView()
                .tag(AppSection.dashboard)
                .tabItem {
                    Label(AppSection.dashboard.title, systemImage: AppSection.dashboard.systemImage)
                }
            SellerOrganizerView()
                .tag(AppSection.organizer)
                .tabItem {
                    Label(AppSection.organizer.title, systemImage: AppSection.organizer.systemImage)
                }
            SellerEventsView()
                .tag(AppSection.events)
                .tabItem {
                    Label(AppSection.events.title, systemImage: AppSection.events.systemImage)
                }
            SellerOrdersView()
                .tag(AppSection.orders)
                .tabItem {
                    Label(AppSection.orders.title, systemImage: AppSection.orders.systemImage)
                }
            TicketScannerView()
                .tag(AppSection.scanner)
                .tabItem {
                    Label(AppSection.scanner.title, systemImage: AppSection.scanner.systemImage)
                }
        }
        .appChrome()
        .animation(reduceMotion ? nil : AppMotion.feedback, value: selectedTab)
    }
}
