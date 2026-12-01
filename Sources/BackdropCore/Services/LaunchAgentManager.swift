import Foundation

/// Manages a macOS 12-compatible LaunchAgent plist in ~/Library/LaunchAgents/.
public final class LaunchAgentManager {
    public static let bundleIdentifier = "com.backdrop.app"

    private let fileManager = FileManager.default

    public var launchAgentURL: URL {
        let home = URL(fileURLWithPath: NSHomeDirectory())
        return home
            .appendingPathComponent("Library/LaunchAgents", isDirectory: true)
            .appendingPathComponent("\(Self.bundleIdentifier).plist")
    }

    public init() {}

    public func isEnabled() -> Bool {
        fileManager.fileExists(atPath: launchAgentURL.path)
    }

    public func setEnabled(_ enabled: Bool) throws {
        if enabled {
            try install()
        } else {
            try remove()
        }
    }

    public func refreshIfEnabled() {
        if isEnabled() {
            try? install()
        }
    }

    private func install() throws {
        let dir = launchAgentURL.deletingLastPathComponent()
        try fileManager.createDirectory(at: dir, withIntermediateDirectories: true)

        let executablePath = Bundle.main.executablePath ?? ProcessInfo.processInfo.arguments.first ?? "/Applications/Backdrop.app/Contents/MacOS/Backdrop"

        let plist: [String: Any] = [
            "Label": Self.bundleIdentifier,
            "ProgramArguments": [executablePath, "--background"],
            "RunAtLoad": true,
            "KeepAlive": false
        ]

        let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        try data.write(to: launchAgentURL, options: .atomic)
    }

    private func remove() throws {
        if fileManager.fileExists(atPath: launchAgentURL.path) {
            try fileManager.removeItem(at: launchAgentURL)
        }
    }
}
