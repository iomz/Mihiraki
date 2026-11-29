import AppKit
import MihirakiCore
import Sparkle
import UniformTypeIdentifiers

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSMenuItemValidation {
    private var readers: [ReaderWindowController] = []
    private let recentMenu = NSMenu(title: "Open Recent")
    private var directionalItems: [(item: NSMenuItem, towardNext: Bool)] = []
    // Sparkle owns update consent, persisted preferences and scheduling.
    private let updaterController = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: nil, userDriverDelegate: nil)

    func applicationWillFinishLaunching(_ notification: Notification) {
        Preferences.registerDefaults()
        BookLoader.purgeTemporaryFiles()
        // The View menu has its own full screen item.
        UserDefaults.standard.set(false, forKey: "NSFullScreenMenuItemEverywhere")
        updaterController.startUpdater()
        NSApp.mainMenu = buildMainMenu()
        updateArrowKeys()
        NotificationCenter.default.addObserver(forName: Preferences.didChange, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateArrowKeys() }
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.activate()
    }

    /// Launch and signing smoke check for release scripts: builds the menus and starts
    /// Sparkle without running the event loop, opening books or sending network requests.
    func checkDistributionConfiguration() -> Bool {
        updaterController.startUpdater()
        NSApp.mainMenu = buildMainMenu()
        let updater = updaterController.updater
        let appMenu = NSApp.mainMenu?.items.first?.submenu
        let information = AboutInformation()
        print("Automatic checks: \(updater.automaticallyChecksForUpdates); interval: \(updater.updateCheckInterval); background downloads: \(updater.automaticallyDownloadsUpdates)")
        let expectedInterval = UserDefaults.standard.object(forKey: "SUScheduledCheckInterval") as? Double ?? 86400
        return updater.canCheckForUpdates
            && updater.automaticallyChecksForUpdates == UserDefaults.standard.bool(forKey: "SUEnableAutomaticChecks")
            && updater.updateCheckInterval == expectedInterval
            && !updater.automaticallyDownloadsUpdates
            && information.version == Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
            && information.build == Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String
            && appMenu?.items.first?.action == #selector(showAbout(_:))
            && appMenu?.items.first?.target === self
            && appMenu?.items.contains { $0.action == #selector(SPUStandardUpdaterController.checkForUpdates(_:)) && $0.target === updaterController } == true
            && appMenu?.items.contains { $0.action == #selector(toggleAutomaticChecks(_:)) && $0.target === self } == true
    }

    @objc private func showAbout(_ sender: Any?) {
        NSApp.orderFrontStandardAboutPanel(options: AboutInformation().panelOptions)
    }

    @objc private func toggleAutomaticChecks(_ sender: Any?) {
        updaterController.updater.automaticallyChecksForUpdates.toggle()
    }

    func applicationWillTerminate(_ notification: Notification) {
        for reader in readers { reader.close() }
        BookLoader.purgeTemporaryFiles()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        open(urls)
    }

    func applicationShouldOpenUntitledFile(_ sender: NSApplication) -> Bool { true }

    func applicationOpenUntitledFile(_ sender: NSApplication) -> Bool {
        openDocument(nil)
        return true
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { openDocument(nil) }
        return false
    }

    // MARK: Opening

    func open(_ urls: [URL]) {
        for url in urls { open(url) }
    }

    private func open(_ url: URL) {
        let url = url.standardizedFileURL
        if let existing = readers.first(where: { $0.sourceURL == url }) {
            existing.showWindow(nil)
            return
        }
        Preferences.addRecentBook(url)
        NSDocumentController.shared.noteNewRecentDocumentURL(url)

        let reader = ReaderWindowController(url: url)
        reader.onClose = { [weak self] closed in self?.readers.removeAll { $0 === closed } }
        reader.onOpenRequest = { [weak self] urls in self?.open(urls) }
        if let previous = readers.last?.window, !previous.styleMask.contains(.fullScreen) {
            // Offset from the previous window so stacked books stay visible.
            reader.window?.setFrameTopLeftPoint(NSPoint(x: previous.frame.minX + 24, y: previous.frame.maxY - 24))
        }
        readers.append(reader)
        reader.showWindow(nil)
        if Preferences.openInFullScreen, let window = reader.window, !window.styleMask.contains(.fullScreen) {
            window.toggleFullScreen(nil)
        }
        reader.load()
    }

    @objc func openDocument(_ sender: Any?) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = BookLoader.archiveExtensions.compactMap { UTType(filenameExtension: $0) } + [.folder]
        panel.message = "Choose a zip/rar archive or a folder of images."
        guard panel.runModal() == .OK else { return }
        open(panel.urls)
    }

    @objc private func openRecent(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else { return }
        open(url)
    }

    @objc private func clearRecent(_ sender: Any?) {
        Preferences.clearRecentBooks()
        NSDocumentController.shared.clearRecentDocuments(nil)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        guard menu === recentMenu else { return }
        menu.removeAllItems()
        for url in Preferences.recentBooks where FileManager.default.fileExists(atPath: url.path) {
            let item = NSMenuItem(title: url.lastPathComponent, action: #selector(openRecent(_:)), keyEquivalent: "")
            item.representedObject = url
            item.target = self
            item.image = NSWorkspace.shared.icon(forFile: url.path)
            item.image?.size = NSSize(width: 16, height: 16)
            menu.addItem(item)
        }
        if !menu.items.isEmpty { menu.addItem(.separator()) }
        menu.addItem(withTitle: "Clear Menu", action: #selector(clearRecent(_:)), keyEquivalent: "").target = self
    }

    // MARK: Preferences actions

    @objc private func setSinglePage(_ sender: Any?) { Preferences.twoPage = false }
    @objc private func setTwoPage(_ sender: Any?) { Preferences.twoPage = true }
    @objc private func setRightToLeft(_ sender: Any?) { Preferences.rightToLeft = true }
    @objc private func setLeftToRight(_ sender: Any?) { Preferences.rightToLeft = false }
    @objc private func toggleFirstPageAlone(_ sender: Any?) { Preferences.firstPageAlone.toggle() }
    @objc private func toggleOpenInFullScreen(_ sender: Any?) { Preferences.openInFullScreen.toggle() }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(toggleAutomaticChecks(_:)) {
            menuItem.state = updaterController.updater.automaticallyChecksForUpdates ? .on : .off
            return !updaterController.updater.sessionInProgress
        }
        let checked: Bool? = switch menuItem.action {
        case #selector(setSinglePage(_:)): !Preferences.twoPage
        case #selector(setTwoPage(_:)): Preferences.twoPage
        case #selector(setRightToLeft(_:)): Preferences.rightToLeft
        case #selector(setLeftToRight(_:)): !Preferences.rightToLeft
        case #selector(toggleFirstPageAlone(_:)): Preferences.firstPageAlone
        case #selector(toggleOpenInFullScreen(_:)): Preferences.openInFullScreen
        default: nil
        }
        if let checked { menuItem.state = checked ? .on : .off }
        return true
    }

    /// The arrow toward the next page depends on the reading direction.
    private func updateArrowKeys() {
        let left = String(UnicodeScalar(UInt16(NSLeftArrowFunctionKey))!)
        let right = String(UnicodeScalar(UInt16(NSRightArrowFunctionKey))!)
        for (item, towardNext) in directionalItems {
            item.keyEquivalent = towardNext == Preferences.rightToLeft ? left : right
        }
    }

    // MARK: Menus

    private func buildMainMenu() -> NSMenu {
        let main = NSMenu()
        let appName = ProcessInfo.processInfo.processName

        main.addSubmenu("") { menu in
            menu.addItem(withTitle: "About \(appName)", action: #selector(showAbout(_:)), keyEquivalent: "").target = self
            menu.addItem(withTitle: "Check for Updates…", action: #selector(SPUStandardUpdaterController.checkForUpdates(_:)), keyEquivalent: "")
                .target = updaterController
            menu.addItem(withTitle: "Automatically Check for Updates", action: #selector(toggleAutomaticChecks(_:)), keyEquivalent: "")
                .target = self
            menu.addItem(.separator())
            let services = NSMenu(title: "Services")
            menu.addItem(withTitle: "Services", action: nil, keyEquivalent: "").submenu = services
            NSApp.servicesMenu = services
            menu.addItem(.separator())
            menu.addItem(withTitle: "Hide \(appName)", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
            menu.addItem(withTitle: "Hide Others", action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
                .keyEquivalentModifierMask = [.command, .option]
            menu.addItem(withTitle: "Show All", action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
            menu.addItem(.separator())
            menu.addItem(withTitle: "Quit \(appName)", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        }

        main.addSubmenu("File") { menu in
            menu.addItem(withTitle: "Open…", action: #selector(openDocument(_:)), keyEquivalent: "o")
            recentMenu.delegate = self
            menu.addItem(withTitle: "Open Recent", action: nil, keyEquivalent: "").submenu = recentMenu
            menu.addItem(.separator())
            menu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        }

        main.addSubmenu("View") { menu in
            menu.addItem(withTitle: "Single Page", action: #selector(setSinglePage(_:)), keyEquivalent: "1")
            menu.addItem(withTitle: "Two Pages (見開き)", action: #selector(setTwoPage(_:)), keyEquivalent: "2")
            menu.addItem(.separator())
            menu.addItem(withTitle: "Right to Left (Manga)", action: #selector(setRightToLeft(_:)), keyEquivalent: "")
            menu.addItem(withTitle: "Left to Right", action: #selector(setLeftToRight(_:)), keyEquivalent: "")
            menu.addItem(withTitle: "Show First Page Alone", action: #selector(toggleFirstPageAlone(_:)), keyEquivalent: "")
            menu.addItem(.separator())
            menu.addItem(withTitle: "Open Books in Full Screen", action: #selector(toggleOpenInFullScreen(_:)), keyEquivalent: "")
            menu.addItem(withTitle: "Toggle Full Screen", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f")
                .keyEquivalentModifierMask = [.command, .control]
        }

        main.addSubmenu("Go") { menu in
            let next = menu.addItem(withTitle: "Next Page", action: #selector(ReaderWindowController.nextPage(_:)), keyEquivalent: "")
            next.keyEquivalentModifierMask = []
            let previous = menu.addItem(withTitle: "Previous Page", action: #selector(ReaderWindowController.previousPage(_:)), keyEquivalent: "")
            previous.keyEquivalentModifierMask = []
            menu.addItem(.separator())
            let forward = menu.addItem(withTitle: "Shift Forward One Page", action: #selector(ReaderWindowController.shiftForward(_:)), keyEquivalent: "")
            forward.keyEquivalentModifierMask = [.shift]
            let backward = menu.addItem(withTitle: "Shift Back One Page", action: #selector(ReaderWindowController.shiftBackward(_:)), keyEquivalent: "")
            backward.keyEquivalentModifierMask = [.shift]
            menu.addItem(.separator())
            let home = String(UnicodeScalar(UInt16(NSHomeFunctionKey))!)
            let end = String(UnicodeScalar(UInt16(NSEndFunctionKey))!)
            menu.addItem(withTitle: "First Page", action: #selector(ReaderWindowController.firstPage(_:)), keyEquivalent: home)
                .keyEquivalentModifierMask = []
            menu.addItem(withTitle: "Last Page", action: #selector(ReaderWindowController.lastPage(_:)), keyEquivalent: end)
                .keyEquivalentModifierMask = []
            directionalItems = [(next, true), (previous, false), (forward, true), (backward, false)]
        }

        main.addSubmenu("Window") { menu in
            menu.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
            menu.addItem(withTitle: "Zoom", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
            NSApp.windowsMenu = menu
        }
        return main
    }
}

private extension NSMenu {
    func addSubmenu(_ title: String, _ build: (NSMenu) -> Void) {
        let submenu = NSMenu(title: title)
        build(submenu)
        addItem(withTitle: title, action: nil, keyEquivalent: "").submenu = submenu
    }
}
