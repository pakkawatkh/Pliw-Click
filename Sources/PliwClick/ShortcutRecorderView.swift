import AppKit
import SwiftUI
import PliwClickCore

struct ShortcutRecorderView: View {
    @Binding var keyCode: UInt16
    @Binding var modifiers: UInt64
    @Binding var displayLabel: String
    let language: AppLanguage

    @State private var isRecording = false
    @State private var monitor: Any?

    var body: some View {
        Button {
            if isRecording {
                stopRecording()
            } else {
                startRecording()
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: isRecording ? "record.circle.fill" : "keyboard")
                    .foregroundColor(isRecording ? .red : .accentColor)
                Text(buttonTitle)
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .lineLimit(1)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .frame(minWidth: 150)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isRecording ? Color.red.opacity(0.12) : Color.primary.opacity(0.06))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(isRecording ? Color.red.opacity(0.6) : Color.primary.opacity(0.15), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .onDisappear { stopRecording() }
    }

    private var buttonTitle: String {
        if isRecording {
            return L10n.t("กดปุ่มคีย์ลัด...", "Press shortcut...", lang: language)
        }
        if displayLabel.isEmpty {
            return L10n.t("คลิกเพื่อบันทึกคีย์ลัด", "Click to record", lang: language)
        }
        return displayLabel
    }

    private func startRecording() {
        stopRecording()
        isRecording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            // Esc without modifiers cancels recording
            let mods = event.modifierFlags.intersection([.command, .option, .control, .shift])
            if event.keyCode == 53 && mods.isEmpty {
                stopRecording()
                return nil
            }

            let isFunctionKey = (122...126).contains(Int(event.keyCode))
                || [96, 97, 98, 99, 100, 101, 103, 109, 111, 118, 120].contains(Int(event.keyCode))
            guard !mods.isEmpty || isFunctionKey else {
                NSSound.beep()
                return nil
            }

            var cgFlags: CGEventFlags = []
            if mods.contains(.command) { cgFlags.insert(.maskCommand) }
            if mods.contains(.option) { cgFlags.insert(.maskAlternate) }
            if mods.contains(.control) { cgFlags.insert(.maskControl) }
            if mods.contains(.shift) { cgFlags.insert(.maskShift) }

            keyCode = event.keyCode
            modifiers = cgFlags.rawValue
            displayLabel = Self.formatShortcut(keyCode: event.keyCode, mods: mods, charactersIgnoringModifiers: event.charactersIgnoringModifiers)
            stopRecording()
            return nil
        }
    }

    private func stopRecording() {
        isRecording = false
        if let m = monitor {
            NSEvent.removeMonitor(m)
            monitor = nil
        }
    }

    static func formatShortcut(keyCode: UInt16, mods: NSEvent.ModifierFlags, charactersIgnoringModifiers: String?) -> String {
        var out = ""
        if mods.contains(.control) { out += "⌃" }
        if mods.contains(.option) { out += "⌥" }
        if mods.contains(.shift) { out += "⇧" }
        if mods.contains(.command) { out += "⌘" }
        out += keyLabel(for: keyCode, chars: charactersIgnoringModifiers)
        return out
    }

    private static func keyLabel(for keyCode: UInt16, chars: String?) -> String {
        switch keyCode {
        case 36: return "↩"
        case 48: return "⇥"
        case 49: return "Space"
        case 51: return "⌫"
        case 53: return "⎋"
        case 123: return "←"
        case 124: return "→"
        case 125: return "↓"
        case 126: return "↑"
        case 122: return "F1"
        case 120: return "F2"
        case 99: return "F3"
        case 118: return "F4"
        case 96: return "F5"
        case 97: return "F6"
        case 98: return "F7"
        case 100: return "F8"
        case 101: return "F9"
        case 109: return "F10"
        case 103: return "F11"
        case 111: return "F12"
        default:
            let cleaned = (chars ?? "").trimmingCharacters(in: .controlCharacters).uppercased()
            return cleaned.isEmpty ? "Key(\(keyCode))" : cleaned
        }
    }
}
