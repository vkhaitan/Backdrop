# Backdrop

A native macOS desktop wallpaper browser and auto-rotator built with Swift 5.8 and SwiftUI for **macOS 12 Monterey and newer**. Designed with a provider-neutral `WallpaperProvider` architecture (starting with **Wallhaven.cc**) so additional wallpaper sources can be added easily.

## Features
- **Search & Filtering**: Keywords, sorting (`relevance`, `date_added`, `views`, `favorites`, `toplist`, `random`), categories, purity (optional API key for NSFW), color swatches, aspect ratios, and resolution modes (`Any`, `At least ≥`, `Exact =`) with **Match Current Display**.
- **Saved Tag Chip Bar**: Persists searched tags locally as one-click chips with `×` remove buttons.
- **Favorites & Blocklist**: Save full-resolution favorites locally (exempt from cache pruning) and block wallpapers from search results and rotation.
- **Desktop Wallpaper & History**: Applies across all displays via `NSWorkspace` with configurable scaling (*Fill*, *Fit*, *Stretch*, *Center*) and tracks the last 20 wallpapers for quick rollback.
- **Auto-Rotation & Smart Triggers**: Daily or custom interval scheduling, wake-from-sleep catch-up, Day/Night appearance-aware tags, offline fallback to Favorites/history, global hotkey (`⌃⌥N` by default), and Launch at Login (`LaunchAgent`).
- **Menu Bar (`NSStatusItem`)**: Quick status, Next/Previous Wallpaper, Skip & Block Current, Pause/Resume Rotation, Open Window, and Quit.

## Command-Line Build, Test & Run

```bash
# Build debug binary
swift build

# Run unit tests
swift test

# Run directly from CLI
swift run Backdrop
```

## Package as a macOS `.app` Bundle

```bash
chmod +x scripts/bundle_app.sh
./scripts/bundle_app.sh
open dist/Backdrop.app
```
