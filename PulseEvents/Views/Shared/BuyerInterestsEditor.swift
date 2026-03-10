import SwiftUI

struct BuyerInterestsEditor: View {
    @Binding var selectedInterests: [String]
    @Binding var customInterestDraft: String

    var suggestedInterests: [String] = BuyerInterestCatalog.defaults

    private let columns = [GridItem(.adaptive(minimum: 112), spacing: 8)]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Interests")
                .font(AppTheme.caption(12))
                .foregroundStyle(AppColors.textMuted)

            LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
                ForEach(allInterests, id: \.self) { interest in
                    Button {
                        toggleSelection(for: interest)
                    } label: {
                        Text(interest)
                            .font(AppTheme.caption(13))
                            .foregroundStyle(isSelected(interest) ? AppColors.background : AppColors.text)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(isSelected(interest) ? AppColors.primary : AppColors.elevatedSurface.opacity(0.92))
                            )
                            .overlay {
                                Capsule(style: .continuous)
                                    .stroke(AppColors.stroke.opacity(0.75), lineWidth: isSelected(interest) ? 0 : 1)
                            }
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 8) {
                TextField("Add custom interest", text: $customInterestDraft)
                    .textFieldStyle(ThemedTextFieldStyle())

                Button("Add") {
                    addCustomInterest()
                }
                .font(AppTheme.bodyStrong(14))
                .foregroundStyle(AppColors.background)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(
                    Capsule(style: .continuous)
                        .fill(AppColors.primary)
                )
                .disabled(customInterestDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            if selectedInterests.isEmpty {
                Text("Select at least one category or add your own.")
                    .font(AppTheme.caption(12))
                    .foregroundStyle(AppColors.textMuted)
            }
        }
        .onAppear {
            selectedInterests = BuyerInterestCatalog.normalized(selectedInterests)
        }
    }

    private var allInterests: [String] {
        BuyerInterestCatalog.normalized(suggestedInterests + selectedInterests)
    }

    private func isSelected(_ interest: String) -> Bool {
        selectedInterests.contains { $0.localizedCaseInsensitiveCompare(interest) == .orderedSame }
    }

    private func toggleSelection(for interest: String) {
        if let index = selectedInterests.firstIndex(where: { $0.localizedCaseInsensitiveCompare(interest) == .orderedSame }) {
            selectedInterests.remove(at: index)
        } else {
            selectedInterests.append(interest)
        }
        selectedInterests = BuyerInterestCatalog.normalized(selectedInterests)
    }

    private func addCustomInterest() {
        let trimmed = customInterestDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        selectedInterests.append(trimmed)
        selectedInterests = BuyerInterestCatalog.normalized(selectedInterests)
        customInterestDraft = ""
    }
}
