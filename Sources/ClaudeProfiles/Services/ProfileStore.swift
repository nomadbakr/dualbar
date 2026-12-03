import Foundation

/// Persists profile metadata to `~/Library/Application Support/Claude-Profiles/profiles.json`
/// and manages profile data directories on disk.
@MainActor
final class ProfileStore: ObservableObject {
    @Published private(set) var defaultProfile: Profile
    @Published private(set) var profiles: [Profile]

    let profilesRootURL: URL
    let defaultClaudeDataURL: URL
    let settingsFileURL: URL

    private let fileManager: FileManager

    init(
        profilesRootURL: URL? = nil,
        defaultClaudeDataURL: URL? = nil,
        fileManager: FileManager = .default
    ) {
        self.fileManager = fileManager

        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support", isDirectory: true)

        self.profilesRootURL = profilesRootURL
            ?? appSupport.appendingPathComponent("Claude-Profiles", isDirectory: true)
        self.defaultClaudeDataURL = defaultClaudeDataURL
            ?? appSupport.appendingPathComponent("Claude", isDirectory: true)
        self.settingsFileURL = self.profilesRootURL.appendingPathComponent("profiles.json", isDirectory: false)

        self.defaultProfile = Profile.makeBuiltInDefault()
        self.profiles = []

        ensureRootDirectory()
        loadAndDiscoverExistingFolders()
    }

    /// All entries shown in the menu: built-in Default first, followed by custom profiles.
    var allEntries: [Profile] {
        [defaultProfile] + profiles
    }

    /// Returns the on-disk data directory URL for a profile (`Claude/` for Default, `Claude-Profiles/<folder>` otherwise).
    func dataDirectoryURL(for profile: Profile) -> URL {
        guard let folder = profile.folderName, !profile.isDefault else {
            return defaultClaudeDataURL
        }
        return profilesRootURL.appendingPathComponent(folder, isDirectory: true)
    }

    /// Creates a new custom profile, prepares its `0700` directory, and saves `profiles.json`.
    @discardableResult
    func addProfile(
        name: String,
        colour: ProfileColour,
        icon: ProfileIcon,
        accountHint: String = "",
        shortcut: KeyboardShortcutSpec? = nil
    ) throws -> Profile {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            throw ProfileStoreError.emptyName
        }

        let folderName = uniqueFolderSlug(from: trimmedName)
        let folderURL = profilesRootURL.appendingPathComponent(folderName, isDirectory: true)
        try createProtectedDirectory(at: folderURL)

        let created = Profile(
            id: UUID(),
            name: trimmedName,
            folderName: folderName,
            colour: colour,
            icon: icon,
            accountHint: accountHint.trimmingCharacters(in: .whitespacesAndNewlines),
            shortcut: shortcut,
            hasCompletedInitialSignIn: false
        )
        profiles.append(created)
        try save()
        return created
    }

    /// Updates display properties, account hint, or shortcut for Default or a custom profile.
    /// Existing `folderName` on disk is intentionally kept stable so Electron internal paths never break.
    func updateProfile(_ updated: Profile) throws {
        let trimmedName = updated.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            throw ProfileStoreError.emptyName
        }

        if updated.isDefault {
            var copy = updated
            copy.id = Profile.defaultProfileID
            copy.name = "Default"
            copy.folderName = nil
            copy.accountHint = updated.accountHint.trimmingCharacters(in: .whitespacesAndNewlines)
            copy.hasCompletedInitialSignIn = true
            defaultProfile = copy
            try save()
            return
        }

        guard let idx = profiles.firstIndex(where: { $0.id == updated.id }) else {
            throw ProfileStoreError.profileNotFound
        }
        var copy = updated
        copy.name = trimmedName
        copy.folderName = profiles[idx].folderName
        copy.accountHint = updated.accountHint.trimmingCharacters(in: .whitespacesAndNewlines)
        profiles[idx] = copy
        try save()
    }

    /// Marks a profile's initial sign-in flag as completed.
    func markInitialSignInComplete(profileID: UUID) {
        guard let idx = profiles.firstIndex(where: { $0.id == profileID }) else { return }
        guard !profiles[idx].hasCompletedInitialSignIn else { return }
        profiles[idx].hasCompletedInitialSignIn = true
        try? save()
    }

    /// Deletes a custom profile and moves its local data directory to the macOS Trash.
    func deleteProfile(_ profile: Profile) throws {
        guard !profile.isDefault else {
            throw ProfileStoreError.cannotDeleteDefault
        }
        guard let idx = profiles.firstIndex(where: { $0.id == profile.id }) else {
            throw ProfileStoreError.profileNotFound
        }

        let dirURL = dataDirectoryURL(for: profile)
        if fileManager.fileExists(atPath: dirURL.path) {
            try fileManager.trashItem(at: dirURL, resultingItemURL: nil)
        }

        profiles.remove(at: idx)
        try save()
    }

    /// Ensures a custom profile's folder exists with `0700` owner-only permissions right before launch.
    func prepareDataDirectoryForLaunch(_ profile: Profile) throws -> URL {
        let url = dataDirectoryURL(for: profile)
        if !profile.isDefault {
            try createProtectedDirectory(at: url)
        }
        return url
    }

    // MARK: - Persistence & Folder Discovery

    private func ensureRootDirectory() {
        try? createProtectedDirectory(at: profilesRootURL)
    }

    private func createProtectedDirectory(at url: URL) throws {
        try fileManager.createDirectory(
            at: url,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700]
        )
        try? fileManager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: url.path)
    }

    func loadAndDiscoverExistingFolders() {
        if fileManager.fileExists(atPath: settingsFileURL.path),
           let data = try? Data(contentsOf: settingsFileURL),
           let decoded = try? JSONDecoder().decode(ProfilesDocument.self, from: data) {
            var loadedDefault = decoded.defaultProfile
            loadedDefault.id = Profile.defaultProfileID
            loadedDefault.name = "Default"
            loadedDefault.folderName = nil
            loadedDefault.hasCompletedInitialSignIn = true
            self.defaultProfile = loadedDefault
            self.profiles = decoded.profiles.filter { !$0.isDefault && $0.folderName != nil }
        }

        // Automatically adopt any existing profile directories in Claude-Profiles/ (such as Phase 1 test-a/test-b).
        let knownFolders = Set(profiles.compactMap(\.folderName))
        let palette: [ProfileColour] = [.blue, .teal, .emerald, .amber, .rose, .indigo, .slate]
        let symbols: [String] = ["person.fill", "briefcase.fill", "building.2.fill", "hammer.fill", "terminal.fill"]

        if let items = try? fileManager.contentsOfDirectory(
            at: profilesRootURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) {
            var didImport = false
            let sortedItems = items.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
            for itemURL in sortedItems {
                let isDir = (try? itemURL.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
                let folderName = itemURL.lastPathComponent
                guard isDir, !knownFolders.contains(folderName) else { continue }

                let index = profiles.count
                let adopted = Profile(
                    id: UUID(),
                    name: folderName,
                    folderName: folderName,
                    colour: palette[index % palette.count],
                    icon: .symbol(symbols[index % symbols.count]),
                    accountHint: "",
                    shortcut: nil,
                    hasCompletedInitialSignIn: false
                )
                profiles.append(adopted)
                didImport = true
            }
            if didImport || !fileManager.fileExists(atPath: settingsFileURL.path) {
                try? save()
            }
        }
    }

    func save() throws {
        ensureRootDirectory()
        let document = ProfilesDocument(
            schemaVersion: 1,
            defaultProfile: defaultProfile,
            profiles: profiles
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(document)
        try data.write(to: settingsFileURL, options: [.atomic])
    }

    /// Converts a human-readable profile name into a safe, non-colliding directory slug.
    func uniqueFolderSlug(from displayName: String) -> String {
        let lowered = displayName.lowercased()
        let cleanedScalars = lowered.unicodeScalars.map { scalar -> Character in
            if CharacterSet.alphanumerics.contains(scalar) {
                return Character(scalar)
            }
            return "-"
        }
        let collapsed = String(cleanedScalars)
            .split(separator: "-", omittingEmptySubsequences: true)
            .joined(separator: "-")

        let base = collapsed.isEmpty ? "profile" : String(collapsed.prefix(40))
        let safeBase = (base == "profiles.json" || base == "default") ? "\(base)-profile" : base

        let existingFolders = Set(profiles.compactMap(\.folderName))
        var candidate = safeBase
        var counter = 2
        while existingFolders.contains(candidate)
            || fileManager.fileExists(atPath: profilesRootURL.appendingPathComponent(candidate).path) {
            candidate = "\(safeBase)-\(counter)"
            counter += 1
        }
        return candidate
    }
}

enum ProfileStoreError: LocalizedError {
    case emptyName
    case profileNotFound
    case cannotDeleteDefault

    var errorDescription: String? {
        switch self {
        case .emptyName:
            return "Profile name cannot be empty."
        case .profileNotFound:
            return "Could not find the selected profile."
        case .cannotDeleteDefault:
            return "The built-in Default entry cannot be deleted."
        }
    }
}
