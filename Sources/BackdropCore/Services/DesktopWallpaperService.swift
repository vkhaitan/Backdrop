import Foundation
import AppKit

public enum DesktopWallpaperError: LocalizedError {
    case fileMissing(URL)
    case noScreensAvailable
    case workspaceFailed(String)

    public var errorDescription: String? {
        switch self {
        case .fileMissing(let url):
            return "Wallpaper image file not found at \(url.path)."
        case .noScreensAvailable:
            return "No active displays found."
        case .workspaceFailed(let message):
            return "Failed to set desktop wallpaper: \(message)"
        }
    }
}

public final class DesktopWallpaperService {
    public init() {}

    @MainActor
    public func applyWallpaper(fileURL: URL, scaling: WallpaperScalingMode) throws {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            throw DesktopWallpaperError.fileMissing(fileURL)
        }

        let screens = NSScreen.screens
        guard !screens.isEmpty else {
            throw DesktopWallpaperError.noScreensAvailable
        }

        let options = scaling.workspaceOptions
        for screen in screens {
            do {
                try NSWorkspace.shared.setDesktopImageURL(fileURL, for: screen, options: options)
            } catch {
                throw DesktopWallpaperError.workspaceFailed(error.localizedDescription)
            }
        }
    }

    @MainActor
    public func currentMainDisplayPixelSize() -> (width: Int, height: Int) {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else {
            return (1920, 1080)
        }
        let scale = screen.backingScaleFactor
        let width = Int((screen.frame.width * scale).rounded())
        let height = Int((screen.frame.height * scale).rounded())
        return (max(1, width), max(1, height))
    }
}
