import SwiftUI
import BackdropCore

struct HistoryStripView: View {
    @ObservedObject var viewModel: AppViewModel

    var body: some View {
        if !viewModel.history.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Recent History (\(viewModel.history.count)/20)")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.secondary)
                    Spacer()
                    if viewModel.history.count >= 2 {
                        Button("Previous Wallpaper") {
                            Task { await viewModel.applyPreviousWallpaper() }
                        }
                        .font(.caption)
                        .buttonStyle(.link)
                        .hoverInteractive(showBackground: true)
                    }
                }
                .padding(.horizontal, 12)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(viewModel.history) { record in
                            let isCurrent = viewModel.currentWallpaper?.id == record.id
                            Button {
                                Task { await viewModel.applyLocalRecord(record) }
                            } label: {
                                ZStack(alignment: .bottomLeading) {
                                    CachedAsyncImage(url: record.thumbnailURL ?? viewModel.storage.resolveLocalFileURL(for: record))
                                        .frame(width: 96, height: 54)
                                        .clipped()
                                        .cornerRadius(6)

                                    if isCurrent {
                                        Text("ACTIVE")
                                            .font(.system(size: 8, weight: .bold))
                                            .padding(.horizontal, 4)
                                            .padding(.vertical, 1)
                                            .background(Color.accentColor)
                                            .foregroundColor(.white)
                                            .cornerRadius(3)
                                            .padding(3)
                                    }
                                }
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6)
                                        .stroke(isCurrent ? Color.accentColor : Color.clear, lineWidth: 2)
                                )
                            }
                            .buttonStyle(.plain)
                            .hoverInteractive(scale: 1.05)
                            .help("Reapply \(record.id) (\(record.resolution))")
                        }
                    }
                    .padding(.horizontal, 12)
                }
            }
            .padding(.vertical, 6)
            .background(Color(NSColor.controlBackgroundColor).opacity(0.45))
        }
    }
}
