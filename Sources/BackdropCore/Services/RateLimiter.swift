import Foundation

/// Sliding-window rate limiter to respect API limits (e.g. Wallhaven's 45 requests/minute).
public actor RateLimiter {
    private let maxRequests: Int
    private let windowSeconds: TimeInterval
    private var timestamps: [Date] = []

    public init(maxRequests: Int = 45, windowSeconds: TimeInterval = 60) {
        self.maxRequests = maxRequests
        self.windowSeconds = windowSeconds
    }

    public func waitIfNeeded(now: Date = Date()) async {
        pruneOldTimestamps(now: now)
        if timestamps.count >= maxRequests, let oldest = timestamps.first {
            let waitDuration = windowSeconds - now.timeIntervalSince(oldest) + 0.05
            if waitDuration > 0 {
                let nanos = UInt64(waitDuration * 1_000_000_000)
                try? await Task.sleep(nanoseconds: nanos)
            }
            pruneOldTimestamps(now: Date())
        }
        timestamps.append(Date())
    }

    public func remainingQuota(now: Date = Date()) -> Int {
        pruneOldTimestamps(now: now)
        return max(0, maxRequests - timestamps.count)
    }

    private func pruneOldTimestamps(now: Date) {
        let cutoff = now.addingTimeInterval(-windowSeconds)
        timestamps.removeAll { $0 < cutoff }
    }
}
