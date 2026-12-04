import Foundation

public enum GestureKind: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case tap
    case swipeUp
    case swipeDown
    case swipeLeft
    case swipeRight
    case pinchIn
    case spreadOut

    public var id: String { rawValue }

    public var requiresMultipleFingers: Bool {
        self == .pinchIn || self == .spreadOut
    }

    public var symbolName: String {
        switch self {
        case .tap: return "hand.tap"
        case .swipeUp: return "arrow.up"
        case .swipeDown: return "arrow.down"
        case .swipeLeft: return "arrow.left"
        case .swipeRight: return "arrow.right"
        case .pinchIn: return "arrow.down.right.and.arrow.up.left"
        case .spreadOut: return "arrow.up.left.and.arrow.down.right"
        }
    }

    public func label(lang: AppLanguage) -> String {
        switch self {
        case .tap: return L10n.t("แตะ (Tap)", "Tap", lang: lang)
        case .swipeUp: return L10n.t("ปัดขึ้น (Swipe Up)", "Swipe Up", lang: lang)
        case .swipeDown: return L10n.t("ปัดลง (Swipe Down)", "Swipe Down", lang: lang)
        case .swipeLeft: return L10n.t("ปัดซ้าย (Swipe Left)", "Swipe Left", lang: lang)
        case .swipeRight: return L10n.t("ปัดขวา (Swipe Right)", "Swipe Right", lang: lang)
        case .pinchIn: return L10n.t("หุบนิ้วเข้า (Pinch In)", "Pinch In", lang: lang)
        case .spreadOut: return L10n.t("กางนิ้วออก (Spread Out)", "Spread Out", lang: lang)
        }
    }
}

public struct GestureTrigger: Codable, Equatable, Hashable, Sendable {
    public var fingers: Int
    public var kind: GestureKind

    public init(fingers: Int, kind: GestureKind) {
        let minF = kind.requiresMultipleFingers ? 2 : 1
        self.fingers = max(minF, min(10, fingers))
        self.kind = kind
    }

    public func displayTitle(lang: AppLanguage) -> String {
        let fingerText = lang == .th ? "\(fingers) นิ้ว" : "\(fingers)-Finger"
        return "\(fingerText) · \(kind.label(lang: lang))"
    }
}

public enum BuiltInAction: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case switchTabLeft
    case switchTabRight
    case newTab
    case closeTab
    case reopenTab
    case browserBack
    case browserForward
    case missionControl
    case appExpose
    case showDesktop
    case spaceLeft
    case spaceRight
    case lockScreen
    case playPause
    case volumeUp
    case volumeDown
    case mute

    public var id: String { rawValue }

    public func label(lang: AppLanguage) -> String {
        switch self {
        case .switchTabLeft:  return L10n.t("แท็บก่อนหน้า (⌘⌥←)", "Previous Tab (⌘⌥←)", lang: lang)
        case .switchTabRight: return L10n.t("แท็บถัดไป (⌘⌥→)", "Next Tab (⌘⌥→)", lang: lang)
        case .newTab:         return L10n.t("เปิดแท็บใหม่ (⌘T)", "New Tab (⌘T)", lang: lang)
        case .closeTab:       return L10n.t("ปิดแท็บ (⌘W)", "Close Tab (⌘W)", lang: lang)
        case .reopenTab:      return L10n.t("เปิดแท็บที่เพิ่งปิด (⌘⇧T)", "Reopen Closed Tab (⌘⇧T)", lang: lang)
        case .browserBack:    return L10n.t("ย้อนกลับ (⌘[)", "Back (⌘[)", lang: lang)
        case .browserForward: return L10n.t("ไปข้างหน้า (⌘])", "Forward (⌘])", lang: lang)
        case .missionControl: return L10n.t("Mission Control", "Mission Control", lang: lang)
        case .appExpose:      return L10n.t("App Exposé", "App Exposé", lang: lang)
        case .showDesktop:    return L10n.t("แสดงหน้า Desktop", "Show Desktop", lang: lang)
        case .spaceLeft:      return L10n.t("Desktop ก่อนหน้า (⌃←)", "Previous Desktop (⌃←)", lang: lang)
        case .spaceRight:     return L10n.t("Desktop ถัดไป (⌃→)", "Next Desktop (⌃→)", lang: lang)
        case .lockScreen:     return L10n.t("ล็อกหน้าจอ (⌃⌘Q)", "Lock Screen (⌃⌘Q)", lang: lang)
        case .playPause:      return L10n.t("เล่น / หยุดสื่อ", "Play / Pause Media", lang: lang)
        case .volumeUp:       return L10n.t("เพิ่มเสียง", "Volume Up", lang: lang)
        case .volumeDown:     return L10n.t("ลดเสียง", "Volume Down", lang: lang)
        case .mute:           return L10n.t("ปิด / เปิดเสียง", "Mute / Unmute", lang: lang)
        }
    }
}

public enum GestureAction: Codable, Equatable, Hashable, Sendable {
    case keyboardShortcut(keyCode: UInt16, modifiers: UInt64, displayLabel: String)
    case builtIn(BuiltInAction)
    case middleClick
    case openApp(bundleID: String, appName: String)

    public func summary(lang: AppLanguage) -> String {
        switch self {
        case .keyboardShortcut(_, _, let label):
            return "\(L10n.t("คีย์ลัด", "Shortcut", lang: lang)): \(label)"
        case .builtIn(let action):
            return action.label(lang: lang)
        case .middleClick:
            return L10n.t("คลิกกลาง (Middle-Click)", "Middle-Click", lang: lang)
        case .openApp(_, let appName):
            return "\(L10n.t("เปิดแอป", "Open App", lang: lang)): \(appName)"
        }
    }
}

public struct GestureRule: Identifiable, Codable, Equatable, Hashable, Sendable {
    public var id: UUID
    public var isEnabled: Bool
    public var trigger: GestureTrigger
    public var action: GestureAction
    /// nil = Global (all apps), non-nil = only when this bundleID is frontmost (overrides global).
    public var scopeBundleID: String?
    public var scopeAppName: String?

    public init(
        id: UUID = UUID(),
        isEnabled: Bool = true,
        trigger: GestureTrigger,
        action: GestureAction,
        scopeBundleID: String? = nil,
        scopeAppName: String? = nil
    ) {
        self.id = id
        self.isEnabled = isEnabled
        self.trigger = trigger
        self.action = action
        self.scopeBundleID = scopeBundleID
        self.scopeAppName = scopeAppName
    }
}
