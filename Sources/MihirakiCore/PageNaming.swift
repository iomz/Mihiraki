import Foundation

/// Rules for which archive/folder entries are pages and in what order.
public enum PageNaming {
    public static let imageExtensions: Set<String> = [
        "jpg", "jpeg", "png", "gif", "webp", "bmp", "tif", "tiff", "heic", "heif", "avif", "jxl",
    ]

    /// True for image files that are not hidden or macOS metadata
    /// (`__MACOSX/`, `._name`, `.DS_Store`).
    public static func isPage(_ path: String) -> Bool {
        let components = path.split(separator: "/")
        guard let name = components.last else { return false }
        if components.contains(where: { $0.hasPrefix(".") || $0 == "__MACOSX" }) { return false }
        let ext = (name as NSString).pathExtension.lowercased()
        return imageExtensions.contains(ext)
    }

    /// Finder-style natural order: "2.jpg" before "10.jpg".
    public static func precedes(_ a: String, _ b: String) -> Bool {
        a.localizedStandardCompare(b) == .orderedAscending
    }

    /// Decodes a raw entry name. Zip files made on Japanese Windows store
    /// names in Shift_JIS without saying so; try UTF-8 first, then Shift_JIS.
    public static func decodeName(_ bytes: [UInt8]) -> String? {
        if let utf8 = String(validating: bytes, as: UTF8.self) { return utf8 }
        let data = Data(bytes)
        if let sjis = String(data: data, encoding: .shiftJIS) { return sjis }
        return String(data: data, encoding: .isoLatin1)
    }
}
