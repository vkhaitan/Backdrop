import XCTest
@testable import BackdropCore

final class BackdropCoreTests: XCTestCase {
    private var tempDir: URL!
    private var storage: StorageManager!

    override func setUp() {
        super.setUp()
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("BackdropTests_\(UUID().uuidString)", isDirectory: true)
        storage = StorageManager(baseDirectory: tempDir)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDir)
        super.tearDown()
    }

    // MARK: - Wallhaven API Query Building

    func testBuildSearchURLWithAtLeastAndColors() {
        let query = SearchQuery(
            keywords: "cyberpunk",
            sorting: .views,
            order: .desc,
            categories: CategoryFilter(general: true, anime: false, people: false),
            purity: PurityFilter(sfw: true, sketchy: true, nsfw: true),
            resolutionMode: .atLeast,
            width: 2560,
            height: 1440,
            aspectRatio: .r16x9,
            colorHex: "#0066CC"
        )

        // Without API key, NSFW bit must remain 0
        let urlNoKey = WallhavenProvider.buildSearchURL(query: query, page: 2, apiKey: nil)
        XCTAssertNotNil(urlNoKey)
        let itemsNoKey = URLComponents(url: urlNoKey!, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let dictNoKey = Dictionary(uniqueKeysWithValues: itemsNoKey.map { ($0.name, $0.value ?? "") })

        XCTAssertEqual(dictNoKey["q"], "cyberpunk")
        XCTAssertEqual(dictNoKey["sorting"], "views")
        XCTAssertEqual(dictNoKey["order"], "desc")
        XCTAssertEqual(dictNoKey["categories"], "100")
        XCTAssertEqual(dictNoKey["purity"], "110")
        XCTAssertEqual(dictNoKey["atleast"], "2560x1440")
        XCTAssertNil(dictNoKey["resolutions"])
        XCTAssertEqual(dictNoKey["ratios"], "16x9")
        XCTAssertEqual(dictNoKey["colors"], "0066cc")
        XCTAssertEqual(dictNoKey["page"], "2")
        XCTAssertNil(dictNoKey["apikey"])
    }

    func testBuildSearchURLWithExactResolutionAndAPIKey() {
        let query = SearchQuery(
            keywords: "minimal",
            sorting: .toplist,
            purity: PurityFilter(sfw: true, sketchy: false, nsfw: true),
            resolutionMode: .exact,
            width: 3840,
            height: 2160,
            aspectRatio: .any
        )

        let url = WallhavenProvider.buildSearchURL(query: query, page: 1, apiKey: "secret-key")
        XCTAssertNotNil(url)
        let items = URLComponents(url: url!, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let dict = Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })

        XCTAssertEqual(dict["resolutions"], "3840x2160")
        XCTAssertNil(dict["atleast"])
        XCTAssertEqual(dict["purity"], "101")
        XCTAssertEqual(dict["apikey"], "secret-key")
        XCTAssertNil(dict["ratios"])
    }

    // MARK: - Tag Persistence & Deduplication

    func testSavedTagsDeduplicationAndRemoval() {
        storage.saveTag("nature")
        storage.saveTag("space")
        storage.saveTag("Nature") // case-insensitive duplicate moves to front

        let tags = storage.loadTags()
        XCTAssertEqual(tags, ["Nature", "space"])

        let afterRemove = storage.removeTag("SPACE")
        XCTAssertEqual(afterRemove, ["Nature"])
    }

    // MARK: - Blocklist Filtering

    func testBlocklistFiltering() {
        let item1 = makeSampleWallpaper(id: "wh1")
        let item2 = makeSampleWallpaper(id: "wh2")
        let item3 = makeSampleWallpaper(id: "wh3")

        storage.blockWallpaper(id: "wh2")
        let filtered = storage.filterBlocked([item1, item2, item3])
        XCTAssertEqual(filtered.map { $0.id }, ["wh1", "wh3"])
    }

    // MARK: - History Limit (20) & Cache Pruning

    func testHistoryCapsAt20AndExemptFromPruning() throws {
        for i in 1...25 {
            let fileName = "wallhaven_id\(i).jpg"
            _ = try storage.saveCachedWallpaper(fileName: fileName, data: Data("img\(i)".utf8))
            let record = LocalWallpaperRecord(
                id: "id\(i)",
                localFileName: fileName,
                resolution: "1920x1080",
                width: 1920,
                height: 1080
            )
            storage.recordHistory(record)
        }

        let history = storage.loadHistory()
        XCTAssertEqual(history.count, 20)
        XCTAssertEqual(history.first?.id, "id25")
        XCTAssertEqual(history.last?.id, "id6")

        // Prune to 20: id1..id5 should be deleted, id6..id25 preserved
        storage.pruneCache(maxCached: 20)
        XCTAssertFalse(FileManager.default.fileExists(atPath: storage.cachedWallpaperURL(fileName: "wallhaven_id1.jpg").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: storage.cachedWallpaperURL(fileName: "wallhaven_id25.jpg").path))
    }

    // MARK: - Scheduler Wake Catch-Up & Day/Night & Offline Fallback

    func testShouldRotateOnWake() {
        var settings = AppSettings()
        settings.rotationEnabled = true
        settings.rotationMode = .customInterval
        settings.customIntervalMinutes = 30

        let now = Date()
        let twentyMinsAgo = now.addingTimeInterval(-20 * 60)
        let fortyMinsAgo = now.addingTimeInterval(-40 * 60)

        XCTAssertFalse(RotationScheduler.shouldRotateOnWake(lastRotation: twentyMinsAgo, settings: settings, now: now))
        XCTAssertTrue(RotationScheduler.shouldRotateOnWake(lastRotation: fortyMinsAgo, settings: settings, now: now))
        XCTAssertTrue(RotationScheduler.shouldRotateOnWake(lastRotation: nil, settings: settings, now: now))
    }

    func testShouldRotateOnWakeDailySchedule() {
        var settings = AppSettings()
        settings.rotationEnabled = true
        settings.rotationMode = .daily
        settings.dailyHour = 9
        settings.dailyMinute = 0

        let cal = Calendar.current
        let today942 = cal.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 9, minute: 42))!
        let yesterday2115 = cal.date(from: DateComponents(year: 2026, month: 11, day: 30, hour: 21, minute: 15))!
        let today0905 = cal.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 9, minute: 5))!

        // Yesterday 21:15 < today 09:00 -> missed today's 09:00 rotation -> MUST rotate
        XCTAssertTrue(RotationScheduler.shouldRotateOnWake(lastRotation: yesterday2115, settings: settings, now: today942))
        // Already rotated today at 09:05 -> should NOT rotate again at 09:42
        XCTAssertFalse(RotationScheduler.shouldRotateOnWake(lastRotation: today0905, settings: settings, now: today942))
    }

    func testBuildRotationQueryDayNight() {
        var settings = AppSettings()
        settings.dayNightEnabled = true
        settings.lightModePreset = AppearancePreset(tag: "sunny beach", colorHex: "ffff00")
        settings.darkModePreset = AppearancePreset(tag: "night city", colorHex: "000000")

        let lightQuery = RotationScheduler.buildRotationQuery(
            baseQuery: SearchQuery(),
            settings: settings,
            savedTags: ["fallback"],
            isDarkMode: false
        )
        XCTAssertEqual(lightQuery.keywords, "sunny beach")
        XCTAssertEqual(lightQuery.colorHex, "ffff00")

        let darkQuery = RotationScheduler.buildRotationQuery(
            baseQuery: SearchQuery(),
            settings: settings,
            savedTags: ["fallback"],
            isDarkMode: true
        )
        XCTAssertEqual(darkQuery.keywords, "night city")
        XCTAssertEqual(darkQuery.colorHex, "000000")
    }

    func testOfflineFallbackSkipsBlockedAndCurrent() {
        let fav1 = LocalWallpaperRecord(id: "fav1", localFileName: "f1.jpg", resolution: "1920x1080", width: 1920, height: 1080)
        let fav2 = LocalWallpaperRecord(id: "fav2", localFileName: "f2.jpg", resolution: "1920x1080", width: 1920, height: 1080)

        let picked = RotationScheduler.pickOfflineFallback(
            favorites: [fav1, fav2],
            history: [],
            blocklist: ["fav1"],
            currentID: "fav2",
            fileExists: { _ in true }
        )
        XCTAssertNil(picked)

        let pickedOther = RotationScheduler.pickOfflineFallback(
            favorites: [fav1, fav2],
            history: [],
            blocklist: ["fav1"],
            currentID: nil,
            fileExists: { _ in true }
        )
        XCTAssertEqual(pickedOther?.id, "fav2")
    }

    // MARK: - Settings Persistence

    func testSettingsPersistSearchQueryAndDecodeLegacyJSON() throws {
        var settings = AppSettings()
        settings.scalingMode = .fit
        settings.lastSearchQuery = SearchQuery(
            keywords: "landscape",
            sorting: .favorites,
            resolutionMode: .exact,
            width: 3840,
            height: 2160,
            aspectRatio: .r21x9,
            colorHex: "0066cc"
        )
        storage.saveSettings(settings)

        let reloaded = storage.loadSettings()
        XCTAssertEqual(reloaded.scalingMode, .fit)
        XCTAssertEqual(reloaded.lastSearchQuery.resolutionMode, .exact)
        XCTAssertEqual(reloaded.lastSearchQuery.width, 3840)
        XCTAssertEqual(reloaded.lastSearchQuery.height, 2160)
        XCTAssertEqual(reloaded.lastSearchQuery.aspectRatio, .r21x9)
        XCTAssertEqual(reloaded.lastSearchQuery.keywords, "landscape")

        // Verify legacy JSON without lastSearchQuery decodes cleanly
        let legacyJSON = #"{"scalingMode":"center","rotationEnabled":true}"#.data(using: .utf8)!
        let decodedLegacy = try JSONDecoder().decode(AppSettings.self, from: legacyJSON)
        XCTAssertEqual(decodedLegacy.scalingMode, .center)
        XCTAssertTrue(decodedLegacy.rotationEnabled)
        XCTAssertEqual(decodedLegacy.lastSearchQuery, SearchQuery())
    }

    func testPickFavoriteCandidateSequentialAndShuffle() {
        let fav1 = LocalWallpaperRecord(id: "f1", localFileName: "f1.jpg", resolution: "1920x1080", width: 1920, height: 1080)
        let fav2 = LocalWallpaperRecord(id: "f2", localFileName: "f2.jpg", resolution: "1920x1080", width: 1920, height: 1080)
        let fav3 = LocalWallpaperRecord(id: "f3", localFileName: "f3.jpg", resolution: "1920x1080", width: 1920, height: 1080)

        // Sequential from f1 skips blocked f2 -> picks f3
        let nextSeq = RotationScheduler.pickFavoriteCandidate(
            favorites: [fav1, fav2, fav3],
            blocklist: ["f2"],
            currentID: "f1",
            shuffle: false,
            fileExists: { _ in true }
        )
        XCTAssertEqual(nextSeq?.id, "f3")

        // Sequential wraps around from f3 -> f1
        let wrapped = RotationScheduler.pickFavoriteCandidate(
            favorites: [fav1, fav2, fav3],
            blocklist: ["f2"],
            currentID: "f3",
            shuffle: false,
            fileExists: { _ in true }
        )
        XCTAssertEqual(wrapped?.id, "f1")

        // Shuffle avoids currentID when multiple exist
        let shuffled = RotationScheduler.pickFavoriteCandidate(
            favorites: [fav1, fav3],
            blocklist: [],
            currentID: "f1",
            shuffle: true,
            fileExists: { _ in true }
        )
        XCTAssertEqual(shuffled?.id, "f3")
    }

    // MARK: - Helpers

    private func makeSampleWallpaper(id: String) -> WallpaperItem {
        let url = URL(string: "https://w.wallhaven.cc/full/00/\(id).jpg")!
        return WallpaperItem(
            id: id,
            fullImageURL: url,
            thumbnailLargeURL: url,
            thumbnailSmallURL: url,
            thumbnailOriginalURL: url,
            width: 1920,
            height: 1080,
            resolution: "1920x1080"
        )
    }
}
