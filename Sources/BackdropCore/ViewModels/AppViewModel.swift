import Foundation
import AppKit
import Combine

@MainActor
public final class AppViewModel: ObservableObject {
    // MARK: - Published State (macOS 12 ObservableObject)

    @Published public var searchQuery: SearchQuery
    @Published public var wallpapers: [WallpaperItem] = []
    @Published public var savedTags: [String] = []
    @Published public var favorites: [LocalWallpaperRecord] = []
    @Published public var history: [LocalWallpaperRecord] = []
    @Published public var blocklist: Set<String> = []
    @Published public var settings: AppSettings

    @Published public var isLoading = false
    @Published public var isLoadingMore = false
    @Published public var isApplyingWallpaper = false
    @Published public var hasMorePages = false
    @Published public var totalResults = 0
    @Published public var errorMessage: String?
    @Published public var statusMessage: String?

    @Published public var selectedWallpaper: WallpaperItem?
    @Published public var showSettings = false

    public var currentWallpaper: LocalWallpaperRecord? {
        history.first
    }

    public var onStatusNeedsRefresh: (() -> Void)?

    // MARK: - Dependencies

    public let provider: WallpaperProvider
    public let storage: StorageManager
    public let desktopService: DesktopWallpaperService
    public let scheduler: RotationScheduler
    public let hotkeyManager: HotkeyManager
    public let launchAgentManager: LaunchAgentManager

    private var currentPage = 1
    private var isRotating = false
    private var cancellables = Set<AnyCancellable>()

    public init(
        provider: WallpaperProvider = WallhavenProvider(),
        storage: StorageManager = StorageManager(),
        desktopService: DesktopWallpaperService = DesktopWallpaperService(),
        scheduler: RotationScheduler = RotationScheduler(),
        hotkeyManager: HotkeyManager = HotkeyManager(),
        launchAgentManager: LaunchAgentManager = LaunchAgentManager()
    ) {
        self.provider = provider
        self.storage = storage
        self.desktopService = desktopService
        self.scheduler = scheduler
        self.hotkeyManager = hotkeyManager
        self.launchAgentManager = launchAgentManager

        var loadedSettings = storage.loadSettings()
        loadedSettings.launchAtLogin = launchAgentManager.isEnabled()
        launchAgentManager.refreshIfEnabled()
        self.settings = loadedSettings

        self.savedTags = storage.loadTags()
        self.favorites = storage.loadFavorites()
        self.history = storage.loadHistory()
        self.blocklist = storage.loadBlocklist()
        self.searchQuery = loadedSettings.lastSearchQuery

        configureSchedulerAndHotkey()

        $searchQuery
            .dropFirst()
            .debounce(for: .milliseconds(250), scheduler: RunLoop.main)
            .sink { [weak self] query in
                guard let self = self else { return }
                self.settings.lastSearchQuery = query
                self.storage.saveSettings(self.settings)
            }
            .store(in: &cancellables)
    }

    public func bootstrap(loadInitialGrid: Bool = true) {
        Task {
            if RotationScheduler.shouldRotateOnWake(
                lastRotation: settings.lastRotationDate,
                settings: settings
            ) {
                await rotateNextWallpaper()
            }
            if loadInitialGrid {
                await search(resetPage: true, saveTag: false)
            }
        }
    }

    // MARK: - Search & Pagination

    public func search(resetPage: Bool = true, saveTag: Bool = true) async {
        if resetPage {
            currentPage = 1
            isLoading = true
        } else {
            isLoadingMore = true
        }
        errorMessage = nil

        let trimmed = searchQuery.keywords.trimmingCharacters(in: .whitespacesAndNewlines)
        if saveTag && !trimmed.isEmpty {
            savedTags = storage.saveTag(trimmed)
        }

        do {
            let page = try await provider.search(
                query: searchQuery,
                page: currentPage,
                apiKey: settings.wallhavenAPIKey
            )
            let filtered = storage.filterBlocked(page.items)
            if resetPage {
                wallpapers = filtered
            } else {
                let existingIDs = Set(wallpapers.map { $0.id })
                let uniqueNew = filtered.filter { !existingIDs.contains($0.id) }
                wallpapers.append(contentsOf: uniqueNew)
            }
            hasMorePages = page.hasMore
            totalResults = page.total
        } catch {
            errorMessage = error.localizedDescription
        }

        isLoading = false
        isLoadingMore = false
    }

    public func loadMore() async {
        guard hasMorePages, !isLoadingMore, !isLoading else { return }
        currentPage += 1
        await search(resetPage: false, saveTag: false)
    }

    // MARK: - Saved Tags

    public func selectSavedTag(_ tag: String) {
        searchQuery.keywords = tag
        Task {
            await search(resetPage: true, saveTag: false)
        }
    }

    public func removeSavedTag(_ tag: String) {
        savedTags = storage.removeTag(tag)
        if settings.rotationTagSource?.caseInsensitiveCompare(tag) == .orderedSame {
            updateSettings { $0.rotationTagSource = nil }
        }
    }

    // MARK: - Display Resolution Helper

    public func matchCurrentDisplayResolution() {
        let size = desktopService.currentMainDisplayPixelSize()
        searchQuery.width = size.width
        searchQuery.height = size.height
        if searchQuery.resolutionMode == .any {
            searchQuery.resolutionMode = .atLeast
        }
    }

    // MARK: - Apply Wallpaper

    public func applyWallpaper(_ item: WallpaperItem, tagUsed: String? = nil) async {
        isApplyingWallpaper = true
        errorMessage = nil
        statusMessage = "Downloading \(item.resolution)…"

        do {
            let fileName = storage.cachedFileName(for: item)
            let localURL: URL
            let cachedURL = storage.cachedWallpaperURL(fileName: fileName)

            if FileManager.default.fileExists(atPath: cachedURL.path) {
                localURL = cachedURL
            } else {
                let data = try await provider.downloadImageData(from: item.fullImageURL)
                localURL = try storage.saveCachedWallpaper(fileName: fileName, data: data)
            }

            try desktopService.applyWallpaper(fileURL: localURL, scaling: settings.scalingMode)

            let record = LocalWallpaperRecord(
                from: item,
                localFileName: fileName,
                tagUsed: tagUsed ?? (searchQuery.keywords.isEmpty ? nil : searchQuery.keywords)
            )
            history = storage.recordHistory(record)
            storage.pruneCache(maxCached: settings.maxCachedWallpapers)

            updateSettings { $0.lastRotationDate = Date() }
            statusMessage = "Applied \(item.id) (\(item.resolution))"
            onStatusNeedsRefresh?()
        } catch {
            errorMessage = error.localizedDescription
            statusMessage = nil
        }

        isApplyingWallpaper = false
    }

    public func applyLocalRecord(_ record: LocalWallpaperRecord) async {
        guard let fileURL = storage.resolveLocalFileURL(for: record) else {
            errorMessage = "Local file for \(record.id) is no longer available."
            return
        }

        isApplyingWallpaper = true
        errorMessage = nil
        do {
            try desktopService.applyWallpaper(fileURL: fileURL, scaling: settings.scalingMode)
            history = storage.recordHistory(record)
            updateSettings { $0.lastRotationDate = Date() }
            statusMessage = "Applied \(record.id) (\(record.resolution))"
            onStatusNeedsRefresh?()
        } catch {
            errorMessage = error.localizedDescription
        }
        isApplyingWallpaper = false
    }

    public func applyPreviousWallpaper() async {
        guard history.count >= 2 else {
            statusMessage = "No previous wallpaper in history."
            return
        }
        let previous = history[1]
        await applyLocalRecord(previous)
    }

    // MARK: - Favorites

    public func isFavorite(_ id: String) -> Bool {
        favorites.contains { $0.id == id }
    }

    public func toggleFavorite(_ item: WallpaperItem) async {
        if isFavorite(item.id) {
            favorites = storage.removeFavorite(id: item.id)
            statusMessage = "Removed \(item.id) from Favorites"
        } else {
            do {
                let fileName = storage.cachedFileName(for: item)
                let cachedURL = storage.cachedWallpaperURL(fileName: fileName)
                let data: Data
                if FileManager.default.fileExists(atPath: cachedURL.path) {
                    data = try Data(contentsOf: cachedURL)
                } else {
                    data = try await provider.downloadImageData(from: item.fullImageURL)
                }
                favorites = try storage.addFavorite(item, imageData: data)
                statusMessage = "Saved \(item.id) to Favorites"
            } catch {
                errorMessage = "Failed to save favorite: \(error.localizedDescription)"
            }
        }
    }

    public func removeFavorite(id: String) {
        favorites = storage.removeFavorite(id: id)
        onStatusNeedsRefresh?()
    }

    public func toggleFavoriteCurrentWallpaper() async {
        guard let current = currentWallpaper else {
            statusMessage = "No active wallpaper to favorite."
            return
        }
        await toggleFavoriteRecord(current)
    }

    public func toggleFavoriteRecord(_ record: LocalWallpaperRecord) async {
        if isFavorite(record.id) {
            favorites = storage.removeFavorite(id: record.id)
            statusMessage = "Removed \(record.id) from Favorites"
            onStatusNeedsRefresh?()
            return
        }

        do {
            let data: Data
            if let localURL = storage.resolveLocalFileURL(for: record) {
                data = try Data(contentsOf: localURL)
            } else if let remote = record.remoteURL {
                data = try await provider.downloadImageData(from: remote)
            } else {
                errorMessage = "Image file for \(record.id) is unavailable."
                return
            }
            favorites = try storage.addFavoriteRecord(record, imageData: data)
            statusMessage = "Saved \(record.id) to Favorites"
            onStatusNeedsRefresh?()
        } catch {
            errorMessage = "Failed to save favorite: \(error.localizedDescription)"
        }
    }

    // MARK: - Blocklist

    public func blockWallpaper(id: String) {
        blocklist = storage.blockWallpaper(id: id)
        wallpapers.removeAll { $0.id == id }
        if selectedWallpaper?.id == id {
            selectedWallpaper = nil
        }
        statusMessage = "Blocked \(id)"
        onStatusNeedsRefresh?()
    }

    public func skipAndBlockCurrent() async {
        if let current = currentWallpaper {
            blockWallpaper(id: current.id)
        }
        await rotateNextWallpaper()
    }

    public func clearBlocklist() {
        storage.clearBlocklist()
        blocklist = []
    }

    // MARK: - Auto-Rotation & Smart Triggers

    public func rotateNextWallpaper() async {
        guard !isRotating else { return }
        isRotating = true
        defer { isRotating = false }

        if settings.rotationTagSource == AppSettings.favoritesTagSource {
            if let picked = RotationScheduler.pickFavoriteCandidate(
                favorites: favorites,
                blocklist: blocklist,
                currentID: currentWallpaper?.id,
                shuffle: settings.shuffleRotation,
                fileExists: { [storage] rec in storage.resolveLocalFileURL(for: rec) != nil }
            ) {
                await applyLocalRecord(picked)
                statusMessage = "Favorites rotation: applied \(picked.id)"
            } else {
                errorMessage = "No Favorites available to rotate. Star some wallpapers first!"
            }
            return
        }

        let isDark = RotationScheduler.isSystemDarkMode()
        let rotationQuery = RotationScheduler.buildRotationQuery(
            baseQuery: searchQuery,
            settings: settings,
            savedTags: savedTags,
            isDarkMode: isDark
        )

        do {
            let page = try await provider.search(
                query: rotationQuery,
                page: 1,
                apiKey: settings.wallhavenAPIKey
            )
            let candidates = storage.filterBlocked(page.items).filter { $0.id != currentWallpaper?.id }
            if let picked = settings.shuffleRotation ? candidates.randomElement() : candidates.first {
                await applyWallpaper(picked, tagUsed: rotationQuery.keywords.isEmpty ? nil : rotationQuery.keywords)
                return
            }
        } catch {
            // Fall through to offline fallback
        }

        // Offline / empty API fallback: pick from Favorites or cached History
        if let fallback = RotationScheduler.pickOfflineFallback(
            favorites: favorites,
            history: history,
            blocklist: blocklist,
            currentID: currentWallpaper?.id,
            fileExists: { [storage] rec in storage.resolveLocalFileURL(for: rec) != nil }
        ) {
            await applyLocalRecord(fallback)
            statusMessage = "Offline fallback: applied \(fallback.id)"
        } else {
            errorMessage = "Rotation failed and no offline fallback wallpapers are available."
        }
    }

    public func toggleRotationEnabled() {
        updateSettings { $0.rotationEnabled.toggle() }
    }

    // MARK: - Settings, Hotkey & LaunchAgent

    public func updateSettings(_ mutate: (inout AppSettings) -> Void) {
        mutate(&settings)
        storage.saveSettings(settings)
        configureSchedulerAndHotkey()
        onStatusNeedsRefresh?()
    }

    public func setScalingMode(_ mode: WallpaperScalingMode) {
        updateSettings { $0.scalingMode = mode }
        if let current = currentWallpaper {
            Task {
                await applyLocalRecord(current)
            }
        }
    }

    public func setLaunchAtLogin(_ enabled: Bool) {
        do {
            try launchAgentManager.setEnabled(enabled)
            updateSettings { $0.launchAtLogin = enabled }
        } catch {
            errorMessage = "Launch at Login failed: \(error.localizedDescription)"
        }
    }

    private func configureSchedulerAndHotkey() {
        scheduler.start(
            settings: settings,
            onTrigger: { [weak self] in
                guard let self = self else { return }
                Task { @MainActor in
                    if RotationScheduler.shouldRotateOnWake(
                        lastRotation: self.settings.lastRotationDate,
                        settings: self.settings
                    ) || self.settings.rotationEnabled {
                        await self.rotateNextWallpaper()
                    }
                }
            },
            onThemeChanged: { [weak self] _ in
                guard let self = self, self.settings.dayNightEnabled else { return }
                Task { @MainActor in
                    await self.rotateNextWallpaper()
                }
            }
        )

        hotkeyManager.register(config: settings.hotkey) { [weak self] in
            guard let self = self else { return }
            Task { @MainActor in
                await self.rotateNextWallpaper()
            }
        }
    }
}
