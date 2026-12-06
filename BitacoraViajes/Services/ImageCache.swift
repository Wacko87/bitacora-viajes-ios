import UIKit
import CryptoKit

/// In-memory decoded UIImage cache to avoid synchronous UIImage(data:) decoding on every SwiftUI body re-render.
public final class ImageCache: @unchecked Sendable {
    public static let shared = ImageCache()

    private let cache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 120
        c.totalCostLimit = 64 * 1024 * 1024 // 64 MB
        return c
    }()

    private init() {}

    public func image(for data: Data?, cacheKey: String? = nil) -> UIImage? {
        guard let data, !data.isEmpty else { return nil }
        let key: NSString
        if let cacheKey {
            key = "\(cacheKey)_\(data.count)" as NSString
        } else {
            let digest = SHA256.hash(data: data.prefix(256))
            let hex = digest.compactMap { String(format: "%02x", $0) }.joined()
            key = "\(hex)_\(data.count)" as NSString
        }

        if let cached = cache.object(forKey: key) {
            return cached
        }

        guard let decoded = UIImage(data: data) else { return nil }
        let cost = Int(decoded.size.width * decoded.size.height * decoded.scale * 4)
        cache.setObject(decoded, forKey: key, cost: max(1, cost))
        return decoded
    }
}
