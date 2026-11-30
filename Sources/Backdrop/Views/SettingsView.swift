import SwiftUI
import AppKit
import BackdropCore

struct SettingsView: View {
    @ObservedObject var viewModel: AppViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var intervalMinutesText: String = ""
    @State private var apiKeyDraft: String = ""
    @State private var lightTagDraft: String = ""
    @State private var darkTagDraft: String = ""

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Backdrop Settings")
                    .font(.title3)
                    .fontWeight(.semibold)
                Spacer()
                Button("Done") {
                    dismiss()
                }
                .keyboardShortcut(.escape, modifiers: [])
            }
            .padding(16)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Display & Scaling
                    GroupBox(label: Text("Desktop Wallpaper").font(.headline)) {
                        VStack(alignment: .leading, spacing: 10) {
                            Picker("Image Scaling:", selection: Binding(
                                get: { viewModel.settings.scalingMode },
                                set: { mode in viewModel.setScalingMode(mode) }
                            )) {
                                ForEach(WallpaperScalingMode.allCases) { mode in
                                    Text(mode.displayName).tag(mode)
                                }
                            }
                            .pickerStyle(.segmented)
                        }
                        .padding(8)
                    }

                    // Auto-Rotation
                    GroupBox(label: Text("Auto-Rotation & Schedule").font(.headline)) {
                        VStack(alignment: .leading, spacing: 12) {
                            Toggle("Enable Automatic Wallpaper Rotation", isOn: Binding(
                                get: { viewModel.settings.rotationEnabled },
                                set: { val in viewModel.updateSettings { $0.rotationEnabled = val } }
                            ))

                            Picker("Schedule:", selection: Binding(
                                get: { viewModel.settings.rotationMode },
                                set: { mode in viewModel.updateSettings { $0.rotationMode = mode } }
                            )) {
                                ForEach(RotationMode.allCases) { mode in
                                    Text(mode.displayName).tag(mode)
                                }
                            }
                            .pickerStyle(.segmented)

                            if viewModel.settings.rotationMode == .customInterval {
                                HStack(spacing: 8) {
                                    Text("Every")
                                    TextField("Minutes", text: $intervalMinutesText)
                                        .textFieldStyle(.roundedBorder)
                                        .frame(width: 70)
                                        .onSubmit { commitInterval() }
                                    Text("minutes")
                                    Button("Apply") { commitInterval() }

                                    Spacer()

                                    ForEach([15, 60, 360], id: \.self) { mins in
                                        Button(mins >= 60 ? "\(mins / 60)h" : "\(mins)m") {
                                            intervalMinutesText = "\(mins)"
                                            viewModel.updateSettings { $0.customIntervalMinutes = mins }
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)
                                    }
                                }
                            } else {
                                HStack(spacing: 12) {
                                    Text("Daily at:")
                                    Stepper("Hour: \(viewModel.settings.dailyHour)", value: Binding(
                                        get: { viewModel.settings.dailyHour },
                                        set: { h in viewModel.updateSettings { $0.dailyHour = (h + 24) % 24 } }
                                    ), in: 0...23)
                                    Stepper("Min: \(String(format: "%02d", viewModel.settings.dailyMinute))", value: Binding(
                                        get: { viewModel.settings.dailyMinute },
                                        set: { m in viewModel.updateSettings { $0.dailyMinute = (m + 60) % 60 } }
                                    ), in: 0...59)
                                }
                            }

                            Picker("Tag Source:", selection: Binding(
                                get: { viewModel.settings.rotationTagSource ?? "" },
                                set: { val in
                                    viewModel.updateSettings { $0.rotationTagSource = val.isEmpty ? nil : val }
                                }
                            )) {
                                Text("All Saved Tags").tag("")
                                Text("★ Favorites Only (\(viewModel.favorites.count))").tag(AppSettings.favoritesTagSource)
                                ForEach(viewModel.savedTags, id: \.self) { tag in
                                    Text("#\(tag)").tag(tag)
                                }
                            }

                            Toggle("Shuffle results when rotating", isOn: Binding(
                                get: { viewModel.settings.shuffleRotation },
                                set: { val in viewModel.updateSettings { $0.shuffleRotation = val } }
                            ))
                        }
                        .padding(8)
                    }

                    // Day / Night Appearance-Aware Tags
                    GroupBox(label: Text("Day / Night Appearance-Aware Tags").font(.headline)) {
                        VStack(alignment: .leading, spacing: 10) {
                            Toggle("Adapt wallpaper tag to macOS Light / Dark Mode", isOn: Binding(
                                get: { viewModel.settings.dayNightEnabled },
                                set: { val in viewModel.updateSettings { $0.dayNightEnabled = val } }
                            ))

                            if viewModel.settings.dayNightEnabled {
                                HStack {
                                    Text("Light Mode Tag:")
                                        .frame(width: 115, alignment: .leading)
                                    TextField("e.g. nature bright", text: $lightTagDraft)
                                        .textFieldStyle(.roundedBorder)
                                        .onSubmit { commitAppearanceTags() }
                                }
                                HStack {
                                    Text("Dark Mode Tag:")
                                        .frame(width: 115, alignment: .leading)
                                    TextField("e.g. dark minimal", text: $darkTagDraft)
                                        .textFieldStyle(.roundedBorder)
                                        .onSubmit { commitAppearanceTags() }
                                }
                                Button("Save Day/Night Tags") {
                                    commitAppearanceTags()
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                        .padding(8)
                    }

                    // Shortcut & System
                    GroupBox(label: Text("System & Shortcut").font(.headline)) {
                        VStack(alignment: .leading, spacing: 10) {
                            Picker("Global 'Next Wallpaper' Hotkey:", selection: Binding(
                                get: { viewModel.settings.hotkey },
                                set: { hk in viewModel.updateSettings { $0.hotkey = hk } }
                            )) {
                                ForEach(HotkeyConfig.presets, id: \.displayString) { preset in
                                    Text(preset.displayString).tag(preset)
                                }
                            }

                            Toggle("Launch at Login (LaunchAgent)", isOn: Binding(
                                get: { viewModel.settings.launchAtLogin },
                                set: { val in viewModel.setLaunchAtLogin(val) }
                            ))
                        }
                        .padding(8)
                    }

                    // Provider API Key
                    GroupBox(label: Text("Wallhaven.cc API Key").font(.headline)) {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                SecureField("Optional API Key (required for NSFW)", text: $apiKeyDraft)
                                    .textFieldStyle(.roundedBorder)
                                Button("Save") {
                                    viewModel.updateSettings { $0.wallhavenAPIKey = apiKeyDraft.trimmingCharacters(in: .whitespacesAndNewlines) }
                                }
                            }
                            Text("Stored locally in Application Support. Required only for NSFW purity results.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(8)
                    }

                    // Storage & Blocklist
                    GroupBox(label: Text("Storage & Blocklist").font(.headline)) {
                        HStack {
                            Text("Blocked wallpapers: \(viewModel.blocklist.count)")
                                .font(.caption)
                            Spacer()
                            Button("Clear Blocklist") {
                                viewModel.clearBlocklist()
                            }
                            .disabled(viewModel.blocklist.isEmpty)

                            Button("Reveal Storage Folder") {
                                NSWorkspace.shared.open(viewModel.storage.baseDirectory)
                            }
                        }
                        .padding(8)
                    }
                }
                .padding(16)
            }
        }
        .frame(minWidth: 560, minHeight: 560)
        .onAppear {
            intervalMinutesText = "\(viewModel.settings.customIntervalMinutes)"
            apiKeyDraft = viewModel.settings.wallhavenAPIKey
            lightTagDraft = viewModel.settings.lightModePreset.tag
            darkTagDraft = viewModel.settings.darkModePreset.tag
        }
        .onDisappear {
            commitInterval()
            commitAppearanceTags()
            let trimmedKey = apiKeyDraft.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmedKey != viewModel.settings.wallhavenAPIKey {
                viewModel.updateSettings { $0.wallhavenAPIKey = trimmedKey }
            }
        }
    }

    private func commitInterval() {
        if let mins = Int(intervalMinutesText), mins > 0 {
            viewModel.updateSettings { $0.customIntervalMinutes = mins }
        }
    }

    private func commitAppearanceTags() {
        viewModel.updateSettings {
            $0.lightModePreset.tag = lightTagDraft
            $0.darkModePreset.tag = darkTagDraft
        }
    }
}
