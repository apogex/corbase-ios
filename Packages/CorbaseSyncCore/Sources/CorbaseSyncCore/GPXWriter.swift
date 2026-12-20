import Foundation

public enum GPXWriter {
    public static func makeGPX(
        name: String,
        points: [GPXTrackPoint],
        timeZone: TimeZone = .current
    ) -> Data {
        var lines: [String] = []
        lines.reserveCapacity(points.count * 3 + 8)
        lines.append("<?xml version=\"1.0\" encoding=\"UTF-8\"?>")
        lines.append("<gpx version=\"1.1\" creator=\"Corbase Sync\" xmlns=\"http://www.topografix.com/GPX/1/1\">")
        lines.append("  <trk>")
        lines.append("    <name>\(escapeXML(name))</name>")
        lines.append("    <trkseg>")
        for pt in points {
            let lat = String(format: "%.7f", pt.latitude)
            let lon = String(format: "%.7f", pt.longitude)
            let ts = ISO8601OffsetFormatter.string(from: pt.timestamp, timeZone: timeZone)
            lines.append("      <trkpt lat=\"\(lat)\" lon=\"\(lon)\">")
            if let ele = pt.elevation, ele.isFinite {
                lines.append("        <ele>\(String(format: "%.2f", ele))</ele>")
            }
            lines.append("        <time>\(ts)</time>")
            lines.append("      </trkpt>")
        }
        lines.append("    </trkseg>")
        lines.append("  </trk>")
        lines.append("</gpx>")
        return Data((lines.joined(separator: "\n") + "\n").utf8)
    }

    private static func escapeXML(_ value: String) -> String {
        value
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&apos;")
    }
}
