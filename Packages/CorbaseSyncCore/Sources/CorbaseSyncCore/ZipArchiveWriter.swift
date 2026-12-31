import Foundation
import zlib
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

public enum ZipWriterError: Error, Equatable, Sendable {
    case compressionFailed(Int32)
    case entryTooLarge
    case archiveTooLarge
    case invalidEntryPath
}

private let zipCompressionLevel: Int32 = 4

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
        let localHeaderSize = 30 + nameData.count
        guard UInt64(archiveData.count) + UInt64(localHeaderSize) + UInt64(payload.count) <= UInt64(UInt32.max) else {
            throw ZipWriterError.archiveTooLarge
        }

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
        guard result.count <= Int(UInt32.max) else {
            throw ZipWriterError.archiveTooLarge
        }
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

            guard UInt64(centralDirSize) + UInt64(header.count) <= UInt64(UInt32.max),
                  UInt64(result.count) + UInt64(header.count) <= UInt64(UInt32.max) else {
                throw ZipWriterError.archiveTooLarge
            }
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
        #if os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)
        try finalData.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        #else
        try finalData.write(to: url, options: .atomic)
        #endif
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
              !normalized.utf8.contains(0),
              normalized.utf8.count <= Int(UInt16.max) else {
            throw ZipWriterError.invalidEntryPath
        }
        let segments = normalized.split(separator: "/", omittingEmptySubsequences: false)
        guard !segments.contains("..") else {
            throw ZipWriterError.invalidEntryPath
        }
        return normalized
    }

    fileprivate static func dosTimestamp(from date: Date) -> (UInt16, UInt16) {
        var epoch = time_t(floor(date.timeIntervalSince1970))
        var result = tm()
        gmtime_r(&epoch, &result)
        let year = max(1980, min(2107, Int(result.tm_year) + 1900)) - 1980
        let month = max(1, min(12, Int(result.tm_mon) + 1))
        let day = max(1, min(31, Int(result.tm_mday)))
        let hour = max(0, min(23, Int(result.tm_hour)))
        let minute = max(0, min(59, Int(result.tm_min)))
        let second = max(0, min(59, Int(result.tm_sec))) / 2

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
        let fm = FileManager.default
        #if os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)
        fm.createFile(
            atPath: outputURL.path,
            contents: nil,
            attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication]
        )
        #else
        fm.createFile(atPath: outputURL.path, contents: nil)
        #endif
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
        let normalizedPath = try ZipArchiveWriter.sanitizeEntryPath(path)
        let attrs = try FileManager.default.attributesOfItem(atPath: fileURL.path)
        guard (attrs[.type] as? FileAttributeType) == .typeRegular else {
            throw ZipWriterError.invalidEntryPath
        }
        let fileSize = (attrs[.size] as? NSNumber)?.uint64Value ?? 0
        if fileSize == 0 {
            try addEntry(path: normalizedPath, data: Data(), modifiedAt: modifiedAt)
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

        while true {
            let hasMore: Bool = try autoreleasepool {
                guard let chunk = try readHandle.read(upToCount: Self.chunkSize), !chunk.isEmpty else {
                    return false
                }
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
                        try outBuffer.withUnsafeMutableBytes { outRaw in
                            guard let outPtr = outRaw.bindMemory(to: Bytef.self).baseAddress else { return }
                            stream.next_out = outPtr
                            stream.avail_out = uInt(Self.chunkSize)
                            status = deflate(&stream, Z_NO_FLUSH)
                            produced = Self.chunkSize - Int(stream.avail_out)
                            guard status == Z_OK else {
                                throw ZipWriterError.compressionFailed(status)
                            }
                            if produced > 0 {
                                try writeRawBytes(UnsafeRawPointer(outPtr), count: produced)
                                totalCompressed += UInt64(produced)
                            }
                        }
                    }
                }
                return true
            }
            if !hasMore { break }
        }

        var finishStatus: Int32 = Z_OK
        repeat {
            try outBuffer.withUnsafeMutableBytes { outRaw in
                guard let outPtr = outRaw.bindMemory(to: Bytef.self).baseAddress else { return }
                stream.next_out = outPtr
                stream.avail_out = uInt(Self.chunkSize)
                finishStatus = deflate(&stream, Z_FINISH)
                let produced = Self.chunkSize - Int(stream.avail_out)
                guard finishStatus == Z_OK || finishStatus == Z_STREAM_END else {
                    throw ZipWriterError.compressionFailed(finishStatus)
                }
                if produced > 0 {
                    try writeRawBytes(UnsafeRawPointer(outPtr), count: produced)
                    totalCompressed += UInt64(produced)
                }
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
        guard entries.count <= Int(UInt16.max) else {
            throw ZipWriterError.archiveTooLarge
        }
        let centralDirOffset = UInt32(currentOffset)
        var centralDirSize: UInt64 = 0
        var centralDir = Data()
        centralDir.reserveCapacity(entries.reduce(22) { $0 + 46 + $1.nameData.count })

        for entry in entries {
            centralDir.appendLE(UInt32(0x02014B50))
            centralDir.appendLE(UInt16(20))
            centralDir.appendLE(UInt16(20))
            centralDir.appendLE(Self.utf8Flag)
            centralDir.appendLE(entry.method)
            centralDir.appendLE(entry.dosTime)
            centralDir.appendLE(entry.dosDate)
            centralDir.appendLE(entry.crc32)
            centralDir.appendLE(entry.compressedSize)
            centralDir.appendLE(entry.uncompressedSize)
            centralDir.appendLE(UInt16(entry.nameData.count))
            centralDir.appendLE(UInt16(0))
            centralDir.appendLE(UInt16(0))
            centralDir.appendLE(UInt16(0))
            centralDir.appendLE(UInt16(0))
            centralDir.appendLE(UInt32(0))
            centralDir.appendLE(entry.localHeaderOffset)
            centralDir.append(entry.nameData)

            centralDirSize += UInt64(46 + entry.nameData.count)
            guard centralDirSize <= UInt64(UInt32.max) else {
                throw ZipWriterError.archiveTooLarge
            }
        }

        let entryCount = UInt16(entries.count)
        centralDir.appendLE(UInt32(0x06054B50))
        centralDir.appendLE(UInt16(0))
        centralDir.appendLE(UInt16(0))
        centralDir.appendLE(entryCount)
        centralDir.appendLE(entryCount)
        centralDir.appendLE(UInt32(centralDirSize))
        centralDir.appendLE(centralDirOffset)
        centralDir.appendLE(UInt16(0))
        try writeBytes(centralDir)

        try fileHandle.close()
        isClosed = true
        return Int(currentOffset)
    }

    private func writeBytes(_ data: Data) throws {
        try fileHandle.write(contentsOf: data)
        currentOffset += UInt64(data.count)
    }

    private func writeRawBytes(_ ptr: UnsafeRawPointer, count: Int) throws {
        guard count > 0 else { return }
        let fd = fileHandle.fileDescriptor
        var remaining = count
        var offset = 0
        while remaining > 0 {
            #if canImport(Darwin)
            let written = Darwin.write(fd, ptr.advanced(by: offset), remaining)
            #else
            let written = Glibc.write(fd, ptr.advanced(by: offset), remaining)
            #endif
            if written < 0 {
                if errno == EINTR { continue }
                throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
            }
            if written == 0 {
                throw POSIXError(.EIO)
            }
            offset += written
            remaining -= written
        }
        currentOffset += UInt64(count)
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
