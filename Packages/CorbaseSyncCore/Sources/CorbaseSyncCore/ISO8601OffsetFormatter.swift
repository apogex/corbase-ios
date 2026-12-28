import Foundation
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

public enum ISO8601OffsetFormatter {
    /// Formats a date as ISO-8601 with an explicit numeric timezone offset (e.g. `2026-12-20T09:41:00+01:00`).
    /// Uses `+00:00` for UTC instead of `Z` so downstream parsers always preserve the exact sample offset.
    /// Uses POSIX `gmtime_r` + direct ASCII buffer encoding to avoid per-sample `Calendar` allocations.
    public static func string(from date: Date, timeZone: TimeZone = .current) -> String {
        let offsetSeconds = timeZone.secondsFromGMT(for: date)
        let localTM = decomposedLocalTime(for: date, offsetSeconds: offsetSeconds)
        let absOffset = abs(offsetSeconds)
        let offsetHours = absOffset / 3600
        let offsetMinutes = (absOffset % 3600) / 60

        return String(unsafeUninitializedCapacity: 25) { buf in
            writeDigits4(localTM.year, to: buf, at: 0)
            buf[4] = 0x2D // '-'
            writeDigits2(localTM.month, to: buf, at: 5)
            buf[7] = 0x2D // '-'
            writeDigits2(localTM.day, to: buf, at: 8)
            buf[10] = 0x54 // 'T'
            writeDigits2(localTM.hour, to: buf, at: 11)
            buf[13] = 0x3A // ':'
            writeDigits2(localTM.minute, to: buf, at: 14)
            buf[16] = 0x3A // ':'
            writeDigits2(localTM.second, to: buf, at: 17)
            buf[19] = offsetSeconds >= 0 ? 0x2B : 0x2D // '+' / '-'
            writeDigits2(offsetHours, to: buf, at: 20)
            buf[22] = 0x3A // ':'
            writeDigits2(offsetMinutes, to: buf, at: 23)
            return 25
        }
    }

    /// Formats a local calendar day as `YYYY-MM-DD`.
    public static func dayString(from date: Date, timeZone: TimeZone = .current) -> String {
        let offsetSeconds = timeZone.secondsFromGMT(for: date)
        let localTM = decomposedLocalTime(for: date, offsetSeconds: offsetSeconds)

        return String(unsafeUninitializedCapacity: 10) { buf in
            writeDigits4(localTM.year, to: buf, at: 0)
            buf[4] = 0x2D // '-'
            writeDigits2(localTM.month, to: buf, at: 5)
            buf[7] = 0x2D // '-'
            writeDigits2(localTM.day, to: buf, at: 8)
            return 10
        }
    }

    /// Formats the standard archive filename `corbase-YYYYMMDD-HHMMSS.zip` in local time.
    public static func archiveFilename(from date: Date, timeZone: TimeZone = .current) -> String {
        let offsetSeconds = timeZone.secondsFromGMT(for: date)
        let localTM = decomposedLocalTime(for: date, offsetSeconds: offsetSeconds)
        return String(
            format: "corbase-%04d%02d%02d-%02d%02d%02d.zip",
            localTM.year,
            localTM.month,
            localTM.day,
            localTM.hour,
            localTM.minute,
            localTM.second
        )
    }

    /// Resolves a timezone identifier if present and valid, falling back to `fallback` (default: `.current`).
    public static func resolveTimeZone(identifier: String?, fallback: TimeZone = .current) -> TimeZone {
        guard let identifier, !identifier.isEmpty, let tz = TimeZone(identifier: identifier) else {
            return fallback
        }
        return tz
    }

    private struct LocalParts {
        let year: Int
        let month: Int
        let day: Int
        let hour: Int
        let minute: Int
        let second: Int
    }

    private static func decomposedLocalTime(for date: Date, offsetSeconds: Int) -> LocalParts {
        let rawEpoch = floor(date.timeIntervalSince1970)
        var localEpoch = time_t(Int64(rawEpoch) + Int64(offsetSeconds))
        var result = tm()
        gmtime_r(&localEpoch, &result)
        return LocalParts(
            year: Int(result.tm_year) + 1900,
            month: Int(result.tm_mon) + 1,
            day: Int(result.tm_mday),
            hour: Int(result.tm_hour),
            minute: Int(result.tm_min),
            second: Int(result.tm_sec)
        )
    }

    @inline(__always)
    private static func writeDigits2(_ value: Int, to buf: UnsafeMutableBufferPointer<UInt8>, at index: Int) {
        let v = max(0, min(99, value))
        buf[index] = UInt8(48 + v / 10)
        buf[index + 1] = UInt8(48 + v % 10)
    }

    @inline(__always)
    private static func writeDigits4(_ value: Int, to buf: UnsafeMutableBufferPointer<UInt8>, at index: Int) {
        let v = max(0, min(9999, value))
        buf[index] = UInt8(48 + (v / 1000) % 10)
        buf[index + 1] = UInt8(48 + (v / 100) % 10)
        buf[index + 2] = UInt8(48 + (v / 10) % 10)
        buf[index + 3] = UInt8(48 + v % 10)
    }
}
