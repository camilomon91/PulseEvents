import SwiftUI

struct GlassCard<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: AppTheme.cornerRadius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            AppColors.surface.opacity(0.94),
                            AppColors.elevatedSurface.opacity(0.88)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            RoundedRectangle(cornerRadius: AppTheme.cornerRadius, style: .continuous)
                .stroke(AppColors.stroke.opacity(0.56), lineWidth: 1)

            RoundedRectangle(cornerRadius: AppTheme.cornerRadius, style: .continuous)
                .strokeBorder(AppColors.primary.opacity(0.16), lineWidth: 0.7)
                .blendMode(.screen)

            content
                .padding(AppTheme.cardPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .overlay(alignment: .topTrailing) {
            Rectangle()
                .fill(AppColors.accent.opacity(0.34))
                .frame(width: 52, height: 2)
                .offset(x: -16, y: 12)
        }
        .shadow(color: AppColors.deepShadow.opacity(0.42), radius: 22, x: 0, y: 10)
    }
}
