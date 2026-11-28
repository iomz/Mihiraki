import Foundation

/// Reading preferences shared by all windows, stored in UserDefaults.
@MainActor
enum Preferences {
    static let didChange = Notification.Name("Mihiraki.PreferencesDidChange")

    private static let defaults = UserDefaults.standard
    private enum Key {
        static let twoPage = "TwoPage"
        static let rightToLeft = "RightToLeft"
        static let firstPageAlone = "FirstPageAlone"
        static let openInFullScreen = "OpenInFullScreen"
        static let lastPositions = "LastPositions"
        static let recentBooks = "RecentBooks"
    }

    static func registerDefaults() {
        defaults.register(defaults: [
            Key.twoPage: true,
            Key.rightToLeft: true,
            Key.firstPageAlone: true,
            Key.openInFullScreen: true,
        ])
    }

    static var twoPage: Bool {
        get { defaults.bool(forKey: Key.twoPage) }
        set { defaults.set(newValue, forKey: Key.twoPage); notify() }
    }

    /// Manga order: the next page is on the left.
    static var rightToLeft: Bool {
        get { defaults.bool(forKey: Key.rightToLeft) }
        set { defaults.set(newValue, forKey: Key.rightToLeft); notify() }
    }

    /// Show the cover by itself so that facing pages pair up correctly.
    static var firstPageAlone: Bool {
        get { defaults.bool(forKey: Key.firstPageAlone) }
        set { defaults.set(newValue, forKey: Key.firstPageAlone); notify() }
    }

    static var openInFullScreen: Bool {
        get { defaults.bool(forKey: Key.openInFullScreen) }
        set { defaults.set(newValue, forKey: Key.openInFullScreen); notify() }
    }

    static func lastPosition(for url: URL) -> Int? {
        (defaults.dictionary(forKey: Key.lastPositions) as? [String: Int])?[url.path]
    }

    static func setLastPosition(_ position: Int, for url: URL) {
        var positions = defaults.dictionary(forKey: Key.lastPositions) as? [String: Int] ?? [:]
        positions[url.path] = position
        defaults.set(positions, forKey: Key.lastPositions)
    }

    static var recentBooks: [URL] {
        (defaults.stringArray(forKey: Key.recentBooks) ?? []).map { URL(fileURLWithPath: $0) }
    }

    static func addRecentBook(_ url: URL) {
        var paths = defaults.stringArray(forKey: Key.recentBooks) ?? []
        paths.removeAll { $0 == url.path }
        paths.insert(url.path, at: 0)
        defaults.set(Array(paths.prefix(15)), forKey: Key.recentBooks)
    }

    static func clearRecentBooks() {
        defaults.removeObject(forKey: Key.recentBooks)
    }

    private static func notify() {
        NotificationCenter.default.post(name: didChange, object: nil)
    }
}
