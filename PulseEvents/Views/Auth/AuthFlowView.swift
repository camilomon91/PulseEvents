import SwiftUI

struct AuthFlowView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedIndex = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 10) {
                    SectionEyebrow(text: "Urban Under")

                    Text("Pulse")
                        .font(AppTheme.gothicDisplay(66))
                        .foregroundStyle(AppColors.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)

                    Text("EVENT ACCESS")
                        .font(AppTheme.condensedHeadline(34))
                        .tracking(2)
                        .foregroundStyle(AppColors.primary)

                    Text("Members only nights, hidden lineups, and curated live sets.")
                        .font(AppTheme.body(16))
                        .foregroundStyle(AppColors.textMuted)

                    HandwrittenAccent(text: "after dark")
                }

                BrandStrip(label: "Pulse Events")

                Picker("Authentication", selection: $selectedIndex) {
                    Text("Login").tag(0)
                    Text("Sign Up").tag(1)
                }
                .pickerStyle(.segmented)
                .tint(AppColors.primary)

                if selectedIndex == 0 {
                    LoginView()
                        .transition(formTransition(from: .leading))
                } else {
                    SignupView()
                        .transition(formTransition(from: .trailing))
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        .animation(reduceMotion ? nil : AppMotion.feedback, value: selectedIndex)
    }

    private func formTransition(from edge: Edge) -> AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .opacity
            .combined(with: .move(edge: edge))
            .combined(with: .scale(scale: 0.985))
    }
}

#Preview {
    AuthFlowView()
}
