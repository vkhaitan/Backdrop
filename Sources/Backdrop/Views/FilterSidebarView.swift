import SwiftUI
import BackdropCore

struct FilterSidebarView: View {
    @ObservedObject var viewModel: AppViewModel
    @State private var keywordsDraft: String = ""

    private let colorColumns = Array(repeating: GridItem(.fixed(22), spacing: 6), count: 6)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Group {
                    // Search Box
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Search")
                            .font(.headline)

                        HStack(spacing: 6) {
                            TextField("Keywords or tags…", text: $keywordsDraft)
                                .textFieldStyle(.roundedBorder)
                                .onSubmit {
                                    viewModel.searchQuery.keywords = keywordsDraft
                                    Task { await viewModel.search(resetPage: true, saveTag: true) }
                                }

                            Button {
                                viewModel.searchQuery.keywords = keywordsDraft
                                Task { await viewModel.search(resetPage: true, saveTag: true) }
                            } label: {
                                Image(systemName: "magnifyingglass")
                            }
                            .keyboardShortcut(.return, modifiers: [])
                            .hoverInteractive(scale: 1.05)
                        }
                    }

                    Divider()

                    // Sorting
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Sort & Order")
                            .font(.headline)

                        Picker("Sort", selection: $viewModel.searchQuery.sorting) {
                            ForEach(SortOption.allCases) { option in
                                Text(option.displayName).tag(option)
                            }
                        }
                        .labelsHidden()

                        Picker("Order", selection: $viewModel.searchQuery.order) {
                            ForEach(SortOrder.allCases) { order in
                                Text(order.displayName).tag(order)
                            }
                        }
                        .pickerStyle(.segmented)
                    }

                    Divider()

                    // Categories & Purity
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Categories")
                            .font(.headline)
                        Toggle("General", isOn: $viewModel.searchQuery.categories.general)
                        Toggle("Anime", isOn: $viewModel.searchQuery.categories.anime)
                        Toggle("People", isOn: $viewModel.searchQuery.categories.people)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Purity")
                            .font(.headline)
                        Toggle("SFW", isOn: $viewModel.searchQuery.purity.sfw)
                        Toggle("Sketchy", isOn: $viewModel.searchQuery.purity.sketchy)
                        let hasKey = !viewModel.settings.wallhavenAPIKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        Toggle("NSFW (requires API key)", isOn: $viewModel.searchQuery.purity.nsfw)
                            .disabled(!hasKey)
                    }
                }

                Divider()

                Group {
                    // Resolution
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Resolution")
                            .font(.headline)

                        Picker("Mode", selection: $viewModel.searchQuery.resolutionMode) {
                            ForEach(ResolutionMode.allCases) { mode in
                                Text(mode.displayName).tag(mode)
                            }
                        }
                        .labelsHidden()

                        if viewModel.searchQuery.resolutionMode != .any {
                            HStack(spacing: 6) {
                                TextField("W", value: $viewModel.searchQuery.width, formatter: NumberFormatter())
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 68)
                                Text("×")
                                    .foregroundColor(.secondary)
                                TextField("H", value: $viewModel.searchQuery.height, formatter: NumberFormatter())
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 68)
                            }

                            Button {
                                viewModel.matchCurrentDisplayResolution()
                            } label: {
                                Label("Match Current Display", systemImage: "display")
                                    .frame(maxWidth: .infinity)
                            }
                            .hoverInteractive(scale: 1.02)

                            VStack(alignment: .leading, spacing: 4) {
                                ForEach(ResolutionPreset.common) { preset in
                                    Button(preset.label) {
                                        viewModel.searchQuery.width = preset.width
                                        viewModel.searchQuery.height = preset.height
                                    }
                                    .buttonStyle(.link)
                                    .font(.caption)
                                    .hoverInteractive(scale: 1.02, showBackground: true)
                                }
                            }
                        }
                    }

                    Divider()

                    // Aspect Ratio
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Aspect Ratio")
                            .font(.headline)

                        Picker("Aspect Ratio", selection: $viewModel.searchQuery.aspectRatio) {
                            ForEach(AspectRatioOption.allCases) { ratio in
                                Text(ratio.displayName).tag(ratio)
                            }
                        }
                        .labelsHidden()
                    }

                    Divider()

                    // Color Swatch Picker
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Color")
                                .font(.headline)
                            Spacer()
                            if viewModel.searchQuery.colorHex != nil {
                                Button("Clear") {
                                    viewModel.searchQuery.colorHex = nil
                                }
                                .buttonStyle(.link)
                                .font(.caption)
                                .hoverInteractive(showBackground: true)
                            }
                        }

                        LazyVGrid(columns: colorColumns, spacing: 6) {
                            ForEach(SearchQuery.swatchPalette, id: \.self) { hex in
                                let selected = viewModel.searchQuery.colorHex?.lowercased() == hex.lowercased()
                                Button {
                                    viewModel.searchQuery.colorHex = selected ? nil : hex
                                } label: {
                                    RoundedRectangle(cornerRadius: 4)
                                        .fill(Color(hex: hex))
                                        .frame(width: 22, height: 22)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 4)
                                                .stroke(selected ? Color.white : Color.black.opacity(0.25), lineWidth: selected ? 2 : 1)
                                        )
                                }
                                .buttonStyle(.plain)
                                .hoverInteractive(scale: 1.15)
                                .help("#\(hex)")
                            }
                        }
                    }

                    Button {
                        viewModel.searchQuery.keywords = keywordsDraft
                        Task { await viewModel.search(resetPage: true, saveTag: true) }
                    } label: {
                        Text("Apply Filters & Search")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .hoverInteractive(scale: 1.02)
                    .padding(.top, 4)
                }
            }
            .padding(14)
        }
        .background(VisualEffectBlur(material: .sidebar, blendingMode: .withinWindow))
        .onAppear {
            keywordsDraft = viewModel.searchQuery.keywords
        }
        .onChange(of: viewModel.searchQuery.keywords) { newValue in
            if keywordsDraft != newValue {
                keywordsDraft = newValue
            }
        }
    }
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255.0
        let g = Double((int >> 8) & 0xFF) / 255.0
        let b = Double(int & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}
