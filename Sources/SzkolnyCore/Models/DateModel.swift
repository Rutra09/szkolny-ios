// szkolny-ios/Sources/SzkolnyCore/Models/DateModel.swift

import Foundation

/// Integer-packed date in `YYYYMMDD` format (matching `szkolny-android` `Date`).
public struct SchoolDate: Codable, Hashable, Comparable, Sendable {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    public init(value: Int) {
        let y = value / 10_000
        let m = (value % 10_000) / 100
        let d = value % 100
        self.year = y > 0 ? y : 2000
        self.month = (1...12).contains(m) ? m : 1
        self.day = (1...31).contains(d) ? d : 1
    }

    public var value: Int {
        year * 10_000 + month * 100 + day
    }

    /// `YYYY-MM-DD`
    public var isoDateString: String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    /// `DD.MM.YYYY`
    public var formattedPL: String {
        String(format: "%02d.%02d.%04d", day, month, year)
    }

    /// `DD.MM`
    public var shortFormattedPL: String {
        String(format: "%02d.%02d", day, month)
    }

    /// 0 = Monday ... 6 = Sunday (matches Android `Date.weekDay`)
    public var weekdayIndex: Int {
        let cal = Self.polishCalendar
        let weekday = cal.component(.weekday, from: asDate) // 1=Sun, 2=Mon...7=Sat
        return (weekday + 5) % 7
    }

    public var weekdayNamePL: String {
        switch weekdayIndex {
        case 0: return "Poniedziałek"
        case 1: return "Wtorek"
        case 2: return "Środa"
        case 3: return "Czwartek"
        case 4: return "Piątek"
        case 5: return "Sobota"
        default: return "Niedziela"
        }
    }

    public var weekdayShortPL: String {
        switch weekdayIndex {
        case 0: return "Pon"
        case 1: return "Wt"
        case 2: return "Śr"
        case 3: return "Czw"
        case 4: return "Pt"
        case 5: return "Sob"
        default: return "Nd"
        }
    }

    public var asDate: Date {
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = day
        comps.hour = 0
        comps.minute = 0
        comps.second = 0
        comps.timeZone = Self.warsawTimeZone
        return Self.polishCalendar.date(from: comps) ?? Date(timeIntervalSince1970: 0)
    }

    public var millis: Int64 {
        Int64(asDate.timeIntervalSince1970 * 1000.0)
    }

    public func mondayOfWeek() -> SchoolDate {
        addingDays(-weekdayIndex)
    }

    public func sundayOfWeek() -> SchoolDate {
        addingDays(6 - weekdayIndex)
    }

    public func addingDays(_ days: Int) -> SchoolDate {
        let target = Self.polishCalendar.date(byAdding: .day, value: days, to: asDate) ?? asDate
        return SchoolDate.from(date: target)
    }

    public func combine(with time: SchoolTime?) -> Int64 {
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = day
        comps.hour = time?.hour ?? 0
        comps.minute = time?.minute ?? 0
        comps.second = time?.second ?? 0
        comps.timeZone = Self.warsawTimeZone
        let date = Self.polishCalendar.date(from: comps) ?? asDate
        return Int64(date.timeIntervalSince1970 * 1000.0)
    }

    public static func today(now: Date = Date()) -> SchoolDate {
        from(date: now)
    }

    public static func from(date: Date) -> SchoolDate {
        let comps = polishCalendar.dateComponents([.year, .month, .day], from: date)
        return SchoolDate(
            year: comps.year ?? 2000,
            month: comps.month ?? 1,
            day: comps.day ?? 1
        )
    }

    public static func fromMillis(_ millis: Int64) -> SchoolDate {
        from(date: Date(timeIntervalSince1970: TimeInterval(millis) / 1000.0))
    }

    /// Parses `YYYY-MM-DD`
    public static func fromYMD(_ text: String?) -> SchoolDate? {
        guard let text else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 10 else { return nil }
        let prefix = String(trimmed.prefix(10))
        let parts = prefix.split(separator: "-")
        guard parts.count == 3,
              let y = Int(parts[0]),
              let m = Int(parts[1]),
              let d = Int(parts[2]),
              (1...12).contains(m),
              (1...31).contains(d) else {
            return nil
        }
        return SchoolDate(year: y, month: m, day: d)
    }

    /// Parses `YYYY-MM-DD HH:MM:SS` or ISO-8601 into Unix milliseconds (`Int64`).
    public static func parseISOTimestampMillis(_ text: String?) -> Int64 {
        guard let text else { return Int64(Date().timeIntervalSince1970 * 1000.0) }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return Int64(Date().timeIntervalSince1970 * 1000.0)
        }

        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let parsed = isoFormatter.date(from: trimmed) {
            return Int64(parsed.timeIntervalSince1970 * 1000.0)
        }
        isoFormatter.formatOptions = [.withInternetDateTime]
        if let parsed = isoFormatter.date(from: trimmed) {
            return Int64(parsed.timeIntervalSince1970 * 1000.0)
        }

        let formats = [
            "yyyy-MM-dd HH:mm:ss",
            "yyyy-MM-dd'T'HH:mm:ss",
            "yyyy-MM-dd HH:mm",
            "yyyy-MM-dd"
        ]
        for format in formats {
            let df = DateFormatter()
            df.locale = Locale(identifier: "en_US_POSIX")
            df.timeZone = warsawTimeZone
            df.dateFormat = format
            if let parsed = df.date(from: trimmed) {
                return Int64(parsed.timeIntervalSince1970 * 1000.0)
            }
        }
        return Int64(Date().timeIntervalSince1970 * 1000.0)
    }

    public static func formatTimestampPL(_ millis: Int64) -> String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "pl_PL")
        df.timeZone = warsawTimeZone
        df.dateFormat = "dd.MM.yyyy, HH:mm"
        return df.string(from: Date(timeIntervalSince1970: TimeInterval(millis) / 1000.0))
    }

    public static func formatShortDatePL(_ millis: Int64) -> String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "pl_PL")
        df.timeZone = warsawTimeZone
        df.dateFormat = "dd.MM.yyyy"
        return df.string(from: Date(timeIntervalSince1970: TimeInterval(millis) / 1000.0))
    }

    public static func < (lhs: SchoolDate, rhs: SchoolDate) -> Bool {
        lhs.value < rhs.value
    }

    public static let warsawTimeZone = TimeZone(identifier: "Europe/Warsaw") ?? .current

    public static var polishCalendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = warsawTimeZone
        cal.locale = Locale(identifier: "pl_PL")
        cal.firstWeekday = 2
        return cal
    }
}

/// Integer-packed time in `HHMMSS` format (matching `szkolny-android` `Time`).
public struct SchoolTime: Codable, Hashable, Comparable, Sendable {
    public let hour: Int
    public let minute: Int
    public let second: Int

    public init(hour: Int, minute: Int, second: Int = 0) {
        self.hour = hour
        self.minute = minute
        self.second = second
    }

    public init(value: Int) {
        let h = value / 10_000
        let m = (value % 10_000) / 100
        let s = value % 100
        self.hour = h
        self.minute = m
        self.second = s
    }

    public var value: Int {
        hour * 10_000 + minute * 100 + second
    }

    public var inMinutes: Int {
        hour * 60 + minute
    }

    public var inSeconds: Int {
        hour * 3600 + minute * 60 + second
    }

    public var formattedHM: String {
        String(format: "%d:%02d", hour, minute)
    }

    public var formattedHMS: String {
        String(format: "%02d:%02d:%02d", hour, minute, second)
    }

    public func addingSeconds(_ delta: Int) -> SchoolTime {
        var total = (inSeconds + delta) % 86_400
        if total < 0 { total += 86_400 }
        return SchoolTime(
            hour: total / 3600,
            minute: (total % 3600) / 60,
            second: total % 60
        )
    }

    /// Parses `HH:MM` or `HH:MM:SS`
    public static func fromHM(_ text: String?) -> SchoolTime? {
        guard let text else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = trimmed.split(separator: ":")
        guard parts.count >= 2,
              let h = Int(parts[0]),
              let m = Int(parts[1]),
              (0...23).contains(h),
              (0...59).contains(m) else {
            return nil
        }
        let s = parts.count >= 3 ? (Int(parts[2]) ?? 0) : 0
        return SchoolTime(hour: h, minute: m, second: (0...59).contains(s) ? s : 0)
    }

    public static func fromSeconds(_ totalSeconds: Int) -> SchoolTime {
        var clamped = totalSeconds % 86_400
        if clamped < 0 { clamped += 86_400 }
        return SchoolTime(
            hour: clamped / 3600,
            minute: (clamped % 3600) / 60,
            second: clamped % 60
        )
    }

    public static func now(date: Date = Date()) -> SchoolTime {
        let comps = SchoolDate.polishCalendar.dateComponents([.hour, .minute, .second], from: date)
        return SchoolTime(
            hour: comps.hour ?? 0,
            minute: comps.minute ?? 0,
            second: comps.second ?? 0
        )
    }

    public static func < (lhs: SchoolTime, rhs: SchoolTime) -> Bool {
        lhs.value < rhs.value
    }
}
