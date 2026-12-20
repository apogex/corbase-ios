import Foundation
import zlib

public enum ZipWriterError: Error, Sendable {
    case compressionFailed(Int32)
    case entryTooLarge
    case archiveTooLarge
}

/// Minimal pure-Swift + `zlib` ZIP archive writer with deflate compression and UTF-8 filenames.
public final class ZipArchiveWriter {
    private struct EntryMeta {
        let nameData: Data
        let method: UInt16
        let crc32: UInt32
        let compressedSize: UInt32
        let uncompressedSize: UInt32
        let localHeaderOffset: UInt32
        let dosTime: UInt16
        let dosDate: UInt16
    }

    private static let utf8Flag: UInt16 = 0x0800
    private var archiveData = Data()
    private var entries: [EntryMeta] = []

    public init() {}

    public func addEntry(path: String, data: Data, modifiedAt: Date = Date()) throws {
        guard data.count <= Int(UInt32.max) else {
            throw ZipWriterError.entryTooLarge
        }
        guard archiveData.count <= Int(UInt32.max) else {
            throw ZipWriterError.archiveTooLarge
        }

        let normalizedPath = path.replacingOccurrences(of: "\\", with: "/")
        let nameData = Data(normalizedPath.utf8)
        let checksum = computeCRC32(data)
        let (dosTime, dosDate) = Self.dosTimestamp(from: modifiedAt)

        let method: UInt16
        let payload: Data
        if data.isEmpty {
            method = 0
            payload = data
        } else {
            let deflated = try deflateRaw(data)
            if deflated.count < data.count {
                method = 8
                payload = deflated
            } else {
                method = 0
                payload = data
            }
        }

        let offset = UInt32(archiveData.count)
        let uncompressedSize = UInt32(data.count)
        let compressedSize = UInt32(payload.count)

        // Local file header
        archiveData.appendLE(UInt32(0x04034B50))
        archiveData.appendLE(UInt16(20)) // version needed (2.0)
        archiveData.appendLE(Self.utf8Flag)
        archiveData.appendLE(method)
        archiveData.appendLE(dosTime)
        archiveData.appendLE(dosDate)
        archiveData.appendLE(checksum)
        archiveData.appendLE(compressedSize)
        archiveData.appendLE(uncompressedSize)
        archiveData.appendLE(UInt16(nameData.count))
        archiveData.appendLE(UInt16(0)) // extra length
        archiveData.append(nameData)
        archiveData.append(payload)

        entries.append(
            EntryMeta(
                nameData: nameData,
                method: method,
                crc32: checksum,
                compressedSize: compressedSize,
                uncompressedSize: uncompressedSize,
                localHeaderOffset: offset,
                dosTime: dosTime,
                dosDate: dosDate
            )
        )
    }

    public func buildData() throws -> Data {
        var result = archiveData
        let centralDirOffset = UInt32(result.count)
        var centralDirSize: UInt32 = 0

        for entry in entries {
            var header = Data()
            header.appendLE(UInt32(0x02014B50))
            header.appendLE(UInt16(20)) // version made by
            header.appendLE(UInt16(20)) // version needed
            header.appendLE(Self.utf8Flag)
            header.appendLE(entry.method)
            header.appendLE(entry.dosTime)
            header.appendLE(entry.dosDate)
            header.appendLE(entry.crc32)
            header.appendLE(entry.compressedSize)
            header.appendLE(entry.uncompressedSize)
            header.appendLE(UInt16(entry.nameData.count))
            header.appendLE(UInt16(0)) // extra length
            header.appendLE(UInt16(0)) // comment length
            header.appendLE(UInt16(0)) // disk start
            header.appendLE(UInt16(0)) // internal attributes
            header.appendLE(UInt32(0)) // external attributes
            header.appendLE(entry.localHeaderOffset)
            header.append(entry.nameData)

            result.append(header)
            centralDirSize += UInt32(header.count)
        }

        // End of central directory record
        let entryCount = UInt16(min(entries.count, Int(UInt16.max)))
        result.appendLE(UInt32(0x06054B50))
        result.appendLE(UInt16(0)) // disk number
        result.appendLE(UInt16(0)) // central dir start disk
        result.appendLE(entryCount)
        result.appendLE(entryCount)
        result.appendLE(centralDirSize)
        result.appendLE(centralDirOffset)
        result.appendLE(UInt16(0)) // comment length
        return result
    }

    @discardableResult
    public func finalize(to url: URL) throws -> Int {
        let finalData = try buildData()
        try finalData.write(to: url, options: .atomic)
        return finalData.count
    }

    private func computeCRC32(_ data: Data) -> UInt32 {
        let initial = zlib.crc32(0, nil, 0)
        return data.withUnsafeBytes { rawBuffer -> UInt32 in
            guard let base = rawBuffer.bindMemory(to: Bytef.self).baseAddress else {
                return UInt32(initial)
            }
            let value = zlib.crc32(initial, base, uInt(rawBuffer.count))
            return UInt32(truncatingIfNeeded: value)
        }
    }

    private func deflateRaw(_ input: Data) throws -> Data {
        var stream = z_stream()
        let initStatus = deflateInit2_(
            &stream,
            Z_DEFAULT_COMPRESSION,
            Z_DEFLATED,
            -MAX_WBITS, // raw deflate without zlib header/trailer
            8,
            Z_DEFAULT_STRATEGY,
            ZLIB_VERSION,
            Int32(MemoryLayout<z_stream>.size)
        )
        guard initStatus == Z_OK else {
            throw ZipWriterError.compressionFailed(initStatus)
        }
        defer { deflateEnd(&stream) }

        let chunkSize = 64 * 1024
        var output = Data()
        output.reserveCapacity(max(64, input.count / 2))
        var buffer = [UInt8](repeating: 0, count: chunkSize)

        try input.withUnsafeBytes { rawBuffer in
            let ptr = rawBuffer.bindMemory(to: Bytef.self).baseAddress
            stream.next_in = UnsafeMutablePointer(mutating: ptr)
            stream.avail_in = uInt(rawBuffer.count)

            var status: Int32 = Z_OK
            repeat {
                buffer.withUnsafeMutableBytes { outRaw in
                    stream.next_out = outRaw.bindMemory(to: Bytef.self).baseAddress
                    stream.avail_out = uInt(chunkSize)
                    status = deflate(&stream, Z_FINISH)
                }
                let produced = chunkSize - Int(stream.avail_out)
                if produced > 0 {
                    output.append(contentsOf: buffer[0..<produced])
                }
            } while status == Z_OK

            guard status == Z_STREAM_END else {
                throw ZipWriterError.compressionFailed(status)
            }
        }
        return output
    }

    private static func dosTimestamp(from date: Date) -> (UInt16, UInt16) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let year = max(1980, min(2107, comps.year ?? 1980)) - 1980
        let month = max(1, min(12, comps.month ?? 1))
        let day = max(1, min(31, comps.day ?? 1))
        let hour = max(0, min(23, comps.hour ?? 0))
        let minute = max(0, min(59, comps.minute ?? 0))
        let second = max(0, min(59, comps.second ?? 0)) / 2

        let dosTime = UInt16((hour << 11) | (minute << 5) | second)
        let dosDate = UInt16((year << 9) | (month << 5) | day)
        return (dosTime, dosDate)
    }
}

private extension Data {
    mutating func appendLE<T: FixedWidthInteger>(_ value: T) {
        var le = value.littleEndian
        Swift.withUnsafeBytes(of: &le) { bytes in
            append(contentsOf: bytes)
        }
    }
}
