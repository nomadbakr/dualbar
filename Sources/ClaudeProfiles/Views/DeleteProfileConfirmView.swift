import SwiftUI

/// Explicit confirmation step before deleting a profile and moving its local data folder to Trash.
struct DeleteProfileConfirmView: View {
    @ObservedObject var controller: AppController
    let profile: Profile

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "trash.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(ProfileColour.rose.foreground(for: colorScheme))
                    .frame(width: 30, height: 30)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(ProfileColour.rose.background(for: colorScheme))
                    )

                VStack(alignment: .leading, spacing: 1) {
                    Text("Delete “\(profile.name)”?")
                        .font(.system(size: 13, weight: .semibold))
                    Text("Local profile data will be removed")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Divider()

            Text("Deleting this profile removes it from Claude Profiles and moves its local data folder (including local sign-in state, cache, and settings) to the macOS Trash:")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Text(displayPath)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.primary)
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.05))
                )

            if controller.isRunning(profile) {
                Text("“\(profile.name)” is currently open and will be quit gracefully first.")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(ProfileColour.amber.foreground(for: colorScheme))
            }

            Divider()

            HStack {
                Button("Cancel") {
                    controller.route = .list
                }
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button(role: .destructive) {
                    controller.confirmDeleteProfile(profile)
                } label: {
                    Text("Move Folder to Trash")
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
            }
        }
        .padding(14)
    }

    private var displayPath: String {
        let folder = profile.folderName ?? profile.name
        return "~/Library/Application Support/Claude-Profiles/\(folder)/"
    }
}
