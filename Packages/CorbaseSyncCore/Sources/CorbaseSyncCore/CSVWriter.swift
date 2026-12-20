import Foundation

public enum CSVWriter {
    public static func escapeField(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") || value.contains("\r") {
            let escaped = value.replacingOccurrences(of: "\"", with: "\"\"")
            return "\"\(escaped)\""
        }
        return value
    }

    public static func formatNumber(_ value: Double?) -> String {
        guard let value, value.isFinite else { return "" }
        if abs(value.rounded() - value) < 1e-9, abs(value) < 1e12 {
            return String(format: "%.0f", value)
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

    public static func makeSamplesCSV(rows: [SampleRow]) -> Data {
        var lines: [String] = []
        lines.reserveCapacity(rows.count + 1)
        lines.append("metric_code,start_at,end_at,value_num,value_text,unit,source_name,device")
        for row in rows {
            let fields = [
                row.metricCode,
                row.startAt,
                row.endAt,
                formatNumber(row.valueNum),
                row.valueText,
                row.unit,
                row.sourceName,
                row.device ?? "",
            ]
            lines.append(fields.map(escapeField).joined(separator: ","))
        }
        return Data((lines.joined(separator: "\n") + "\n").utf8)
    }

    public static func makeSleepCSV(rows: [SleepRow]) -> Data {
        var lines: [String] = []
        lines.reserveCapacity(rows.count + 1)
        lines.append("start_at,end_at,stage,source_name")
        for row in rows {
            let fields = [row.startAt, row.endAt, row.stage.rawValue, row.sourceName]
            lines.append(fields.map(escapeField).joined(separator: ","))
        }
        return Data((lines.joined(separator: "\n") + "\n").utf8)
    }

    public static func makeActivitySummariesCSV(rows: [ActivitySummaryRow]) -> Data {
        var lines: [String] = []
        lines.reserveCapacity(rows.count + 1)
        lines.append("day,active_energy,active_goal,exercise_min,exercise_goal,stand_hours,stand_goal")
        for row in rows {
            let fields = [
                row.day,
                formatNumber(row.activeEnergy),
                formatNumber(row.activeGoal),
                formatNumber(row.exerciseMin),
                formatNumber(row.exerciseGoal),
                formatNumber(row.standHours),
                formatNumber(row.standGoal),
            ]
            lines.append(fields.map(escapeField).joined(separator: ","))
        }
        return Data((lines.joined(separator: "\n") + "\n").utf8)
    }
}
