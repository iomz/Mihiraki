import AppKit

@MainActor
protocol PageViewDelegate: AnyObject {
    func pageViewTurnLeft(_ view: PageView)
    func pageViewTurnRight(_ view: PageView)
    func pageViewNext(_ view: PageView)
    func pageViewPrevious(_ view: PageView)
    func pageView(_ view: PageView, didReceive urls: [URL])
}

/// Draws one or two pages side by side, scaled to fit, on black.
/// Translates keys, clicks and scrolling into page turns for its delegate.
final class PageView: NSView {
    weak var delegate: PageViewDelegate?

    /// Images in left-to-right screen order, with their display sizes.
    var spread: [(image: CGImage?, size: CGSize)] = [] {
        didSet { needsDisplay = true }
    }

    var message: String? {
        didSet {
            messageLabel.stringValue = message ?? ""
            messageLabel.isHidden = message == nil
        }
    }

    private let messageLabel = NSTextField(labelWithString: "")
    private let pageLabel = NSTextField(labelWithString: "")
    private var scrollAccumulator: CGFloat = 0
    private var pageLabelFade: DispatchWorkItem?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
        registerForDraggedTypes([.fileURL])

        messageLabel.textColor = .secondaryLabelColor
        messageLabel.font = .systemFont(ofSize: 15)
        messageLabel.isHidden = true

        pageLabel.textColor = .white
        pageLabel.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        pageLabel.wantsLayer = true
        pageLabel.drawsBackground = true
        pageLabel.backgroundColor = NSColor.black.withAlphaComponent(0.6)
        pageLabel.alignment = .center
        pageLabel.alphaValue = 0

        for label in [messageLabel, pageLabel] {
            label.translatesAutoresizingMaskIntoConstraints = false
            addSubview(label)
        }
        NSLayoutConstraint.activate([
            messageLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            messageLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            pageLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            pageLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -16),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var acceptsFirstResponder: Bool { true }
    override var isOpaque: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// Briefly shows the page number at the bottom.
    func flashPageNumber(_ text: String) {
        pageLabel.stringValue = "  \(text)  "
        pageLabel.alphaValue = 1
        pageLabelFade?.cancel()
        let fade = DispatchWorkItem { [weak self] in
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.5
                self?.pageLabel.animator().alphaValue = 0
            }
        }
        pageLabelFade = fade
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2, execute: fade)
    }

    // MARK: Drawing

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.setFill()
        dirtyRect.fill()
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.interpolationQuality = .high
        for (rect, item) in zip(Self.layout(spread.map(\.size), in: bounds), spread) {
            guard let image = item.image else { continue }
            context.draw(image, in: backingAlignedRect(rect, options: .alignAllEdgesNearest))
        }
    }

    /// Scales pages to a common height and centers the row inside `bounds`.
    static func layout(_ sizes: [CGSize], in bounds: CGRect) -> [CGRect] {
        guard !sizes.isEmpty, bounds.width > 0, bounds.height > 0 else { return [] }
        let unitWidth = sizes.reduce(0) { $0 + $1.width / max($1.height, 1) }
        let height = min(bounds.height, bounds.width / unitWidth)
        var x = bounds.midX - unitWidth * height / 2
        let y = bounds.midY - height / 2
        return sizes.map { size in
            let width = size.width / max(size.height, 1) * height
            defer { x += width }
            return CGRect(x: x, y: y, width: width, height: height)
        }
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        needsDisplay = true
    }

    // MARK: Input

    override func keyDown(with event: NSEvent) {
        // Arrow keys are menu key equivalents (see AppDelegate); these are the extras.
        switch event.specialKey {
        case .pageDown?, .downArrow?:
            delegate?.pageViewNext(self)
        case .pageUp?, .upArrow?:
            delegate?.pageViewPrevious(self)
        default:
            switch event.charactersIgnoringModifiers {
            case " ":
                if event.modifierFlags.contains(.shift) { delegate?.pageViewPrevious(self) } else { delegate?.pageViewNext(self) }
            case "f":
                window?.toggleFullScreen(nil)
            default:
                super.keyDown(with: event)
            }
        }
    }

    override func cancelOperation(_ sender: Any?) {
        if let window, window.styleMask.contains(.fullScreen) { window.toggleFullScreen(nil) }
    }

    override func mouseUp(with event: NSEvent) {
        guard event.clickCount == 1 else { return }
        let point = convert(event.locationInWindow, from: nil)
        if point.x < bounds.midX { delegate?.pageViewTurnLeft(self) } else { delegate?.pageViewTurnRight(self) }
    }

    override func scrollWheel(with event: NSEvent) {
        // Mouse wheels turn one page per notch; trackpads need a longer swipe.
        let threshold: CGFloat = event.hasPreciseScrollingDeltas ? 60 : 1
        if event.phase == .began { scrollAccumulator = 0 }
        scrollAccumulator += event.scrollingDeltaY
        if scrollAccumulator <= -threshold {
            scrollAccumulator = 0
            delegate?.pageViewNext(self)
        } else if scrollAccumulator >= threshold {
            scrollAccumulator = 0
            delegate?.pageViewPrevious(self)
        }
    }

    // MARK: Drag and drop

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        droppedURLs(sender).isEmpty ? [] : .copy
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let urls = droppedURLs(sender)
        guard !urls.isEmpty else { return false }
        delegate?.pageView(self, didReceive: urls)
        return true
    }

    private func droppedURLs(_ sender: NSDraggingInfo) -> [URL] {
        sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
    }
}
