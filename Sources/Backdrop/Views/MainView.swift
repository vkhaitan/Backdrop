import SwiftUI
import BackdropCore

enum MainTab: String, CaseIterable, Identifiable {
    case browse = "Browse"
    case favorites = "Favorites"
    var id: String { rawValue }
}

struct MainView: View {
    @ObservedObject var viewModel: AppViewModel
    @State private var selectedTab: MainTab = .browse

    var body: some View {
        HStack(spacing: 0) {
            FilterSidebarView(viewModel: viewModel)
                .frame(width: 255)

            Divider()

            VStack(spacing: 0) {
                // Top Bar
                HStack(spacing: 12) {
                    Picker("", selection: $selectedTab) {
                        ForEach(MainTab.allCases) { tab in
                            Text(tab == .favorites ? "\(tab.rawValue) (\(viewModel.favorites.count))" : tab.rawValue)
                                .tag(tab)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .fixedSize()

                    Spacer()

                    if viewModel.isApplyingWallpaper {
                        ProgressView()
                            .scaleEffect(0.65)
                    }

                    if let status = viewModel.statusMessage {
                        Text(status)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }

                    Picker("Scaling", selection: Binding(
                        get: { viewModel.settings.scalingMode },
                        set: { viewModel.setScalingMode($0) }
                    )) {
                        ForEach(WallpaperScalingMode.allCases) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }
                    .fixedSize()
                    .help("Wallpaper scaling mode (Fill, Fit, Stretch, Center)")

                    if let current = viewModel.currentWallpaper {
                        let isFav = viewModel.isFavorite(current.id)
                        Button {
                            Task { await viewModel.toggleFavoriteCurrentWallpaper() }
                        } label: {
                            Image(systemName: isFav ? "star.fill" : "star")
                                .foregroundColor(isFav ? .yellow : .primary)
                        }
                        .buttonStyle(.bordered)
                        .hoverInteractive(scale: 1.05)
                        .help(isFav ? "Unfavorite current wallpaper (\(current.id))" : "Favorite current wallpaper (\(current.id))")
                    }

                    Button {
                        Task { await viewModel.rotateNextWallpaper() }
                    } label: {
                        Label("Next Wallpaper", systemImage: "arrow.triangle.2.circlepath")
                    }
                    .buttonStyle(.bordered)
                    .hoverInteractive(scale: 1.02)

                    Button {
                        viewModel.showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .buttonStyle(.bordered)
                    .hoverInteractive(scale: 1.05)
                    .help("Settings")
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color(NSColor.windowBackgroundColor))

                Divider()

                // Error Banner
                if let error = viewModel.errorMessage {
                    HStack {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundColor(.orange)
                        Text(error)
                            .font(.caption)
                        Spacer()
                        Button("Dismiss") {
                            viewModel.errorMessage = nil
                        }
                        .font(.caption)
                        .buttonStyle(.link)
                        .hoverInteractive(showBackground: true)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.orange.opacity(0.12))
                }

                TagChipBar(viewModel: viewModel)
                HistoryStripView(viewModel: viewModel)

                Divider()

                if selectedTab == .browse {
                    WallpaperGridView(viewModel: viewModel)
                } else {
                    FavoritesGridView(viewModel: viewModel)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onChange(of: viewModel.selectedWallpaper) { selected in
            if let item = selected {
                FullscreenPreviewController.shared.show(item: item, viewModel: viewModel) {}
            }
        }
        .sheet(isPresented: $viewModel.showSettings) {
            SettingsView(viewModel: viewModel)
        }
    }
}
