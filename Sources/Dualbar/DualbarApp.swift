import Foundation
import SwiftUI

@main
enum DualbarEntry {
    @MainActor
    static func main() {
        if CommandLine.arguments.contains("--self-test") {
            exit(SelfTests.runAll())
        }
        DualbarApp.main()
    }
}

struct DualbarApp: App {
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

/// Crisp monochrome menu bar label using a neutral split-bar SF Symbol.
private struct MenuBarIconLabel: View {
    let runningCount: Int

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: runningCount > 0 ? "square.split.2x1.fill" : "square.split.2x1")
                .symbolRenderingMode(.monochrome)
            if runningCount > 1 {
                Text("\(runningCount)")
                    .font(.caption2.monospacedDigit())
            }
        }
        .accessibilityLabel(
            runningCount == 0
                ? "Dualbar"
                : "Dualbar, \(runningCount) running"
        )
    }
}
