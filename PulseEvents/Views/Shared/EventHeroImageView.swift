import FirebaseStorage
import ImageIO
import SwiftUI
import UIKit

struct EventHeroImageView: View {
    private static let imageCache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 120
        return cache
    }()

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let imageURL: URL?
    let storagePath: String?
    var height: CGFloat = 180
    var cornerRadius: CGFloat = 14
    @State private var storageImage: UIImage?
    @State private var shimmerPhase: CGFloat = -1

    var body: some View {
        Group {
            if let storageImage {
                Image(uiImage: storageImage)
                    .resizable()
                    .scaledToFill()
            } else if let imageURL {
                AsyncImage(url: imageURL, transaction: .init(animation: .easeInOut(duration: 0.2))) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                    case .failure:
                        fallbackOrPlaceholder
                    case .empty:
                        placeholder
                    @unknown default:
                        fallbackOrPlaceholder
                    }
                }
            } else {
                fallbackOrPlaceholder
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .task(id: storagePath) {
            await loadStorageImageIfNeeded()
        }
        .onChange(of: storagePath) {
            storageImage = nil
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(AppColors.stroke.opacity(0.45), lineWidth: 1)
        }
    }

    @ViewBuilder
    private var fallbackOrPlaceholder: some View {
        if let storageImage {
            Image(uiImage: storageImage)
                .resizable()
                .scaledToFill()
        } else {
            placeholder
        }
    }

    private var placeholder: some View {
        ZStack {
            LinearGradient(
                colors: [AppColors.elevatedSurface, AppColors.surface],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            if !reduceMotion {
                LinearGradient(
                    colors: [
                        .clear,
                        AppColors.primary.opacity(0.16),
                        .clear
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .rotationEffect(.degrees(16))
                .offset(x: shimmerPhase * 240)
                .blendMode(.screen)
            }

            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(AppColors.textMuted.opacity(0.8))
                .scaleEffect(reduceMotion ? 1 : 1.03)
                .opacity(reduceMotion ? 1 : 0.92)
        }
        .task {
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: 1.15).repeatForever(autoreverses: false)) {
                shimmerPhase = 1
            }
        }
    }

    private func loadStorageImageIfNeeded() async {
        guard storageImage == nil, let storagePath else { return }

        let cacheKey = NSString(string: storagePath)
        if let cachedImage = Self.imageCache.object(forKey: cacheKey) {
            storageImage = cachedImage
            return
        }

        do {
            let maxSize = Int64(4 * 1024 * 1024)
            let data = try await loadData(
                from: Storage.storage().reference().child(storagePath),
                maxSize: maxSize
            )
            guard let image = downsampledImage(from: data) else { return }
            Self.imageCache.setObject(image, forKey: cacheKey)
            storageImage = image
        } catch { }
    }

    private func loadData(from reference: StorageReference, maxSize: Int64) async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            reference.getData(maxSize: maxSize) { data, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if let data {
                    continuation.resume(returning: data)
                } else {
                    continuation.resume(throwing: NSError(domain: "PulseEvents", code: -1))
                }
            }
        }
    }

    private func downsampledImage(from data: Data) -> UIImage? {
        let options = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, options) else {
            return UIImage(data: data)
        }

        let targetDimension = max(height * UIScreen.main.scale, 420)
        let downsampleOptions = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: Int(targetDimension)
        ] as CFDictionary

        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, downsampleOptions) else {
            return UIImage(data: data)
        }

        return UIImage(cgImage: cgImage)
    }
}
