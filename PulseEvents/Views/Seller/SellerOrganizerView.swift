import SwiftUI

struct SellerOrganizerView: View {
    @Environment(SessionController.self) private var sessionController
    @State private var descriptionText = ""
    @State private var categoryText = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    GlassCard {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionEyebrow(text: "Identity")

                            Text("Organizer Info")
                                .font(AppTheme.condensedHeadline(30))
                                .foregroundStyle(AppColors.text)

                            if let organizationName = sessionController.sellerOrganizationName, !organizationName.isEmpty {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Organization")
                                        .font(AppTheme.caption(12))
                                        .foregroundStyle(AppColors.textMuted)
                                    Text(organizationName)
                                        .font(AppTheme.bodyStrong(16))
                                        .foregroundStyle(AppColors.text)
                                }
                            }

                            TextField("Category", text: $categoryText)
                                .textFieldStyle(ThemedTextFieldStyle())

                            TextField("Description", text: $descriptionText, axis: .vertical)
                                .lineLimit(3, reservesSpace: true)
                                .textFieldStyle(ThemedTextFieldStyle())

                            Button("Save Profile") {
                                Task {
                                    await sessionController.updateSellerProfile(
                                        description: descriptionText,
                                        category: categoryText
                                    )
                                }
                            }
                            .buttonStyle(.bordered)
                            .tint(AppColors.primary)
                            .padding(.top, 4)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            .navigationTitle("Organizer")
            .onAppear {
                descriptionText = sessionController.sellerDescription ?? ""
                categoryText = sessionController.sellerCategory ?? ""
            }
        }
    }
}
