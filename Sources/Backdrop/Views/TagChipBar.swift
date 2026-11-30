import SwiftUI
import BackdropCore

struct TagChipBar: View {
    @ObservedObject var viewModel: AppViewModel

    var body: some View {
        if !viewModel.savedTags.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    Text("Saved Tags:")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    ForEach(viewModel.savedTags, id: \.self) { tag in
                        let isActive = viewModel.searchQuery.keywords.caseInsensitiveCompare(tag) == .orderedSame
                        HStack(spacing: 4) {
                            Button {
                                viewModel.selectSavedTag(tag)
                            } label: {
                                Text(tag)
                                    .font(.caption)
                                    .lineLimit(1)
                            }
                            .buttonStyle(.plain)

                            Button {
                                viewModel.removeSavedTag(tag)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.caption2)
                                    .foregroundColor(isActive ? .white.opacity(0.85) : .secondary)
                            }
                            .buttonStyle(.plain)
                            .help("Remove tag \"\(tag)\"")
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(isActive ? Color.accentColor : Color(NSColor.controlBackgroundColor))
                        .foregroundColor(isActive ? .white : .primary)
                        .cornerRadius(12)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color.secondary.opacity(0.25), lineWidth: 1)
                        )
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
            }
            .background(Color(NSColor.windowBackgroundColor))
        }
    }
}
