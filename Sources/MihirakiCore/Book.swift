import Foundation

/// A readable book: an ordered list of local image files.
///
/// Archives are extracted to `temporaryDirectory`, which the owner deletes
/// with `discard()` when the book is closed. Folders are read in place.
public struct Book: Sendable {
    public let sourceURL: URL
    public let pages: [URL]
    public let temporaryDirectory: URL?

    public var title: String { sourceURL.lastPathComponent }

    public init(sourceURL: URL, pages: [URL], temporaryDirectory: URL?) {
        self.sourceURL = sourceURL
        self.pages = pages
        self.temporaryDirectory = temporaryDirectory
    }

    public func discard() {
        if let temporaryDirectory {
            try? FileManager.default.removeItem(at: temporaryDirectory)
        }
    }
}

public enum BookError: LocalizedError {
    case noImages(URL)
    case archive(URL, String)

    public var errorDescription: String? {
        switch self {
        case .noImages(let url):
            return "“\(url.lastPathComponent)” contains no readable images."
        case .archive(let url, let message):
            return "“\(url.lastPathComponent)” could not be read: \(message)"
        }
    }
}

public enum BookLoader {
    /// File extensions offered in the Open panel and accepted on drop.
    public static let archiveExtensions: Set<String> = ["zip", "cbz", "rar", "cbr", "7z", "cb7"]

    /// Root for extracted archives. One subdirectory per open book.
    public static var temporaryRoot: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("Mihiraki", isDirectory: true)
    }

    /// Opens a folder of images or an archive. Archives are extracted, so call
    /// this off the main thread. Honors task cancellation.
    public static func load(_ url: URL, progress: (@Sendable (Int) -> Void)? = nil) throws -> Book {
        var isDirectory: ObjCBool = false
        if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), isDirectory.boolValue {
            return try loadFolder(url)
        }
        let destination = temporaryRoot.appendingPathComponent(UUID().uuidString, isDirectory: true)
        do {
            let pages = try ArchiveExtractor.extractImages(from: url, to: destination, progress: progress)
            guard !pages.isEmpty else { throw BookError.noImages(url) }
            return Book(sourceURL: url, pages: pages, temporaryDirectory: destination)
        } catch {
            try? FileManager.default.removeItem(at: destination)
            throw error
        }
    }

    /// Deletes leftovers from earlier sessions (for example after a crash).
    public static func purgeTemporaryFiles() {
        try? FileManager.default.removeItem(at: temporaryRoot)
    }

    static func loadFolder(_ url: URL) throws -> Book {
        let keys: [URLResourceKey] = [.isRegularFileKey]
        guard let enumerator = FileManager.default.enumerator(
            at: url, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else { throw BookError.noImages(url) }

        var found: [(path: String, url: URL)] = []
        let base = url.standardizedFileURL.path
        for case let file as URL in enumerator {
            guard (try? file.resourceValues(forKeys: Set(keys)))?.isRegularFile == true else { continue }
            let relative = String(file.standardizedFileURL.path.dropFirst(base.count))
            guard PageNaming.isPage(relative) else { continue }
            found.append((relative, file))
        }
        guard !found.isEmpty else { throw BookError.noImages(url) }
        let pages = found.sorted { PageNaming.precedes($0.path, $1.path) }.map(\.url)
        return Book(sourceURL: url, pages: pages, temporaryDirectory: nil)
    }
}
