import AppKit
import MihirakiCore

/// One window showing one book.
final class ReaderWindowController: NSWindowController, NSWindowDelegate, PageViewDelegate, NSMenuItemValidation {
    let sourceURL: URL
    var onClose: ((ReaderWindowController) -> Void)?
    var onOpenRequest: (([URL]) -> Void)?

    private let pageView = PageView(frame: NSRect(x: 0, y: 0, width: 1200, height: 900))
    private var book: Book?
    private var cache: PageImageCache?
    private var position = 0
    private var loadTask: Task<Void, Never>?
    private var preferencesObserver: NSObjectProtocol?

    init(url: URL) {
        sourceURL = url
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1200, height: 900),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false
        )
        window.title = url.lastPathComponent
        window.representedURL = url
        window.titlebarAppearsTransparent = true
        window.backgroundColor = .black
        window.collectionBehavior = [.fullScreenPrimary]
        window.contentView = pageView
        window.setFrameAutosaveName("ReaderWindow")
        if !window.setFrameUsingName("ReaderWindow") { window.center() }
        window.isReleasedWhenClosed = false
        super.init(window: window)

        window.delegate = self
        pageView.delegate = self
        pageView.message = "Loading…"
        preferencesObserver = NotificationCenter.default.addObserver(
            forName: Preferences.didChange, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.show(self?.position ?? 0) }
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func load() {
        let url = sourceURL
        loadTask = Task { [weak self] in
            let result = await Task.detached(priority: .userInitiated) {
                Result { try BookLoader.load(url) }
            }.value
            guard let self, !Task.isCancelled else {
                if case .success(let book) = result { book.discard() }
                return
            }
            switch result {
            case .success(let book):
                self.present(book)
            case .failure(let error):
                self.pageView.message = nil
                let alert = NSAlert(error: error)
                if let window = self.window {
                    alert.beginSheetModal(for: window) { _ in window.close() }
                } else {
                    alert.runModal()
                }
            }
        }
    }

    private func present(_ book: Book) {
        self.book = book
        cache = PageImageCache(pages: book.pages)
        pageView.message = nil
        let saved = Preferences.lastPosition(for: book.sourceURL) ?? 0
        show(book.pages.indices.contains(saved) ? saved : 0)
    }

    // MARK: Navigation

    private var layout: SpreadLayout {
        SpreadLayout(pageCount: book?.pages.count ?? 0,
                     twoPage: Preferences.twoPage,
                     firstPageAlone: Preferences.firstPageAlone)
    }

    private var isWide: (Int) -> Bool {
        { [cache] in cache?.isWide($0) ?? false }
    }

    private func show(_ newPosition: Int) {
        guard let book, let cache else { return }
        position = newPosition
        let pages = layout.pages(at: position, isWide: isWide)
        let screenOrder = Preferences.rightToLeft ? pages.reversed() : pages
        pageView.spread = screenOrder.map { (cache.image(at: $0), cache.size(of: $0)) }

        let numbers = pages.map { String($0 + 1) }.joined(separator: "–")
        pageView.flashPageNumber("\(numbers) / \(book.pages.count)")
        Preferences.setLastPosition(position, for: book.sourceURL)

        let ahead = (pages.last ?? position) + 1
        cache.prefetch(Array(ahead..<ahead + 4) + [position - 1, position - 2],
                       keep: max(0, position - 4)...(position + 7))
        if window?.styleMask.contains(.fullScreen) == true { NSCursor.setHiddenUntilMouseMoves(true) }
    }

    private func go(_ target: Int?) {
        if let target { show(target) } else { NSSound.beep() }
    }

    @objc func nextPage(_ sender: Any?) { go(layout.next(from: position, isWide: isWide)) }
    @objc func previousPage(_ sender: Any?) { go(layout.previous(from: position, isWide: isWide)) }
    @objc func shiftForward(_ sender: Any?) { go(layout.shiftedForward(from: position)) }
    @objc func shiftBackward(_ sender: Any?) { go(layout.shiftedBackward(from: position)) }
    @objc func firstPage(_ sender: Any?) { go(0) }
    @objc func lastPage(_ sender: Any?) { go(layout.lastPosition(isWide: isWide)) }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        guard book != nil else { return false }
        switch menuItem.action {
        case #selector(nextPage(_:)): return layout.next(from: position, isWide: isWide) != nil
        case #selector(shiftForward(_:)): return layout.shiftedForward(from: position) != nil
        case #selector(previousPage(_:)), #selector(shiftBackward(_:)), #selector(firstPage(_:)): return position > 0
        default: return true
        }
    }

    // MARK: PageViewDelegate

    func pageViewTurnLeft(_ view: PageView) {
        Preferences.rightToLeft ? nextPage(nil) : previousPage(nil)
    }

    func pageViewTurnRight(_ view: PageView) {
        Preferences.rightToLeft ? previousPage(nil) : nextPage(nil)
    }

    func pageViewNext(_ view: PageView) { nextPage(nil) }
    func pageViewPrevious(_ view: PageView) { previousPage(nil) }
    func pageView(_ view: PageView, didReceive urls: [URL]) { onOpenRequest?(urls) }

    // MARK: NSWindowDelegate

    func windowWillClose(_ notification: Notification) {
        loadTask?.cancel()
        if let preferencesObserver { NotificationCenter.default.removeObserver(preferencesObserver) }
        book?.discard()
        book = nil
        onClose?(self)
    }
}
