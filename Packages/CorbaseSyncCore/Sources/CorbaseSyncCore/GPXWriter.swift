import Foundation

public enum GPXWriter {
    public static let footer = "    </trkseg>\n  </trk>\n</gpx>\n"

    public static func header(name: String) -> String {
        """
        <?xml version="1.0" encoding="UTF-8"?>
        <gpx version="1.1" creator="Corbase Sync" xmlns="http://www.topografix.com/GPX/1/1">
          <trk>
            <name>\(escapeXML(name))</name>
            <trkseg>

        """
    }

    public static func formatPoint(_ pt: GPXTrackPoint, timeZone: TimeZone = .current) -> String {
        let lat = String(format: "%.7f", pt.latitude)
        let lon = String(format: "%.7f", pt.longitude)
        let ts = ISO8601OffsetFormatter.string(from: pt.timestamp, timeZone: timeZone)
        if let ele = pt.elevation, ele.isFinite {
            let eleStr = String(format: "%.2f", ele)
            return "      <trkpt lat=\"\(lat)\" lon=\"\(lon)\">\n        <ele>\(eleStr)</ele>\n        <time>\(ts)</time>\n      </trkpt>\n"
        }
        return "      <trkpt lat=\"\(lat)\" lon=\"\(lon)\">\n        <time>\(ts)</time>\n      </trkpt>\n"
    }

    public static func makeGPX(
        name: String,
        points: [GPXTrackPoint],
        timeZone: TimeZone = .current
    ) -> Data {
        var result = header(name: name)
        for pt in points {
            result.append(formatPoint(pt, timeZone: timeZone))
        }
        result.append(footer)
        return Data(result.utf8)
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
