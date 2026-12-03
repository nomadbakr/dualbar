import AppKit
import Darwin
import Foundation

/// Tracks running `Claude.app` instances and maps each PID to either Default or a custom `--user-data-dir`.
///
/// Strictly excludes helpers such as:
/// - `Claude.app/Contents/Helpers/chrome-native-host`
/// - `Claude.app/Contents/Frameworks/Claude Helper*.app`
/// - Any Electron subprocess invoked with `--type=...`
@MainActor
final class ClaudeProcessMonitor: ObservableObject {
    enum InstanceTarget: Equatable, Hashable {
        case defaultClaude
        case customDataDir(String) // Standardized absolute path
    }

    struct RunningInstance: Equatable {
        let pid: pid_t
        let target: InstanceTarget
        let isActive: Bool
    }

    nonisolated static let claudeBundleIdentifier = "com.anthropic.claudefordesktop"
    nonisolated static let mainExecutableSuffix = "/Claude.app/Contents/MacOS/Claude"

    @Published private(set) var runningByTarget: [InstanceTarget: RunningInstance] = [:]

    private var workspaceObservers: [NSObjectProtocol] = []
    private var pollTimer: Timer?
    var onStateChanged: (() -> Void)?

    init() {
        startMonitoring()
        refresh()
    }

    func runningInstance(for profile: Profile, dataDirectoryURL: URL) -> RunningInstance? {
        let target = Self.target(for: profile, dataDirectoryURL: dataDirectoryURL)
        return runningByTarget[target]
    }

    var totalRunningCount: Int {
        runningByTarget.count
    }

    static func target(for profile: Profile, dataDirectoryURL: URL) -> InstanceTarget {
        if profile.isDefault {
            return .defaultClaude
        }
        let normalized = dataDirectoryURL.standardizedFileURL.path
        return .customDataDir(normalized)
    }

    /// Refreshes the map of currently running `Claude.app` main instances.
    func refresh() {
        var updated: [InstanceTarget: RunningInstance] = [:]

        for app in NSWorkspace.shared.runningApplications {
            guard !app.isTerminated else { continue }
            // Exclude background/CLI helpers that do not run as regular GUI apps.
            guard app.activationPolicy == .regular else { continue }

            let execPath = app.executableURL?.path ?? ""
            let bundleMatches = app.bundleIdentifier == Self.claudeBundleIdentifier
            guard bundleMatches || execPath.hasSuffix(Self.mainExecutableSuffix) else {
                continue
            }

            let pid = app.processIdentifier
            let argv = Self.arguments(forPID: pid) ?? (execPath.isEmpty ? [] : [execPath])
            let resolvedExecPath = execPath.isEmpty ? (argv.first ?? "") : execPath

            guard let target = Self.classifyInstance(executablePath: resolvedExecPath, arguments: argv) else {
                continue
            }

            updated[target] = RunningInstance(
                pid: pid,
                target: target,
                isActive: app.isActive
            )
        }

        if updated != runningByTarget {
            runningByTarget = updated
            onStateChanged?()
        }
    }

    // MARK: - Pure Classification (Unit-Testable)

    /// Classifies a process executable path + argv into a main Claude instance target, or `nil` if it is a helper.
    nonisolated static func classifyInstance(executablePath: String, arguments: [String]) -> InstanceTarget? {
        // Must be the main bundle binary (`.../Claude.app/Contents/MacOS/Claude`), never `Contents/Helpers/*` or `Contents/Frameworks/*`.
        guard executablePath.hasSuffix(mainExecutableSuffix) else {
            return nil
        }

        // Exclude Electron renderer, GPU, utility, or crashpad child invocations (`--type=...`).
        for arg in arguments.dropFirst() {
            if arg.hasPrefix("--type=") {
                return nil
            }
        }

        // Extract `--user-data-dir=<path>` or `--user-data-dir <path>`.
        let flagPrefix = "--user-data-dir="
        var index = 1
        while index < arguments.count {
            let arg = arguments[index]
            if arg.hasPrefix(flagPrefix) {
                let rawPath = String(arg.dropFirst(flagPrefix.count))
                guard !rawPath.isEmpty else { return nil }
                let normalized = URL(fileURLWithPath: rawPath).standardizedFileURL.path
                return .customDataDir(normalized)
            } else if arg == "--user-data-dir", index + 1 < arguments.count {
                let rawPath = arguments[index + 1]
                guard !rawPath.isEmpty else { return nil }
                let normalized = URL(fileURLWithPath: rawPath).standardizedFileURL.path
                return .customDataDir(normalized)
            }
            index += 1
        }

        return .defaultClaude
    }

    // MARK: - Kernel Argument Reader (`KERN_PROCARGS2`)

    /// Reads `argv[0..<argc]` directly from Darwin `sysctl` (`KERN_PROCARGS2`) without spawning `/bin/ps`
    /// and stops before `envp` so process environment variables are never read.
    nonisolated static func arguments(forPID pid: pid_t) -> [String]? {
        guard pid > 0 else { return nil }
        var mib: [Int32] = [CTL_KERN, KERN_PROCARGS2, pid]
        var size: Int = 0
        guard sysctl(&mib, 3, nil, &size, nil, 0) == 0, size > MemoryLayout<Int32>.size else {
            return nil
        }

        var buffer = [UInt8](repeating: 0, count: size)
        guard sysctl(&mib, 3, &buffer, &size, nil, 0) == 0 else {
            return nil
        }

        let argc: Int32 = buffer.withUnsafeBytes { raw in
            raw.load(as: Int32.self)
        }
        guard argc > 0 else { return nil }

        var cursor = MemoryLayout<Int32>.size
        // Skip saved exec_path up to its null byte.
        while cursor < size && buffer[cursor] != 0 {
            cursor += 1
        }
        // Skip alignment null bytes before argv[0].
        while cursor < size && buffer[cursor] == 0 {
            cursor += 1
        }

        var result: [String] = []
        result.reserveCapacity(Int(argc))
        for _ in 0..<argc {
            guard cursor < size else { break }
            let start = cursor
            while cursor < size && buffer[cursor] != 0 {
                cursor += 1
            }
            result.append(String(decoding: buffer[start..<cursor], as: UTF8.self))
            cursor += 1
        }
        return result
    }

    // MARK: - Workspace Observation

    private func startMonitoring() {
        let nc = NSWorkspace.shared.notificationCenter
        let names: [NSNotification.Name] = [
            NSWorkspace.didLaunchApplicationNotification,
            NSWorkspace.didTerminateApplicationNotification,
            NSWorkspace.didActivateApplicationNotification
        ]

        for name in names {
            let token = nc.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.refresh()
                }
            }
            workspaceObservers.append(token)
        }

        // Lightweight fallback poll so newly spawned `--args` instances settle reliably.
        pollTimer = Timer.scheduledTimer(withTimeInterval: 2.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refresh()
            }
        }
    }

    deinit {
        pollTimer?.invalidate()
        let nc = NSWorkspace.shared.notificationCenter
        for token in workspaceObservers {
            nc.removeObserver(token)
        }
    }
}
