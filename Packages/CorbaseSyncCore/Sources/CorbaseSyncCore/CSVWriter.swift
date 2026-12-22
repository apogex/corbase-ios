import Foundation

public enum CSVWriter {
    public static func escapeField(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") || value.contains("\r") {
            let escaped = value.replacingOccurrences(of: "\"", with: "\"\"")
            return "\"\(escaped)\""
        }
        return value
    }

    public static func appendEscaped(_ value: String, to out: inout String) {
        if value.utf8.contains(where: { $0 == 0x2C || $0 == 0x22 || $0 == 0x0A || $0 == 0x0D }) {
            out.append("\"")
            for ch in value {
                if ch == "\"" {
                    out.append("\"\"")
                } else {
                    out.append(ch)
                }
            }
            out.append("\"")
        } else {
            out.append(value)
        }
    }

    public static func formatNumber(_ value: Double?) -> String {
        guard let value, value.isFinite else { return "" }
        let rounded = value.rounded()
        if abs(rounded - value) < 1e-9, abs(rounded) < 1e12 {
            return String(Int64(rounded))
        }
        let formatted = String(format: "%.6f", value)
        var end = formatted.endIndex
        while end > formatted.startIndex, formatted[formatted.index(before: end)] == "0" {
            end = formatted.index(before: end)
        }
        if end > formatted.startIndex, formatted[formatted.index(before: end)] == "." {
            end = formatted.index(before: end)
        }
        return String(formatted[..<end])
    }

    public static let samplesHeader = "metric_code,start_at,end_at,value_num,value_text,unit,source_name,device\n"
    public static let sleepHeader = "start_at,end_at,stage,source_name\n"
    public static let activitySummariesHeader = "day,active_energy,active_goal,exercise_min,exercise_goal,stand_hours,stand_goal\n"

    public static func appendSampleRow(_ row: SampleRow, to out: inout String) {
        appendEscaped(row.metricCode, to: &out)
        out.append(",")
        appendEscaped(row.startAt, to: &out)
        out.append(",")
        appendEscaped(row.endAt, to: &out)
        out.append(",")
        out.append(formatNumber(row.valueNum))
        out.append(",")
        appendEscaped(row.valueText, to: &out)
        out.append(",")
        appendEscaped(row.unit, to: &out)
        out.append(",")
        appendEscaped(row.sourceName, to: &out)
        out.append(",")
        if let device = row.device {
            appendEscaped(device, to: &out)
        }
        out.append("\n")
    }

    public static func appendSleepRow(_ row: SleepRow, to out: inout String) {
        appendEscaped(row.startAt, to: &out)
        out.append(",")
        appendEscaped(row.endAt, to: &out)
        out.append(",")
        out.append(row.stage.rawValue)
        out.append(",")
        appendEscaped(row.sourceName, to: &out)
        out.append("\n")
    }

    public static func appendActivitySummaryRow(_ row: ActivitySummaryRow, to out: inout String) {
        appendEscaped(row.day, to: &out)
        out.append(",")
        out.append(formatNumber(row.activeEnergy))
        out.append(",")
        out.append(formatNumber(row.activeGoal))
        out.append(",")
        out.append(formatNumber(row.exerciseMin))
        out.append(",")
        out.append(formatNumber(row.exerciseGoal))
        out.append(",")
        out.append(formatNumber(row.standHours))
        out.append(",")
        out.append(formatNumber(row.standGoal))
        out.append("\n")
    }

    public static func formatSampleRow(_ row: SampleRow) -> String {
        var out = ""
        out.reserveCapacity(128)
        appendSampleRow(row, to: &out)
        return out
    }

    public static func formatSleepRow(_ row: SleepRow) -> String {
        var out = ""
        out.reserveCapacity(96)
        appendSleepRow(row, to: &out)
        return out
    }

    public static func formatActivitySummaryRow(_ row: ActivitySummaryRow) -> String {
        var out = ""
        out.reserveCapacity(64)
        appendActivitySummaryRow(row, to: &out)
        return out
    }

    public static func makeSamplesCSV(rows: [SampleRow]) -> Data {
        var result = samplesHeader
        result.reserveCapacity(samplesHeader.utf8.count + rows.count * 96)
        for row in rows {
            appendSampleRow(row, to: &result)
        }
        return Data(result.utf8)
    }

    public static func makeSleepCSV(rows: [SleepRow]) -> Data {
        var result = sleepHeader
        result.reserveCapacity(sleepHeader.utf8.count + rows.count * 64)
        for row in rows {
            appendSleepRow(row, to: &result)
        }
        return Data(result.utf8)
    }

    public static func makeActivitySummariesCSV(rows: [ActivitySummaryRow]) -> Data {
        var result = activitySummariesHeader
        result.reserveCapacity(activitySummariesHeader.utf8.count + rows.count * 48)
        for row in rows {
            appendActivitySummaryRow(row, to: &result)
        }
        return Data(result.utf8)
    }
}
