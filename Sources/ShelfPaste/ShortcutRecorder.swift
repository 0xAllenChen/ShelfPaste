import SwiftUI
import AppKit
import Carbon

struct Shortcut: Equatable {
    let name: String
    let key: Int
    let modifiers: Int
    let label: String
    static let shelf = Shortcut(name:"shelf",key:kVK_ANSI_V,modifiers:cmdKey|shiftKey,label:"V")
    static let stack = Shortcut(name:"stack",key:kVK_ANSI_C,modifiers:cmdKey|shiftKey,label:"C")
    static let previous = Shortcut(name:"previousBoard",key:kVK_LeftArrow,modifiers:cmdKey,label:"←")
    static let next = Shortcut(name:"nextBoard",key:kVK_RightArrow,modifiers:cmdKey,label:"→")
    static let all = [shelf,stack,previous,next]

    var currentKey: Int { UserDefaults.standard.object(forKey:name+"Key") as? Int ?? key }
    var currentModifiers: Int { UserDefaults.standard.object(forKey:name+"Modifiers") as? Int ?? modifiers }
    var description: String { description(for: L10n.current()) }
    func description(for language: ResolvedLanguage) -> String {
        let rawLabel = UserDefaults.standard.string(forKey:name+"Label") ?? label
        let displayLabel: String
        if currentKey == kVK_Space || rawLabel == "Space" || rawLabel == "空格" {
            displayLabel = L10n.spaceKey(language)
        } else {
            displayLabel = Self.specialKeyNames[currentKey] ?? rawLabel
        }
        return Self.glyphs(currentModifiers) + displayLabel
    }
    static let specialKeyNames: [Int: String] = [
        kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
        kVK_Return: "↩", kVK_ANSI_KeypadEnter: "⌤", kVK_Tab: "⇥",
        kVK_Delete: "⌫", kVK_ForwardDelete: "⌦",
        kVK_Home: "↖", kVK_End: "↘", kVK_PageUp: "⇞", kVK_PageDown: "⇟",
        kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5",
        kVK_F6: "F6", kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10",
        kVK_F11: "F11", kVK_F12: "F12", kVK_F13: "F13", kVK_F14: "F14", kVK_F15: "F15",
        kVK_F16: "F16", kVK_F17: "F17", kVK_F18: "F18", kVK_F19: "F19", kVK_F20: "F20"
    ]
    static func flags(_ e: NSEvent.ModifierFlags) -> Int {
        (e.contains(.control) ? controlKey : 0) | (e.contains(.option) ? optionKey : 0) |
        (e.contains(.shift) ? shiftKey : 0) | (e.contains(.command) ? cmdKey : 0)
    }
    static func glyphs(_ flags: Int) -> String {
        [(controlKey,"⌃"),(optionKey,"⌥"),(shiftKey,"⇧"),(cmdKey,"⌘")].filter { flags & $0.0 != 0 }.map(\.1).joined()
    }
    static func printableTitle(forKeyCode code: Int, characters: String?) -> String? {
        if code == kVK_Space { return "Space" }
        if let special = specialKeyNames[code] { return special }
        guard let raw = characters?.uppercased(), !raw.isEmpty else { return nil }
        guard raw.unicodeScalars.allSatisfy({ scalar in
            !CharacterSet.controlCharacters.contains(scalar) && scalar.value >= 0x20 && scalar.value != 0x7F && !(0xF700...0xF8FF).contains(scalar.value)
        }) else { return nil }
        return raw
    }
    func matches(_ event: NSEvent) -> Bool { currentKey == Int(event.keyCode) && currentModifiers == Self.flags(event.modifierFlags) }
    func record(_ event: NSEvent) -> Bool {
        let code = Int(event.keyCode), modifiers = Self.flags(event.modifierFlags)
        guard modifiers & (cmdKey|controlKey|optionKey) != 0,
              !Self.all.contains(where:{ $0 != self && $0.currentKey == code && $0.currentModifiers == modifiers }),
              !([kVK_ANSI_C,kVK_ANSI_V,kVK_ANSI_X,kVK_ANSI_Q].contains(code) && modifiers == cmdKey) else { return false }
        guard let title = Self.printableTitle(forKeyCode: code, characters: event.charactersIgnoringModifiers) else { return false }
        let defaults = UserDefaults.standard
        defaults.set(code,forKey:name+"Key"); defaults.set(modifiers,forKey:name+"Modifiers"); defaults.set(title,forKey:name+"Label")
        return true
    }
    func reset() { for suffix in ["Key","Modifiers","Label"] { UserDefaults.standard.removeObject(forKey:name+suffix) } }
}

struct ShortcutRecorder: NSViewRepresentable {
    let shortcut: Shortcut
    let controller: AppController
    var language: ResolvedLanguage = L10n.current()
    func makeNSView(context: Context) -> RecorderButton {
        let button = RecorderButton(); button.shortcut = shortcut; button.controller = controller; button.language = language
        button.bezelStyle = .rounded; button.target = button; button.action = #selector(RecorderButton.beginRecording)
        button.setAccessibilityLabel(L10n.recordShortcutLabel(language)); return button
    }
    func updateNSView(_ button: RecorderButton,context: Context) {
        button.language = language
        button.setAccessibilityLabel(L10n.recordShortcutLabel(language))
        if button.monitor == nil { button.title = shortcut.description(for: language) }
        else { button.title = L10n.pressShortcutPrompt(language) }
    }
}
final class RecorderButton: NSButton {
    var shortcut = Shortcut.shelf
    weak var controller: AppController?
    var language: ResolvedLanguage = L10n.current()
    var monitor: Any?
    var resignObserver: NSObjectProtocol?
    @objc func beginRecording() {
        if monitor != nil { endRecording(); return }
        guard let window else { return }
        controller?.keys.unregister(.shelf); controller?.keys.unregister(.stack)
        title = L10n.pressShortcutPrompt(language)
        resignObserver = NotificationCenter.default.addObserver(forName:NSWindow.didResignKeyNotification,object:window,queue:.main) { [weak self] _ in self?.endRecording() }
        monitor = NSEvent.addLocalMonitorForEvents(matching:.keyDown) { [weak self] event in
            guard let self else { return event }
            if event.keyCode == kVK_Escape { self.endRecording(); return nil }
            if self.shortcut.record(event) { self.endRecording() } else { NSSound.beep() }
            return nil
        }
    }
    func endRecording() {
        if let monitor { NSEvent.removeMonitor(monitor); self.monitor = nil }
        if let resignObserver { NotificationCenter.default.removeObserver(resignObserver); self.resignObserver = nil }
        title = shortcut.description(for: language); controller?.configureKeys()
    }
    override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); if window == nil && monitor != nil { endRecording() } }
}
