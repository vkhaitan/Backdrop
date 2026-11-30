import SwiftUI
import BackdropCore

struct TagChipBar: View {
    @ObservedObject var viewModel: AppViewModel
    @State private var showAllTagsPopover = false
    @State private var tagFilterText = ""

    var body: some View {
        if !viewModel.savedTags.isEmpty {
            HStack(spacing: 8) {
                Text("Saved Tags:")
                    .font(.caption)
                    .foregroundColor(.secondary)

                ScrollViewReader { proxy in
                    HStack(spacing: 4) {
                        Button {
                            if let first = viewModel.savedTags.first {
                                withAnimation {
                                    proxy.scrollTo(first, anchor: .leading)
                                }
                            }
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.caption2)
                        }
                        .buttonStyle(.plain)
                        .foregroundColor(.secondary)
                        .help("Scroll to start")

                        ScrollView(.horizontal, showsIndicators: true) {
                            LazyHStack(spacing: 8) {
                                ForEach(viewModel.savedTags, id: \.self) { tag in
                                    TagChipItem(
                                        tag: tag,
                                        isActive: viewModel.searchQuery.keywords.caseInsensitiveCompare(tag) == .orderedSame,
                                        onSelect: { viewModel.selectSavedTag(tag) },
                                        onRemove: { viewModel.removeSavedTag(tag) }
                                    )
                                    .id(tag)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                        .frame(height: 30)

                        Button {
                            if let last = viewModel.savedTags.last {
                                withAnimation {
                                    proxy.scrollTo(last, anchor: .trailing)
                                }
                            }
                        } label: {
                            Image(systemName: "chevron.right")
                                .font(.caption2)
                        }
                        .buttonStyle(.plain)
                        .foregroundColor(.secondary)
                        .hoverInteractive(scale: 1.15, showBackground: true)
                        .help("Scroll to end")
                    }
                }

                Button {
                    tagFilterText = ""
                    showAllTagsPopover.toggle()
                } label: {
                    Label("All (\(viewModel.savedTags.count))", systemImage: "line.3.horizontal.decrease.circle")
                        .font(.caption)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .hoverInteractive(scale: 1.03)
                .popover(isPresented: $showAllTagsPopover, arrowEdge: .bottom) {
                    AllTagsPopoverView(
                        viewModel: viewModel,
                        filterText: $tagFilterText,
                        isPresented: $showAllTagsPopover
                    )
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color(NSColor.windowBackgroundColor))
        }
    }
}

private struct TagChipItem: View {
    let tag: String
    let isActive: Bool
    let onSelect: () -> Void
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 4) {
            Button(action: onSelect) {
                Text(tag)
                    .font(.caption)
                    .lineLimit(1)
            }
            .buttonStyle(.plain)
            .hoverInteractive(scale: 1.03)

            Button(action: onRemove) {
                Image(systemName: "xmark.circle.fill")
                    .font(.caption2)
                    .foregroundColor(isActive ? .white.opacity(0.85) : .secondary)
            }
            .buttonStyle(.plain)
            .hoverInteractive(scale: 1.15)
            .help("Remove tag \"\(tag)\"")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(isActive ? Color.accentColor : Color(NSColor.controlBackgroundColor))
        .foregroundColor(isActive ? .white : .primary)
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.secondary.opacity(0.25), lineWidth: 1)
        )
    }
}

private struct AllTagsPopoverView: View {
    @ObservedObject var viewModel: AppViewModel
    @Binding var filterText: String
    @Binding var isPresented: Bool

    private var filteredTags: [String] {
        let trimmed = filterText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return viewModel.savedTags }
        return viewModel.savedTags.filter { $0.localizedCaseInsensitiveContains(trimmed) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Saved Tags (\(viewModel.savedTags.count))")
                .font(.headline)

            TextField("Filter saved tags…", text: $filterText)
                .textFieldStyle(.roundedBorder)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    ForEach(filteredTags, id: \.self) { tag in
                        HStack {
                            Button {
                                viewModel.selectSavedTag(tag)
                                isPresented = false
                            } label: {
                                Text(tag)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .buttonStyle(.plain)

                            Button {
                                viewModel.removeSavedTag(tag)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundColor(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color(NSColor.controlBackgroundColor))
                        .cornerRadius(6)
                    }
                }
            }
            .frame(height: 240)
        }
        .padding(12)
        .frame(width: 280)
    }
}
