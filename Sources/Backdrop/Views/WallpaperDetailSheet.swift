import SwiftUI
import BackdropCore

struct WallpaperDetailSheet: View {
    let item: WallpaperItem
    @ObservedObject var viewModel: AppViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Text("Wallpaper \(item.id)")
                    .font(.headline)
                Spacer()
                Button("Close") {
                    dismiss()
                }
            }

            CachedAsyncImage(url: item.thumbnailOriginalURL, contentMode: .fit)
                .frame(maxWidth: .infinity, maxHeight: 420)
                .background(Color.black.opacity(0.1))
                .cornerRadius(8)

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
                        dismiss()
                    }
                } label: {
                    Label("Set as Wallpaper", systemImage: "display")
                }
                .buttonStyle(.borderedProminent)

                Button {
                    Task { await viewModel.toggleFavorite(item) }
                } label: {
                    Label(
                        viewModel.isFavorite(item.id) ? "Favorited" : "Favorite",
                        systemImage: viewModel.isFavorite(item.id) ? "star.fill" : "star"
                    )
                }

                Button {
                    viewModel.blockWallpaper(id: item.id)
                    dismiss()
                } label: {
                    Label("Block", systemImage: "nosign")
                }

                Spacer()

                if let pageURL = item.pageURL {
                    Link("Open on Web", destination: pageURL)
                        .font(.caption)
                }
            }
        }
        .padding(18)
        .frame(minWidth: 680, minHeight: 540)
    }
}
