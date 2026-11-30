import SwiftUI
import AppKit
import BackdropCore

@MainActor
final class DetailWindowController {
    static let shared = DetailWindowController()
    private var window: NSWindow?
    private var closeObserver: NSObjectProtocol?

    func show(item: WallpaperItem, viewModel: AppViewModel) {
        let rootView = WallpaperDetailSheet(item: item, viewModel: viewModel) {
            self.close(viewModel: viewModel)
        }

        if let existing = window {
            existing.title = "Preview — \(item.id) (\(item.resolution))"
            existing.contentViewController = NSHostingController(rootView: rootView)
            existing.makeKeyAndOrderFront(nil)
            return
        }

        let hosting = NSHostingController(rootView: rootView)
        let win = NSWindow(contentViewController: hosting)
        win.title = "Preview — \(item.id) (\(item.resolution))"
        win.setContentSize(NSSize(width: 780, height: 600))
        win.minSize = NSSize(width: 640, height: 500)
        win.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        win.isReleasedWhenClosed = false
        win.center()
        win.makeKeyAndOrderFront(nil)

        closeObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification,
            object: win,
            queue: .main
        ) { _ in
            Task { @MainActor in
                viewModel.selectedWallpaper = nil
            }
        }

        self.window = win
    }

    func close(viewModel: AppViewModel) {
        window?.orderOut(nil)
        viewModel.selectedWallpaper = nil
    }
}

private enum DetailPreviewMode: String, CaseIterable, Identifiable {
    case desktop = "Desktop Preview"
    case original = "Full Image"
    var id: String { rawValue }
}

struct WallpaperDetailSheet: View {
    let item: WallpaperItem
    @ObservedObject var viewModel: AppViewModel
    var onClose: (() -> Void)? = nil

    @State private var previewMode: DetailPreviewMode = .desktop

    private var screenAspectRatio: CGFloat {
        if let screen = NSScreen.main ?? NSScreen.screens.first, screen.frame.height > 0 {
            return screen.frame.width / screen.frame.height
        }
        return 16.0 / 10.0
    }

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Text("Wallpaper \(item.id)")
                    .font(.headline)

                Spacer()

                Picker("", selection: $previewMode) {
                    ForEach(DetailPreviewMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .fixedSize()

                Spacer()

                Button {
                    FullscreenPreviewController.shared.show(item: item, viewModel: viewModel) {
                        onClose?()
                    }
                } label: {
                    Label("Fullscreen", systemImage: "arrow.up.left.and.arrow.down.right")
                }
                .buttonStyle(.bordered)
                .hoverInteractive(scale: 1.03)
                .help("Preview full screen (Esc to exit)")

                Button("Close") {
                    onClose?()
                }
                .keyboardShortcut(.escape, modifiers: [])
                .hoverInteractive(scale: 1.03)
            }

            if previewMode == .desktop {
                DesktopMockupPreview(
                    imageURL: item.fullImageURL,
                    scalingMode: viewModel.settings.scalingMode,
                    screenAspectRatio: screenAspectRatio,
                    wallpaperWidth: item.width,
                    wallpaperHeight: item.height
                )
                .frame(maxWidth: .infinity, maxHeight: 420)
            } else {
                CachedAsyncImage(url: item.fullImageURL, contentMode: .fit)
                    .frame(maxWidth: .infinity, maxHeight: 420)
                    .background(Color.black.opacity(0.1))
                    .cornerRadius(8)
            }

            HStack(spacing: 16) {
                Label(item.resolution, systemImage: "aspectratio")
                Label(item.formattedFileSize, systemImage: "doc")
                Label(item.category.capitalized, systemImage: "folder")
                Label(item.purity.uppercased(), systemImage: "eye")
                Spacer()
                HStack(spacing: 4) {
                    ForEach(item.colors, id: \.self) { hex in
                        Circle()
                            .fill(Color(hex: hex))
                            .frame(width: 14, height: 14)
                            .overlay(Circle().stroke(Color.primary.opacity(0.2), lineWidth: 0.5))
                    }
                }
            }
            .font(.caption)
            .foregroundColor(.secondary)

            Divider()

            HStack(spacing: 10) {
                Picker("Scaling:", selection: Binding(
                    get: { viewModel.settings.scalingMode },
                    set: { viewModel.setScalingMode($0) }
                )) {
                    ForEach(WallpaperScalingMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .fixedSize()

                Button {
                    Task {
                        await viewModel.applyWallpaper(item)
                        onClose?()
                    }
                } label: {
                    Label("Set as Wallpaper", systemImage: "display")
                }
                .buttonStyle(.borderedProminent)
                .hoverInteractive(scale: 1.03)

                Button {
                    Task { await viewModel.toggleFavorite(item) }
                } label: {
                    Label(
                        viewModel.isFavorite(item.id) ? "Favorited" : "Favorite",
                        systemImage: viewModel.isFavorite(item.id) ? "star.fill" : "star"
                    )
                }
                .hoverInteractive(scale: 1.03)

                Button {
                    viewModel.blockWallpaper(id: item.id)
                    onClose?()
                } label: {
                    Label("Block", systemImage: "nosign")
                }
                .hoverInteractive(scale: 1.03)

                Spacer()

                if let pageURL = item.pageURL {
                    Link("Open on Web", destination: pageURL)
                        .font(.caption)
                        .hoverInteractive(showBackground: true)
                }
            }
        }
        .padding(18)
        .frame(minWidth: 720, minHeight: 560)
    }
}

private struct DesktopMockupPreview: View {
    let imageURL: URL
    let scalingMode: WallpaperScalingMode
    let screenAspectRatio: CGFloat
    let wallpaperWidth: Int
    let wallpaperHeight: Int

    var body: some View {
        GeometryReader { geo in
            let maxW = geo.size.width
            let maxH = geo.size.height
            let fitW = min(maxW, maxH * screenAspectRatio)
            let fitH = fitW / screenAspectRatio

            ZStack {
                Color.black

                scaledWallpaper(containerWidth: fitW, containerHeight: fitH)

                // Simulated macOS Menu Bar & Dock overlay
                VStack(spacing: 0) {
                    HStack(spacing: 8) {
                        Image(systemName: "applelogo")
                            .font(.system(size: 8))
                        Text("Finder  File  Edit  View")
                            .font(.system(size: 8, weight: .medium))
                        Spacer()
                        Image(systemName: "wifi")
                            .font(.system(size: 8))
                        Text("Tue 8:20 PM")
                            .font(.system(size: 8, weight: .medium))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .frame(height: 16)
                    .background(Color.black.opacity(0.35))

                    Spacer()

                    // Simulated macOS Dock
                    HStack(spacing: 5) {
                        ForEach(0..<7, id: \.self) { idx in
                            RoundedRectangle(cornerRadius: 4)
                                .fill(dockColor(idx))
                                .frame(width: 14, height: 14)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.ultraThinMaterial)
                    .cornerRadius(8)
                    .padding(.bottom, 6)
                }
            }
            .frame(width: fitW, height: fitH)
            .clipped()
            .cornerRadius(10)
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color.primary.opacity(0.25), lineWidth: 2)
            )
            .shadow(color: Color.black.opacity(0.3), radius: 10, x: 0, y: 4)
            .frame(width: maxW, height: maxH)
        }
    }

    @ViewBuilder
    private func scaledWallpaper(containerWidth: CGFloat, containerHeight: CGFloat) -> some View {
        switch scalingMode {
        case .fill:
            CachedAsyncImage(url: imageURL, contentMode: .fill)
                .frame(width: containerWidth, height: containerHeight)
                .clipped()
        case .fit:
            CachedAsyncImage(url: imageURL, contentMode: .fit)
                .frame(width: containerWidth, height: containerHeight)
        case .stretch:
            StretchAsyncImage(url: imageURL)
                .frame(width: containerWidth, height: containerHeight)
        case .center:
            let displayPxW = NSScreen.main?.frame.width ?? 1440
            let scale = containerWidth / max(1, displayPxW)
            let backingScale = NSScreen.main?.backingScaleFactor ?? 2.0
            let logicalW = CGFloat(wallpaperWidth) / backingScale * scale
            let logicalH = CGFloat(wallpaperHeight) / backingScale * scale
            CachedAsyncImage(url: imageURL, contentMode: .fit)
                .frame(width: max(40, logicalW), height: max(40, logicalH))
                .frame(width: containerWidth, height: containerHeight)
                .clipped()
        }
    }

    private func dockColor(_ index: Int) -> Color {
        let palette: [Color] = [.blue, .cyan, .orange, .purple, .green, .pink, .indigo]
        return palette[index % palette.count].opacity(0.85)
    }
}

private struct StretchAsyncImage: View {
    let url: URL
    @State private var nsImage: NSImage?

    var body: some View {
        Group {
            if let img = nsImage {
                Image(nsImage: img)
                    .resizable()
            } else {
                ProgressView()
            }
        }
        .onAppear {
            Task {
                nsImage = await ThumbnailCache.shared.loadImage(from: url)
            }
        }
    }
}
