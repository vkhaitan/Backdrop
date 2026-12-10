import Foundation
import AppKit
import SwiftUI
import BackdropCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let viewModel = AppViewModel()
    private var statusItem: NSStatusItem?
    private var mainWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let launchedInBackground = ProcessInfo.processInfo.arguments.contains("--background")

        setupMainMenu()
        setupStatusBar()
        viewModel.onStatusNeedsRefresh = { [weak self] in
            self?.rebuildMenu()
        }
        viewModel.bootstrap(loadInitialGrid: !launchedInBackground)

        NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification,
            object: nil,
            queue: .main
        ) { notification in
            let closingWindow = notification.object as? NSWindow
            Task { @MainActor [weak self] in
                guard let self = self,
                      let closingWindow = closingWindow,
                      closingWindow === self.mainWindow else { return }
                NSApp.setActivationPolicy(.accessory)
            }
        }

        if launchedInBackground {
            NSApp.setActivationPolicy(.accessory)
        } else {
            openMainWindow()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Keep running in the menu bar so scheduled rotation continues
        return false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            openMainWindow()
        }
        return true
    }

    // MARK: - Main Menu (macOS 12 compatible)

    private func setupMainMenu() {
        let mainMenu = NSMenu()

        // App Menu
        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "About Backdrop", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(openSettingsClicked), keyEquivalent: ",")
        settingsItem.target = self
        appMenu.addItem(settingsItem)
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Hide Backdrop", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        let hideOthersItem = appMenu.addItem(withTitle: "Hide Others", action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        hideOthersItem.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(withTitle: "Show All", action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit Backdrop", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenuItem.submenu = appMenu

        // Edit Menu (enables Cmd+C/V/X/A in search and settings fields)
        let editMenuItem = NSMenuItem()
        mainMenu.addItem(editMenuItem)
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenuItem.submenu = editMenu

        // Window Menu
        let windowMenuItem = NSMenuItem()
        mainMenu.addItem(windowMenuItem)
        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowMenu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        windowMenuItem.submenu = windowMenu
        NSApp.windowsMenu = windowMenu

        NSApp.mainMenu = mainMenu
    }

    // MARK: - NSStatusBar & NSMenu (macOS 12 compatible)

    private func setupStatusBar() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.image = makeMenuBarIcon()
            button.toolTip = "Backdrop Wallpaper Manager"
        }
        self.statusItem = item
        rebuildMenu()
    }

    private func makeMenuBarIcon() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { rect in
            NSColor.black.setStroke()
            NSColor.black.setFill()

            // Outer rounded frame
            let frameRect = rect.insetBy(dx: 1.5, dy: 2.5)
            let framePath = NSBezierPath(roundedRect: frameRect, xRadius: 3.0, yRadius: 3.0)
            framePath.lineWidth = 1.4
            framePath.stroke()

            // Sun dot
            let sun = NSBezierPath(ovalIn: NSRect(x: 11.2, y: 10.6, width: 2.4, height: 2.4))
            sun.fill()

            // Mountain silhouette inside frame
            let mountain = NSBezierPath()
            mountain.move(to: NSPoint(x: frameRect.minX + 1.0, y: frameRect.minY + 1.0))
            mountain.line(to: NSPoint(x: 6.8, y: 9.8))
            mountain.line(to: NSPoint(x: 10.0, y: 6.2))
            mountain.line(to: NSPoint(x: 12.2, y: 8.3))
            mountain.line(to: NSPoint(x: frameRect.maxX - 1.0, y: frameRect.minY + 1.0))
            mountain.close()
            mountain.fill()

            return true
        }
        image.isTemplate = true
        return image
    }

    func rebuildMenu() {
        let menu = NSMenu()

        // Status header
        let statusTitle: String
        if let current = viewModel.currentWallpaper {
            let tagPart = current.tagUsed.map { " • #\($0)" } ?? ""
            statusTitle = "Current: \(current.id) (\(current.resolution))\(tagPart)"
        } else {
            statusTitle = "No wallpaper applied yet"
        }
        let statusMenuItem = NSMenuItem(title: statusTitle, action: nil, keyEquivalent: "")
        statusMenuItem.isEnabled = false
        menu.addItem(statusMenuItem)

        let rotationStateText = viewModel.settings.rotationEnabled
            ? "Auto-Rotation: Active (\(viewModel.settings.rotationMode.displayName))"
            : "Auto-Rotation: Paused"
        let rotationStateItem = NSMenuItem(title: rotationStateText, action: nil, keyEquivalent: "")
        rotationStateItem.isEnabled = false
        menu.addItem(rotationStateItem)

        menu.addItem(.separator())

        // Next Wallpaper Now
        let nextItem = NSMenuItem(
            title: "Next Wallpaper Now (\(viewModel.settings.hotkey.displayString))",
            action: #selector(nextWallpaperClicked),
            keyEquivalent: ""
        )
        nextItem.target = self
        menu.addItem(nextItem)

        // Previous Wallpaper
        let prevItem = NSMenuItem(
            title: "Previous Wallpaper",
            action: #selector(previousWallpaperClicked),
            keyEquivalent: ""
        )
        prevItem.target = self
        prevItem.isEnabled = viewModel.history.count >= 2
        menu.addItem(prevItem)

        // Favorite Current Wallpaper
        let isCurrFav = viewModel.currentWallpaper.map { viewModel.isFavorite($0.id) } ?? false
        let favTitle = isCurrFav ? "★ Unfavorite Current Wallpaper" : "☆ Favorite Current Wallpaper"
        let favItem = NSMenuItem(
            title: favTitle,
            action: #selector(favoriteCurrentClicked),
            keyEquivalent: ""
        )
        favItem.target = self
        favItem.isEnabled = viewModel.currentWallpaper != nil
        menu.addItem(favItem)

        // Skip & Block Current
        let blockItem = NSMenuItem(
            title: "Skip & Block Current",
            action: #selector(skipAndBlockClicked),
            keyEquivalent: ""
        )
        blockItem.target = self
        menu.addItem(blockItem)

        menu.addItem(.separator())

        // Pause / Resume Rotation
        let pauseTitle = viewModel.settings.rotationEnabled ? "Pause Rotation" : "Resume Rotation"
        let pauseItem = NSMenuItem(title: pauseTitle, action: #selector(toggleRotationClicked), keyEquivalent: "")
        pauseItem.target = self
        menu.addItem(pauseItem)

        menu.addItem(.separator())

        // Open Window & Settings
        let openItem = NSMenuItem(title: "Open Window", action: #selector(openWindowClicked), keyEquivalent: "o")
        openItem.target = self
        menu.addItem(openItem)

        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(openSettingsClicked), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit Backdrop", action: #selector(quitClicked), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem?.menu = menu
    }

    // MARK: - Menu Actions

    @objc private func nextWallpaperClicked() {
        Task { await viewModel.rotateNextWallpaper() }
    }

    @objc private func previousWallpaperClicked() {
        Task { await viewModel.applyPreviousWallpaper() }
    }

    @objc private func favoriteCurrentClicked() {
        Task { await viewModel.toggleFavoriteCurrentWallpaper() }
    }

    @objc private func skipAndBlockClicked() {
        Task { await viewModel.skipAndBlockCurrent() }
    }

    @objc private func toggleRotationClicked() {
        viewModel.toggleRotationEnabled()
    }

    @objc private func openWindowClicked() {
        openMainWindow()
    }

    @objc private func openSettingsClicked() {
        openSettings()
    }

    @objc private func quitClicked() {
        NSApp.terminate(nil)
    }

    func openMainWindow() {
        NSApp.setActivationPolicy(.regular)

        if mainWindow == nil {
            let hostingController = NSHostingController(rootView: MainView(viewModel: viewModel))
            let window = NSWindow(contentViewController: hostingController)
            window.title = "Backdrop"
            window.setContentSize(NSSize(width: 1080, height: 700))
            window.minSize = NSSize(width: 960, height: 640)
            window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            window.isReleasedWhenClosed = false
            window.isRestorable = false
            window.center()
            mainWindow = window
        }

        if let window = mainWindow {
            if window.isMiniaturized {
                window.deminiaturize(nil)
            }
            window.makeKeyAndOrderFront(nil)
        }
        NSApp.activate(ignoringOtherApps: true)

        if viewModel.wallpapers.isEmpty && !viewModel.isLoading {
            Task {
                await viewModel.search(resetPage: true, saveTag: false)
            }
        }
    }

    func openSettings() {
        openMainWindow()
        viewModel.showSettings = true
    }
}
