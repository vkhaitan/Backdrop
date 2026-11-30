import SwiftUI
import BackdropCore

struct FavoritesGridView: View {
    @ObservedObject var viewModel: AppViewModel

    private let columns = [
        GridItem(.adaptive(minimum: 240, maximum: 340), spacing: 16)
    ]

    var body: some View {
        ScrollView {
            if viewModel.favorites.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "star")
                        .font(.system(size: 44, weight: .light))
                        .foregroundColor(.secondary)
                    Text("No Favorites Yet")
                        .font(.title3)
                        .fontWeight(.medium)
                    Text("Click the star icon on any wallpaper to save it locally. Favorites are exempt from cache pruning and used for offline fallback.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 360)
                }
                .frame(maxWidth: .infinity, minHeight: 360)
            } else {
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(viewModel.favorites) { record in
                        FavoriteCardView(record: record, viewModel: viewModel)
                    }
                }
                .padding(18)
            }
        }
    }
}

private struct FavoriteCardView: View {
    let record: LocalWallpaperRecord
    @ObservedObject var viewModel: AppViewModel
    @State private var isHovering = false

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .topTrailing) {
                Color.clear
                    .frame(height: 168)
                    .overlay(
                        CachedAsyncImage(url: viewModel.storage.favoriteFileURL(for: record))
                    )
                    .clipped()

                Text(record.resolution)
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(.ultraThinMaterial)
                    .foregroundColor(.primary)
                    .cornerRadius(6)
                    .padding(8)
            }

            HStack(spacing: 8) {
                Button {
                    Task { await viewModel.applyLocalRecord(record) }
                } label: {
                    Label("Set Wallpaper", systemImage: "display")
                        .font(.caption.weight(.medium))
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                Spacer()

                Button {
                    viewModel.removeFavorite(id: record.id)
                } label: {
                    Image(systemName: "star.fill")
                        .font(.system(size: 13))
                        .foregroundColor(.yellow)
                }
                .buttonStyle(.plain)
                .help("Remove from Favorites")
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
