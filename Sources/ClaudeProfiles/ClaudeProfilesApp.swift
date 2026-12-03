import Foundation
import SwiftUI

@main
enum ClaudeProfilesEntry {
    @MainActor
    static func main() {
        if CommandLine.arguments.contains("--self-test") {
            exit(SelfTests.runAll())
        }
        ClaudeProfilesApp.main()
    }
}

struct ClaudeProfilesApp: App {
    @StateObject private var controller = AppController()

    var body: some Scene {
        MenuBarExtra {
            MenuBarContentView(controller: controller)
        } label: {
            MenuBarIconLabel(runningCount: controller.monitor.totalRunningCount)
        }
        .menuBarExtraStyle(.window)
    }
}

/// Crisp monochrome menu bar label using native SF Symbols.
private struct MenuBarIconLabel: View {
    let runningCount: Int

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: runningCount > 0 ? "person.2.crop.square.stack.fill" : "person.2.crop.square.stack")
                .symbolRenderingMode(.monochrome)
            if runningCount > 1 {
                Text("\(runningCount)")
                    .font(.caption2.monospacedDigit())
            }
        }
        .accessibilityLabel(
            runningCount == 0
                ? "Claude Profiles"
                : "Claude Profiles, \(runningCount) running"
        )
    }
}
