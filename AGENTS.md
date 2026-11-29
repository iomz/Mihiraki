# Repository instructions

Mihiraki is a minimal native macOS (Apple Silicon) reader for manga and comics, built with SwiftPM and AppKit.
Read `README.md` for usage and layout, and `DEVELOPMENT.md` for signing, the Sparkle key and the release steps.

## Build and test

- `make app` builds `build/Mihiraki.app`; `make test` runs the `MihirakiCore` unit tests; `make check` builds the app and runs the About, updater and bundle checks.
- The Makefile is the build entry point; there is no Xcode project.
  macOS ships GNU Make 3.81, so avoid newer features such as `--eval`.
- Builds are arm64 only and need only the Command Line Tools.
  Full Xcode is optional: when `actool` is found, `make app` also compiles `Assets.car` and adds `CFBundleIconName` to the bundled `Info.plist`.
  The `HAVE_ACTOOL` check in the Makefile must stay identical to the lookup in `Scripts/compile-icon-catalog.sh`.
- `Tests/ReleaseChecks` holds standalone Swift programs that the `Scripts/test-*.sh` scripts compile and run.
  They are not a SwiftPM test target; keep unit tests for `MihirakiCore` in `Tests/MihirakiCoreTests`.
- Running `Mihiraki.app/Contents/MacOS/Mihiraki --distribution-check` builds the menus, starts Sparkle, checks the wiring and exits before the event loop.
  Keep it free of book loading and network requests.

## Code

- Swift 6 language mode. `AppDelegate` is `@MainActor`; the updater uses `SPUStandardUpdaterController` without an updater delegate, which avoids isolation conflicts with Sparkle's protocols.
- `MihirakiCore` stays UI-free.
  Archive extraction uses the system libarchive through `Sources/CArchive`, because the macOS SDK ships the library but not its header.
- `main.swift` sets `LC_CTYPE` to UTF-8 so libarchive decodes entry names correctly; keep it before anything touches archives.

## App icon

- There are two icon rasters on purpose.
  `Resources/Artwork/AppIcon.png` has its own rounded square and becomes `AppIcon.icns`.
  `Resources/AppIcon.icon/Assets/AppIcon.png` is full-bleed because `actool` applies the system mask itself.
  Do not merge them into one file.
- Both PNGs are rendered from `Resources/Artwork/AppIcon.svg` by `Scripts/render-icon.sh` and committed, so builds do not need `rsvg-convert`.
- The README header shows `Resources/Artwork/AppIcon.png` centered at 128 px above a centered title.

## Updates and signing

- Sparkle 2.10.0 is pinned exactly in `Package.swift`; `Package.resolved` is committed.
- Leave `SUEnableAutomaticChecks` out of `Resources/Info.plist` so Sparkle asks the user for consent.
  Keep automatic download and installation off, and never trigger update checks from app code paths.
- `Scripts/sign-app.sh` signs Sparkle's helpers first and the app last, never with `--deep`.
  It uses the sole installed Apple Development identity, `MIHIRAKI_SIGNING_IDENTITY` when several are installed, and ad-hoc signing when none is installed.
- The Sparkle EdDSA key lives in the login Keychain under account `io.github.iomz.Mihiraki`, and the owner keeps an offline backup.
  Scripts only look it up with `generate_keys -p`.
  Never generate, replace, export or print the private key, and never change `SUPublicEDKey`.

## Releases

- The version and build live only in `Resources/Info.plist`.
  Every release needs a build number greater than all published ones, because Sparkle orders updates by build.
- Follow the release steps in `DEVELOPMENT.md`.
  Release scripts refuse to overwrite earlier output under `build/`; move an old candidate aside rather than deleting it.
- `build/` is disposable.
  Restore earlier DMGs from GitHub Releases and the published feed from `gh-pages` instead of trusting local copies.
- Publish the DMG as a GitHub Release, download it again and compare its SHA-256 and size, and only then publish the feed.
  The feed goes to the root of `gh-pages` as `appcast.xml` and `.nojekyll`, from a separate checkout, with a normal commit and push.
- Never force-push `gh-pages`, and never replace a published tag, release asset or feed entry.
- Releases are development-signed, not Developer ID signed or notarized.
  Do not claim that Gatekeeper accepts a download or that an installed copy updated unless that was actually tested.
- v0.1.0 (build 1) is published; its tag points at `4cc4684`.

## Approval

- Merging a PR never releases anything.
  Opening a PR or getting one approved is not a release instruction either.
- The owner's "release" (optionally with a version, such as "release 0.2.0") authorizes the whole release as one workflow: version and build bump, release commit and push, tag, GitHub Release with its DMG, and feed publication on `gh-pages`.
  Do not ask again between those steps; stop at the first failed check and report it.
- Always offer a release when one is due, and wait for the owner's answer instead of starting it.
  A release is due when `main` has unreleased commits that change the app for its users (features, fixes, dependency updates), typically right after merging such a PR.
  Name the commits since the last tag and propose the next SemVer: minor for features, patch for fixes.
  Commits that change only docs, tests, CI or release tooling do not call for an offer.
- Creating or replacing signing keys, changing repository or Pages settings, deleting published artifacts, rewriting history and replacing an installed app also need explicit approval.

## Conventions

- Commits use Conventional Commits, for example `feat(app): …`, `build(release): …`, `docs: …`.
- In Markdown, write one sentence per line and do not hard-wrap prose.
- The project is MIT licensed; bundled Sparkle keeps its own license as `Sparkle-LICENSE.txt`.
