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
    var description: String {
        Self.glyphs(currentModifiers) + (UserDefaults.standard.string(forKey:name+"Label") ?? label)
    }
    static func flags(_ e: NSEvent.ModifierFlags) -> Int {
        (e.contains(.control) ? controlKey : 0) | (e.contains(.option) ? optionKey : 0) |
        (e.contains(.shift) ? shiftKey : 0) | (e.contains(.command) ? cmdKey : 0)
    }
    static func glyphs(_ flags: Int) -> String {
        [(controlKey,"⌃"),(optionKey,"⌥"),(shiftKey,"⇧"),(cmdKey,"⌘")].filter { flags & $0.0 != 0 }.map(\.1).joined()
    }
    func matches(_ event: NSEvent) -> Bool { currentKey == Int(event.keyCode) && currentModifiers == Self.flags(event.modifierFlags) }
    func record(_ event: NSEvent) -> Bool {
        let code = Int(event.keyCode), modifiers = Self.flags(event.modifierFlags)
        guard modifiers & (cmdKey|controlKey|optionKey) != 0,
              !Self.all.contains(where:{ $0 != self && $0.currentKey == code && $0.currentModifiers == modifiers }),
              !([kVK_ANSI_C,kVK_ANSI_V,kVK_ANSI_X,kVK_ANSI_Q].contains(code) && modifiers == cmdKey) else { return false }
        let names = [kVK_LeftArrow:"←",kVK_RightArrow:"→",kVK_UpArrow:"↑",kVK_DownArrow:"↓",kVK_Space:"空格",kVK_Return:"↩",kVK_Tab:"⇥"]
        guard let title = names[code] ?? event.charactersIgnoringModifiers?.uppercased(), !title.isEmpty else { return false }
        let defaults = UserDefaults.standard
        defaults.set(code,forKey:name+"Key"); defaults.set(modifiers,forKey:name+"Modifiers"); defaults.set(title,forKey:name+"Label")
        return true
    }
    func reset() { for suffix in ["Key","Modifiers","Label"] { UserDefaults.standard.removeObject(forKey:name+suffix) } }
}

struct ShortcutRecorder: NSViewRepresentable {
    let shortcut: Shortcut
    let controller: AppController
    func makeNSView(context: Context) -> RecorderButton {
        let button = RecorderButton(); button.shortcut = shortcut; button.controller = controller
        button.bezelStyle = .rounded; button.target = button; button.action = #selector(RecorderButton.beginRecording)
        button.setAccessibilityLabel("录制快捷键"); return button
    }
    func updateNSView(_ button: RecorderButton,context: Context) { if button.monitor == nil { button.title = shortcut.description } }
}
final class RecorderButton: NSButton {
    var shortcut = Shortcut.shelf
    weak var controller: AppController?
    var monitor: Any?
    var resignObserver: NSObjectProtocol?
    @objc func beginRecording() {
        if monitor != nil { endRecording(); return }
        guard let window else { return }
        controller?.keys.unregister(.shelf); controller?.keys.unregister(.stack)
        title = "请按组合键…"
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
        title = shortcut.description; controller?.configureKeys()
    }
    override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); if window == nil && monitor != nil { endRecording() } }
}
