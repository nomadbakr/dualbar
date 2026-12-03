import AppKit
import Combine
import Foundation

/// Central @MainActor coordinator connecting storage, process monitoring, launching,
/// duplicate-account warnings, global shortcuts, and popover navigation state.
@MainActor
final class AppController: ObservableObject {
    enum ActiveRoute: Equatable {
        case list
        case addProfile
        case editProfile(Profile)
        case firstSignIn(target: Profile, runningOthers: [Profile])
        case confirmDelete(Profile)
    }

    let store: ProfileStore
    let monitor: ClaudeProcessMonitor
    let launcher: ClaudeLauncher
    let hotKeys: HotKeyManager
    let loginItem: LoginItemManager

    @Published var route: ActiveRoute = .list
    @Published private(set) var accountConflicts: [AccountConflictDetector.AccountConflict] = []
    @Published var bannerError: String?
    @Published var isBusyWithSoloSignIn: Bool = false

    private var cancellables: Set<AnyCancellable> = []

    init(
        store: ProfileStore? = nil,
        monitor: ClaudeProcessMonitor? = nil
    ) {
        let resolvedStore = store ?? ProfileStore()
        let resolvedMonitor = monitor ?? ClaudeProcessMonitor()
        let resolvedLauncher = ClaudeLauncher(store: resolvedStore, monitor: resolvedMonitor)
        let resolvedHotKeys = HotKeyManager()
        let resolvedLoginItem = LoginItemManager()

        self.store = resolvedStore
        self.monitor = resolvedMonitor
        self.launcher = resolvedLauncher
        self.hotKeys = resolvedHotKeys
        self.loginItem = resolvedLoginItem

        bindUpdates()
        syncAll()
    }

    // MARK: - Derived Helpers

    var allEntries: [Profile] {
        store.allEntries
    }

    func isRunning(_ profile: Profile) -> Bool {
        let dir = store.dataDirectoryURL(for: profile)
        return monitor.runningInstance(for: profile, dataDirectoryURL: dir) != nil
    }

    func isActiveWindow(_ profile: Profile) -> Bool {
        let dir = store.dataDirectoryURL(for: profile)
        return monitor.runningInstance(for: profile, dataDirectoryURL: dir)?.isActive == true
    }

    func needsInitialSignIn(_ profile: Profile) -> Bool {
        guard !profile.isDefault else { return false }
        if profile.hasCompletedInitialSignIn { return false }
        let dir = store.dataDirectoryURL(for: profile)
        return !AccountConflictDetector.hasSignedInOnDisk(dataDirectoryURL: dir)
    }

    func hasDuplicateAccountConflict(_ profile: Profile) -> Bool {
        accountConflicts.contains { $0.profileIDs.contains(profile.id) }
    }

    // MARK: - User Actions

    func handlePrimaryClick(_ profile: Profile, dismissPopover: (() -> Void)? = nil) {
        bannerError = nil
        switch launcher.openOrActivate(profile) {
        case .launchedOrActivated:
            refreshConflicts()
            dismissPopover?()
        case .requiresFirstSignInPrompt(let target, let others):
            route = .firstSignIn(target: target, runningOthers: others)
        }
    }

    func startSoloSignInFlow(for profile: Profile) {
        bannerError = nil
        monitor.refresh()
        let others = launcher.runningProfiles(excluding: profile.id)
        if others.isEmpty {
            launcher.launchNow(profile)
            closeActivePopoverWindow()
        } else {
            route = .firstSignIn(target: profile, runningOthers: others)
        }
    }

    func confirmQuitOthersAndSignIn(_ target: Profile) {
        isBusyWithSoloSignIn = true
        Task { @MainActor in
            let ok = await launcher.quitOthersAndLaunchSolo(target)
            isBusyWithSoloSignIn = false
            if ok {
                route = .list
                refreshConflicts()
                closeActivePopoverWindow()
            } else {
                bannerError = launcher.lastErrorMessage
            }
        }
    }

    func launchAnywayWithoutQuitting(_ target: Profile) {
        route = .list
        launcher.launchNow(target)
        refreshConflicts()
        closeActivePopoverWindow()
    }

    func finishSoloSignInAndReopen() {
        Task { @MainActor in
            await launcher.finishSoloSignInAndReopenPrevious()
            refreshConflicts()
        }
    }

    func confirmDeleteProfile(_ profile: Profile) {
        bannerError = nil
        Task { @MainActor in
            if isRunning(profile) {
                _ = launcher.quit(profile)
                // Wait briefly so Electron releases file locks before moving folder to Trash.
                let deadline = Date().addingTimeInterval(4.0)
                while Date() < deadline {
                    monitor.refresh()
                    if !isRunning(profile) { break }
                    try? await Task.sleep(nanoseconds: 150_000_000)
                }
            }

            do {
                try store.deleteProfile(profile)
                route = .list
                syncAll()
            } catch {
                bannerError = "Could not move profile folder to Trash: \(error.localizedDescription)"
                route = .list
            }
        }
    }

    func revealDataFolder(for profile: Profile) {
        let dir = store.dataDirectoryURL(for: profile)
        if !profile.isDefault {
            _ = try? store.prepareDataDirectoryForLaunch(profile)
        }
        NSWorkspace.shared.activateFileViewerSelecting([dir])
    }

    func revealProfilesRootFolder() {
        NSWorkspace.shared.open(store.profilesRootURL)
    }

    func refreshAll() {
        monitor.refresh()
        loginItem.refresh()
        refreshConflicts()
    }

    func syncAll() {
        hotKeys.syncShortcuts(for: store.allEntries)
        refreshConflicts()
    }

    func refreshConflicts() {
        let entries = store.allEntries.map { ($0, store.dataDirectoryURL(for: $0)) }
        accountConflicts = AccountConflictDetector.detectConflicts(entries: entries)

        // Opportunistically mark profiles whose config.json now proves initial sign-in succeeded.
        for profile in store.profiles where !profile.hasCompletedInitialSignIn {
            let dir = store.dataDirectoryURL(for: profile)
            if AccountConflictDetector.hasSignedInOnDisk(dataDirectoryURL: dir) {
                store.markInitialSignInComplete(profileID: profile.id)
            }
        }
    }

    // MARK: - Wiring

    private func bindUpdates() {
        // Forward child ObservableObject changes so SwiftUI views stay reactive.
        store.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)

        monitor.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)

        launcher.objectWillChange
            .sink { [weak self] _ in
                self?.bannerError = self?.launcher.lastErrorMessage
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)

        loginItem.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)

        monitor.onStateChanged = { [weak self] in
            self?.refreshConflicts()
        }

        hotKeys.onHotKeyTriggered = { [weak self] profileID in
            guard let self,
                  let profile = self.store.allEntries.first(where: { $0.id == profileID }) else {
                return
            }
            switch self.launcher.openOrActivate(profile) {
            case .launchedOrActivated:
                self.refreshConflicts()
            case .requiresFirstSignInPrompt(let target, let others):
                self.presentBackgroundHotKeySignInAlert(target: target, runningOthers: others)
            }
        }
    }

    private func presentBackgroundHotKeySignInAlert(target: Profile, runningOthers: [Profile]) {
        NSApp.activate(ignoringOtherApps: true)
        let names = runningOthers.map(\.name).joined(separator: ", ")
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "First-time sign-in for “\(target.name)”"
        alert.informativeText = "\(names) \(runningOthers.count == 1 ? "is" : "are") currently open. Quit other instances temporarily so the browser sign-in callback lands in the right window?"
        alert.addButton(withTitle: "Quit Others & Sign In")
        alert.addButton(withTitle: "Launch Anyway")
        alert.addButton(withTitle: "Cancel")

        let response = alert.runModal()
        switch response {
        case .alertFirstButtonReturn:
            confirmQuitOthersAndSignIn(target)
        case .alertSecondButtonReturn:
            launcher.launchNow(target)
        default:
            break
        }
    }

    private func closeActivePopoverWindow() {
        if let window = NSApp.keyWindow, window.level != .normal || window.styleMask.contains(.borderless) {
            window.orderOut(nil)
        } else {
            NSApp.keyWindow?.orderOut(nil)
        }
    }
}
