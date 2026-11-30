import Foundation

/// Provider-neutral representation of a wallpaper item.
public struct WallpaperItem: Identifiable, Codable, Equatable, Hashable, Sendable {
    public let id: String
    public let providerID: String
    public let pageURL: URL?
    public let fullImageURL: URL
    public let thumbnailLargeURL: URL
    public let thumbnailSmallURL: URL
    public let thumbnailOriginalURL: URL
    public let width: Int
    public let height: Int
    public let resolution: String
    public let fileSizeBytes: Int
    public let fileType: String
    public let category: String
    public let purity: String
    public let colors: [String]
    public let views: Int
    public let favorites: Int
    public let source: String
    public let createdAt: String

    public init(
        id: String,
        providerID: String = "wallhaven",
        pageURL: URL? = nil,
        fullImageURL: URL,
        thumbnailLargeURL: URL,
        thumbnailSmallURL: URL,
        thumbnailOriginalURL: URL,
        width: Int,
        height: Int,
        resolution: String,
        fileSizeBytes: Int = 0,
        fileType: String = "image/jpeg",
        category: String = "general",
        purity: String = "sfw",
        colors: [String] = [],
        views: Int = 0,
        favorites: Int = 0,
        source: String = "",
        createdAt: String = ""
    ) {
        self.id = id
        self.providerID = providerID
        self.pageURL = pageURL
        self.fullImageURL = fullImageURL
        self.thumbnailLargeURL = thumbnailLargeURL
        self.thumbnailSmallURL = thumbnailSmallURL
        self.thumbnailOriginalURL = thumbnailOriginalURL
        self.width = width
        self.height = height
        self.resolution = resolution
        self.fileSizeBytes = fileSizeBytes
        self.fileType = fileType
        self.category = category
        self.purity = purity
        self.colors = colors
        self.views = views
        self.favorites = favorites
        self.source = source
        self.createdAt = createdAt
    }

    public var formattedFileSize: String {
        guard fileSizeBytes > 0 else { return "Unknown" }
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useKB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: Int64(fileSizeBytes))
    }

    public var fileExtension: String {
        let ext = fullImageURL.pathExtension.lowercased()
        if !ext.isEmpty { return ext }
        if fileType.contains("png") { return "png" }
        return "jpg"
    }
}

/// Paginated search response from a wallpaper provider.
public struct WallpaperPage: Sendable {
    public let items: [WallpaperItem]
    public let currentPage: Int
    public let lastPage: Int
    public let total: Int

    public var hasMore: Bool {
        currentPage < lastPage
    }

    public init(items: [WallpaperItem], currentPage: Int, lastPage: Int, total: Int) {
        self.items = items
        self.currentPage = currentPage
        self.lastPage = lastPage
        self.total = total
    }
}

/// Locally persisted record for wallpaper history and favorites.
public struct LocalWallpaperRecord: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let providerID: String
    public let localFileName: String
    public let remoteURL: URL?
    public let thumbnailURL: URL?
    public let resolution: String
    public let width: Int
    public let height: Int
    public var appliedAt: Date
    public var tagUsed: String?

    public init(
        id: String,
        providerID: String = "wallhaven",
        localFileName: String,
        remoteURL: URL? = nil,
        thumbnailURL: URL? = nil,
        resolution: String,
        width: Int,
        height: Int,
        appliedAt: Date = Date(),
        tagUsed: String? = nil
    ) {
        self.id = id
        self.providerID = providerID
        self.localFileName = localFileName
        self.remoteURL = remoteURL
        self.thumbnailURL = thumbnailURL
        self.resolution = resolution
        self.width = width
        self.height = height
        self.appliedAt = appliedAt
        self.tagUsed = tagUsed
    }

    public init(from item: WallpaperItem, localFileName: String, tagUsed: String? = nil) {
        self.id = item.id
        self.providerID = item.providerID
        self.localFileName = localFileName
        self.remoteURL = item.fullImageURL
        self.thumbnailURL = item.thumbnailLargeURL
        self.resolution = item.resolution
        self.width = item.width
        self.height = item.height
        self.appliedAt = Date()
        self.tagUsed = tagUsed
    }
}
