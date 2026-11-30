import SwiftUI
import AppKit
import BackdropCore

@MainActor
final class FullscreenPreviewController {
    static let shared = FullscreenPreviewController()
    private var previewWindow: NSWindow?
    private var keyMonitor: Any?

    func show(item: WallpaperItem, viewModel: AppViewModel, onApplied: @escaping () -> Void) {
        close()

        let screen = NSScreen.main ?? NSScreen.screens.first
        let frame = screen?.frame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

        let rootView = FullscreenPreviewView(
            item: item,
            viewModel: viewModel,
            screenFrame: frame,
            onSetWallpaper: {
                Task {
                    await viewModel.applyWallpaper(item)
                    self.close()
                    viewModel.selectedWallpaper = nil
                    onApplied()
                }
            },
            onClose: {
                self.close()
                viewModel.selectedWallpaper = nil
            }
        )

        let window = NSWindow(
            contentRect: frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.level = .statusBar + 1
        window.backgroundColor = .black
        window.isOpaque = true
        window.hasShadow = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.contentViewController = NSHostingController(rootView: rootView)
        window.setFrame(frame, display: true)
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { // Escape
                self?.close()
                Task { @MainActor in
                    viewModel.selectedWallpaper = nil
                }
                return nil
            }
            return event
        }

        self.previewWindow = window
    }

    func close() {
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }
        previewWindow?.orderOut(nil)
        previewWindow = nil
    }
}

private struct FullscreenPreviewView: View {
    let item: WallpaperItem
    @ObservedObject var viewModel: AppViewModel
    let screenFrame: NSRect
    let onSetWallpaper: () -> Void
    let onClose: () -> Void

    @State private var nsImage: NSImage?
    @State private var showHUD = true

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let img = nsImage {
                scaledImage(img)
            } else {
                VStack(spacing: 12) {
                    ProgressView()
                        .scaleEffect(1.2)
                    Text("Loading full-resolution preview (\(item.resolution))…")
                        .font(.callout)
                        .foregroundColor(.white.opacity(0.85))
                }
            }

            if showHUD {
                VStack {
                    Spacer()
                    HStack(spacing: 12) {
                        Text("\(item.id) • \(item.resolution)")
                            .font(.caption)
                            .foregroundColor(.secondary)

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
                            onSetWallpaper()
                        } label: {
                            Label("Set as Wallpaper", systemImage: "display")
                        }
                        .buttonStyle(.borderedProminent)
                        .hoverInteractive(scale: 1.03)

                        Button {
                            Task { await viewModel.toggleFavorite(item) }
                        } label: {
                            Image(systemName: viewModel.isFavorite(item.id) ? "star.fill" : "star")
                                .foregroundColor(viewModel.isFavorite(item.id) ? .yellow : .primary)
                        }
                        .buttonStyle(.bordered)
                        .hoverInteractive(scale: 1.05)
                        .help(viewModel.isFavorite(item.id) ? "Remove from Favorites" : "Save to Favorites")

                        Button {
                            viewModel.blockWallpaper(id: item.id)
                            onClose()
                        } label: {
                            Image(systemName: "nosign")
                        }
                        .buttonStyle(.bordered)
                        .hoverInteractive(scale: 1.05)
                        .help("Block & never show again")

                        Button("Close (Esc)") {
                            onClose()
                        }
                        .buttonStyle(.bordered)
                        .hoverInteractive(scale: 1.03)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.ultraThinMaterial)
                    .cornerRadius(14)
                    .shadow(color: Color.black.opacity(0.4), radius: 12, x: 0, y: 4)
                    .padding(.bottom, 32)
                }
            }
        }
        .frame(width: screenFrame.width, height: screenFrame.height)
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.2)) {
                showHUD.toggle()
            }
        }
        .onAppear {
            Task {
                nsImage = await ThumbnailCache.shared.loadImage(from: item.fullImageURL)
            }
        }
    }

    @ViewBuilder
    private func scaledImage(_ img: NSImage) -> some View {
        switch viewModel.settings.scalingMode {
        case .fill:
            Image(nsImage: img)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: screenFrame.width, height: screenFrame.height)
                .clipped()
        case .fit:
            Image(nsImage: img)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: screenFrame.width, height: screenFrame.height)
        case .stretch:
            Image(nsImage: img)
                .resizable()
                .frame(width: screenFrame.width, height: screenFrame.height)
        case .center:
            let backingScale = NSScreen.main?.backingScaleFactor ?? 2.0
            Image(nsImage: img)
                .resizable()
                .frame(
                    width: CGFloat(item.width) / backingScale,
                    height: CGFloat(item.height) / backingScale
                )
                .frame(width: screenFrame.width, height: screenFrame.height)
                .clipped()
        }
    }
}
