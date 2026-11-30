import Foundation

/// Concrete WallpaperProvider implementation for Wallhaven.cc API v1.
public final class WallhavenProvider: WallpaperProvider, @unchecked Sendable {
    public let providerID = "wallhaven"
    public let displayName = "Wallhaven.cc"

    private let session: URLSession
    private let rateLimiter: RateLimiter

    public init(session: URLSession = .shared, rateLimiter: RateLimiter = RateLimiter(maxRequests: 45, windowSeconds: 60)) {
        self.session = session
        self.rateLimiter = rateLimiter
    }

    public static func buildSearchURL(query: SearchQuery, page: Int, apiKey: String?) -> URL? {
        var components = URLComponents(string: "https://wallhaven.cc/api/v1/search")
        var items: [URLQueryItem] = []

        let trimmedKeywords = query.keywords.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedKeywords.isEmpty {
            items.append(URLQueryItem(name: "q", value: trimmedKeywords))
        }

        items.append(URLQueryItem(name: "sorting", value: query.sorting.rawValue))
        items.append(URLQueryItem(name: "order", value: query.order.rawValue))
        items.append(URLQueryItem(name: "categories", value: query.categories.bitString))

        let hasKey = !(apiKey?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
        items.append(URLQueryItem(name: "purity", value: query.purity.bitString(hasAPIKey: hasKey)))

        switch query.resolutionMode {
        case .any:
            break
        case .atLeast:
            if query.width > 0 && query.height > 0 {
                items.append(URLQueryItem(name: "atleast", value: "\(query.width)x\(query.height)"))
            }
        case .exact:
            if query.width > 0 && query.height > 0 {
                items.append(URLQueryItem(name: "resolutions", value: "\(query.width)x\(query.height)"))
            }
        }

        if query.aspectRatio != .any {
            items.append(URLQueryItem(name: "ratios", value: query.aspectRatio.rawValue))
        }

        if let color = query.colorHex?.trimmingCharacters(in: .whitespacesAndNewlines), !color.isEmpty {
            let cleanColor = color.replacingOccurrences(of: "#", with: "").lowercased()
            items.append(URLQueryItem(name: "colors", value: cleanColor))
        }

        items.append(URLQueryItem(name: "page", value: String(max(1, page))))

        if let key = apiKey?.trimmingCharacters(in: .whitespacesAndNewlines), !key.isEmpty {
            items.append(URLQueryItem(name: "apikey", value: key))
        }

        components?.queryItems = items
        return components?.url
    }

    public func search(query: SearchQuery, page: Int, apiKey: String?) async throws -> WallpaperPage {
        guard let url = Self.buildSearchURL(query: query, page: page, apiKey: apiKey) else {
            throw WallpaperProviderError.invalidURL
        }

        await rateLimiter.waitIfNeeded()

        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        if let key = apiKey?.trimmingCharacters(in: .whitespacesAndNewlines), !key.isEmpty {
            request.setValue(key, forHTTPHeaderField: "X-API-Key")
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw WallpaperProviderError.networkFailed(error.localizedDescription)
        }

        if let http = response as? HTTPURLResponse {
            switch http.statusCode {
            case 200...299:
                break
            case 401:
                throw WallpaperProviderError.unauthorized
            case 429:
                let retryAfter = http.value(forHTTPHeaderField: "Retry-After").flatMap(Int.init)
                throw WallpaperProviderError.rateLimited(retryAfterSeconds: retryAfter)
            default:
                throw WallpaperProviderError.httpError(statusCode: http.statusCode)
            }
        }

        do {
            let decoded = try JSONDecoder().decode(WallhavenSearchResponse.self, from: data)
            let items = decoded.data.compactMap { $0.toWallpaperItem() }
            return WallpaperPage(
                items: items,
                currentPage: decoded.meta.current_page,
                lastPage: decoded.meta.last_page,
                total: decoded.meta.total
            )
        } catch {
            throw WallpaperProviderError.decodingFailed(error.localizedDescription)
        }
    }

    public func downloadImageData(from url: URL) async throws -> Data {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(from: url)
        } catch {
            throw WallpaperProviderError.networkFailed(error.localizedDescription)
        }

        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            if http.statusCode == 429 {
                let retryAfter = http.value(forHTTPHeaderField: "Retry-After").flatMap(Int.init)
                throw WallpaperProviderError.rateLimited(retryAfterSeconds: retryAfter)
            }
            throw WallpaperProviderError.httpError(statusCode: http.statusCode)
        }
        return data
    }
}

// MARK: - Wallhaven API v1 DTOs

private struct WallhavenSearchResponse: Decodable {
    let data: [WallhavenWallpaperDTO]
    let meta: WallhavenMetaDTO
}

private struct WallhavenMetaDTO: Decodable {
    let current_page: Int
    let last_page: Int
    let total: Int
}

private struct WallhavenWallpaperDTO: Decodable {
    let id: String
    let url: String?
    let views: Int?
    let favorites: Int?
    let source: String?
    let purity: String?
    let category: String?
    let dimension_x: Int
    let dimension_y: Int
    let resolution: String
    let file_size: Int?
    let file_type: String?
    let created_at: String?
    let colors: [String]?
    let path: String
    let thumbs: WallhavenThumbsDTO

    func toWallpaperItem() -> WallpaperItem? {
        guard let fullURL = URL(string: path),
              let largeThumb = URL(string: thumbs.large),
              let smallThumb = URL(string: thumbs.small),
              let origThumb = URL(string: thumbs.original) else {
            return nil
        }

        return WallpaperItem(
            id: id,
            providerID: "wallhaven",
            pageURL: url.flatMap(URL.init(string:)),
            fullImageURL: fullURL,
            thumbnailLargeURL: largeThumb,
            thumbnailSmallURL: smallThumb,
            thumbnailOriginalURL: origThumb,
            width: dimension_x,
            height: dimension_y,
            resolution: resolution,
            fileSizeBytes: file_size ?? 0,
            fileType: file_type ?? "image/jpeg",
            category: category ?? "general",
            purity: purity ?? "sfw",
            colors: colors ?? [],
            views: views ?? 0,
            favorites: favorites ?? 0,
            source: source ?? "",
            createdAt: created_at ?? ""
        )
    }
}

private struct WallhavenThumbsDTO: Decodable {
    let large: String
    let original: String
    let small: String
}
