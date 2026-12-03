import Foundation

/// Reads only non-secret UI state keys from `<userData>/config.json` to:
/// 1. Check whether a profile has completed its initial sign-in on disk.
/// 2. Warn when two or more profiles (including Default) appear signed into the same account.
///
/// Safety rule: Never reads, copies, logs, or persists tokens, cookies, or macOS Keychain items.
enum AccountConflictDetector {
    /// Non-secret subset of `<userData>/config.json` written by Claude Desktop.
    private struct ClaudePublicConfig: Decodable {
        struct BootSideSessions: Decodable {
            let accountUuid: String?
        }
        struct SSHTransportState: Decodable {
            let accountUuid: String?
        }

        let lastKnownAccountUuid: String?
        let windowSizeWasSignedIn: Bool?
        let bootSideSessions: BootSideSessions?
        let sshTransportFlagLastAnswer: SSHTransportState?

        var resolvedAccountUUID: String? {
            let candidates = [
                lastKnownAccountUuid,
                bootSideSessions?.accountUuid,
                sshTransportFlagLastAnswer?.accountUuid
            ]
            return candidates
                .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
                .first { !$0.isEmpty }
        }
    }

    struct AccountConflict: Identifiable, Equatable {
        var id: String { profileIDs.map(\.uuidString).sorted().joined(separator: ",") }
        let profileIDs: [UUID]
        let profileNames: [String]
    }

    /// Returns `true` if Claude Desktop's non-secret `config.json` indicates an account has signed in at least once.
    static func hasSignedInOnDisk(dataDirectoryURL: URL) -> Bool {
        guard let config = readPublicConfig(in: dataDirectoryURL) else {
            return false
        }
        if config.windowSizeWasSignedIn == true {
            return true
        }
        return config.resolvedAccountUUID != nil
    }

    /// Detects duplicate accounts across Default and custom profiles using:
    /// - Non-secret `accountUuid` in `<userData>/config.json` (automatic detection)
    /// - Optional user-entered `accountHint` labels (manual email/label fallback)
    static func detectConflicts(entries: [(profile: Profile, dataDirectoryURL: URL)]) -> [AccountConflict] {
        var groupsByKey: [String: [Profile]] = [:]

        for entry in entries {
            if let accountUUID = readPublicConfig(in: entry.dataDirectoryURL)?.resolvedAccountUUID {
                groupsByKey["uuid:\(accountUUID)", default: []].append(entry.profile)
            }

            let hint = entry.profile.accountHint
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased()
            if !hint.isEmpty {
                groupsByKey["hint:\(hint)", default: []].append(entry.profile)
            }
        }

        // Deduplicate groups that refer to the exact same set of profiles.
        var seenProfileSets = Set<String>()
        var results: [AccountConflict] = []

        for (_, matchedProfiles) in groupsByKey {
            var uniqueProfiles: [Profile] = []
            var seenIDs = Set<UUID>()
            for p in matchedProfiles where seenIDs.insert(p.id).inserted {
                uniqueProfiles.append(p)
            }
            guard uniqueProfiles.count >= 2 else { continue }

            let conflict = AccountConflict(
                profileIDs: uniqueProfiles.map(\.id),
                profileNames: uniqueProfiles.map(\.name)
            )
            if seenProfileSets.insert(conflict.id).inserted {
                results.append(conflict)
            }
        }

        return results.sorted { $0.profileNames.joined() < $1.profileNames.joined() }
    }

    private static func readPublicConfig(in dataDirectoryURL: URL) -> ClaudePublicConfig? {
        let configURL = dataDirectoryURL.appendingPathComponent("config.json", isDirectory: false)
        guard let data = try? Data(contentsOf: configURL) else {
            return nil
        }
        return try? JSONDecoder().decode(ClaudePublicConfig.self, from: data)
    }
}
