import SwiftUI

/// Inline form inside the menu bar popover for creating or editing a profile's name,
/// colour, SF Symbol/emoji, optional account label, and global keyboard shortcut.
struct ProfileEditorView: View {
    @ObservedObject var controller: AppController
    let existingProfile: Profile?

    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var isNameFocused: Bool

    @State private var name: String = ""
    @State private var accountHint: String = ""
    @State private var selectedColour: ProfileColour = .blue
    @State private var iconMode: ProfileIcon.Kind = .sfSymbol
    @State private var selectedSymbol: String = ProfileSymbolPreset.person.rawValue
    @State private var customEmoji: String = "💼"
    @State private var shortcut: KeyboardShortcutSpec?
    @State private var validationMessage: String?

    private let quickEmojis = ["🏠", "💼", "🎨", "🧪", "🚀", "📚", "⚡️", "🌿"]

    private var isDefaultProfile: Bool {
        existingProfile?.isDefault == true
    }

    private var currentIcon: ProfileIcon {
        switch iconMode {
        case .sfSymbol:
            return .symbol(selectedSymbol)
        case .emoji:
            let trimmed = customEmoji.trimmingCharacters(in: .whitespacesAndNewlines)
            let firstGrapheme = trimmed.first.map(String.init) ?? "💼"
            return .emoji(firstGrapheme)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack {
                Text(headerTitle)
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                ProfileBadgeView(colour: selectedColour, icon: currentIcon, size: 28)
            }

            Divider()

            // Name & Account Note
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Name")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    if isDefaultProfile {
                        Text("Default (Standard Claude.app)")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 3)
                    } else {
                        TextField("e.g. Personal or Work", text: $name)
                            .textFieldStyle(.roundedBorder)
                            .focused($isNameFocused)
                            .onSubmit { save() }
                    }
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text("Account label (optional)")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    TextField("e.g. Pro, Free, or email for duplicate checks", text: $accountHint)
                        .textFieldStyle(.roundedBorder)
                }
            }

            // Colour Picker
            VStack(alignment: .leading, spacing: 5) {
                Text("Colour")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)

                HStack(spacing: 8) {
                    ForEach(ProfileColour.allCases) { colour in
                        Button {
                            selectedColour = colour
                        } label: {
                            ZStack {
                                Circle()
                                    .fill(colour.swatch(for: colorScheme))
                                    .frame(width: 22, height: 22)
                                if selectedColour == colour {
                                    Circle()
                                        .strokeBorder(Color.primary, lineWidth: 2)
                                        .frame(width: 28, height: 28)
                                }
                            }
                            .frame(width: 28, height: 28)
                            .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(colour.label)
                        .help(colour.label)
                    }
                }
            }

            // Icon / Emoji Picker
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Icon")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Picker("Icon style", selection: $iconMode) {
                        Text("Symbol").tag(ProfileIcon.Kind.sfSymbol)
                        Text("Emoji").tag(ProfileIcon.Kind.emoji)
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .controlSize(.small)
                    .frame(width: 136)
                }

                if iconMode == .sfSymbol {
                    HStack(spacing: 6) {
                        ForEach(ProfileSymbolPreset.allCases) { preset in
                            let isChosen = selectedSymbol == preset.rawValue
                            Button {
                                selectedSymbol = preset.rawValue
                            } label: {
                                Image(systemName: preset.rawValue)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(isChosen ? selectedColour.foreground(for: colorScheme) : .secondary)
                                    .frame(width: 30, height: 28)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6)
                                            .fill(isChosen ? selectedColour.background(for: colorScheme) : Color.primary.opacity(0.05))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 6)
                                            .strokeBorder(isChosen ? selectedColour.border(for: colorScheme) : Color.clear, lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(preset.rawValue)
                        }
                    }
                } else {
                    HStack(spacing: 6) {
                        TextField("Emoji", text: $customEmoji)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 52)
                            .onChange(of: customEmoji) { _, newValue in
                                if let first = newValue.trimmingCharacters(in: .whitespacesAndNewlines).first {
                                    let single = String(first)
                                    if customEmoji != single {
                                        customEmoji = single
                                    }
                                }
                            }

                        ForEach(quickEmojis, id: \.self) { item in
                            Button {
                                customEmoji = item
                            } label: {
                                Text(item)
                                    .font(.system(size: 15))
                                    .frame(width: 26, height: 26)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6)
                                            .fill(customEmoji == item ? selectedColour.background(for: colorScheme) : Color.clear)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            // Global Keyboard Shortcut
            VStack(alignment: .leading, spacing: 4) {
                Text("Keyboard shortcut (optional)")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                ShortcutRecorderButton(shortcut: $shortcut)
            }

            // Data Folder Path Caption
            Text(folderPathPreview)
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundStyle(.tertiary)
                .lineLimit(1)
                .truncationMode(.middle)

            if let validationMessage {
                Text(validationMessage)
                    .font(.caption)
                    .foregroundStyle(ProfileColour.rose.foreground(for: colorScheme))
            }

            Divider()

            HStack {
                Button("Cancel") {
                    controller.route = .list
                }
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button(existingProfile == nil ? "Create Profile" : "Save") {
                    save()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(14)
        .onAppear {
            populateInitialValues()
            if !isDefaultProfile {
                isNameFocused = true
            }
        }
    }

    private var headerTitle: String {
        if isDefaultProfile {
            return "Customize Default"
        }
        return existingProfile == nil ? "New Profile" : "Edit Profile"
    }

    private var folderPathPreview: String {
        if isDefaultProfile {
            return "~/Library/Application Support/Claude/"
        }
        if let existing = existingProfile?.folderName {
            return "~/Library/Application Support/Claude-Profiles/\(existing)/"
        }
        let previewSlug = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "<profile-name>"
            : controller.store.uniqueFolderSlug(from: name)
        return "~/Library/Application Support/Claude-Profiles/\(previewSlug)/"
    }

    private func populateInitialValues() {
        if let profile = existingProfile {
            name = profile.name
            accountHint = profile.accountHint
            selectedColour = profile.colour
            iconMode = profile.icon.kind
            switch profile.icon.kind {
            case .sfSymbol:
                selectedSymbol = profile.icon.value
            case .emoji:
                customEmoji = profile.icon.value
            }
            shortcut = profile.shortcut
        } else {
            let palette: [ProfileColour] = [.blue, .teal, .emerald, .amber, .rose, .indigo, .slate]
            selectedColour = palette[controller.store.profiles.count % palette.count]
            iconMode = .sfSymbol
            selectedSymbol = controller.store.profiles.isEmpty
                ? ProfileSymbolPreset.person.rawValue
                : ProfileSymbolPreset.briefcase.rawValue
        }
    }

    private func save() {
        validationMessage = nil

        if let shortcut {
            let duplicateOwner = controller.allEntries.first { entry in
                entry.id != existingProfile?.id && entry.shortcut == shortcut
            }
            if let duplicateOwner {
                validationMessage = "Shortcut \(shortcut.displayString) is already assigned to “\(duplicateOwner.name)”."
                return
            }
        }

        do {
            if var existing = existingProfile {
                if !existing.isDefault {
                    existing.name = name
                }
                existing.colour = selectedColour
                existing.icon = currentIcon
                existing.accountHint = accountHint
                existing.shortcut = shortcut
                try controller.store.updateProfile(existing)
            } else {
                try controller.store.addProfile(
                    name: name,
                    colour: selectedColour,
                    icon: currentIcon,
                    accountHint: accountHint,
                    shortcut: shortcut
                )
            }
            controller.syncAll()
            controller.route = .list
        } catch {
            validationMessage = error.localizedDescription
        }
    }
}
