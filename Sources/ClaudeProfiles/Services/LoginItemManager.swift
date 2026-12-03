import Foundation
import ServiceManagement

/// Manages native macOS 14+ Launch at Login registration via `SMAppService.mainApp`.
@MainActor
final class LoginItemManager: ObservableObject {
    @Published private(set) var isEnabled: Bool = false
    @Published var statusNote: String?

    var isRunningFromAppBundle: Bool {
        Bundle.main.bundleURL.pathExtension == "app"
    }

    init() {
        refresh()
    }

    func refresh() {
        guard isRunningFromAppBundle else {
            isEnabled = false
            return
        }
        let status = SMAppService.mainApp.status
        isEnabled = (status == .enabled || status == .requiresApproval)
        if status == .requiresApproval {
            statusNote = "Approve Claude Profiles in System Settings > General > Login Items."
        } else {
            statusNote = nil
        }
    }

    func setEnabled(_ enabled: Bool) {
        guard isRunningFromAppBundle else {
            statusNote = "Build and launch 'Claude Profiles.app' to enable Launch at Login."
            isEnabled = false
            return
        }

        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            refresh()
        } catch {
            refresh()
            statusNote = "Could not update Login Item: \(error.localizedDescription)"
        }
    }
}
