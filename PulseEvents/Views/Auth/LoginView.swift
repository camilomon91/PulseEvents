import SwiftUI

struct LoginView: View {
    @Environment(SessionController.self) private var sessionController
    @State private var email = ""
    @State private var password = ""

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 14) {
                SectionEyebrow(text: "Member Entry")

                Text("Welcome back")
                    .font(AppTheme.condensedHeadline(30))
                    .foregroundStyle(AppColors.text)

                VStack(spacing: 10) {
                    TextField("Email", text: $email)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.emailAddress)
                        .textFieldStyle(ThemedTextFieldStyle())

                    SecureField("Password", text: $password)
                        .textFieldStyle(ThemedTextFieldStyle())
                }

                Button("Enter Venue") {
                    Task {
                        await sessionController.signIn(email: email, password: password)
                    }
                }
                .buttonStyle(.bordered)
                .tint(AppColors.primary)
                .padding(.top, 4)

                if let errorMessage = sessionController.errorMessage {
                    Text(errorMessage)
                        .font(AppTheme.caption(13))
                        .foregroundStyle(AppColors.accent)
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
        }
    }
}
