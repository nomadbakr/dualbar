import SwiftUI

/// Curated per-profile colour palette with WCAG AA+ contrast in both Light and Dark modes.
enum ProfileColour: String, CaseIterable, Codable, Identifiable {
    case terracotta
    case blue
    case teal
    case emerald
    case amber
    case rose
    case indigo
    case slate

    var id: String { rawValue }

    var label: String {
        switch self {
        case .terracotta: return "Coral"
        case .blue:       return "Blue"
        case .teal:       return "Teal"
        case .emerald:    return "Green"
        case .amber:      return "Amber"
        case .rose:       return "Rose"
        case .indigo:     return "Cobalt"
        case .slate:      return "Slate"
        }
    }

    /// Accessible foreground colour (>= 4.5:1 against the badge tint in both Light and Dark modes).
    func foreground(for scheme: ColorScheme) -> Color {
        switch (self, scheme) {
        case (.terracotta, .light): return Color(red: 0.66, green: 0.23, blue: 0.08)
        case (.terracotta, .dark):  return Color(red: 1.00, green: 0.64, blue: 0.48)

        case (.blue, .light):       return Color(red: 0.00, green: 0.34, blue: 0.72)
        case (.blue, .dark):        return Color(red: 0.46, green: 0.73, blue: 1.00)

        case (.teal, .light):       return Color(red: 0.00, green: 0.40, blue: 0.44)
        case (.teal, .dark):        return Color(red: 0.38, green: 0.86, blue: 0.89)

        case (.emerald, .light):    return Color(red: 0.07, green: 0.43, blue: 0.20)
        case (.emerald, .dark):     return Color(red: 0.44, green: 0.90, blue: 0.56)

        case (.amber, .light):      return Color(red: 0.54, green: 0.30, blue: 0.00)
        case (.amber, .dark):       return Color(red: 1.00, green: 0.80, blue: 0.36)

        case (.rose, .light):       return Color(red: 0.66, green: 0.10, blue: 0.30)
        case (.rose, .dark):        return Color(red: 1.00, green: 0.56, blue: 0.73)

        case (.indigo, .light):     return Color(red: 0.23, green: 0.22, blue: 0.64)
        case (.indigo, .dark):      return Color(red: 0.68, green: 0.69, blue: 1.00)

        case (.slate, .light):      return Color(red: 0.23, green: 0.26, blue: 0.30)
        case (.slate, .dark):       return Color(red: 0.79, green: 0.82, blue: 0.86)

        @unknown default:           return .primary
        }
    }

    /// Subtle tinted surface behind the profile icon/emoji.
    func background(for scheme: ColorScheme) -> Color {
        foreground(for: scheme).opacity(scheme == .dark ? 0.20 : 0.13)
    }

    /// Crisp 1pt border stroke for the badge swatch.
    func border(for scheme: ColorScheme) -> Color {
        foreground(for: scheme).opacity(scheme == .dark ? 0.38 : 0.28)
    }

    /// Solid swatch dot used in the colour picker.
    func swatch(for scheme: ColorScheme) -> Color {
        foreground(for: scheme)
    }
}

/// Curated SF Symbols offered alongside custom emoji input.
enum ProfileSymbolPreset: String, CaseIterable, Identifiable {
    case splitView = "square.split.2x1"
    case person = "person.fill"
    case briefcase = "briefcase.fill"
    case building = "building.2.fill"
    case hammer = "hammer.fill"
    case paintbrush = "paintbrush.fill"
    case terminal = "terminal.fill"
    case graduationcap = "graduationcap.fill"

    var id: String { rawValue }
}

/// Serializable global keyboard shortcut stored per profile in `profiles.json`.
struct KeyboardShortcutSpec: Codable, Equatable, Hashable {
    var keyCode: UInt32
    var carbonModifiers: UInt32
    var displayString: String
}

/// Icon representation for a profile: either an SF Symbol name or a short emoji/monogram.
struct ProfileIcon: Codable, Equatable, Hashable {
    enum Kind: String, Codable {
        case sfSymbol
        case emoji
    }

    var kind: Kind
    var value: String

    static func symbol(_ name: String) -> ProfileIcon {
        ProfileIcon(kind: .sfSymbol, value: name)
    }

    static func emoji(_ text: String) -> ProfileIcon {
        ProfileIcon(kind: .emoji, value: text)
    }
}

/// Represents either the built-in Default `Claude.app` data folder or a custom profile under `Claude-Profiles/`.
struct Profile: Identifiable, Codable, Equatable {
    static let defaultProfileID = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!

    var id: UUID
    var name: String
    /// Directory name inside `~/Library/Application Support/Claude-Profiles/`. `nil` for the built-in Default entry.
    var folderName: String?
    var colour: ProfileColour
    var icon: ProfileIcon
    /// Optional human-readable account label (e.g. "Personal Pro" or email) for clarity and duplicate checks.
    var accountHint: String
    var shortcut: KeyboardShortcutSpec?
    /// Tracks whether the user has completed or acknowledged first-time sign-in for this profile.
    var hasCompletedInitialSignIn: Bool

    var isDefault: Bool {
        id == Self.defaultProfileID || folderName == nil
    }

    /// Built-in entry representing standard `Claude.app` (`~/Library/Application Support/Claude`).
    static func makeBuiltInDefault() -> Profile {
        Profile(
            id: defaultProfileID,
            name: "Default",
            folderName: nil,
            colour: .slate,
            icon: .symbol("square.split.2x1"),
            accountHint: "",
            shortcut: nil,
            hasCompletedInitialSignIn: true
        )
    }
}

/// Top-level JSON document persisted at `~/Library/Application Support/Claude-Profiles/profiles.json`.
struct ProfilesDocument: Codable, Equatable {
    var schemaVersion: Int = 1
    var defaultProfile: Profile
    var profiles: [Profile]
}
