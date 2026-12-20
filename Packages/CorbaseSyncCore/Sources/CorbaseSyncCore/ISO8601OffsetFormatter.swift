import Foundation

public enum ISO8601OffsetFormatter {
    /// Formats a date as ISO-8601 with an explicit numeric timezone offset (e.g. `2026-12-20T09:41:00+01:00`).
    /// Uses `+00:00` for UTC instead of `Z` so downstream parsers always preserve the exact sample offset.
    public static func string(from date: Date, timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let comps = calendar.dateComponents(
            [.year, .month, .day, .hour, .minute, .second],
            from: date
        )
        let offsetSeconds = timeZone.secondsFromGMT(for: date)
        let sign = offsetSeconds >= 0 ? "+" : "-"
        let absSeconds = abs(offsetSeconds)
        let offsetHours = absSeconds / 3600
        let offsetMinutes = (absSeconds % 3600) / 60

        return String(
            format: "%04d-%02d-%02dT%02d:%02d:%02d%@%02d:%02d",
            comps.year ?? 1970,
            comps.month ?? 1,
            comps.day ?? 1,
            comps.hour ?? 0,
            comps.minute ?? 0,
            comps.second ?? 0,
            sign,
            offsetHours,
            offsetMinutes
        )
    }

    /// Formats a local calendar day as `YYYY-MM-DD`.
    public static func dayString(from date: Date, timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        return String(
            format: "%04d-%02d-%02d",
            comps.year ?? 1970,
            comps.month ?? 1,
            comps.day ?? 1
        )
    }

    /// Formats the standard archive filename `corbase-YYYYMMDD-HHMMSS.zip` in local time.
    public static func archiveFilename(from date: Date, timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let comps = calendar.dateComponents(
            [.year, .month, .day, .hour, .minute, .second],
            from: date
        )
        return String(
            format: "corbase-%04d%02d%02d-%02d%02d%02d.zip",
            comps.year ?? 1970,
            comps.month ?? 1,
            comps.day ?? 1,
            comps.hour ?? 0,
            comps.minute ?? 0,
            comps.second ?? 0
        )
    }

    /// Resolves a timezone identifier if present and valid, falling back to `TimeZone.current`.
    public static func resolveTimeZone(identifier: String?) -> TimeZone {
        guard let identifier, !identifier.isEmpty, let tz = TimeZone(identifier: identifier) else {
            return .current
        }
        return tz
    }
}
