import Foundation

/// Manages local persistence in ~/Library/Application Support/Backdrop/ (or a custom directory for tests).
public final class StorageManager {
    public let baseDirectory: URL
    public let wallpapersDirectory: URL
    public let favoritesDirectory: URL

    private let tagsFileURL: URL
    private let blocklistFileURL: URL
    private let historyFileURL: URL
    private let favoritesFileURL: URL
    private let settingsFileURL: URL

    private let fileManager = FileManager.default
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder
    private let maxHistoryCount = 20

    public init(baseDirectory: URL? = nil) {
        if let custom = baseDirectory {
            self.baseDirectory = custom
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
            self.baseDirectory = appSupport.appendingPathComponent("Backdrop", isDirectory: true)
        }

        self.wallpapersDirectory = self.baseDirectory.appendingPathComponent("Wallpapers", isDirectory: true)
        self.favoritesDirectory = self.baseDirectory.appendingPathComponent("Favorites", isDirectory: true)
        self.tagsFileURL = self.baseDirectory.appendingPathComponent("tags.json")
        self.blocklistFileURL = self.baseDirectory.appendingPathComponent("blocklist.json")
        self.historyFileURL = self.baseDirectory.appendingPathComponent("history.json")
        self.favoritesFileURL = self.baseDirectory.appendingPathComponent("favorites.json")
        self.settingsFileURL = self.baseDirectory.appendingPathComponent("settings.json")

        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec

        ensureDirectories()
    }

    private func ensureDirectories() {
        try? fileManager.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
        try? fileManager.createDirectory(at: wallpapersDirectory, withIntermediateDirectories: true)
        try? fileManager.createDirectory(at: favoritesDirectory, withIntermediateDirectories: true)
    }

    // MARK: - Saved Search Tags

    public func loadTags() -> [String] {
        guard let data = try? Data(contentsOf: tagsFileURL),
              let tags = try? decoder.decode([String].self, from: data) else {
            return []
        }
        return tags
    }

    @discardableResult
    public func saveTag(_ rawTag: String) -> [String] {
        let trimmed = rawTag.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return loadTags() }

        var tags = loadTags()
        tags.removeAll { $0.caseInsensitiveCompare(trimmed) == .orderedSame }
        tags.insert(trimmed, at: 0)
        persist(tags, to: tagsFileURL)
        return tags
    }

    @discardableResult
    public func removeTag(_ tag: String) -> [String] {
        var tags = loadTags()
        tags.removeAll { $0.caseInsensitiveCompare(tag) == .orderedSame }
        persist(tags, to: tagsFileURL)
        return tags
    }

    // MARK: - Blocklist

    public func loadBlocklist() -> Set<String> {
        guard let data = try? Data(contentsOf: blocklistFileURL),
              let ids = try? decoder.decode([String].self, from: data) else {
            return []
        }
        return Set(ids)
    }

    @discardableResult
    public func blockWallpaper(id: String) -> Set<String> {
        var set = loadBlocklist()
        set.insert(id)
        persist(Array(set).sorted(), to: blocklistFileURL)
        return set
    }

    @discardableResult
    public func unblockWallpaper(id: String) -> Set<String> {
        var set = loadBlocklist()
        set.remove(id)
        persist(Array(set).sorted(), to: blocklistFileURL)
        return set
    }

    public func clearBlocklist() {
        persist([String](), to: blocklistFileURL)
    }

    public func filterBlocked(_ items: [WallpaperItem]) -> [WallpaperItem] {
        let blocked = loadBlocklist()
        guard !blocked.isEmpty else { return items }
        return items.filter { !blocked.contains($0.id) }
    }

    // MARK: - History (Last 20)

    public func loadHistory() -> [LocalWallpaperRecord] {
        guard let data = try? Data(contentsOf: historyFileURL),
              let records = try? decoder.decode([LocalWallpaperRecord].self, from: data) else {
            return []
        }
        return records
    }

    @discardableResult
    public func recordHistory(_ record: LocalWallpaperRecord) -> [LocalWallpaperRecord] {
        var history = loadHistory()
        history.removeAll { $0.id == record.id }
        var updated = record
        updated.appliedAt = Date()
        history.insert(updated, at: 0)
        if history.count > maxHistoryCount {
            history = Array(history.prefix(maxHistoryCount))
        }
        persist(history, to: historyFileURL)
        return history
    }

    // MARK: - Favorites (Exempt from Pruning)

    public func loadFavorites() -> [LocalWallpaperRecord] {
        guard let data = try? Data(contentsOf: favoritesFileURL),
              let records = try? decoder.decode([LocalWallpaperRecord].self, from: data) else {
            return []
        }
        return records
    }

    public func isFavorite(id: String) -> Bool {
        loadFavorites().contains { $0.id == id }
    }

    @discardableResult
    public func addFavorite(_ item: WallpaperItem, imageData: Data) throws -> [LocalWallpaperRecord] {
        let fileName = "\(item.providerID)_\(item.id).\(item.fileExtension)"
        let record = LocalWallpaperRecord(from: item, localFileName: fileName)
        return try addFavoriteRecord(record, imageData: imageData)
    }

    @discardableResult
    public func addFavoriteRecord(_ record: LocalWallpaperRecord, imageData: Data) throws -> [LocalWallpaperRecord] {
        ensureDirectories()
        let fileURL = favoritesDirectory.appendingPathComponent(record.localFileName)
        try imageData.write(to: fileURL, options: .atomic)

        var favorites = loadFavorites()
        favorites.removeAll { $0.id == record.id }
        favorites.insert(record, at: 0)
        persist(favorites, to: favoritesFileURL)
        return favorites
    }

    @discardableResult
    public func removeFavorite(id: String) -> [LocalWallpaperRecord] {
        var favorites = loadFavorites()
        if let existing = favorites.first(where: { $0.id == id }) {
            let fileURL = favoritesDirectory.appendingPathComponent(existing.localFileName)
            try? fileManager.removeItem(at: fileURL)
        }
        favorites.removeAll { $0.id == id }
        persist(favorites, to: favoritesFileURL)
        return favorites
    }

    public func favoriteFileURL(for record: LocalWallpaperRecord) -> URL {
        favoritesDirectory.appendingPathComponent(record.localFileName)
    }

    // MARK: - Wallpaper Cache & Pruning

    public func cachedFileName(for item: WallpaperItem) -> String {
        "\(item.providerID)_\(item.id).\(item.fileExtension)"
    }

    public func cachedWallpaperURL(fileName: String) -> URL {
        wallpapersDirectory.appendingPathComponent(fileName)
    }

    public func saveCachedWallpaper(fileName: String, data: Data) throws -> URL {
        ensureDirectories()
        let url = wallpapersDirectory.appendingPathComponent(fileName)
        try data.write(to: url, options: .atomic)
        return url
    }

    public func resolveLocalFileURL(for record: LocalWallpaperRecord) -> URL? {
        let favURL = favoritesDirectory.appendingPathComponent(record.localFileName)
        if fileManager.fileExists(atPath: favURL.path) {
            return favURL
        }
        let cacheURL = wallpapersDirectory.appendingPathComponent(record.localFileName)
        if fileManager.fileExists(atPath: cacheURL.path) {
            return cacheURL
        }
        return nil
    }

    /// Prunes non-favorite cached images beyond `maxCached`, always preserving active history items.
    public func pruneCache(maxCached: Int) {
        let limit = max(20, maxCached)
        let protectedNames = Set(loadHistory().map { $0.localFileName })

        guard let files = try? fileManager.contentsOfDirectory(
            at: wallpapersDirectory,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else { return }

        let unprotected = files.filter { !protectedNames.contains($0.lastPathComponent) }
        let totalCount = files.count
        guard totalCount > limit else { return }

        let excess = totalCount - limit
        let sortedOldestFirst = unprotected.sorted { lhs, rhs in
            let lDate = (try? lhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let rDate = (try? rhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return lDate < rDate
        }

        for url in sortedOldestFirst.prefix(excess) {
            try? fileManager.removeItem(at: url)
        }
    }

    // MARK: - Settings

    public func loadSettings() -> AppSettings {
        guard let data = try? Data(contentsOf: settingsFileURL),
              let settings = try? decoder.decode(AppSettings.self, from: data) else {
            return AppSettings()
        }
        return settings
    }

    public func saveSettings(_ settings: AppSettings) {
        persist(settings, to: settingsFileURL)
    }

    // MARK: - Helpers

    private func persist<T: Encodable>(_ value: T, to url: URL) {
        ensureDirectories()
        if let data = try? encoder.encode(value) {
            try? data.write(to: url, options: .atomic)
        }
    }
}
