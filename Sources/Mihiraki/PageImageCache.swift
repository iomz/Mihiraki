import AppKit
import ImageIO

/// Decodes page images with ImageIO and keeps the ones near the current
/// position. Pages on screen are decoded synchronously (no blank flashes);
/// neighbors are decoded in the background.
@MainActor
final class PageImageCache {
    private let pages: [URL]
    private var images: [Int: CGImage] = [:]
    private var sizes: [Int: CGSize] = [:]
    private var inFlight: Set<Int> = []

    init(pages: [URL]) {
        self.pages = pages
    }

    /// Display size (EXIF orientation applied) read from the file header.
    func size(of index: Int) -> CGSize {
        if let size = sizes[index] { return size }
        let size = ImageDecoding.pixelSize(of: pages[index]) ?? CGSize(width: 1, height: 1.4)
        sizes[index] = size
        return size
    }

    func isWide(_ index: Int) -> Bool {
        let size = size(of: index)
        return size.width > size.height
    }

    func image(at index: Int) -> CGImage? {
        if let image = images[index] { return image }
        let image = ImageDecoding.decode(pages[index], maxPixelSize: Self.maxPixelSize)
        images[index] = image
        return image
    }

    /// Decodes `indices` in the background and drops images outside `keep`.
    func prefetch(_ indices: [Int], keep: ClosedRange<Int>) {
        images = images.filter { keep.contains($0.key) }
        for index in indices where pages.indices.contains(index) && images[index] == nil && !inFlight.contains(index) {
            inFlight.insert(index)
            let url = pages[index]
            let limit = Self.maxPixelSize
            Task.detached(priority: .utility) {
                let decoded = ImageDecoding.decode(url, maxPixelSize: limit).map(SendableImage.init)
                await MainActor.run { [weak self] in
                    guard let self else { return }
                    self.inFlight.remove(index)
                    if keep.contains(index), self.images[index] == nil { self.images[index] = decoded?.image }
                }
            }
        }
    }

    /// Pages never need more pixels than the largest screen has along its long side.
    private static var maxPixelSize: Int {
        let longest = NSScreen.screens.map { max($0.frame.width, $0.frame.height) * $0.backingScaleFactor }.max()
        return Int(longest ?? 4096)
    }
}

private struct SendableImage: @unchecked Sendable {
    let image: CGImage
}

enum ImageDecoding {
    static func pixelSize(of url: URL) -> CGSize? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? CGFloat,
              let height = properties[kCGImagePropertyPixelHeight] as? CGFloat
        else { return nil }
        let orientation = properties[kCGImagePropertyOrientation] as? UInt32 ?? 1
        return (5...8).contains(orientation) ? CGSize(width: height, height: width) : CGSize(width: width, height: height)
    }

    /// Fully decoded, orientation-corrected image no larger than `maxPixelSize` on its long side.
    nonisolated static func decode(_ url: URL, maxPixelSize: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
