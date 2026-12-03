import Foundation

/// Lightweight built-in verification suite (`--self-test`) so automated checks run cleanly
/// on Apple Command Line Tools without requiring full Xcode / XCTest.
enum SelfTests {
    private struct Failure: Error, CustomStringConvertible {
        let description: String
    }

    private static func expect(_ condition: @autoclosure () -> Bool, _ message: String) throws {
        if !condition() {
            throw Failure(description: message)
        }
    }

    @MainActor
    static func runAll() -> Int32 {
        do {
            try testHelperProcessExclusion()
            try testDefaultAndCustomClassification()
            try testDuplicateAccountDetection()
            try testProfileStorePersistenceAndRename()
            print("PASS: All 4 ClaudeProfiles self-test suites succeeded.")
            return 0
        } catch {
            fputs("FAIL: \(error)\n", stderr)
            return 1
        }
    }

    private static func testHelperProcessExclusion() throws {
        let chromeHelper = ClaudeProcessMonitor.classifyInstance(
            executablePath: "/Applications/Claude.app/Contents/Helpers/chrome-native-host",
            arguments: ["/Applications/Claude.app/Contents/Helpers/chrome-native-host", "chrome-extension://abc"]
        )
        try expect(chromeHelper == nil, "chrome-native-host must be excluded")

        let rendererHelper = ClaudeProcessMonitor.classifyInstance(
            executablePath: "/Applications/Claude.app/Contents/Frameworks/Claude Helper (Renderer).app/Contents/MacOS/Claude Helper (Renderer)",
            arguments: [
                "/Applications/Claude.app/Contents/Frameworks/Claude Helper (Renderer).app/Contents/MacOS/Claude Helper (Renderer)",
                "--type=renderer"
            ]
        )
        try expect(rendererHelper == nil, "Electron renderer helper must be excluded")

        let utilityChild = ClaudeProcessMonitor.classifyInstance(
            executablePath: "/Applications/Claude.app/Contents/MacOS/Claude",
            arguments: ["/Applications/Claude.app/Contents/MacOS/Claude", "--type=utility"]
        )
        try expect(utilityChild == nil, "--type=utility child must be excluded")
    }

    private static func testDefaultAndCustomClassification() throws {
        let defaultTarget = ClaudeProcessMonitor.classifyInstance(
            executablePath: "/Applications/Claude.app/Contents/MacOS/Claude",
            arguments: ["/Applications/Claude.app/Contents/MacOS/Claude"]
        )
        try expect(defaultTarget == .defaultClaude, "Expected .defaultClaude when no --user-data-dir is passed")

        let customTarget = ClaudeProcessMonitor.classifyInstance(
            executablePath: "/Applications/Claude.app/Contents/MacOS/Claude",
            arguments: [
                "/Applications/Claude.app/Contents/MacOS/Claude",
                "--user-data-dir=/Users/example/Library/Application Support/Claude-Profiles/work/"
            ]
        )
        try expect(
            customTarget == .customDataDir("/Users/example/Library/Application Support/Claude-Profiles/work"),
            "Expected normalized custom data dir path"
        )
    }

    private static func testDuplicateAccountDetection() throws {
        let tempRoot = URL(fileURLWithPath: "/tmp")
            .appendingPathComponent("claude-profiles-selftest-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempRoot, withIntermediateDirectories: true)

        let defaultDir = tempRoot.appendingPathComponent("DefaultClaude", isDirectory: true)
        let workDir = tempRoot.appendingPathComponent("work", isDirectory: true)
        let personalDir = tempRoot.appendingPathComponent("personal", isDirectory: true)
        try FileManager.default.createDirectory(at: defaultDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: workDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: personalDir, withIntermediateDirectories: true)

        let sharedJSON = #"{"lastKnownAccountUuid":"11111111-2222-3333-4444-555555555555","windowSizeWasSignedIn":true}"#
        let distinctJSON = #"{"lastKnownAccountUuid":"99999999-8888-7777-6666-555555555555","windowSizeWasSignedIn":true}"#
        try Data(sharedJSON.utf8).write(to: defaultDir.appendingPathComponent("config.json"))
        try Data(sharedJSON.utf8).write(to: workDir.appendingPathComponent("config.json"))
        try Data(distinctJSON.utf8).write(to: personalDir.appendingPathComponent("config.json"))

        let defaultProfile = Profile.makeBuiltInDefault()
        let workProfile = Profile(
            id: UUID(), name: "Work", folderName: "work",
            colour: .blue, icon: .symbol("briefcase.fill"),
            accountHint: "", shortcut: nil, hasCompletedInitialSignIn: true
        )
        let personalProfile = Profile(
            id: UUID(), name: "Personal", folderName: "personal",
            colour: .teal, icon: .symbol("person.fill"),
            accountHint: "", shortcut: nil, hasCompletedInitialSignIn: true
        )

        try expect(AccountConflictDetector.hasSignedInOnDisk(dataDirectoryURL: workDir), "Expected signed-in state from config.json")
        let conflicts = AccountConflictDetector.detectConflicts(entries: [
            (defaultProfile, defaultDir),
            (workProfile, workDir),
            (personalProfile, personalDir)
        ])
        try expect(conflicts.count == 1, "Expected exactly 1 duplicate-account conflict")
        try expect(conflicts.first?.profileNames == ["Default", "Work"], "Expected Default and Work to collide")
    }

    @MainActor
    private static func testProfileStorePersistenceAndRename() throws {
        let tempRoot = URL(fileURLWithPath: "/tmp")
            .appendingPathComponent("claude-profiles-store-\(UUID().uuidString)", isDirectory: true)
        let profilesDir = tempRoot.appendingPathComponent("Claude-Profiles", isDirectory: true)
        let defaultDir = tempRoot.appendingPathComponent("Claude", isDirectory: true)
        try FileManager.default.createDirectory(
            at: profilesDir.appendingPathComponent("test-a", isDirectory: true),
            withIntermediateDirectories: true
        )

        let store = ProfileStore(profilesRootURL: profilesDir, defaultClaudeDataURL: defaultDir)
        try expect(store.profiles.map(\.folderName) == ["test-a"], "Expected pre-existing test-a folder to be adopted")

        var renamed = store.profiles[0]
        renamed.name = "Personal Pro"
        try store.updateProfile(renamed)
        try expect(store.profiles[0].name == "Personal Pro", "Expected display name to update")
        try expect(store.profiles[0].folderName == "test-a", "Expected on-disk folderName to stay stable")

        let added = try store.addProfile(name: "Work Account", colour: .emerald, icon: .emoji("💼"))
        try expect(added.folderName == "work-account", "Expected clean kebab-case folder slug")

        let reloaded = ProfileStore(profilesRootURL: profilesDir, defaultClaudeDataURL: defaultDir)
        try expect(reloaded.profiles.map(\.name) == ["Personal Pro", "Work Account"], "Expected profiles.json round-trip")
    }
}
