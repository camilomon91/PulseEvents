import SwiftUI

struct BuyerProfileView: View {
    @Environment(SessionController.self) private var sessionController

    @State private var name = ""
    @State private var birthDate = Date()
    @State private var selectedInterests: [String] = []
    @State private var customInterestDraft = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    GlassCard {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionEyebrow(text: "Identity")

                            Text("Buyer Profile")
                                .font(AppTheme.condensedHeadline(30))
                                .foregroundStyle(AppColors.text)

                            TextField("Name", text: $name)
                                .textFieldStyle(ThemedTextFieldStyle())

                            DatePicker("Birth date", selection: $birthDate, displayedComponents: .date)
                                .font(AppTheme.body(15))
                                .foregroundStyle(AppColors.text)

                            BuyerInterestsEditor(
                                selectedInterests: $selectedInterests,
                                customInterestDraft: $customInterestDraft
                            )

                            Button("Save Profile") {
                                Task {
                                    await sessionController.updateBuyerProfile(
                                        name: name,
                                        birthDate: birthDate,
                                        interests: selectedInterests
                                    )
                                }
                            }
                            .buttonStyle(.bordered)
                            .tint(AppColors.primary)
                            .padding(.top, 4)
                            .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || selectedInterests.isEmpty)

                            Button("Logout", role: .destructive) {
                                sessionController.signOut()
                            }
                            .font(AppTheme.bodyStrong(14))
                            .foregroundStyle(AppColors.accent)
                            .padding(.top, 2)

                            if let errorMessage = sessionController.errorMessage {
                                Text(errorMessage)
                                    .font(AppTheme.caption(13))
                                    .foregroundStyle(AppColors.accent)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            .navigationTitle("Profile")
            .onAppear {
                name = sessionController.displayName ?? ""
                birthDate = sessionController.buyerBirthDate ?? Date()
                selectedInterests = sessionController.buyerInterests
            }
        }
    }
}
