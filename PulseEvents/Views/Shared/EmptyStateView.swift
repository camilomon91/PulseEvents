import SwiftUI

struct EmptyStateView: View {
    let title: String
    let message: String

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionEyebrow(text: "Update")

                Text(title)
                    .font(AppTheme.condensedHeadline(28))
                    .foregroundStyle(AppColors.text)

                Text(message)
                    .font(AppTheme.body(15))
                    .foregroundStyle(AppColors.textMuted)
                    .fixedSize(horizontal: false, vertical: true)

                HandwrittenAccent(text: "Stay tuned")
                    .padding(.top, 2)
            }
        }
    }
}
