import CArchive
import Foundation

/// Extracts image entries from any archive format the system libarchive
/// reads (zip, rar, rar5, 7z, tar, ...).
///
/// Entries are written as `00000.jpg`, `00001.png`, ... in reading order,
/// so archive-supplied names never become file system paths.
public enum ArchiveExtractor {
    public static func extractImages(
        from archiveURL: URL, to destination: URL, progress: (@Sendable (Int) -> Void)? = nil
    ) throws -> [URL] {
        guard let archive = archive_read_new() else {
            throw BookError.archive(archiveURL, "libarchive could not be initialized")
        }
        defer { archive_read_free(archive) }
        archive_read_support_filter_all(archive)
        archive_read_support_format_all(archive)

        guard archive_read_open_filename(archive, archiveURL.path, 1 << 16) == ARCHIVE_OK else {
            throw BookError.archive(archiveURL, errorMessage(archive))
        }
        try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)

        var extracted: [(name: String, file: URL)] = []
        var buffer = [UInt8](repeating: 0, count: 1 << 20)
        var entry: OpaquePointer?

        while true {
            try Task.checkCancellation()
            let status = archive_read_next_header(archive, &entry)
            if status == ARCHIVE_EOF { break }
            if status == ARCHIVE_FATAL || entry == nil {
                // Keep what was read so far; a truncated archive is still readable up to here.
                if extracted.isEmpty { throw BookError.archive(archiveURL, errorMessage(archive)) }
                break
            }
            guard let entry, archive_entry_filetype(entry) & mode_t(AE_IFMT) == mode_t(AE_IFREG),
                  let name = entryName(entry), PageNaming.isPage(name)
            else {
                archive_read_data_skip(archive)
                continue
            }

            let ext = (name as NSString).pathExtension.lowercased()
            let file = destination.appendingPathComponent(String(format: "%05d.%@", extracted.count, ext))
            if try write(archive, to: file, buffer: &buffer) {
                extracted.append((name, file))
                progress?(extracted.count)
            } else {
                try? FileManager.default.removeItem(at: file)
                if extracted.isEmpty { throw BookError.archive(archiveURL, errorMessage(archive)) }
                break
            }
        }

        return extracted.sorted { PageNaming.precedes($0.name, $1.name) }.map(\.file)
    }

    /// Streams the current entry's data to `file`. Returns false on a read error.
    private static func write(_ archive: OpaquePointer, to file: URL, buffer: inout [UInt8]) throws -> Bool {
        guard FileManager.default.createFile(atPath: file.path, contents: nil) else {
            throw CocoaError(.fileWriteUnknown, userInfo: [NSFilePathErrorKey: file.path])
        }
        let handle = try FileHandle(forWritingTo: file)
        defer { try? handle.close() }
        while true {
            let count = buffer.withUnsafeMutableBytes { archive_read_data(archive, $0.baseAddress, $0.count) }
            if count == 0 { return true }
            if count < 0 { return false }
            try handle.write(contentsOf: buffer[0..<count])
        }
    }

    private static func entryName(_ entry: OpaquePointer) -> String? {
        if let raw = archive_entry_pathname(entry) {
            let bytes = Array(UnsafeBufferPointer(start: UnsafeRawPointer(raw).assumingMemoryBound(to: UInt8.self),
                                                  count: strlen(raw)))
            if let name = PageNaming.decodeName(bytes) { return name }
        }
        return archive_entry_pathname_utf8(entry).map { String(cString: $0) }
    }

    private static func errorMessage(_ archive: OpaquePointer) -> String {
        archive_error_string(archive).map { String(cString: $0) } ?? "unknown archive error"
    }
}
