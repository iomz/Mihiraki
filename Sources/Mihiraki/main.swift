import AppKit
import Darwin

// libarchive converts entry names (for example from RAR's Unicode names)
// into the process locale. GUI apps start in the "C" locale, so use UTF-8.
setlocale(LC_CTYPE, "UTF-8")

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
if CommandLine.arguments.contains("--distribution-check") {
    guard delegate.checkDistributionConfiguration() else {
        fatalError("Sparkle/menu distribution configuration check failed")
    }
    print("Sparkle started; About and update menus wired; automatic preference preserved; background downloads disabled.")
    exit(0)
}
app.run()
