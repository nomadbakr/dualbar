import AppKit
import Carbon.HIToolbox
import SwiftUI

/// Compact keyboard shortcut recorder button using a local `NSEvent` key monitor while active.
struct ShortcutRecorderButton: View {
    @Binding var shortcut: KeyboardShortcutSpec?

    @State private var isRecording = false
    @State private var eventMonitor: Any?

    var body: some View {
        HStack(spacing: 6) {
            Button {
                if isRecording {
                    stopRecording()
                } else {
                    startRecording()
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: isRecording ? "record.circle.fill" : "command")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(isRecording ? Color.accentColor : .secondary)

                    Text(buttonLabel)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(isRecording ? Color.accentColor : .primary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(
                            isRecording ? Color.accentColor : Color.secondary.opacity(0.35),
                            lineWidth: isRecording ? 1.5 : 1
                        )
                )
            }
            .buttonStyle(.plain)

            if shortcut != nil && !isRecording {
                Button {
                    shortcut = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Clear keyboard shortcut")
                .help("Clear shortcut")
            }

            Spacer()
        }
        .onDisappear {
            stopRecording()
        }
    }

    private var buttonLabel: String {
        if isRecording {
            return "Type shortcut (Esc to cancel)…"
        }
        return shortcut?.displayString ?? "Record Shortcut"
    }

    private func startRecording() {
        stopRecording()
        isRecording = true

        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { event in
            if Int(event.keyCode) == kVK_Escape {
                stopRecording()
                return nil
            }
            if Int(event.keyCode) == kVK_Delete || Int(event.keyCode) == kVK_ForwardDelete {
                shortcut = nil
                stopRecording()
                return nil
            }
            if let recorded = HotKeyManager.shortcutSpec(from: event) {
                shortcut = recorded
                stopRecording()
                return nil
            }
            NSSound.beep()
            return nil
        }
    }

    private func stopRecording() {
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
        isRecording = false
    }
}
