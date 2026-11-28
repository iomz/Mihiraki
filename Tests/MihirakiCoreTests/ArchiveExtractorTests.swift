import Foundation
import Testing
@testable import MihirakiCore

struct ArchiveExtractorTests {
    let workDirectory: URL

    init() throws {
        workDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("MihirakiCoreTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: workDirectory, withIntermediateDirectories: true)
    }

    @Test func extractsZipInNaturalOrder() throws {
        defer { try? FileManager.default.removeItem(at: workDirectory) }
        let source = workDirectory.appendingPathComponent("src", isDirectory: true)
        try FileManager.default.createDirectory(at: source.appendingPathComponent("__MACOSX"),
                                                withIntermediateDirectories: true)
        for name in ["10.jpg", "2.jpg", "1.png", "notes.txt", "__MACOSX/._1.png"] {
            try Data(name.utf8).write(to: source.appendingPathComponent(name))
        }
        let zip = workDirectory.appendingPathComponent("book.cbz")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/zip")
        process.currentDirectoryURL = source
        process.arguments = ["-q", "-r", zip.path, "."]
        try process.run()
        process.waitUntilExit()
        #expect(process.terminationStatus == 0)

        let pages = try ArchiveExtractor.extractImages(from: zip, to: workDirectory.appendingPathComponent("out"))
        let contents = try pages.map { try String(contentsOf: $0, encoding: .utf8) }
        #expect(contents == ["1.png", "2.jpg", "10.jpg"])
        #expect(pages.allSatisfy { $0.deletingLastPathComponent().lastPathComponent == "out" })
    }

    @Test func extractsRar() throws {
        defer { try? FileManager.default.removeItem(at: workDirectory) }
        let rar = workDirectory.appendingPathComponent("book.cbr")
        let files = [("vol/02.jpg", Data("second".utf8)), ("vol/01.jpg", Data("first".utf8))]
        try RAR4Writer.storedArchive(files).write(to: rar)

        let pages = try ArchiveExtractor.extractImages(from: rar, to: workDirectory.appendingPathComponent("out"))
        let contents = try pages.map { try String(contentsOf: $0, encoding: .utf8) }
        #expect(contents == ["first", "second"])
    }

    @Test func rejectsNonArchive() throws {
        defer { try? FileManager.default.removeItem(at: workDirectory) }
        let bogus = workDirectory.appendingPathComponent("bogus.zip")
        try Data("not an archive".utf8).write(to: bogus)
        #expect(throws: BookError.self) {
            _ = try BookLoader.load(bogus)
        }
    }
}

/// Builds an uncompressed RAR 4 archive, so RAR reading is tested without a `rar` binary.
enum RAR4Writer {
    static func storedArchive(_ files: [(name: String, data: Data)]) -> Data {
        var out = Data([0x52, 0x61, 0x72, 0x21, 0x1A, 0x07, 0x00]) // marker block
        out.append(block(type: 0x73, flags: 0, body: Data(count: 6))) // main header
        for file in files {
            let name = Data(file.name.replacingOccurrences(of: "/", with: "\\").utf8)
            var body = Data()
            body.appendLE(UInt32(file.data.count)) // packed size
            body.appendLE(UInt32(file.data.count)) // unpacked size
            body.append(2) // host OS: Windows
            body.appendLE(crc32(file.data))
            body.appendLE(UInt32(0x5821_0000)) // DOS timestamp
            body.append(20) // version needed
            body.append(0x30) // method: store
            body.appendLE(UInt16(name.count))
            body.appendLE(UInt32(0x20)) // attributes: archive
            body.append(name)
            out.append(block(type: 0x74, flags: 0x8000, body: body))
            out.append(file.data)
        }
        out.append(block(type: 0x7B, flags: 0x4000, body: Data()))
        return out
    }

    private static func block(type: UInt8, flags: UInt16, body: Data) -> Data {
        var header = Data([type])
        header.appendLE(flags)
        header.appendLE(UInt16(7 + body.count))
        header.append(body)
        var out = Data()
        out.appendLE(UInt16(crc32(header) & 0xFFFF))
        out.append(header)
        return out
    }

    private static func crc32(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFF_FFFF
        for byte in data {
            crc ^= UInt32(byte)
            for _ in 0..<8 { crc = (crc >> 1) ^ (0xEDB8_8320 & (0 &- (crc & 1))) }
        }
        return ~crc
    }
}

private extension Data {
    mutating func appendLE<T: FixedWidthInteger>(_ value: T) {
        Swift.withUnsafeBytes(of: value.littleEndian) { append(contentsOf: $0) }
    }
}
