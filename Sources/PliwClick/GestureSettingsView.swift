import AppKit
import SwiftUI
import PliwClickCore

struct GestureSettingsTab: View {
    @ObservedObject var config: PliwClickConfig

    @State private var editingRule: GestureRule?
    @State private var isCreatingNew = false

    private var lang: AppLanguage { config.language }

    var body: some View {
        Form {
            Section {
                Toggle(L10n.t("เปิดใช้งานท่าทางอิสระ (Custom Gestures)", "Enable Custom Gestures", lang: lang), isOn: $config.customGesturesEnabled)

                Text(L10n.t(
                    "กำหนดจำนวนนิ้ว (1–5+ นิ้ว) ท่าทางปัด/หุบ/กาง/แตะ และคีย์ลัดหรือคำสั่งได้อิสระ หากท่าทางชนกับ System Settings > Trackpad ของ macOS แนะนำให้ปิดท่าทางนั้นในระบบก่อน",
                    "Map any finger count and swipe, pinch, spread, or tap gesture to shortcuts or actions. Disable conflicting system gestures in System Settings > Trackpad if needed.",
                    lang: lang
                ))
                .font(.caption)
                .foregroundColor(.secondary)
            }

            Section {
                if config.gestureRules.isEmpty {
                    HStack {
                        Spacer()
                        VStack(spacing: 6) {
                            Image(systemName: "hand.draw")
                                .font(.title2)
                                .foregroundColor(.secondary)
                            Text(L10n.t("ยังไม่มีกฎท่าทางที่ตั้งค่าไว้", "No custom gesture rules yet", lang: lang))
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(.vertical, 12)
                        Spacer()
                    }
                } else {
                    ForEach(config.gestureRules) { rule in
                        GestureRuleRow(
                            rule: rule,
                            language: lang,
                            onToggle: { enabled in
                                if let idx = config.gestureRules.firstIndex(where: { $0.id == rule.id }) {
                                    config.gestureRules[idx].isEnabled = enabled
                                }
                            },
                            onEdit: {
                                isCreatingNew = false
                                editingRule = rule
                            },
                            onDelete: {
                                config.gestureRules.removeAll { $0.id == rule.id }
                            }
                        )
                    }
                }

                HStack {
                    Button {
                        isCreatingNew = true
                        editingRule = GestureRule(
                            trigger: GestureTrigger(fingers: 4, kind: .swipeUp),
                            action: .builtIn(.missionControl)
                        )
                    } label: {
                        Label(L10n.t("เพิ่มท่าทางใหม่", "Add Gesture Rule", lang: lang), systemImage: "plus.circle.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)

                    Button {
                        loadFourFingerPreset()
                    } label: {
                        Label(L10n.t("โหลดชุด 4 นิ้ว macOS", "Load 4F macOS Preset", lang: lang), systemImage: "wand.and.stars")
                    }
                    .controlSize(.small)

                    Spacer()

                    if !config.gestureRules.isEmpty {
                        Button(L10n.t("ล้างทั้งหมด", "Clear All", lang: lang)) {
                            config.gestureRules.removeAll()
                        }
                        .controlSize(.small)
                    }
                }
            } header: {
                Text(L10n.t("รายการท่าทาง (\(config.gestureRules.count))", "Gesture Rules (\(config.gestureRules.count))", lang: lang))
            }

            Section(L10n.t("ความไวท่าทาง", "Gesture Sensitivity", lang: lang)) {
                HStack {
                    Text(L10n.t("ระยะปัด (Swipe)", "Swipe Distance", lang: lang))
                    Slider(value: $config.gestureSwipeThreshold, in: 0.06...0.30, step: 0.01)
                    Text("\(Int((config.gestureSwipeThreshold * 100).rounded()))%")
                        .monospacedDigit()
                        .foregroundColor(.secondary)
                        .frame(width: 40, alignment: .trailing)
                }

                HStack {
                    Text(L10n.t("ระยะหุบ/กาง (Pinch)", "Pinch / Spread", lang: lang))
                    Slider(value: $config.gesturePinchThreshold, in: 0.04...0.20, step: 0.005)
                    Text("\(Int((config.gesturePinchThreshold * 100).rounded()))%")
                        .monospacedDigit()
                        .foregroundColor(.secondary)
                        .frame(width: 40, alignment: .trailing)
                }
            }
        }
        .formStyle(.grouped)
        .sheet(item: $editingRule) { draft in
            GestureRuleEditorSheet(
                initialRule: draft,
                isNew: isCreatingNew,
                language: lang,
                onSave: { saved in
                    if let idx = config.gestureRules.firstIndex(where: { $0.id == saved.id }) {
                        config.gestureRules[idx] = saved
                    } else {
                        config.gestureRules.append(saved)
                    }
                    editingRule = nil
                },
                onCancel: {
                    editingRule = nil
                }
            )
        }
    }

    private func loadFourFingerPreset() {
        let presets: [GestureRule] = [
            GestureRule(trigger: GestureTrigger(fingers: 4, kind: .swipeLeft), action: .builtIn(.spaceRight)),
            GestureRule(trigger: GestureTrigger(fingers: 4, kind: .swipeRight), action: .builtIn(.spaceLeft)),
            GestureRule(trigger: GestureTrigger(fingers: 4, kind: .swipeUp), action: .builtIn(.missionControl)),
            GestureRule(trigger: GestureTrigger(fingers: 4, kind: .swipeDown), action: .builtIn(.appExpose))
        ]
        for rule in presets {
            let exists = config.gestureRules.contains {
                $0.trigger == rule.trigger && $0.scopeBundleID == nil
            }
            if !exists {
                config.gestureRules.append(rule)
            }
        }
    }
}

private struct GestureRuleRow: View {
    let rule: GestureRule
    let language: AppLanguage
    let onToggle: (Bool) -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Toggle("", isOn: Binding(get: { rule.isEnabled }, set: onToggle))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.mini)

            Text("\(rule.trigger.fingers)F")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(Color.accentColor.opacity(0.15), in: RoundedRectangle(cornerRadius: 5))
                .foregroundColor(.accentColor)

            Image(systemName: rule.trigger.kind.symbolName)
                .font(.system(size: 12))
                .frame(width: 16)
                .foregroundColor(.secondary)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(rule.trigger.displayTitle(lang: language))
                        .font(.system(size: 12, weight: .semibold))
                        .lineLimit(1)

                    if let appName = rule.scopeAppName, !appName.isEmpty {
                        Text(appName)
                            .font(.system(size: 10, weight: .medium))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Color.orange.opacity(0.16), in: Capsule())
                            .foregroundColor(.orange)
                    }
                }
                Text(rule.action.summary(lang: language))
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            Button(action: onEdit) {
                Image(systemName: "pencil")
                    .font(.system(size: 11))
            }
            .buttonStyle(.borderless)

            Button(role: .destructive, action: onDelete) {
                Image(systemName: "trash")
                    .font(.system(size: 11))
                    .foregroundColor(.red)
            }
            .buttonStyle(.borderless)
        }
        .opacity(rule.isEnabled ? 1.0 : 0.55)
    }
}

private struct GestureRuleEditorSheet: View {
    enum ActionCategory: String, CaseIterable {
        case shortcut
        case builtIn
        case middleClick
        case openApp
    }

    let isNew: Bool
    let language: AppLanguage
    let onSave: (GestureRule) -> Void
    let onCancel: () -> Void

    @State private var ruleID: UUID
    @State private var isEnabled: Bool
    @State private var fingers: Int
    @State private var kind: GestureKind
    @State private var actionCategory: ActionCategory

    @State private var keyCode: UInt16 = 13 // W
    @State private var modifiers: UInt64 = CGEventFlags.maskCommand.rawValue
    @State private var shortcutLabel: String = "⌘W"
    @State private var builtInAction: BuiltInAction = .missionControl
    @State private var appBundleID: String = "com.apple.Safari"
    @State private var appName: String = "Safari"

    @State private var useAppScope: Bool
    @State private var scopeBundleID: String
    @State private var scopeAppName: String

    init(
        initialRule: GestureRule,
        isNew: Bool,
        language: AppLanguage,
        onSave: @escaping (GestureRule) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.isNew = isNew
        self.language = language
        self.onSave = onSave
        self.onCancel = onCancel

        _ruleID = State(initialValue: initialRule.id)
        _isEnabled = State(initialValue: initialRule.isEnabled)
        _fingers = State(initialValue: initialRule.trigger.fingers)
        _kind = State(initialValue: initialRule.trigger.kind)
        _useAppScope = State(initialValue: initialRule.scopeBundleID != nil)
        _scopeBundleID = State(initialValue: initialRule.scopeBundleID ?? "")
        _scopeAppName = State(initialValue: initialRule.scopeAppName ?? "")

        switch initialRule.action {
        case .keyboardShortcut(let code, let mods, let label):
            _actionCategory = State(initialValue: .shortcut)
            _keyCode = State(initialValue: code)
            _modifiers = State(initialValue: mods)
            _shortcutLabel = State(initialValue: label)
        case .builtIn(let b):
            _actionCategory = State(initialValue: .builtIn)
            _builtInAction = State(initialValue: b)
        case .middleClick:
            _actionCategory = State(initialValue: .middleClick)
        case .openApp(let bID, let name):
            _actionCategory = State(initialValue: .openApp)
            _appBundleID = State(initialValue: bID)
            _appName = State(initialValue: name)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(isNew ? L10n.t("เพิ่มท่าทางใหม่", "New Gesture Rule", lang: language) : L10n.t("แก้ไขท่าทาง", "Edit Gesture Rule", lang: language))
                .font(.headline)

            Form {
                Section(L10n.t("1. ท่าทาง (Trigger)", "1. Trigger", lang: language)) {
                    Stepper(value: $fingers, in: (kind.requiresMultipleFingers ? 2 : 1)...6) {
                        HStack {
                            Text(L10n.t("จำนวนนิ้ว", "Finger Count", lang: language))
                            Spacer()
                            Text(language == .th ? "\(fingers) นิ้ว" : "\(fingers) fingers")
                                .fontWeight(.semibold)
                                .monospacedDigit()
                        }
                    }

                    Picker(L10n.t("รูปแบบ", "Gesture", lang: language), selection: $kind) {
                        ForEach(GestureKind.allCases) { item in
                            Label(item.label(lang: language), systemImage: item.symbolName).tag(item)
                        }
                    }
                    .onChange(of: kind) { newKind in
                        if newKind.requiresMultipleFingers && fingers < 2 {
                            fingers = 2
                        }
                    }
                }

                Section(L10n.t("2. การทำงาน (Action)", "2. Action", lang: language)) {
                    Picker(L10n.t("ประเภท", "Type", lang: language), selection: $actionCategory) {
                        Text(L10n.t("คีย์ลัด (Shortcut)", "Shortcut", lang: language)).tag(ActionCategory.shortcut)
                        Text(L10n.t("คำสั่งสำเร็จรูป", "Built-in", lang: language)).tag(ActionCategory.builtIn)
                        Text(L10n.t("คลิกกลาง", "Middle-Click", lang: language)).tag(ActionCategory.middleClick)
                        Text(L10n.t("เปิดแอป", "Open App", lang: language)).tag(ActionCategory.openApp)
                    }
                    .pickerStyle(.segmented)

                    switch actionCategory {
                    case .shortcut:
                        HStack {
                            Text(L10n.t("คีย์ลัด", "Shortcut", lang: language))
                            Spacer()
                            ShortcutRecorderView(
                                keyCode: $keyCode,
                                modifiers: $modifiers,
                                displayLabel: $shortcutLabel,
                                language: language
                            )
                        }
                    case .builtIn:
                        Picker(L10n.t("คำสั่ง", "Command", lang: language), selection: $builtInAction) {
                            ForEach(BuiltInAction.allCases) { item in
                                Text(item.label(lang: language)).tag(item)
                            }
                        }
                    case .middleClick:
                        Text(L10n.t("ส่งคำสั่งคลิกกลาง (Middle-Click / Autoscroll)", "Trigger middle-click / Autoscroll", lang: language))
                            .font(.caption)
                            .foregroundColor(.secondary)
                    case .openApp:
                        HStack {
                            Text(appName.isEmpty ? L10n.t("ยังไม่เลือกแอป", "No app selected", lang: language) : appName)
                                .lineLimit(1)
                            Spacer()
                            Button(L10n.t("เลือกแอป...", "Choose App...", lang: language)) {
                                if let picked = pickApplication() {
                                    appBundleID = picked.bundleID
                                    appName = picked.name
                                }
                            }
                        }
                    }
                }

                Section(L10n.t("3. ขอบเขตแอป (Scope)", "3. App Scope", lang: language)) {
                    Toggle(L10n.t("ใช้เฉพาะแอปที่ระบุ", "Specific App Only", lang: language), isOn: $useAppScope)
                    if useAppScope {
                        HStack {
                            Text(scopeAppName.isEmpty ? L10n.t("ยังไม่เลือกแอป", "No app selected", lang: language) : scopeAppName)
                                .lineLimit(1)
                            Spacer()
                            Button(L10n.t("เลือกแอป...", "Choose App...", lang: language)) {
                                if let picked = pickApplication() {
                                    scopeBundleID = picked.bundleID
                                    scopeAppName = picked.name
                                }
                            }
                        }
                    }
                }
            }
            .formStyle(.grouped)

            HStack {
                Spacer()
                Button(L10n.t("ยกเลิก", "Cancel", lang: language), action: onCancel)
                    .keyboardShortcut(.cancelAction)
                Button(L10n.t("บันทึก", "Save", lang: language)) {
                    onSave(buildRule())
                }
                .buttonStyle(.borderedProminent)
                .disabled(actionCategory == .shortcut && shortcutLabel.isEmpty)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(16)
        .frame(width: 440, height: 430)
    }

    private func buildRule() -> GestureRule {
        let finalAction: GestureAction
        switch actionCategory {
        case .shortcut:
            finalAction = .keyboardShortcut(keyCode: keyCode, modifiers: modifiers, displayLabel: shortcutLabel)
        case .builtIn:
            finalAction = .builtIn(builtInAction)
        case .middleClick:
            finalAction = .middleClick
        case .openApp:
            finalAction = .openApp(bundleID: appBundleID, appName: appName)
        }

        let cleanScopeID = (useAppScope && !scopeBundleID.isEmpty) ? scopeBundleID : nil
        let cleanScopeName = cleanScopeID != nil ? scopeAppName : nil

        return GestureRule(
            id: ruleID,
            isEnabled: isEnabled,
            trigger: GestureTrigger(fingers: fingers, kind: kind),
            action: finalAction,
            scopeBundleID: cleanScopeID,
            scopeAppName: cleanScopeName
        )
    }

    private func pickApplication() -> (bundleID: String, name: String)? {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK,
              let url = panel.url,
              let bundle = Bundle(url: url),
              let bID = bundle.bundleIdentifier else {
            return nil
        }
        let name = FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
        return (bID, name)
    }
}
