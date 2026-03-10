import SwiftUI

struct SignupView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(SessionController.self) private var sessionController
    @State private var role: UserRole = .buyer

    @State private var email = ""
    @State private var password = ""

    @State private var buyerName = ""
    @State private var buyerBirthDate = Date()
    @State private var buyerInterests: [String] = []
    @State private var buyerCustomInterestDraft = ""

    @State private var sellerName = ""
    @State private var sellerDescription = ""
    @State private var sellerCategory = ""

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 16) {
                SectionEyebrow(text: "New Identity")

                Text("Create your profile")
                    .font(AppTheme.condensedHeadline(30))
                    .foregroundStyle(AppColors.text)

                Picker("Role", selection: $role) {
                    ForEach(UserRole.allCases, id: \.self) { role in
                        Text(role.title).tag(role)
                    }
                }
                .pickerStyle(.segmented)
                .tint(AppColors.primary)

                TextField("Email", text: $email)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.emailAddress)
                    .textFieldStyle(ThemedTextFieldStyle())

                SecureField("Password", text: $password)
                    .textFieldStyle(ThemedTextFieldStyle())

                Group {
                    if role == .buyer {
                        buyerFields
                    } else {
                        sellerFields
                    }
                }
                .transition(.opacity)

                Button("Join Nightlist") {
                    Task {
                        if role == .buyer {
                            await sessionController.signUpBuyer(
                                email: email,
                                password: password,
                                name: buyerName,
                                birthDate: buyerBirthDate,
                                interests: buyerInterests
                            )
                        } else {
                            await sessionController.signUpSeller(
                                email: email,
                                password: password,
                                organizationName: sellerName,
                                description: sellerDescription,
                                category: sellerCategory
                            )
                        }
                    }
                }
                .buttonStyle(.bordered)
                .tint(AppColors.primary)
                .disabled(isJoinDisabled)

                if let errorMessage = sessionController.errorMessage {
                    Text(errorMessage)
                        .font(AppTheme.caption(13))
                        .foregroundStyle(AppColors.accent)
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .animation(reduceMotion ? nil : AppMotion.feedback, value: role)
        }
    }

    private var buyerFields: some View {
        VStack(spacing: 12) {
            TextField("Name", text: $buyerName)
                .textFieldStyle(ThemedTextFieldStyle())

            DatePicker("Birth date", selection: $buyerBirthDate, displayedComponents: .date)
                .font(AppTheme.body(15))
                .foregroundStyle(AppColors.text)

            BuyerInterestsEditor(
                selectedInterests: $buyerInterests,
                customInterestDraft: $buyerCustomInterestDraft
            )
        }
    }

    private var sellerFields: some View {
        VStack(spacing: 12) {
            TextField("Organization name", text: $sellerName)
                .textFieldStyle(ThemedTextFieldStyle())

            TextField("Category", text: $sellerCategory)
                .textFieldStyle(ThemedTextFieldStyle())

            TextField("Description", text: $sellerDescription, axis: .vertical)
                .lineLimit(3, reservesSpace: true)
                .textFieldStyle(ThemedTextFieldStyle())
        }
    }

    private var isJoinDisabled: Bool {
        let emailBlank = email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let passwordBlank = password.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        guard !emailBlank, !passwordBlank else { return true }

        if role == .buyer {
            return buyerName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || buyerInterests.isEmpty
        }

        return sellerName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
            sellerCategory.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
