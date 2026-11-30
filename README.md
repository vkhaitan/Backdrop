# Backdrop

A native macOS desktop wallpaper browser and auto-rotator built with Swift and SwiftUI for **macOS 12 Monterey and newer**. Designed with a provider-neutral `WallpaperProvider` architecture (starting with **Wallhaven.cc**) so additional wallpaper sources can be added easily.

> **Disclaimer:** Backdrop is an independent open-source project and is not affiliated with, endorsed by, or sponsored by Wallhaven.cc. All wallpapers remain the property of their respective creators and are fetched directly for personal desktop use.

## Features
- **Search & Filtering**: Keywords, sorting (`relevance`, `date_added`, `views`, `favorites`, `toplist`, `random`), categories, purity (optional API key for NSFW), color swatches, aspect ratios, and resolution modes (`Any`, `At least ≥`, `Exact =`) with **Match Current Display**.
- **Saved Tag Chip Bar**: Persists searched tags locally as one-click chips with `×` remove buttons, quick scroll chevrons, and a searchable **All (N)** popover.
- **Full-Resolution Fullscreen Preview**: Click any wallpaper or the eye button to preview full-screen with live scaling simulation (**Fill Screen**, **Fit to Screen**, **Stretch**, **Center**), **Set as Wallpaper**, **Favorite**, and **Block**.
- **Favorites & Blocklist**: Save full-resolution favorites locally (exempt from cache pruning), favorite the currently active or recent wallpaper, and block wallpapers from search results and rotation.
- **Desktop Wallpaper & History**: Applies across all displays via `NSWorkspace` with live scaling updates and tracks the last 20 wallpapers for quick rollback.
- **Auto-Rotation & Smart Triggers**: Daily or custom interval scheduling, **Favorites Only** cycling mode, wake-from-sleep catch-up, Day/Night appearance-aware tags, offline fallback to Favorites/history, global hotkey (`⌃⌥N` by default), and Launch at Login (`LaunchAgent`).
- **Menu Bar (`NSStatusItem`)**: Quick status, Next/Previous Wallpaper, Favorite Current Wallpaper, Skip & Block Current, Pause/Resume Rotation, Open Window, Settings, and Quit. Closing the window hides the Dock icon while keeping the menu bar app running.

## Installation (DMG)

1. Download `Backdrop-1.0.0.dmg` from GitHub Releases.
2. Open the DMG and drag **Backdrop.app** into **Applications**.
3. **First Launch (Ad-hoc Signed):** Since the release bundle is ad-hoc signed without a paid Apple Developer ID certificate, macOS Gatekeeper may show an "unidentified developer" prompt on first launch. Right-click **Backdrop.app** in Applications → **Open** (or run `xattr -cr /Applications/Backdrop.app`).

## Command-Line Build, Test & Run

```bash
# Build debug binary
swift build

# Run unit tests
swift test

# Run directly from CLI
swift run Backdrop
```

*(If your `xcode-select` points to a newer macOS SDK that mismatches the active Swift 5.8 compiler, pass `-Xswiftc -sdk -Xswiftc /Library/Developer/CommandLineTools/SDKs/MacOSX13.1.sdk`.)*

## Package `.app` Bundle & `.dmg` Installer

```bash
# Build dist/Backdrop.app
./scripts/bundle_app.sh

# Build dist/Backdrop-1.0.0.dmg
./scripts/create_dmg.sh
```

## License

Released under the [MIT License](LICENSE).
