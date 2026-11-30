import Foundation
import AppKit

/// In-memory NSCache for wallpaper thumbnails so LazyVGrid scrolling is smooth on macOS 12.
public final class ThumbnailCache: @unchecked Sendable {
    public static let shared = ThumbnailCache()

    private let cache: NSCache<NSURL, NSImage> = {
        let c = NSCache<NSURL, NSImage>()
        c.countLimit = 250
        c.totalCostLimit = 120 * 1024 * 1024
        return c
    }()

    public init() {}

    public func image(for url: URL) -> NSImage? {
        cache.object(forKey: url as NSURL)
    }

    public func store(_ image: NSImage, for url: URL) {
        cache.setObject(image, forKey: url as NSURL)
    }

    public func loadImage(from url: URL) async -> NSImage? {
        if let cached = image(for: url) {
            return cached
        }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            if let img = NSImage(data: data) {
                store(img, for: url)
                return img
            }
        } catch {
            return nil
        }
        return nil
    }
}
