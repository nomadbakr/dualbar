import AppKit
import Foundation

/// Launches unmodified `Claude.app` instances, activates running windows, and coordinates
/// the solo first-sign-in workflow so `claude://` OAuth callbacks land in the intended window.
@MainActor
final class ClaudeLauncher: ObservableObject {
    enum LaunchDecision: Equatable {
        case launchedOrActivated
        case requiresFirstSignInPrompt(target: Profile, runningOthers: [Profile])
    }

    /// Profiles that were gracefully quit for a solo sign-in session and can be reopened in one click.
    @Published var suspendedProfileIDs: [UUID] = []
    @Published var activeSoloSignInProfileID: UUID?
    @Published var lastErrorMessage: String?

    private let store: ProfileStore
    private let monitor: ClaudeProcessMonitor

    init(store: ProfileStore, monitor: ClaudeProcessMonitor) {
        self.store = store
        self.monitor = monitor
    }

    /// Primary row click behaviour:
    /// - If already running: brings that exact `Claude.app` window to the front.
    /// - If not running and needs initial sign-in while other instances are open: requests confirmation.
    /// - Otherwise: launches immediately.
    func openOrActivate(_ profile: Profile) -> LaunchDecision {
        lastErrorMessage = nil
        monitor.refresh()

        let dataDir = store.dataDirectoryURL(for: profile)
        if let running = monitor.runningInstance(for: profile, dataDirectoryURL: dataDir) {
            bringToFront(pid: running.pid)
            return .launchedOrActivated
        }

        let signedInAlready = profile.isDefault
            || profile.hasCompletedInitialSignIn
            || AccountConflictDetector.hasSignedInOnDisk(dataDirectoryURL: dataDir)

        if signedInAlready && !profile.isDefault && !profile.hasCompletedInitialSignIn {
            store.markInitialSignInComplete(profileID: profile.id)
        }

        let otherRunningProfiles = runningProfiles(excluding: profile.id)
        if !signedInAlready && !otherRunningProfiles.isEmpty {
            return .requiresFirstSignInPrompt(target: profile, runningOthers: otherRunningProfiles)
        }

        launchNow(profile)
        return .launchedOrActivated
    }

    /// Launches a profile immediately via `/usr/bin/open -n -a "Claude"`, without checking first-sign-in prompts.
    func launchNow(_ profile: Profile) {
        lastErrorMessage = nil
        guard isClaudeAppInstalled() else {
            lastErrorMessage = "Claude.app was not found in /Applications or ~/Applications."
            return
        }

        do {
            let dataDir = try store.prepareDataDirectoryForLaunch(profile)
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
            if profile.isDefault {
                process.arguments = ["-n", "-a", "Claude"]
            } else {
                process.arguments = ["-n", "-a", "Claude", "--args", "--user-data-dir=\(dataDir.path)"]
            }
            try process.run()
            process.waitUntilExit()

            if process.terminationStatus != 0 {
                lastErrorMessage = "macOS could not launch Claude.app (exit code \(process.terminationStatus))."
                return
            }

            // Refresh shortly after LaunchServices starts the new process.
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 700_000_000)
                self.monitor.refresh()
            }
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    /// Brings a specific `Claude.app` instance (by PID) to the foreground using macOS 14+ cooperative activation.
    func bringToFront(pid: pid_t) {
        guard let app = NSRunningApplication(processIdentifier: pid), !app.isTerminated else {
            monitor.refresh()
            return
        }
        app.unhide()
        NSApp.yieldActivation(to: app)
        _ = app.activate(options: [.activateAllWindows])
    }

    /// Sends a graceful Cocoa quit (`Cmd+Q` equivalent) to a single profile's running instance.
    @discardableResult
    func quit(_ profile: Profile) -> Bool {
        let dataDir = store.dataDirectoryURL(for: profile)
        guard let running = monitor.runningInstance(for: profile, dataDirectoryURL: dataDir),
              let app = NSRunningApplication(processIdentifier: running.pid) else {
            return true
        }
        return app.terminate()
    }

    /// Gracefully quits all other running Claude instances, remembers them, and launches `target` solo for OAuth sign-in.
    func quitOthersAndLaunchSolo(_ target: Profile) async -> Bool {
        lastErrorMessage = nil
        monitor.refresh()

        let others = runningProfiles(excluding: target.id)
        let previouslyOpenIDs = others.map(\.id)

        for other in others {
            _ = quit(other)
        }

        // Wait up to 6 seconds for graceful termination (never force-kill user windows).
        let deadline = Date().addingTimeInterval(6.0)
        while Date() < deadline {
            monitor.refresh()
            if runningProfiles(excluding: target.id).isEmpty {
                break
            }
            try? await Task.sleep(nanoseconds: 150_000_000)
        }

        monitor.refresh()
        if !runningProfiles(excluding: target.id).isEmpty {
            lastErrorMessage = "Some Claude windows are still closing. Please close them and try again."
            return false
        }

        suspendedProfileIDs = previouslyOpenIDs
        activeSoloSignInProfileID = target.id

        let targetDir = store.dataDirectoryURL(for: target)
        if let existing = monitor.runningInstance(for: target, dataDirectoryURL: targetDir) {
            bringToFront(pid: existing.pid)
        } else {
            launchNow(target)
        }
        return true
    }

    /// Marks the solo sign-in profile as signed in and relaunches the previously open profiles.
    func finishSoloSignInAndReopenPrevious() async {
        if let soloID = activeSoloSignInProfileID {
            store.markInitialSignInComplete(profileID: soloID)
        }
        let idsToReopen = suspendedProfileIDs
        suspendedProfileIDs = []
        activeSoloSignInProfileID = nil

        let lookup = Dictionary(uniqueKeysWithValues: store.allEntries.map { ($0.id, $0) })
        for (index, id) in idsToReopen.enumerated() {
            guard let profile = lookup[id] else { continue }
            let dir = store.dataDirectoryURL(for: profile)
            if monitor.runningInstance(for: profile, dataDirectoryURL: dir) == nil {
                launchNow(profile)
                if index + 1 < idsToReopen.count {
                    try? await Task.sleep(nanoseconds: 800_000_000)
                }
            }
        }
    }

    func dismissSoloSignInBanner() {
        if let soloID = activeSoloSignInProfileID {
            let dir = store.allEntries.first(where: { $0.id == soloID }).map { store.dataDirectoryURL(for: $0) }
            if let dir, AccountConflictDetector.hasSignedInOnDisk(dataDirectoryURL: dir) {
                store.markInitialSignInComplete(profileID: soloID)
            }
        }
        suspendedProfileIDs = []
        activeSoloSignInProfileID = nil
    }

    func runningProfiles(excluding excludedID: UUID? = nil) -> [Profile] {
        store.allEntries.filter { entry in
            guard entry.id != excludedID else { return false }
            let dir = store.dataDirectoryURL(for: entry)
            return monitor.runningInstance(for: entry, dataDirectoryURL: dir) != nil
        }
    }

    func isClaudeAppInstalled() -> Bool {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: ClaudeProcessMonitor.claudeBundleIdentifier) {
            return FileManager.default.fileExists(atPath: url.path)
        }
        let candidates = [
            "/Applications/Claude.app",
            (NSHomeDirectory() as NSString).appendingPathComponent("Applications/Claude.app")
        ]
        return candidates.contains { FileManager.default.fileExists(atPath: $0) }
    }
}
