import SwiftUI

enum AppColors {
    static let background = Color(red: 0.038, green: 0.042, blue: 0.039)
    static let backgroundLift = Color(red: 0.080, green: 0.085, blue: 0.081)
    static let surface = Color(red: 0.115, green: 0.123, blue: 0.117)
    static let elevatedSurface = Color(red: 0.153, green: 0.165, blue: 0.156)
    static let stroke = Color(red: 0.343, green: 0.378, blue: 0.355)

    static let primary = Color(red: 0.655, green: 0.756, blue: 0.678)
    static let primaryDim = Color(red: 0.448, green: 0.524, blue: 0.468)
    static let accent = Color(red: 0.842, green: 0.369, blue: 0.338)

    static let text = Color(red: 0.943, green: 0.936, blue: 0.909)
    static let textMuted = Color(red: 0.727, green: 0.748, blue: 0.706)
    static let deepShadow = Color(red: 0.010, green: 0.010, blue: 0.009)
}

enum AppTheme {
    static let cornerRadius: CGFloat = 18
    static let cardPadding: CGFloat = 18
    static let contentSpacing: CGFloat = 16

    static func gothicDisplay(_ size: CGFloat) -> Font {
        .custom("Old English Text MT", size: size, relativeTo: .largeTitle)
    }

    static func condensedHeadline(_ size: CGFloat) -> Font {
        .custom("AvenirNextCondensed-DemiBold", size: size, relativeTo: .title2)
    }

    static func body(_ size: CGFloat = 16) -> Font {
        .custom("AvenirNext-Regular", size: size, relativeTo: .body)
    }

    static func bodyStrong(_ size: CGFloat = 16) -> Font {
        .custom("AvenirNext-Medium", size: size, relativeTo: .body)
    }

    static func caption(_ size: CGFloat = 13) -> Font {
        .custom("AvenirNext-Regular", size: size, relativeTo: .caption)
    }

    static func handwrittenAccent(_ size: CGFloat) -> Font {
        .custom("SnellRoundhand-Bold", size: size, relativeTo: .title3)
    }
}

struct GradientBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    AppColors.background,
                    AppColors.backgroundLift
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(AppColors.primary.opacity(0.10))
                .frame(width: 420, height: 420)
                .blur(radius: 16)
                .offset(x: -160, y: -310)

            Circle()
                .fill(AppColors.accent.opacity(0.09))
                .frame(width: 320, height: 320)
                .blur(radius: 18)
                .offset(x: 170, y: 290)

            DistressedTextureOverlay()
                .opacity(0.40)
        }
        .ignoresSafeArea()
    }
}

struct DistressedTextureOverlay: View {
    var body: some View {
        Canvas { context, size in
            for index in 0..<340 {
                let x = CGFloat((index * 79) % 1000) / 1000 * size.width
                let y = CGFloat((index * 173) % 1000) / 1000 * size.height
                let dot = CGRect(x: x, y: y, width: 1.25, height: 1.25)
                context.fill(
                    Path(ellipseIn: dot),
                    with: .color(AppColors.text.opacity(index.isMultiple(of: 3) ? 0.085 : 0.043))
                )
            }

            for index in 0..<42 {
                let x = CGFloat((index * 59) % 1000) / 1000 * size.width
                let y = CGFloat((index * 131) % 1000) / 1000 * size.height
                var path = Path()
                path.move(to: CGPoint(x: x, y: y))
                path.addLine(to: CGPoint(x: x + CGFloat(16 + (index % 34)), y: y - CGFloat(6 + (index % 13))))
                context.stroke(path, with: .color(AppColors.textMuted.opacity(0.12)), lineWidth: 0.8)
            }
        }
        .blendMode(.softLight)
        .allowsHitTesting(false)
    }
}

struct BrandStrip: View {
    let label: String

    var body: some View {
        GeometryReader { geometry in
            let count = max(2, Int(geometry.size.width / 140))
            HStack(spacing: 10) {
                ForEach(0..<count, id: \.self) { _ in
                    Text(label.uppercased())
                        .font(AppTheme.condensedHeadline(12))
                        .tracking(1.8)
                        .foregroundStyle(AppColors.primary.opacity(0.90))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(
                            Capsule()
                                .fill(AppColors.primary.opacity(0.12))
                        )
                        .overlay {
                            Capsule()
                                .stroke(AppColors.primary.opacity(0.28), lineWidth: 1)
                        }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(height: 28)
    }
}

struct SectionEyebrow: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .font(AppTheme.condensedHeadline(12))
            .tracking(2.2)
            .foregroundStyle(AppColors.primary)
    }
}

struct HandwrittenAccent: View {
    let text: String

    var body: some View {
        Text(text)
            .font(AppTheme.handwrittenAccent(22))
            .foregroundStyle(AppColors.accent)
            .rotationEffect(.degrees(-6))
    }
}

struct AppChromeModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .toolbarBackground(AppColors.backgroundLift.opacity(0.94), for: .navigationBar)
            .toolbarBackground(AppColors.backgroundLift.opacity(0.98), for: .tabBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarBackground(.visible, for: .tabBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .tabBar)
    }
}

extension View {
    func appChrome() -> some View {
        modifier(AppChromeModifier())
    }
}

struct ThemedTextFieldStyle: TextFieldStyle {
    func _body(configuration: TextField<Self._Label>) -> some View {
        configuration
            .font(AppTheme.body(16))
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(AppColors.elevatedSurface.opacity(0.90))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(AppColors.stroke.opacity(0.72), lineWidth: 1)
            }
            .foregroundStyle(AppColors.text)
    }
}
