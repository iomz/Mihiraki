# Mihiraki development

## Identity

Bundle identifier `io.github.iomz.Mihiraki`, executable and SwiftPM target `Mihiraki`, bundle `Mihiraki.app`.
The version (`CFBundleShortVersionString`) and build (`CFBundleVersion`) live only in `Resources/Info.plist`.
Sparkle orders updates by build number, so every release needs a build number greater than all published ones.

## Build and checks

Requires Apple Silicon, macOS 15 or later and Swift tools 6.0 or later.
Sparkle is pinned to 2.10.0.
Full Xcode is optional; without it `make app` ships `AppIcon.icns` only and leaves out `Assets.car` and `CFBundleIconName`.

```bash
make test        # MihirakiCore unit tests
make check       # build/Mihiraki.app, then About, updater and bundle checks
```

`make app` embeds `Sparkle.framework` and signs the bundle with `Scripts/sign-app.sh`: Sparkle's helpers first, then the app, never with `--deep`.
The script uses the sole installed Apple Development identity; with several installed, set `MIHIRAKI_SIGNING_IDENTITY` to the SHA-1 of the one to use.
With none installed it signs ad-hoc.

`--distribution-check` makes the app build its menus, start Sparkle, check the update and About wiring, and exit before the event loop, so no book opens and no update request is sent.

## Sparkle signing key

Updates are signed with the EdDSA key stored in the login Keychain under account `io.github.iomz.Mihiraki` (created 2026-11-29).
Its public half is `SUPublicEDKey` in `Resources/Info.plist`.
The scripts only look the key up (`generate_keys -p`) and fail when it is missing; they never create, replace or export it.
`Scripts/verify-sparkle-key.sh trusted.app` proves the Keychain key matches a trusted bundle by signing a random challenge.

Keep an offline backup of the private key, for example in a password manager.
To export it, run Sparkle's tool yourself and store the file somewhere safe, then delete it:

```bash
.build/artifacts/sparkle/Sparkle/bin/generate_keys --account io.github.iomz.Mihiraki -x mihiraki-sparkle.key
```

On another Mac, restore it with `generate_keys --account io.github.iomz.Mihiraki -f mihiraki-sparkle.key`.
Losing the key means installed copies can no longer accept updates; never generate a replacement without deciding how existing users will move to it.

## Release

The feed is `https://iomz.github.io/Mihiraki/appcast.xml`, served by GitHub Pages from the root of the `gh-pages` branch.
Each DMG is a GitHub Release asset at `https://github.com/iomz/Mihiraki/releases/download/vVERSION/Mihiraki-VERSION-arm64.dmg`.
Everything under `build/` is disposable; restore earlier DMGs and the feed from GitHub rather than relying on local copies.
The scripts refuse to overwrite earlier output; move a previous candidate aside before rebuilding the same version.

1. Bump the version and build in `Resources/Info.plist`, update the README download link, and commit on `main`.
2. Build, check and package from that clean commit:

   ```bash
   make dmg                                   # build/releases/VERSION/{Mihiraki.app,Mihiraki-VERSION-arm64.dmg}
   Scripts/verify-sparkle-key.sh build/releases/VERSION/Mihiraki.app
   ```

3. Restore the published feed and the DMGs it lists, then sign the new DMG and merge the feed:

   ```bash
   mkdir -p build/update-archives build/validation
   gh release download vPREVIOUS -p 'Mihiraki-*.dmg' -D build/update-archives   # once per listed release
   git fetch origin gh-pages
   git show origin/gh-pages:appcast.xml > build/validation/previous-appcast.xml
   make appcast PREVIOUS=build/validation/previous-appcast.xml   # omit PREVIOUS for the first release
   make pages                                 # build/pages/VERSION/{appcast.xml,.nojekyll}
   ```

   `Scripts/generate-appcast.sh` signs only the new DMG, keeps earlier entries and their signatures unchanged, and rejects a previous feed with a build that is not older or a URL outside this repository.
   The distribution check then verifies every enclosure's size and EdDSA signature, and that a tampered archive is rejected.

4. Push `main`, tag the release commit `vVERSION`, push the tag, and publish the DMG as a GitHub Release.
   Download the public asset elsewhere and compare its SHA-256 and size with the local DMG.
5. Only then publish the feed: copy `build/pages/VERSION/appcast.xml` and `.nojekyll` to the root of a separate `gh-pages` checkout, commit and push normally.
   Check that the live HTTPS appcast matches the generated one.

Never force-push `gh-pages`, and never replace a published tag, release asset or feed entry.
Publication checks do not prove that an installed copy updates; test that by hand.

## Releases

- v0.1.0 (build 1), 2026-11-29: first release.
