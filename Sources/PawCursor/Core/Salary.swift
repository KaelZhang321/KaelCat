import Foundation

/// Persisted salary calculator configuration (JSON, independent of integer options line).
struct SalaryConfig: Codable, Equatable {
    var monthlySalary: Double = 20000
    var startMinute: Int = 9 * 60      // 09:00
    var endMinute: Int = 18 * 60       // 18:00
    var workDaysPerMonth: Double = 21.75
    var lunchMinutes: Int = 0
    /// 0 = Mon–Fri (double rest), 1 = Mon–Sat (single rest), 2 = every day.
    var scheduleMode: Int = 0
    var lastReportKey: String = ""
}

enum SalaryCalculator {
    static let lunchChoices: [Int] = [0, 30, 60, 90]
    static let workDaysChoices: [Double] = [21.75, 22, 24, 26]

    /// weekday: 1 = Sunday ... 7 = Saturday (Foundation Calendar convention).
    static func isWorkday(weekday: Int, scheduleMode: Int) -> Bool {
        switch scheduleMode {
        case 0: return weekday >= 2 && weekday <= 6
        case 1: return weekday >= 2 && weekday <= 7
        default: return true
        }
    }

    /// Total span from start to end in minutes (supports overnight shifts end < start).
    static func workSpanMinutes(_ cfg: SalaryConfig) -> Int {
        let span = (cfg.endMinute - cfg.startMinute + 1440) % 1440
        return span >= 30 ? span : 0
    }

    static func dailyPaidMinutes(_ cfg: SalaryConfig) -> Int {
        let span = workSpanMinutes(cfg)
        return max(0, span - max(0, min(cfg.lunchMinutes, max(0, span - 15))))
    }

    static func dailyPaidHours(_ cfg: SalaryConfig) -> Double {
        Double(dailyPaidMinutes(cfg)) / 60.0
    }

    static func hourlyRate(_ cfg: SalaryConfig) -> Double {
        let days = max(1, cfg.workDaysPerMonth)
        let hours = max(0.25, dailyPaidHours(cfg))
        return max(0, cfg.monthlySalary) / days / hours
    }

    static func dailySalary(_ cfg: SalaryConfig) -> Double {
        max(0, cfg.monthlySalary) / max(1, cfg.workDaysPerMonth)
    }

    /// Smoothly prorated paid minutes from work start (lunch deduction spread evenly over the day).
    static func paidMinutesElapsed(_ cfg: SalaryConfig, minuteOfDay: Double) -> Double {
        let span = Double(workSpanMinutes(cfg))
        guard span > 0 else { return 0 }
        let rawElapsed = min(span, max(0, minuteOfDay - Double(cfg.startMinute)))
        let ratio = Double(dailyPaidMinutes(cfg)) / span
        return rawElapsed * ratio
    }

    static func earnedToday(_ cfg: SalaryConfig, minuteOfDay: Double) -> Double {
        hourlyRate(cfg) * (paidMinutesElapsed(cfg, minuteOfDay: minuteOfDay) / 60.0)
    }

    static func formatTime(_ minute: Int) -> String {
        let m = ((minute % 1440) + 1440) % 1440
        return String(format: "%02d:%02d", m / 60, m % 60)
    }

    static func hourKey(year: Int, month: Int, day: Int, hour: Int) -> String {
        "\(year)-\(String(format: "%02d", month))-\(String(format: "%02d", day))-\(hour)"
    }

    static func hourKey(nowWall: TimeInterval, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day, .hour], from: Date(timeIntervalSince1970: nowWall))
        return hourKey(year: c.year ?? 0, month: c.month ?? 0, day: c.day ?? 0, hour: c.hour ?? 0)
    }

    /// Due at each whole hour (any frame during minute == 0 of an hour, once per hour via lastReportKey),
    /// on working days and inside [startMinute, endMinute] (skips the first minute at work start).
    static func reportDue(nowWall: TimeInterval, cfg: SalaryConfig, calendar: Calendar = .current) -> Bool {
        guard workSpanMinutes(cfg) > 0 else { return false }
        let date = Date(timeIntervalSince1970: nowWall)
        let c = calendar.dateComponents([.hour, .minute, .weekday], from: date)
        guard let hour = c.hour, let minute = c.minute, let weekday = c.weekday else { return false }
        guard minute == 0, isWorkday(weekday: weekday, scheduleMode: cfg.scheduleMode) else { return false }
        let mod = hour * 60
        guard mod >= cfg.startMinute + 1, mod <= cfg.endMinute else { return false }
        let key = hourKey(nowWall: nowWall, calendar: calendar)
        return cfg.lastReportKey != key
    }

    static func load(from url: URL) -> SalaryConfig {
        guard let data = try? Data(contentsOf: url),
              let cfg = try? JSONDecoder().decode(SalaryConfig.self, from: data) else {
            return SalaryConfig()
        }
        return cfg
    }

    static func save(_ cfg: SalaryConfig, to url: URL) {
        if let data = try? JSONEncoder().encode(cfg), let text = String(data: data, encoding: .utf8) {
            try? Roster.atomicWrite(file: url, text: text)
        }
    }
}
