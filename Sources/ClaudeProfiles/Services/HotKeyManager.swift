import AppKit
import Carbon.HIToolbox
import Foundation

/// Registers zero-dependency global keyboard shortcuts per profile using macOS Carbon `RegisterEventHotKey`.
@MainActor
final class HotKeyManager {
    private static let hotKeySignature: OSType = 0x4350_5246 // 'CPRF'

    private var eventHandlerRef: EventHandlerRef?
    private var registeredRefs: [UInt32: EventHotKeyRef] = [:]
    private var profileIDBySlot: [UInt32: UUID] = [:]
    var onHotKeyTriggered: ((UUID) -> Void)?

    init() {
        installHandlerIfNeeded()
    }

    /// Replaces all active global hotkeys with the shortcuts configured across `profiles`.
    func syncShortcuts(for profiles: [Profile]) {
        unregisterAll()

        var nextSlot: UInt32 = 1
        for profile in profiles {
            guard let spec = profile.shortcut else { continue }
            let slot = nextSlot
            nextSlot += 1

            let hotKeyID = EventHotKeyID(signature: Self.hotKeySignature, id: slot)
            var ref: EventHotKeyRef?
            let status = RegisterEventHotKey(
                spec.keyCode,
                spec.carbonModifiers,
                hotKeyID,
                GetApplicationEventTarget(),
                0,
                &ref
            )
            if status == noErr, let ref {
                registeredRefs[slot] = ref
                profileIDBySlot[slot] = profile.id
            }
        }
    }

    func unregisterAll() {
        for (_, ref) in registeredRefs {
            UnregisterEventHotKey(ref)
        }
        registeredRefs.removeAll()
        profileIDBySlot.removeAll()
    }

    private func installHandlerIfNeeded() {
        guard eventHandlerRef == nil else { return }

        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, userData -> OSStatus in
                guard let event, let userData else { return OSStatus(eventNotHandledErr) }
                var hotKeyID = EventHotKeyID()
                let err = GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hotKeyID
                )
                guard err == noErr, hotKeyID.signature == HotKeyManager.hotKeySignature else {
                    return OSStatus(eventNotHandledErr)
                }

                let manager = Unmanaged<HotKeyManager>.fromOpaque(userData).takeUnretainedValue()
                let slot = hotKeyID.id
                Task { @MainActor in
                    if let profileID = manager.profileIDBySlot[slot] {
                        manager.onHotKeyTriggered?(profileID)
                    }
                }
                return noErr
            },
            1,
            &eventSpec,
            selfPtr,
            &eventHandlerRef
        )
    }

    deinit {
        for (_, ref) in registeredRefs {
            UnregisterEventHotKey(ref)
        }
        if let handler = eventHandlerRef {
            RemoveEventHandler(handler)
        }
    }

    // MARK: - NSEvent Conversion Helpers

    static func shortcutSpec(from event: NSEvent) -> KeyboardShortcutSpec? {
        let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
        // Require at least Command, Option, or Control so normal typing keys are never captured globally.
        guard !flags.intersection([.command, .option, .control]).isEmpty else {
            return nil
        }

        guard let keyLabel = keyGlyph(for: event.keyCode, charactersIgnoringModifiers: event.charactersIgnoringModifiers) else {
            return nil
        }

        var carbonMods: UInt32 = 0
        var symbols = ""
        if flags.contains(.control) {
            carbonMods |= UInt32(controlKey)
            symbols += "⌃"
        }
        if flags.contains(.option) {
            carbonMods |= UInt32(optionKey)
            symbols += "⌥"
        }
        if flags.contains(.shift) {
            carbonMods |= UInt32(shiftKey)
            symbols += "⇧"
        }
        if flags.contains(.command) {
            carbonMods |= UInt32(cmdKey)
            symbols += "⌘"
        }

        return KeyboardShortcutSpec(
            keyCode: UInt32(event.keyCode),
            carbonModifiers: carbonMods,
            displayString: symbols + keyLabel
        )
    }

    private static func keyGlyph(for keyCode: UInt16, charactersIgnoringModifiers: String?) -> String? {
        switch Int(keyCode) {
        case kVK_ANSI_0: return "0"
        case kVK_ANSI_1: return "1"
        case kVK_ANSI_2: return "2"
        case kVK_ANSI_3: return "3"
        case kVK_ANSI_4: return "4"
        case kVK_ANSI_5: return "5"
        case kVK_ANSI_6: return "6"
        case kVK_ANSI_7: return "7"
        case kVK_ANSI_8: return "8"
        case kVK_ANSI_9: return "9"
        case kVK_Space:  return "Space"
        case kVK_Return: return "↩"
        case kVK_Tab:    return "⇥"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        default:
            guard let chars = charactersIgnoringModifiers?.uppercased(),
                  let scalar = chars.unicodeScalars.first,
                  CharacterSet.alphanumerics.contains(scalar) else {
                return nil
            }
            return String(scalar)
        }
    }
}
