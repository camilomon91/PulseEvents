import SwiftUI

enum AppMotion {
    static let standard = 0.24
    static let content = 0.34

    static var feedback: Animation {
        .timingCurve(0.22, 1, 0.36, 1, duration: standard)
    }

    static var settle: Animation {
        .timingCurve(0.25, 1, 0.5, 1, duration: content)
    }
}

struct PulseLoadingView: View {
    let title: String
    let subtitle: String?

    init(title: String, subtitle: String? = nil) {
        self.title = title
        self.subtitle = subtitle
    }

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .stroke(AppColors.stroke.opacity(0.55), lineWidth: 2)
                    .frame(width: 44, height: 44)

                Circle()
                    .trim(from: 0, to: 0.73)
                    .stroke(
                        AngularGradient(
                            colors: [AppColors.primary.opacity(0.35), AppColors.primary, AppColors.accent.opacity(0.8)],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 3, lineCap: .round)
                    )
                    .frame(width: 44, height: 44)
            }

            VStack(spacing: 4) {
                Text(title)
                    .font(AppTheme.condensedHeadline(20))
                    .foregroundStyle(AppColors.text)
                if let subtitle {
                    Text(subtitle)
                        .font(AppTheme.caption(13))
                        .foregroundStyle(AppColors.textMuted)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(AppColors.surface.opacity(0.9))
        )
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(AppColors.stroke.opacity(0.72), lineWidth: 1)
        }
    }
}
