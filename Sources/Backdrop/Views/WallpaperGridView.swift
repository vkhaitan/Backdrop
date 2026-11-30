import SwiftUI
import BackdropCore

struct WallpaperGridView: View {
    @ObservedObject var viewModel: AppViewModel

    private let columns = [
        GridItem(.adaptive(minimum: 240, maximum: 340), spacing: 16)
    ]

    var body: some View {
        ScrollView {
            if viewModel.isLoading && viewModel.wallpapers.isEmpty {
                VStack(spacing: 14) {
                    ProgressView()
                        .scaleEffect(1.1)
                    Text("Discovering wallpapers from \(viewModel.provider.displayName)…")
                        .font(.callout)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 360)
            } else if viewModel.wallpapers.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.system(size: 44, weight: .light))
                        .foregroundColor(.secondary)
                    Text("No wallpapers found")
                        .font(.title3)
                        .fontWeight(.medium)
                    Text("Try adjusting your search keywords, resolution, or purity filters.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 360)
            } else {
                VStack(spacing: 20) {
                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach(viewModel.wallpapers) { item in
                            WallpaperCardView(item: item, viewModel: viewModel)
                        }
                    }

                    if viewModel.hasMorePages {
                        Button {
                            Task { await viewModel.loadMore() }
                        } label: {
                            HStack(spacing: 8) {
                                if viewModel.isLoadingMore {
                                    ProgressView()
                                        .scaleEffect(0.7)
                                } else {
                                    Image(systemName: "arrow.down.circle")
                                }
                                Text("Load More (\(viewModel.wallpapers.count) of \(viewModel.totalResults))")
                            }
                            .padding(.horizontal, 18)
                            .padding(.vertical, 6)
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isLoadingMore)
                        .padding(.vertical, 8)
                    }
                }
                .padding(18)
            }
        }
    }
}

struct WallpaperCardView: View {
    let item: WallpaperItem
    @ObservedObject var viewModel: AppViewModel
    @State private var isHovering = false

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .topTrailing) {
                Color.clear
                    .frame(height: 168)
                    .overlay(
                        CachedAsyncImage(url: item.thumbnailLargeURL)
                    )
                    .clipped()
                    .contentShape(Rectangle())
                    .onTapGesture {
                        viewModel.selectedWallpaper = item
                    }

                HStack {
                    if viewModel.isFavorite(item.id) {
                        Image(systemName: "star.fill")
                            .font(.system(size: 11))
                            .foregroundColor(.yellow)
                            .padding(6)
                            .background(.ultraThinMaterial)
                            .clipShape(Circle())
                    }
                    Spacer()
                    Text(item.resolution)
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(.ultraThinMaterial)
                        .foregroundColor(.primary)
                        .cornerRadius(6)
                }
                .padding(8)
            }

            HStack(spacing: 8) {
                Button {
                    Task { await viewModel.applyWallpaper(item) }
                } label: {
                    Label("Set Wallpaper", systemImage: "display")
                        .font(.caption.weight(.medium))
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .hoverInteractive(scale: 1.03)

                Button {
                    viewModel.selectedWallpaper = item
                } label: {
                    Image(systemName: "eye")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .hoverInteractive(scale: 1.1, showBackground: true)
                .help("Preview on desktop before setting")

                Spacer()

                Button {
                    Task { await viewModel.toggleFavorite(item) }
                } label: {
                    Image(systemName: viewModel.isFavorite(item.id) ? "star.fill" : "star")
                        .font(.system(size: 13))
                        .foregroundColor(viewModel.isFavorite(item.id) ? .yellow : .secondary)
                }
                .buttonStyle(.plain)
                .hoverInteractive(scale: 1.12, showBackground: true)
                .help(viewModel.isFavorite(item.id) ? "Remove from Favorites" : "Save to Favorites")

                Button {
                    viewModel.blockWallpaper(id: item.id)
                } label: {
                    Image(systemName: "nosign")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .hoverInteractive(scale: 1.12, showBackground: true)
                .help("Block & never show again")
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(Color(NSColor.controlBackgroundColor).opacity(0.85))
        }
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(
                    isHovering ? Color.accentColor.opacity(0.85) : Color.primary.opacity(0.08),
                    lineWidth: isHovering ? 1.5 : 1
                )
        )
        .shadow(color: Color.black.opacity(isHovering ? 0.28 : 0.14), radius: isHovering ? 10 : 5, x: 0, y: isHovering ? 5 : 2)
        .scaleEffect(isHovering ? 1.012 : 1.0)
        .animation(.easeOut(duration: 0.16), value: isHovering)
        .onHover { hovering in
            isHovering = hovering
        }
    }
}
