import SwiftUI
import AppKit
import BackdropCore

struct CachedAsyncImage: View {
    let url: URL?
    var contentMode: ContentMode = .fill

    @State private var nsImage: NSImage?
    @State private var isLoading = false

    var body: some View {
        Group {
            if let img = nsImage {
                Image(nsImage: img)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else {
                ZStack {
                    Color(NSColor.controlBackgroundColor)
                    if isLoading {
                        ProgressView()
                            .scaleEffect(0.7)
                    } else {
                        Image(systemName: "photo")
                            .foregroundColor(.secondary)
                    }
                }
            }
        }
        .onAppear { load() }
        .onChange(of: url) { _ in
            nsImage = nil
            load()
        }
    }

    private func load() {
        guard let url = url else { return }
        if let cached = ThumbnailCache.shared.image(for: url) {
            self.nsImage = cached
            return
        }
        isLoading = true
        Task {
            let loaded = await ThumbnailCache.shared.loadImage(from: url)
            await MainActor.run {
                self.nsImage = loaded
                self.isLoading = false
            }
        }
    }
}
