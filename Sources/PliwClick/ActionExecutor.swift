import AppKit
import CoreGraphics
import Foundation
import PliwClickCore

@MainActor
enum ActionExecutor {
    static func execute(_ action: GestureAction, middleClickHandler: () -> Void) {
        switch action {
        case .middleClick:
            middleClickHandler()
        case .keyboardShortcut(let keyCode, let modifiers, _):
            postKeyCombo(keyCode: CGKeyCode(keyCode), flags: CGEventFlags(rawValue: modifiers))
        case .builtIn(let builtIn):
            executeBuiltIn(builtIn)
        case .openApp(let bundleID, _):
            openApplication(bundleID: bundleID)
        }
    }

    private static func executeBuiltIn(_ action: BuiltInAction) {
        switch action {
        case .switchTabLeft:
            // Cmd+Option+Left (123)
            postKeyCombo(keyCode: 123, flags: [.maskCommand, .maskAlternate])
        case .switchTabRight:
            // Cmd+Option+Right (124)
            postKeyCombo(keyCode: 124, flags: [.maskCommand, .maskAlternate])
        case .newTab:
            // Cmd+T (17)
            postKeyCombo(keyCode: 17, flags: [.maskCommand])
        case .closeTab:
            // Cmd+W (13)
            postKeyCombo(keyCode: 13, flags: [.maskCommand])
        case .reopenTab:
            // Cmd+Shift+T (17)
            postKeyCombo(keyCode: 17, flags: [.maskCommand, .maskShift])
        case .browserBack:
            // Cmd+[ (33)
            postKeyCombo(keyCode: 33, flags: [.maskCommand])
        case .browserForward:
            // Cmd+] (30)
            postKeyCombo(keyCode: 30, flags: [.maskCommand])
        case .missionControl:
            NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Mission Control.app"))
        case .appExpose:
            // Ctrl+Down (125)
            postKeyCombo(keyCode: 125, flags: [.maskControl])
        case .showDesktop:
            // F11 (103)
            postKeyCombo(keyCode: 103, flags: [])
        case .spaceLeft:
            // Ctrl+Left (123)
            postKeyCombo(keyCode: 123, flags: [.maskControl])
        case .spaceRight:
            // Ctrl+Right (124)
            postKeyCombo(keyCode: 124, flags: [.maskControl])
        case .lockScreen:
            // Ctrl+Cmd+Q (12)
            postKeyCombo(keyCode: 12, flags: [.maskControl, .maskCommand])
        case .playPause:
            postMediaKey(NX_KEYTYPE_PLAY)
        case .volumeUp:
            postMediaKey(NX_KEYTYPE_SOUND_UP)
        case .volumeDown:
            postMediaKey(NX_KEYTYPE_SOUND_DOWN)
        case .mute:
            postMediaKey(NX_KEYTYPE_MUTE)
        }
    }

    private static func postKeyCombo(keyCode: CGKeyCode, flags: CGEventFlags) {
        guard let source = CGEventSource(stateID: .hidSystemState) else { return }
        let down = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true)
        let up = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false)
        down?.flags = flags
        up?.flags = flags
        down?.post(tap: .cghidEventTap)
        up?.post(tap: .cghidEventTap)
    }

    private static func openApplication(bundleID: String) {
        if let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first {
            running.activate(options: [.activateIgnoringOtherApps])
            return
        }
        if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            NSWorkspace.shared.openApplication(at: appURL, configuration: NSWorkspace.OpenConfiguration())
        }
    }

    private static let NX_KEYTYPE_SOUND_UP: Int32 = 0
    private static let NX_KEYTYPE_SOUND_DOWN: Int32 = 1
    private static let NX_KEYTYPE_MUTE: Int32 = 7
    private static let NX_KEYTYPE_PLAY: Int32 = 16

    private static func postMediaKey(_ key: Int32) {
        for isDown in [true, false] {
            let flags = NSEvent.ModifierFlags(rawValue: isDown ? 0xa00 : 0xb00)
            let data1 = Int((key << 16) | (isDown ? 0xa00 : 0xb00))
            let ev = NSEvent.otherEvent(
                with: .systemDefined,
                location: .zero,
                modifierFlags: flags,
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                subtype: 8,
                data1: data1,
                data2: -1
            )
            ev?.cgEvent?.post(tap: .cghidEventTap)
        }
    }
}
