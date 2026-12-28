import Foundation

// Timed sedentary / hydration reminder cards. The kitten shows a small badge-tagged
// card above its head and does a gentle stretch; while the user is actively typing,
// reminders defer instead of covering text.
enum HealthReminders {
    static let defaultLines: [String] = [
        "起来喝口水，活动一下肩颈～",
        "久坐提醒：站起来伸个懒腰吧！",
        "让眼睛休息一下，远眺 20 秒吧～"
    ]
    static let intervalMinutesOptions = [30, 45, 60, 90]

    static func intervalLabel(_ index: Int, lang: Int) -> String {
        let m = intervalMinutesOptions[max(0, min(intervalMinutesOptions.count - 1, index))]
        return lang <= 1 ? "\(m) 分钟" : "\(m) min"
    }

    static func load(from url: URL) -> [String] {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return defaultLines }
        let lines = Quips.normalize(text)
        return lines.isEmpty ? defaultLines : lines
    }

    static func save(_ lines: [String], to url: URL) throws {
        let text = (lines.isEmpty ? defaultLines : lines).joined(separator: "\n") + "\n"
        try Roster.atomicWrite(file: url, text: text)
    }
}

/// Pure, deterministic scheduler for periodic health reminders.
/// Defers (by `deferSeconds`) rather than firing while the user is typing, a quip is
/// already on screen, or the app is paused; disabling resets the pending timer cleanly.
final class ReminderScheduler {
    private(set) var nextDueAt: Double = -1
    private(set) var intervalSeconds: Double
    private(set) var deferSeconds: Double
    private(set) var shownCount: Int = 0

    init(intervalSeconds: Double = 45 * 60, deferSeconds: Double = 45) {
        self.intervalSeconds = max(1, intervalSeconds)
        self.deferSeconds = max(0.5, deferSeconds)
    }

    func reset(now: Double, intervalSeconds: Double? = nil) {
        if let s = intervalSeconds, s.isFinite, s > 0 { self.intervalSeconds = max(1, s) }
        nextDueAt = now + self.intervalSeconds
    }

    /// Requests an immediate reminder on the next tick (used by the "try one now" button).
    func requestNow(now: Double) {
        nextDueAt = now
    }

    func tick(now: Double, enabled: Bool, typing: Bool, paused: Bool, busyBubble: Bool) -> Bool {
        guard enabled else {
            nextDueAt = -1
            return false
        }
        if nextDueAt < 0 {
            nextDueAt = now + intervalSeconds
            return false
        }
        if paused {
            if nextDueAt < now { nextDueAt = now + intervalSeconds }
            return false
        }
        if typing || busyBubble {
            if nextDueAt <= now {
                nextDueAt = now + deferSeconds
            }
            return false
        }
        guard now >= nextDueAt else { return false }
        nextDueAt = now + intervalSeconds
        shownCount += 1
        return true
    }
}
