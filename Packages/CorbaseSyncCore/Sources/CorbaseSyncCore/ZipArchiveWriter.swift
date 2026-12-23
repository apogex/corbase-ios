import Foundation
import zlib

public enum ZipWriterError: Error, Equatable, Sendable {
    case compressionFailed(Int32)
    case entryTooLarge
    case archiveTooLarge
    case invalidEntryPath
}

/// Minimal pure-Swift + `zlib` ZIP archive writer with deflate compression and UTF-8 filenames.
private let zipCompressionLevel: Int32 = 4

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
        guard entries.count < Int(UInt16.max) else {
            throw ZipWriterError.archiveTooLarge
        }
        guard data.count <= Int(UInt32.max) else {
            throw ZipWriterError.entryTooLarge
        }
        guard archiveData.count <= Int(UInt32.max) else {
            throw ZipWriterError.archiveTooLarge
        }

        let normalizedPath = try ZipArchiveWriter.sanitizeEntryPath(path)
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
        guard entries.count <= Int(UInt16.max) else {
            throw ZipWriterError.archiveTooLarge
        }
        let entryCount = UInt16(entries.count)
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
            zipCompressionLevel,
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

    fileprivate static func sanitizeEntryPath(_ path: String) throws -> String {
        let normalized = path.replacingOccurrences(of: "\\", with: "/")
        guard !normalized.isEmpty,
              !normalized.hasPrefix("/"),
              !normalized.utf8.contains(0) else {
            throw ZipWriterError.invalidEntryPath
        }
        let segments = normalized.split(separator: "/", omittingEmptySubsequences: false)
        guard !segments.contains("..") else {
            throw ZipWriterError.invalidEntryPath
        }
        return normalized
    }

    fileprivate static func dosTimestamp(from date: Date) -> (UInt16, UInt16) {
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

/// Disk-backed streaming ZIP archive writer with constant memory usage for large CSV entries.
public final class StreamingZipArchiveWriter {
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
    private static let chunkSize = 64 * 1024

    private let fileHandle: FileHandle
    private var isClosed = false
    private var currentOffset: UInt64 = 0
    private var entries: [EntryMeta] = []

    public init(outputURL: URL) throws {
        FileManager.default.createFile(atPath: outputURL.path, contents: nil)
        self.fileHandle = try FileHandle(forWritingTo: outputURL)
    }

    deinit {
        if !isClosed {
            try? fileHandle.close()
        }
    }

    public func addEntry(path: String, data: Data, modifiedAt: Date = Date()) throws {
        guard entries.count < Int(UInt16.max) else {
            throw ZipWriterError.archiveTooLarge
        }
        guard UInt64(data.count) <= UInt64(UInt32.max) else {
            throw ZipWriterError.entryTooLarge
        }
        guard currentOffset <= UInt64(UInt32.max) else {
            throw ZipWriterError.archiveTooLarge
        }

        let normalizedPath = try ZipArchiveWriter.sanitizeEntryPath(path)
        let nameData = Data(normalizedPath.utf8)
        let checksum = computeCRC32(data)
        let (dosTime, dosDate) = ZipArchiveWriter.dosTimestamp(from: modifiedAt)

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

        let headerOffset = UInt32(currentOffset)
        let uncompressedSize = UInt32(data.count)
        let compressedSize = UInt32(payload.count)

        var header = Data()
        header.appendLE(UInt32(0x04034B50))
        header.appendLE(UInt16(20))
        header.appendLE(Self.utf8Flag)
        header.appendLE(method)
        header.appendLE(dosTime)
        header.appendLE(dosDate)
        header.appendLE(checksum)
        header.appendLE(compressedSize)
        header.appendLE(uncompressedSize)
        header.appendLE(UInt16(nameData.count))
        header.appendLE(UInt16(0))
        header.append(nameData)

        try writeBytes(header)
        if !payload.isEmpty {
            try writeBytes(payload)
        }
        guard currentOffset <= UInt64(UInt32.max) else {
            throw ZipWriterError.archiveTooLarge
        }

        entries.append(
            EntryMeta(
                nameData: nameData,
                method: method,
                crc32: checksum,
                compressedSize: compressedSize,
                uncompressedSize: uncompressedSize,
                localHeaderOffset: headerOffset,
                dosTime: dosTime,
                dosDate: dosDate
            )
        )
    }

    public func addEntry(path: String, fileURL: URL, modifiedAt: Date = Date()) throws {
        guard entries.count < Int(UInt16.max) else {
            throw ZipWriterError.archiveTooLarge
        }
        let attrs = try FileManager.default.attributesOfItem(atPath: fileURL.path)
        let fileSize = (attrs[.size] as? NSNumber)?.uint64Value ?? 0
        if fileSize == 0 {
            try addEntry(path: path, data: Data(), modifiedAt: modifiedAt)
            return
        }
        guard fileSize <= UInt64(UInt32.max) else {
            throw ZipWriterError.entryTooLarge
        }
        guard currentOffset <= UInt64(UInt32.max) else {
            throw ZipWriterError.archiveTooLarge
        }

        let readHandle = try FileHandle(forReadingFrom: fileURL)
        defer { try? readHandle.close() }

        let normalizedPath = try ZipArchiveWriter.sanitizeEntryPath(path)
        let nameData = Data(normalizedPath.utf8)
        let (dosTime, dosDate) = ZipArchiveWriter.dosTimestamp(from: modifiedAt)
        let headerOffset = currentOffset
        let method: UInt16 = 8

        var placeholderHeader = Data()
        placeholderHeader.appendLE(UInt32(0x04034B50))
        placeholderHeader.appendLE(UInt16(20))
        placeholderHeader.appendLE(Self.utf8Flag)
        placeholderHeader.appendLE(method)
        placeholderHeader.appendLE(dosTime)
        placeholderHeader.appendLE(dosDate)
        placeholderHeader.appendLE(UInt32(0)) // crc32 placeholder
        placeholderHeader.appendLE(UInt32(0)) // compressedSize placeholder
        placeholderHeader.appendLE(UInt32(0)) // uncompressedSize placeholder
        placeholderHeader.appendLE(UInt16(nameData.count))
        placeholderHeader.appendLE(UInt16(0))
        placeholderHeader.append(nameData)
        try writeBytes(placeholderHeader)

        var stream = z_stream()
        let initStatus = deflateInit2_(
            &stream,
            zipCompressionLevel,
            Z_DEFLATED,
            -MAX_WBITS,
            8,
            Z_DEFAULT_STRATEGY,
            ZLIB_VERSION,
            Int32(MemoryLayout<z_stream>.size)
        )
        guard initStatus == Z_OK else {
            throw ZipWriterError.compressionFailed(initStatus)
        }
        defer { deflateEnd(&stream) }

        var crcValue = zlib.crc32(0, nil, 0)
        var totalUncompressed: UInt64 = 0
        var totalCompressed: UInt64 = 0
        var outBuffer = [UInt8](repeating: 0, count: Self.chunkSize)

        while let chunk = try readHandle.read(upToCount: Self.chunkSize), !chunk.isEmpty {
            totalUncompressed += UInt64(chunk.count)
            guard totalUncompressed <= UInt64(UInt32.max) else {
                throw ZipWriterError.entryTooLarge
            }

            try chunk.withUnsafeBytes { rawBuffer in
                guard let base = rawBuffer.bindMemory(to: Bytef.self).baseAddress else { return }
                crcValue = zlib.crc32(crcValue, base, uInt(rawBuffer.count))
                stream.next_in = UnsafeMutablePointer(mutating: base)
                stream.avail_in = uInt(rawBuffer.count)

                while stream.avail_in > 0 {
                    var status: Int32 = Z_OK
                    var produced = 0
                    outBuffer.withUnsafeMutableBytes { outRaw in
                        stream.next_out = outRaw.bindMemory(to: Bytef.self).baseAddress
                        stream.avail_out = uInt(Self.chunkSize)
                        status = deflate(&stream, Z_NO_FLUSH)
                        produced = Self.chunkSize - Int(stream.avail_out)
                    }
                    guard status == Z_OK else {
                        throw ZipWriterError.compressionFailed(status)
                    }
                    if produced > 0 {
                        try writeBytes(Data(outBuffer[0..<produced]))
                        totalCompressed += UInt64(produced)
                    }
                }
            }
        }

        var finishStatus: Int32 = Z_OK
        repeat {
            var produced = 0
            outBuffer.withUnsafeMutableBytes { outRaw in
                stream.next_out = outRaw.bindMemory(to: Bytef.self).baseAddress
                stream.avail_out = uInt(Self.chunkSize)
                finishStatus = deflate(&stream, Z_FINISH)
                produced = Self.chunkSize - Int(stream.avail_out)
            }
            guard finishStatus == Z_OK || finishStatus == Z_STREAM_END else {
                throw ZipWriterError.compressionFailed(finishStatus)
            }
            if produced > 0 {
                try writeBytes(Data(outBuffer[0..<produced]))
                totalCompressed += UInt64(produced)
            }
        } while finishStatus == Z_OK

        guard totalCompressed <= UInt64(UInt32.max) else {
            throw ZipWriterError.entryTooLarge
        }
        guard currentOffset <= UInt64(UInt32.max) else {
            throw ZipWriterError.archiveTooLarge
        }

        let endOffset = currentOffset
        let finalCRC = UInt32(truncatingIfNeeded: crcValue)
        let compressed32 = UInt32(totalCompressed)
        let uncompressed32 = UInt32(totalUncompressed)

        var patch = Data()
        patch.appendLE(finalCRC)
        patch.appendLE(compressed32)
        patch.appendLE(uncompressed32)

        try fileHandle.seek(toOffset: headerOffset + 14)
        try fileHandle.write(contentsOf: patch)
        try fileHandle.seek(toOffset: endOffset)

        entries.append(
            EntryMeta(
                nameData: nameData,
                method: method,
                crc32: finalCRC,
                compressedSize: compressed32,
                uncompressedSize: uncompressed32,
                localHeaderOffset: UInt32(headerOffset),
                dosTime: dosTime,
                dosDate: dosDate
            )
        )
    }

    @discardableResult
    public func finalize() throws -> Int {
        guard currentOffset <= UInt64(UInt32.max) else {
            throw ZipWriterError.archiveTooLarge
        }
        let centralDirOffset = UInt32(currentOffset)
        var centralDirSize: UInt32 = 0

        for entry in entries {
            var header = Data()
            header.appendLE(UInt32(0x02014B50))
            header.appendLE(UInt16(20))
            header.appendLE(UInt16(20))
            header.appendLE(Self.utf8Flag)
            header.appendLE(entry.method)
            header.appendLE(entry.dosTime)
            header.appendLE(entry.dosDate)
            header.appendLE(entry.crc32)
            header.appendLE(entry.compressedSize)
            header.appendLE(entry.uncompressedSize)
            header.appendLE(UInt16(entry.nameData.count))
            header.appendLE(UInt16(0))
            header.appendLE(UInt16(0))
            header.appendLE(UInt16(0))
            header.appendLE(UInt16(0))
            header.appendLE(UInt32(0))
            header.appendLE(entry.localHeaderOffset)
            header.append(entry.nameData)

            try writeBytes(header)
            centralDirSize += UInt32(header.count)
        }

        guard entries.count <= Int(UInt16.max) else {
            throw ZipWriterError.archiveTooLarge
        }
        let entryCount = UInt16(entries.count)
        var eocd = Data()
        eocd.appendLE(UInt32(0x06054B50))
        eocd.appendLE(UInt16(0))
        eocd.appendLE(UInt16(0))
        eocd.appendLE(entryCount)
        eocd.appendLE(entryCount)
        eocd.appendLE(centralDirSize)
        eocd.appendLE(centralDirOffset)
        eocd.appendLE(UInt16(0))
        try writeBytes(eocd)

        try fileHandle.close()
        isClosed = true
        return Int(currentOffset)
    }

    private func writeBytes(_ data: Data) throws {
        try fileHandle.write(contentsOf: data)
        currentOffset += UInt64(data.count)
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
            zipCompressionLevel,
            Z_DEFLATED,
            -MAX_WBITS,
            8,
            Z_DEFAULT_STRATEGY,
            ZLIB_VERSION,
            Int32(MemoryLayout<z_stream>.size)
        )
        guard initStatus == Z_OK else {
            throw ZipWriterError.compressionFailed(initStatus)
        }
        defer { deflateEnd(&stream) }

        var output = Data()
        output.reserveCapacity(max(64, input.count / 2))
        var buffer = [UInt8](repeating: 0, count: Self.chunkSize)

        try input.withUnsafeBytes { rawBuffer in
            let ptr = rawBuffer.bindMemory(to: Bytef.self).baseAddress
            stream.next_in = UnsafeMutablePointer(mutating: ptr)
            stream.avail_in = uInt(rawBuffer.count)

            var status: Int32 = Z_OK
            repeat {
                buffer.withUnsafeMutableBytes { outRaw in
                    stream.next_out = outRaw.bindMemory(to: Bytef.self).baseAddress
                    stream.avail_out = uInt(Self.chunkSize)
                    status = deflate(&stream, Z_FINISH)
                }
                let produced = Self.chunkSize - Int(stream.avail_out)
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
}

private extension Data {
    mutating func appendLE<T: FixedWidthInteger>(_ value: T) {
        var le = value.littleEndian
        Swift.withUnsafeBytes(of: &le) { bytes in
            append(contentsOf: bytes)
        }
    }
}
