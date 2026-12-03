import SwiftUI

/// Inline safety prompt when launching an un-authenticated profile while other Claude windows are open,
/// protecting `claude://` browser OAuth callbacks from landing in the wrong instance.
struct FirstSignInPromptView: View {
    @ObservedObject var controller: AppController
    let target: Profile
    let runningOthers: [Profile]

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                ProfileBadgeView(colour: target.colour, icon: target.icon, size: 30)
                VStack(alignment: .leading, spacing: 1) {
                    Text("First-time sign-in for “\(target.name)”")
                        .font(.system(size: 13, weight: .semibold))
                    Text("Safe OAuth callback routing")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Divider()

            Text("\(formattedOtherNames) \(runningOthers.count == 1 ? "is" : "are") currently running.")
                .font(.callout.weight(.medium))

            Text("Claude uses the claude:// URL scheme to finish browser sign-in. If other Claude windows stay open during first login, macOS may send the sign-in callback to an already-open window.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Text("Recommended: temporarily quit your other \(runningOthers.count == 1 ? "window" : "windows"), sign into “\(target.name)”, then reopen them in one click from this menu.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if let error = controller.bannerError {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(ProfileColour.rose.foreground(for: colorScheme))
            }

            Divider()

            VStack(spacing: 6) {
                Button {
                    controller.confirmQuitOthersAndSignIn(target)
                } label: {
                    HStack {
                        if controller.isBusyWithSoloSignIn {
                            ProgressView()
                                .controlSize(.small)
                        }
                        Text(controller.isBusyWithSoloSignIn ? "Closing Other Windows…" : "Quit Others & Sign In")
                            .frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(controller.isBusyWithSoloSignIn)
                .keyboardShortcut(.defaultAction)

                HStack {
                    Button("Cancel") {
                        controller.route = .list
                    }
                    .disabled(controller.isBusyWithSoloSignIn)
                    .keyboardShortcut(.cancelAction)

                    Spacer()

                    Button("Launch Anyway") {
                        controller.launchAnywayWithoutQuitting(target)
                    }
                    .disabled(controller.isBusyWithSoloSignIn)
                }
            }
        }
        .padding(14)
    }

    private var formattedOtherNames: String {
        let names = runningOthers.map { "“\($0.name)”" }
        switch names.count {
        case 0: return "Another Claude window"
        case 1: return names[0]
        case 2: return "\(names[0]) and \(names[1])"
        default:
            let head = names.dropLast().joined(separator: ", ")
            return "\(head), and \(names.last!)"
        }
    }
}
