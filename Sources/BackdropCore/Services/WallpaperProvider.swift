import Foundation

public enum WallpaperProviderError: LocalizedError, Sendable {
    case invalidURL
    case rateLimited(retryAfterSeconds: Int?)
    case unauthorized
    case httpError(statusCode: Int)
    case decodingFailed(String)
    case networkFailed(String)

    public var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Failed to construct a valid search URL."
        case .rateLimited(let retryAfter):
            if let seconds = retryAfter {
                return "Rate limit reached (45 req/min). Please wait \(seconds)s before retrying."
            }
            return "Rate limit reached (45 req/min). Please wait a moment before retrying."
        case .unauthorized:
            return "Invalid API key or unauthorized access (HTTP 401)."
        case .httpError(let code):
            return "Server returned HTTP error \(code)."
        case .decodingFailed(let detail):
            return "Failed to parse server response: \(detail)"
        case .networkFailed(let detail):
            return "Network error: \(detail)"
        }
    }
}

/// Provider-neutral interface for wallpaper sources (Wallhaven, Unsplash, local, etc.).
public protocol WallpaperProvider: Sendable {
    var providerID: String { get }
    var displayName: String { get }

    func search(query: SearchQuery, page: Int, apiKey: String?) async throws -> WallpaperPage
    func downloadImageData(from url: URL) async throws -> Data
}
