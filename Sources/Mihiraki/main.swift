import AppKit
import Darwin

// libarchive converts entry names (for example from RAR's Unicode names)
// into the process locale. GUI apps start in the "C" locale, so use UTF-8.
setlocale(LC_CTYPE, "UTF-8")

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
