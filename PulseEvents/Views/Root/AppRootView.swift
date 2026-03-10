import SwiftUI

struct AppRootView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sessionController = SessionController()
    @State private var eventController = EventController()
    @State private var orderController = OrderController()
    @State private var ticketController = TicketController()
    @State private var paymentController = PaymentController()

    var body: some View {
        ZStack {
            GradientBackground()
            content
                .transition(contentTransition)
        }
        .environment(sessionController)
        .environment(eventController)
        .environment(orderController)
        .environment(ticketController)
        .environment(paymentController)
        .tint(AppColors.primary)
        .preferredColorScheme(.dark)
        .appChrome()
        .animation(reduceMotion ? nil : AppMotion.settle, value: sessionController.isAuthenticated)
        .animation(reduceMotion ? nil : AppMotion.settle, value: sessionController.role)
    }

    @ViewBuilder
    private var content: some View {
        if sessionController.isAuthenticated, let role = sessionController.role {
            switch role {
            case .buyer:
                BuyerRootView()
            case .seller:
                SellerRootView()
            }
        } else {
            AuthFlowView()
        }
    }

    private var contentTransition: AnyTransition {
        guard !reduceMotion else { return .identity }
        return .asymmetric(
            insertion: .opacity.combined(with: .scale(scale: 0.985)).combined(with: .move(edge: .bottom)),
            removal: .opacity
        )
    }
}

#Preview {
    AppRootView()
}
