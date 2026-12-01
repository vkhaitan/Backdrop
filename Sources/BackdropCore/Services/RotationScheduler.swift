import Foundation
import AppKit

/// Handles scheduled auto-rotation, wake-from-sleep catch-up, Day/Night appearance switching, and offline fallback.
public final class RotationScheduler {
    private var timer: Timer?
    private var wakeObserver: NSObjectProtocol?
    private var themeObserver: NSObjectProtocol?

    private var onTrigger: (() -> Void)?
    private var onThemeChanged: ((Bool) -> Void)?

    public init() {}

    deinit {
        stop()
    }

    public func start(
        settings: AppSettings,
        onTrigger: @escaping () -> Void,
        onThemeChanged: @escaping (Bool) -> Void
    ) {
        stop()
        self.onTrigger = onTrigger
        self.onThemeChanged = onThemeChanged

        observeWakeAndTheme()

        guard settings.rotationEnabled else { return }

        let interval = Self.nextTimerInterval(for: settings, now: Date())
        let repeating = settings.rotationMode == .customInterval
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: repeating) { [weak self] _ in
            self?.onTrigger?()
            if !repeating {
                // Re-arm daily timer for the next day
                self?.start(settings: settings, onTrigger: onTrigger, onThemeChanged: onThemeChanged)
            }
        }
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
        if let wake = wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(wake)
            wakeObserver = nil
        }
        if let theme = themeObserver {
            DistributedNotificationCenter.default().removeObserver(theme)
            themeObserver = nil
        }
    }

    private func observeWakeAndTheme() {
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.onTrigger?()
        }

        themeObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("AppleInterfaceThemeChangedNotification"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            let dark = Self.isSystemDarkMode()
            self?.onThemeChanged?(dark)
        }
    }

    // MARK: - Pure Scheduling & Fallback Helpers (Testable)

    public static func isSystemDarkMode() -> Bool {
        UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark"
    }

    public static func nextTimerInterval(for settings: AppSettings, now: Date) -> TimeInterval {
        switch settings.rotationMode {
        case .customInterval:
            return settings.effectiveIntervalSeconds
        case .daily:
            let calendar = Calendar.current
            var components = calendar.dateComponents([.year, .month, .day], from: now)
            components.hour = settings.dailyHour
            components.minute = settings.dailyMinute
            components.second = 0

            guard var target = calendar.date(from: components) else {
                return 24 * 60 * 60
            }
            if target <= now {
                target = calendar.date(byAdding: .day, value: 1, to: target) ?? target.addingTimeInterval(24 * 60 * 60)
            }
            return max(10, target.timeIntervalSince(now))
        }
    }

    public static func mostRecentDailySchedule(hour: Int, minute: Int, now: Date) -> Date {
        let calendar = Calendar.current
        var components = calendar.dateComponents([.year, .month, .day], from: now)
        components.hour = hour
        components.minute = minute
        components.second = 0

        guard let todayTarget = calendar.date(from: components) else {
            return now
        }
        if todayTarget <= now {
            return todayTarget
        }
        return calendar.date(byAdding: .day, value: -1, to: todayTarget) ?? todayTarget.addingTimeInterval(-24 * 60 * 60)
    }

    public static func shouldRotateOnWake(
        lastRotation: Date?,
        settings: AppSettings,
        now: Date = Date()
    ) -> Bool {
        guard settings.rotationEnabled else { return false }
        guard let last = lastRotation else { return true }

        switch settings.rotationMode {
        case .customInterval:
            return now.timeIntervalSince(last) >= settings.effectiveIntervalSeconds
        case .daily:
            let mostRecentScheduled = mostRecentDailySchedule(
                hour: settings.dailyHour,
                minute: settings.dailyMinute,
                now: now
            )
            return last < mostRecentScheduled
        }
    }

    public static func buildRotationQuery(
        baseQuery: SearchQuery,
        settings: AppSettings,
        savedTags: [String],
        isDarkMode: Bool
    ) -> SearchQuery {
        var query = baseQuery

        if settings.dayNightEnabled {
            let preset = isDarkMode ? settings.darkModePreset : settings.lightModePreset
            if !preset.tag.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                query.keywords = preset.tag
            }
            if let color = preset.colorHex, !color.isEmpty {
                query.colorHex = color
            }
        } else if let chosenTag = settings.rotationTagSource, !chosenTag.isEmpty {
            query.keywords = chosenTag
        } else if !savedTags.isEmpty {
            query.keywords = settings.shuffleRotation ? (savedTags.randomElement() ?? "") : savedTags[0]
        }

        if settings.shuffleRotation {
            query.sorting = .random
        }
        return query
    }

    public static func pickFavoriteCandidate(
        favorites: [LocalWallpaperRecord],
        blocklist: Set<String>,
        currentID: String?,
        shuffle: Bool,
        fileExists: (LocalWallpaperRecord) -> Bool
    ) -> LocalWallpaperRecord? {
        let valid = favorites.filter { !blocklist.contains($0.id) && fileExists($0) }
        guard !valid.isEmpty else { return nil }
        if valid.count == 1 {
            return valid[0]
        }

        if shuffle {
            let others = valid.filter { $0.id != currentID }
            return others.randomElement() ?? valid.randomElement()
        } else {
            if let currentID = currentID,
               let idx = valid.firstIndex(where: { $0.id == currentID }) {
                let nextIndex = (idx + 1) % valid.count
                return valid[nextIndex]
            }
            return valid.first
        }
    }

    public static func pickOfflineFallback(
        favorites: [LocalWallpaperRecord],
        history: [LocalWallpaperRecord],
        blocklist: Set<String>,
        currentID: String?,
        fileExists: (LocalWallpaperRecord) -> Bool
    ) -> LocalWallpaperRecord? {
        let favCandidates = favorites.filter {
            !blocklist.contains($0.id) && $0.id != currentID && fileExists($0)
        }
        if let pick = favCandidates.randomElement() {
            return pick
        }

        let historyCandidates = history.filter {
            !blocklist.contains($0.id) && $0.id != currentID && fileExists($0)
        }
        return historyCandidates.randomElement()
    }
}
