import Foundation

public enum SortOption: String, CaseIterable, Codable, Identifiable, Sendable {
    case relevance
    case dateAdded = "date_added"
    case views
    case favorites
    case toplist
    case random

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .relevance: return "Relevance"
        case .dateAdded: return "Date Added"
        case .views: return "Views"
        case .favorites: return "Favorites"
        case .toplist: return "Toplist"
        case .random: return "Random"
        }
    }
}

public enum SortOrder: String, CaseIterable, Codable, Identifiable, Sendable {
    case desc
    case asc

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .desc: return "Descending"
        case .asc: return "Ascending"
        }
    }
}

public enum ResolutionMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case any
    case atLeast
    case exact

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .any: return "Any"
        case .atLeast: return "At least (≥)"
        case .exact: return "Exact (=)"
        }
    }
}

public enum AspectRatioOption: String, CaseIterable, Codable, Identifiable, Sendable {
    case any = ""
    case r16x9 = "16x9"
    case r16x10 = "16x10"
    case r21x9 = "21x9"
    case r32x9 = "32x9"
    case r4x3 = "4x3"
    case r5x4 = "5x4"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .any: return "Any Ratio"
        case .r16x9: return "16:9"
        case .r16x10: return "16:10"
        case .r21x9: return "21:9 (Ultrawide)"
        case .r32x9: return "32:9 (Super Ultrawide)"
        case .r4x3: return "4:3"
        case .r5x4: return "5:4"
        }
    }
}

public struct CategoryFilter: Codable, Equatable, Sendable {
    public var general: Bool
    public var anime: Bool
    public var people: Bool

    public init(general: Bool = true, anime: Bool = true, people: Bool = false) {
        self.general = general
        self.anime = anime
        self.people = people
    }

    public var bitString: String {
        "\(general ? "1" : "0")\(anime ? "1" : "0")\(people ? "1" : "0")"
    }
}

public struct PurityFilter: Codable, Equatable, Sendable {
    public var sfw: Bool
    public var sketchy: Bool
    public var nsfw: Bool

    public init(sfw: Bool = true, sketchy: Bool = false, nsfw: Bool = false) {
        self.sfw = sfw
        self.sketchy = sketchy
        self.nsfw = nsfw
    }

    public func bitString(hasAPIKey: Bool) -> String {
        let allowNSFW = hasAPIKey && nsfw
        return "\(sfw ? "1" : "0")\(sketchy ? "1" : "0")\(allowNSFW ? "1" : "0")"
    }
}

public struct ResolutionPreset: Identifiable, Equatable, Sendable {
    public let width: Int
    public let height: Int
    public let label: String

    public var id: String { "\(width)x\(height)" }
    public var dimensionString: String { "\(width)x\(height)" }

    public init(width: Int, height: Int, label: String? = nil) {
        self.width = width
        self.height = height
        self.label = label ?? "\(width)×\(height)"
    }

    public static let common: [ResolutionPreset] = [
        ResolutionPreset(width: 1920, height: 1080, label: "1080p (1920×1080)"),
        ResolutionPreset(width: 2560, height: 1440, label: "1440p (2560×1440)"),
        ResolutionPreset(width: 3840, height: 2160, label: "4K UHD (3840×2160)"),
        ResolutionPreset(width: 5120, height: 2880, label: "5K Retina (5120×2880)")
    ]
}

public struct SearchQuery: Codable, Equatable, Sendable {
    public var keywords: String
    public var sorting: SortOption
    public var order: SortOrder
    public var categories: CategoryFilter
    public var purity: PurityFilter
    public var resolutionMode: ResolutionMode
    public var width: Int
    public var height: Int
    public var aspectRatio: AspectRatioOption
    public var colorHex: String?

    public init(
        keywords: String = "",
        sorting: SortOption = .toplist,
        order: SortOrder = .desc,
        categories: CategoryFilter = CategoryFilter(),
        purity: PurityFilter = PurityFilter(),
        resolutionMode: ResolutionMode = .atLeast,
        width: Int = 1920,
        height: Int = 1080,
        aspectRatio: AspectRatioOption = .any,
        colorHex: String? = nil
    ) {
        self.keywords = keywords
        self.sorting = sorting
        self.order = order
        self.categories = categories
        self.purity = purity
        self.resolutionMode = resolutionMode
        self.width = width
        self.height = height
        self.aspectRatio = aspectRatio
        self.colorHex = colorHex
    }

    /// Wallhaven-supported color palette hex codes (without '#').
    public static let swatchPalette: [String] = [
        "660000", "990000", "cc0000", "cc3333", "ea4c88", "993399",
        "663399", "333399", "0066cc", "0099cc", "66cccc", "77cc33",
        "669900", "336600", "666600", "999900", "cccc33", "ffff00",
        "ffcc33", "ff9900", "ff6600", "cc6633", "996633", "663300",
        "000000", "999999", "cccccc", "ffffff", "424153"
    ]
}
