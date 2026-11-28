<p align="center">
  <img src="Resources/Artwork/AppIcon.png" width="128" height="128" alt="Mihiraki icon">
</p>
<h1 align="center">Mihiraki</h1>

A minimal native macOS (Apple Silicon) reader for manga and comics. The name comes from 見開き (mihiraki), a two-page spread.
It opens zip/cbz, rar/cbr, 7z/cb7 archives and folders of images, and shows them full screen as single pages or two-page spreads (見開き).

## Build

Requires macOS 15 or later and the Xcode Command Line Tools (full Xcode is not needed).

```bash
make app        # builds build/Mihiraki.app
make test       # runs the MihirakiCore tests
make install    # copies the app to /Applications
```

## Keys

| Key | Action |
| --- | --- |
| ← / → | Next / previous page (follows the reading direction) |
| Shift+← / Shift+→ | Shift the spread by one page |
| Space, ↓, Page Down | Next page |
| Shift+Space, ↑, Page Up | Previous page |
| Home / End | First / last page |
| Click left / right half | Turn toward that side |
| Scroll wheel | Next / previous page |
| F, ⌃⌘F | Toggle full screen |
| Esc | Leave full screen |
| ⌘1 / ⌘2 | Single page / two pages |
| ⌘O | Open a book |

The View menu also sets the reading direction (right to left by default), whether the cover is shown alone, and whether books open in full screen.
The last page read is remembered per book.

## Layout

- `Sources/MihirakiCore`: archive extraction, page ordering, and spread navigation (no UI, unit tested).
- `Sources/Mihiraki`: the AppKit app (menus, window, page drawing).
- `Sources/CArchive`: declarations for the system libarchive (`/usr/lib/libarchive.2.dylib`), whose header the macOS SDK does not ship.
- `Resources/Artwork`: the app icon source `AppIcon.svg` and its 1024×1024 render `AppIcon.png`.
- `Resources/AppIcon.icon`: the icon for the compiled asset catalog, a full-bleed render that macOS masks itself.

Archives are extracted to a temporary folder when opened and deleted when the window closes.

## App icon

`make app` turns `Resources/Artwork/AppIcon.png` into `AppIcon.icns` with `Scripts/generate-icon.swift` and `iconutil`.
When full Xcode is installed, it also compiles `Assets.car` from `Resources/AppIcon.icon` with `actool` (`Scripts/compile-icon-catalog.sh`), which newer Finder versions prefer over a plain ICNS.

After editing the SVG, re-render both PNGs (needs `rsvg-convert` from Homebrew's `librsvg`):

```bash
Scripts/render-icon.sh
```

## License

MIT License. See [LICENSE](LICENSE).
