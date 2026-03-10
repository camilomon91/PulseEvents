import SwiftUI

struct BuyerRootView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedTab: AppSection = .explore

    var body: some View {
        TabView(selection: $selectedTab) {
            BuyerHomeView()
                .tag(AppSection.explore)
                .tabItem {
                    Label(AppSection.explore.title, systemImage: AppSection.explore.systemImage)
                }
            BuyerOrdersView()
                .tag(AppSection.orders)
                .tabItem {
                    Label(AppSection.orders.title, systemImage: AppSection.orders.systemImage)
                }
            BuyerTicketsView()
                .tag(AppSection.tickets)
                .tabItem {
                    Label(AppSection.tickets.title, systemImage: AppSection.tickets.systemImage)
                }
            BuyerProfileView()
                .tag(AppSection.profile)
                .tabItem {
                    Label(AppSection.profile.title, systemImage: AppSection.profile.systemImage)
                }
        }
        .appChrome()
        .animation(reduceMotion ? nil : AppMotion.feedback, value: selectedTab)
    }
}
