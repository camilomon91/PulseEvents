import SwiftUI

struct EventCardView: View {
    let event: EventSummary

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                EventHeroImageView(
                    imageURL: event.heroImageURL,
                    storagePath: event.heroImageStoragePath,
                    height: 164,
                    cornerRadius: 12
                )

                SectionEyebrow(text: event.category)

                Text(event.title)
                    .font(AppTheme.condensedHeadline(30))
                    .foregroundStyle(AppColors.text)
                    .lineLimit(2)

                Text(event.subtitle)
                    .font(AppTheme.body(15))
                    .foregroundStyle(AppColors.textMuted)
                    .lineLimit(2)

                HStack(spacing: 8) {
                    Label(event.dateText, systemImage: "calendar")
                    Spacer(minLength: 8)
                    Label(event.locationText, systemImage: "mappin.and.ellipse")
                }
                .font(AppTheme.caption(12))
                .foregroundStyle(AppColors.textMuted)

                if let minPrice = event.ticketTypes.map(\.priceCents).min() {
                    HStack(spacing: 8) {
                        Text("From")
                            .font(AppTheme.caption(13))
                            .foregroundStyle(AppColors.textMuted)
                        Text(priceText(cents: minPrice))
                            .font(AppTheme.condensedHeadline(20))
                            .foregroundStyle(AppColors.primary)
                    }
                }
            }
        }
    }

    private func priceText(cents: Int64) -> String {
        CurrencyFormatter.string(cents: cents, currencyCode: "USD")
    }
}
