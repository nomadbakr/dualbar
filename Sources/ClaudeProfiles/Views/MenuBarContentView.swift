import AppKit
import SwiftUI

/// Main popover view rendered inside `MenuBarExtra(.window)`.
struct MenuBarContentView: View {
    @ObservedObject var controller: AppController
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 0) {
            switch controller.route {
            case .list:
                listBody
            case .addProfile:
                ProfileEditorView(
                    controller: controller,
                    existingProfile: nil
                )
            case .editProfile(let profile):
                ProfileEditorView(
                    controller: controller,
                    existingProfile: profile
                )
            case .firstSignIn(let target, let others):
                FirstSignInPromptView(
                    controller: controller,
                    target: target,
                    runningOthers: others
                )
            case .confirmDelete(let profile):
                DeleteProfileConfirmView(
                    controller: controller,
                    profile: profile
                )
            }
        }
        .frame(width: 344)
        .onAppear {
            controller.refreshAll()
        }
    }

    // MARK: - Main Profile List

    private var listBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            headerBar
            Divider()

            bannersSection

            VStack(alignment: .leading, spacing: 6) {
                // Built-in Default Claude.app entry
                ProfileRowView(
                    profile: controller.store.defaultProfile,
                    isRunning: controller.isRunning(controller.store.defaultProfile),
                    isFrontmost: controller.isActiveWindow(controller.store.defaultProfile),
                    needsInitialSignIn: false,
                    hasConflict: controller.hasDuplicateAccountConflict(controller.store.defaultProfile),
                    onSelect: {
                        controller.handlePrimaryClick(controller.store.defaultProfile)
                    },
                    onLaunchSolo: {
                        controller.startSoloSignInFlow(for: controller.store.defaultProfile)
                    },
                    onQuit: {
                        _ = controller.launcher.quit(controller.store.defaultProfile)
                    },
                    onEdit: {
                        controller.route = .editProfile(controller.store.defaultProfile)
                    },
                    onRevealFolder: {
                        controller.revealDataFolder(for: controller.store.defaultProfile)
                    },
                    onDelete: nil
                )

                Divider()
                    .padding(.vertical, 2)

                HStack {
                    Text("PROFILES")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .tracking(0.4)
                    Spacer()
                    Button {
                        controller.route = .addProfile
                    } label: {
                        Label("Add", systemImage: "plus")
                            .font(.caption.weight(.medium))
                    }
                    .buttonStyle(.borderless)
                    .help("Create a new isolated Claude profile")
                }
                .padding(.horizontal, 6)

                if controller.store.profiles.isEmpty {
                    emptyProfilesHint
                } else {
                    VStack(spacing: 3) {
                        ForEach(controller.store.profiles) { profile in
                            ProfileRowView(
                                profile: profile,
                                isRunning: controller.isRunning(profile),
                                isFrontmost: controller.isActiveWindow(profile),
                                needsInitialSignIn: controller.needsInitialSignIn(profile),
                                hasConflict: controller.hasDuplicateAccountConflict(profile),
                                onSelect: {
                                    controller.handlePrimaryClick(profile)
                                },
                                onLaunchSolo: {
                                    controller.startSoloSignInFlow(for: profile)
                                },
                                onQuit: {
                                    _ = controller.launcher.quit(profile)
                                },
                                onEdit: {
                                    controller.route = .editProfile(profile)
                                },
                                onRevealFolder: {
                                    controller.revealDataFolder(for: profile)
                                },
                                onDelete: {
                                    controller.route = .confirmDelete(profile)
                                }
                            )
                        }
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 10)

            Divider()
            footerBar
        }
    }

    private var headerBar: some View {
        HStack(spacing: 8) {
            Text("Claude Profiles")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)

            if controller.monitor.totalRunningCount > 0 {
                Text("\(controller.monitor.totalRunningCount) running")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(ProfileColour.emerald.foreground(for: colorScheme))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(
                        Capsule()
                            .fill(ProfileColour.emerald.background(for: colorScheme))
                    )
            }

            Spacer()

            Button {
                controller.route = .addProfile
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 12, weight: .semibold))
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Add Profile")
            .help("Add Profile")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private var bannersSection: some View {
        VStack(spacing: 6) {
            if let errorMessage = controller.bannerError, !errorMessage.isEmpty {
                BannerCallout(
                    icon: "exclamationmark.circle.fill",
                    colour: .rose,
                    title: "Action failed",
                    message: errorMessage,
                    actionTitle: nil,
                    onAction: nil,
                    onDismiss: { controller.bannerError = nil }
                )
            }

            if let note = controller.loginItem.statusNote {
                BannerCallout(
                    icon: "info.circle.fill",
                    colour: .blue,
                    title: "Launch at Login",
                    message: note,
                    actionTitle: nil,
                    onAction: nil,
                    onDismiss: { controller.loginItem.statusNote = nil }
                )
            }

            if !controller.launcher.suspendedProfileIDs.isEmpty {
                let soloName = controller.allEntries
                    .first(where: { $0.id == controller.launcher.activeSoloSignInProfileID })?.name ?? "new profile"
                let count = controller.launcher.suspendedProfileIDs.count
                BannerCallout(
                    icon: "person.badge.key.fill",
                    colour: .blue,
                    title: "Solo sign-in active (\(soloName))",
                    message: "Once you finish signing in, reopen your \(count == 1 ? "other window" : "\(count) other windows").",
                    actionTitle: "Reopen (\(count))",
                    onAction: { controller.finishSoloSignInAndReopen() },
                    onDismiss: { controller.launcher.dismissSoloSignInBanner() }
                )
            }

            ForEach(controller.accountConflicts) { conflict in
                BannerCallout(
                    icon: "exclamationmark.triangle.fill",
                    colour: .amber,
                    title: "Same account in \(conflict.profileNames.joined(separator: " & "))",
                    message: "Features like Computer Link and background connectors may conflict across duplicate sessions.",
                    actionTitle: nil,
                    onAction: nil,
                    onDismiss: nil
                )
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, hasAnyBanner ? 10 : 0)
    }

    private var hasAnyBanner: Bool {
        (controller.bannerError?.isEmpty == false)
            || controller.loginItem.statusNote != nil
            || !controller.launcher.suspendedProfileIDs.isEmpty
            || !controller.accountConflicts.isEmpty
    }

    private var emptyProfilesHint: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("No extra profiles yet.")
                .font(.callout.weight(.medium))
                .foregroundStyle(.primary)
            Text("Add a profile (for example, Personal or Work) to run another Claude account side by side.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.primary.opacity(colorScheme == .dark ? 0.06 : 0.04))
        )
        .padding(.horizontal, 4)
        .padding(.vertical, 4)
    }

    private var footerBar: some View {
        HStack {
            Menu {
                Toggle(
                    "Launch at Login",
                    isOn: Binding(
                        get: { controller.loginItem.isEnabled },
                        set: { controller.loginItem.setEnabled($0) }
                    )
                )

                Button("Open Profiles Folder in Finder") {
                    controller.revealProfilesRootFolder()
                }

                Button("Refresh Running Status") {
                    controller.refreshAll()
                }

                Divider()

                Button("Quit Claude Profiles") {
                    NSApplication.shared.terminate(nil)
                }
                .keyboardShortcut("q", modifiers: [.command])
            } label: {
                Label("Settings", systemImage: "gearshape")
                    .font(.caption)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()

            Spacer()

            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
            .buttonStyle(.borderless)
            .font(.caption)
            .foregroundStyle(.secondary)
            .help("Quit Claude Profiles (running Claude windows stay open)")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }
}

// MARK: - Profile Row

struct ProfileRowView: View {
    let profile: Profile
    let isRunning: Bool
    let isFrontmost: Bool
    let needsInitialSignIn: Bool
    let hasConflict: Bool
    let onSelect: () -> Void
    let onLaunchSolo: () -> Void
    let onQuit: () -> Void
    let onEdit: () -> Void
    let onRevealFolder: () -> Void
    let onDelete: (() -> Void)?

    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 8) {
            Button(action: onSelect) {
                HStack(spacing: 10) {
                    ProfileBadgeView(colour: profile.colour, icon: profile.icon, size: 28)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            Text(profile.name)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.primary)
                                .lineLimit(1)

                            if hasConflict {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .font(.system(size: 10))
                                    .foregroundStyle(ProfileColour.amber.foreground(for: colorScheme))
                                    .help("Appears signed into the same account as another profile")
                            }

                            if needsInitialSignIn && !isRunning {
                                Text("Needs sign-in")
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(
                                        Capsule()
                                            .strokeBorder(Color.secondary.opacity(0.35), lineWidth: 1)
                                    )
                            }
                        }

                        subtitleView
                    }

                    Spacer(minLength: 4)

                    if let shortcut = profile.shortcut {
                        Text(shortcut.displayString)
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(
                                RoundedRectangle(cornerRadius: 5)
                                    .fill(Color.primary.opacity(colorScheme == .dark ? 0.09 : 0.06))
                            )
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(isRunning ? "Bring \(profile.name) to front" : "Launch \(profile.name)")

            Menu {
                Button(isRunning ? "Bring to Front" : "Launch") {
                    onSelect()
                }

                Button("Sign In Solo (Quit Others)…") {
                    onLaunchSolo()
                }

                if isRunning {
                    Button("Quit Instance") {
                        onQuit()
                    }
                }

                Divider()

                Button(profile.isDefault ? "Customize Default…" : "Edit Profile…") {
                    onEdit()
                }

                Button("Show Data Folder in Finder") {
                    onRevealFolder()
                }

                if let onDelete {
                    Divider()
                    Button("Delete Profile…", role: .destructive) {
                        onDelete()
                    }
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel("More actions for \(profile.name)")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(isHovering ? Color.primary.opacity(colorScheme == .dark ? 0.10 : 0.06) : Color.clear)
        )
        .onHover { hovering in
            isHovering = hovering
        }
    }

    @ViewBuilder
    private var subtitleView: some View {
        let hint = profile.accountHint.isEmpty
            ? (profile.isDefault ? "Standard Claude.app" : nil)
            : profile.accountHint

        HStack(spacing: 5) {
            if isRunning {
                HStack(spacing: 4) {
                    Circle()
                        .fill(ProfileColour.emerald.foreground(for: colorScheme))
                        .frame(width: 6.5, height: 6.5)
                    Text(isFrontmost ? "Active" : "Running")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(ProfileColour.emerald.foreground(for: colorScheme))
                }
            }

            if let hint {
                if isRunning {
                    Text("·")
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                }
                Text(hint)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }
}

// MARK: - Reusable Profile Badge & Callout

struct ProfileBadgeView: View {
    let colour: ProfileColour
    let icon: ProfileIcon
    let size: CGFloat

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                .fill(colour.background(for: colorScheme))
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                        .strokeBorder(colour.border(for: colorScheme), lineWidth: 1)
                )

            switch icon.kind {
            case .sfSymbol:
                Image(systemName: icon.value)
                    .font(.system(size: size * 0.46, weight: .semibold))
                    .foregroundStyle(colour.foreground(for: colorScheme))
            case .emoji:
                Text(icon.value)
                    .font(.system(size: size * 0.54))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

private struct BannerCallout: View {
    let icon: String
    let colour: ProfileColour
    let title: String
    let message: String
    let actionTitle: String?
    let onAction: (() -> Void)?
    let onDismiss: (() -> Void)?

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(colour.foreground(for: colorScheme))
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.primary)
                Text(message)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                if let actionTitle, let onAction {
                    Button(actionTitle, action: onAction)
                        .controlSize(.small)
                        .buttonStyle(.borderedProminent)
                        .padding(.top, 2)
                }
            }

            Spacer(minLength: 0)

            if let onDismiss {
                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 18, height: 18)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Dismiss notice")
            }
        }
        .padding(9)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(colour.background(for: colorScheme))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(colour.border(for: colorScheme), lineWidth: 1)
                )
        )
    }
}
