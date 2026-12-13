import AppKit
import SwiftUI
import Carbon
import ApplicationServices

final class ShelfPanel: NSPanel { override var canBecomeKey: Bool { true } }

final class AppController: NSObject, NSApplicationDelegate {
    let defaults: UserDefaults
    let clipboard: NSPasteboard
    init(defaults: UserDefaults = .standard, clipboard: NSPasteboard = .general) {
        self.defaults = defaults; self.clipboard = clipboard; super.init()
    }
    var library: Library!
    var state: ShelfState!
    let keys = HotKeys()
    var shelf: ShelfPanel!
    var status: NSStatusItem!
    var stackPanel: NSPanel?
    var auxiliary: NSWindow?
    var welcomeWindow: NSWindow?
    var guideWindow: NSWindow?
    var target: NSRunningApplication?
    var timer: Timer?
    var accessibilityTimer: Timer?
    var lastCount = 0
    var localMonitor: Any?
    var focusObserver: NSObjectProtocol?
    var activeObserver: NSObjectProtocol?
    var activationObserver: NSObjectProtocol?
    var lastExternal: NSRunningApplication?
    var stackUndo: [UUID]?
    var stackPassThrough = false
    var pendingPaste = false
    var draggingFromY: (CGFloat,CGFloat)?
    var nextPrune = Date.distantPast

    func applicationDidFinishLaunching(_ notification: Notification) {
        defaults.register(defaults:["keepDays":30,"height":332,"direct":true,"shelfModifiers":cmdKey|shiftKey,
                                    "stackModifiers":cmdKey|shiftKey,"quickModifier":cmdKey,"plainModifier":shiftKey,"paused":false,"useOCR":true])
        do {
            let support = try FileManager.default.url(for:.applicationSupportDirectory,in:.userDomainMask,appropriateFor:nil,create:true)
            library = try Library(at:support.appendingPathComponent("ShelfPaste",isDirectory:true))
        } catch { let alert = NSAlert(error:error); alert.runModal(); NSApp.terminate(nil); return }
        state = ShelfState(library); state.paused = defaults.bool(forKey:"paused")
        state.handle = { [weak self] action in self?.perform(action) }
        setupMenu()
        shelf = ShelfPanel(contentRect:.zero,styleMask:[.borderless],backing:.buffered,defer:false)
        shelf.isFloatingPanel = true; shelf.level = .popUpMenu; shelf.backgroundColor = .clear; shelf.isOpaque = false
        shelf.hasShadow = true; shelf.isReleasedWhenClosed = false; shelf.hidesOnDeactivate = false
        shelf.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle]
        shelf.title = "ShelfPaste · 剪贴板历史"
        shelf.contentView = NSHostingView(rootView:ShelfView(state:state,library:library,resize:{ [weak self] y,end in self?.resize(y,end) }))
        status = NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        status.button?.target = self; status.button?.action = #selector(statusClick)
        status.button?.sendAction(on:[.leftMouseUp,.rightMouseUp]); updateStatus()
        keys.onPress = { [weak self] slot in self?.hotKey(slot) }; configureKeys()
        localMonitor = NSEvent.addLocalMonitorForEvents(matching:[.keyDown,.flagsChanged,.scrollWheel]) { [weak self] event in
            guard let self else { return event }
            return self.keyEvent(event)
        }
        activationObserver = NSWorkspace.shared.notificationCenter.addObserver(forName:NSWorkspace.didActivateApplicationNotification,object:nil,queue:.main) { [weak self] note in
            if let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
               app.processIdentifier != ProcessInfo.processInfo.processIdentifier { self?.lastExternal = app }
        }
        focusObserver = NotificationCenter.default.addObserver(forName:NSApplication.didResignActiveNotification,object:nil,queue:.main) { [weak self] _ in
            self?.shelf.orderOut(nil)
        }
        activeObserver = NotificationCenter.default.addObserver(forName:NSApplication.didBecomeActiveNotification,object:nil,queue:.main) { [weak self] _ in
            self?.refreshAccessibility()
        }
        if let front = NSWorkspace.shared.frontmostApplication, front != .current { lastExternal = front }
        if defaults.bool(forKey:"didWelcome") { startRecording() } else { welcome() }
    }
    func applicationShouldHandleReopen(_ sender: NSApplication,hasVisibleWindows flag: Bool) -> Bool { showShelf(); return true }
    func setupMenu() {
        let bar = NSMenu(), app = NSMenu(), edit = NSMenu()
        let a = NSMenuItem(); a.submenu = app; bar.addItem(a)
        app.addItem(withTitle:"退出 ShelfPaste",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let e = NSMenuItem(); e.submenu = edit; bar.addItem(e); edit.title = "编辑"
        for (title,action,key) in [("撤销","undo:","z"),("剪切","cut:","x"),("拷贝","copy:","c"),("粘贴","paste:","v"),("全选","selectAll:","a")] {
            edit.addItem(withTitle:title,action:Selector(action),keyEquivalent:key)
        }
        NSApp.mainMenu = bar
    }
    func configureKeys() {
        let shelfOK = keys.register(.shelf,code:Shortcut.shelf.currentKey,modifiers:Shortcut.shelf.currentModifiers)
        let stackOK = keys.register(.stack,code:Shortcut.stack.currentKey,modifiers:Shortcut.stack.currentModifiers)
        let failed = [(shelfOK,"剪贴板"),(stackOK,"堆栈")].filter { !$0.0 }.map { $0.1 }
        state.shortcutWarning = failed.isEmpty ? nil : "\(failed.joined(separator:"和"))快捷键已被占用。可在设置中更换组合键。"
        updateStatus()
    }
    func updateStatus() {
        status?.button?.image = NSImage(systemSymbolName:state.paused ? "pause.circle" : "clipboard",accessibilityDescription:"ShelfPaste")
        status?.button?.toolTip = state.shortcutWarning ?? (state.paused ? "ShelfPaste · 已暂停" : "ShelfPaste · 剪贴板历史")
    }
    @objc func statusClick() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            let menu = NSMenu()
            for (title,sel) in [("剪贴板历史",#selector(showShelf)),("使用指南与快捷键…",#selector(guide)),("设置…",#selector(settings)),(state.paused ? "恢复记录":"暂停记录",#selector(pause)),("退出 ShelfPaste",#selector(quit))] {
                let item = menu.addItem(withTitle:title,action:sel,keyEquivalent:""); item.target = self
            }
            status.menu = menu; status.button?.performClick(nil); status.menu = nil
        } else { toggleShelf() }
    }
    func hotKey(_ slot: HotKeys.Slot) {
        if !defaults.bool(forKey:"didWelcome") { welcome(); return }
        if NSApp.modalWindow != nil { return }
        switch slot {
        case .shelf: toggleShelf()
        case .stack: startStack(shelf.isVisible ? state.selected : [])
        case .next: if !stackPassThrough { pasteStack(at:0) }
        case .all: pasteAll()
        }
    }
    func toggleShelf() { if shelf.isVisible { hideShelf(restore:true) } else { showShelf() } }
    @objc func showShelf() {
        if !defaults.bool(forKey:"didWelcome") { welcome(); return }
        guard let screen = NSScreen.screens.first(where:{ $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main else { return }
        let front = NSWorkspace.shared.frontmostApplication
        target = front != .current ? front : lastExternal
        poll(); state.showBoard(nil); state.quickKeys = false
        let height = min(max(136,defaults.double(forKey:"height")),screen.frame.height*0.8)
        shelf.setFrame(NSRect(x:screen.frame.minX,y:screen.frame.minY,width:screen.frame.width,height:height),display:true)
        NSApp.activate(ignoringOtherApps:true); shelf.makeKeyAndOrderFront(nil)
    }
    func resize(_ y: CGFloat,_ end: Bool) {
        if draggingFromY == nil { draggingFromY = (shelf.frame.maxY,shelf.frame.height) }
        guard let (start,h) = draggingFromY, let screen = shelf.screen else { return }
        var frame = shelf.frame
        frame.size.height = min(max(136,h+y-start),screen.frame.height*0.8)
        shelf.setFrame(frame,display:true)
        if end { defaults.set(frame.height,forKey:"height"); draggingFromY = nil }
    }
    func hideShelf(restore: Bool) {
        shelf.orderOut(nil)
        if restore, let target, !target.isTerminated { target.activate(options:[]) }
    }
    @objc func settings() { showSettings() }
    @objc func guide() { showGuide() }
    @objc func pause() { state.paused.toggle(); defaults.set(state.paused,forKey:"paused"); lastCount = clipboard.changeCount; updateStatus() }
    @objc func quit() { NSApp.terminate(nil) }

    static let accessibilitySettingsURLs: [URL] = [
        "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility",
        "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Accessibility"
    ].compactMap(URL.init(string:))

    @discardableResult
    func refreshAccessibility() -> Bool {
        let trusted = AXIsProcessTrusted()
        if state?.accessibilityTrusted != trusted { state?.accessibilityTrusted = trusted }
        if trusted {
            accessibilityTimer?.invalidate(); accessibilityTimer = nil
            armStackPaste()
        }
        return trusted
    }

    func watchAccessibility() {
        accessibilityTimer?.invalidate()
        let deadline = Date().addingTimeInterval(120)
        let watcher = Timer(timeInterval:1.0,repeats:true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }
            let visible = (self.auxiliary?.isVisible == true) || (self.welcomeWindow?.isVisible == true) || (self.guideWindow?.isVisible == true)
            if self.refreshAccessibility() || !visible || Date() >= deadline {
                timer.invalidate()
                if self.accessibilityTimer === timer { self.accessibilityTimer = nil }
            }
        }
        accessibilityTimer = watcher
        RunLoop.main.add(watcher,forMode:.common)
    }

    @discardableResult
    func openAccessibilitySettings(
        prompt: () -> Bool = {
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String:true] as CFDictionary
            return AXIsProcessTrustedWithOptions(options)
        },
        openURL: (URL) -> Bool = { NSWorkspace.shared.open($0) },
        openSettingsApp: () -> Void = {
            let app = URL(fileURLWithPath:"/System/Applications/System Settings.app")
            NSWorkspace.shared.openApplication(at:app,configuration:NSWorkspace.OpenConfiguration())
        }
    ) -> Bool {
        let trusted = prompt()
        if state?.accessibilityTrusted != trusted { state?.accessibilityTrusted = trusted }
        if trusted {
            armStackPaste()
            return true
        }
        var opened = false
        for url in Self.accessibilitySettingsURLs {
            if openURL(url) { opened = true; break }
        }
        if !opened { openSettingsApp() }
        watchAccessibility()
        return false
    }

    func poll() {
        if Date() >= nextPrune {
            nextPrune = Date().addingTimeInterval(3600)
            let days = defaults.integer(forKey:"keepDays")
            if days > 0 { state.attempt { try library.expire(olderThan:Date().addingTimeInterval(-Double(days)*86400)) } }
        }
        let pb = clipboard, count = pb.changeCount
        guard count != lastCount else { return }
        lastCount = count
        guard !state.paused else { return }
        let source = NSWorkspace.shared.frontmostApplication
        let bundle = source?.bundleIdentifier ?? ""
        guard !Set(defaults.stringArray(forKey:"ignoredApps") ?? []).contains(bundle),
              let payload = Payload(reading:pb), pb.changeCount == count else { return }
        state.attempt {
            let id = try library.capture(payload,source:source?.localizedName ?? "Mac",bundleID:bundle)
            if defaults.bool(forKey:"useOCR") { library.recognize(id) }
            if state.stackOpen { addToStack([id]) }
        }
    }
    func write(_ ids: [UUID],plain: Bool) -> Bool {
        do {
            let payloads = try ids.map(library.payload)
            guard Payload.write(payloads,to:clipboard,plain:plain) else { NSSound.beep(); return false }
            lastCount = clipboard.changeCount; return true
        } catch { library.notice = error.localizedDescription; return false }
    }
    func postShortcut(_ code: CGKeyCode, to app: NSRunningApplication) {
        guard !app.isTerminated else { return }
        let source = CGEventSource(stateID:.privateState)
        for down in [true,false] {
            let event = CGEvent(keyboardEventSource:source,virtualKey:code,keyDown:down)
            event?.flags = .maskCommand; event?.postToPid(app.processIdentifier)
        }
    }
    func paste(_ ids: [UUID],plain: Bool,copyOnly: Bool = false) {
        guard !ids.isEmpty, !pendingPaste, write(ids,plain:plain) else { return }
        let destination = target; hideShelf(restore:true)
        guard !copyOnly,defaults.bool(forKey:"direct"), AXIsProcessTrusted(), let destination, !destination.isTerminated else { return }
        pendingPaste = true
        let count = lastCount
        func deliver(_ attempts: Int) {
            guard clipboard.changeCount == count else { self.pendingPaste = false; return }
            if destination.isActive { self.postShortcut(CGKeyCode(kVK_ANSI_V),to:destination); self.pendingPaste = false }
            else if attempts > 0 { DispatchQueue.main.asyncAfter(deadline:.now()+0.03) { deliver(attempts-1) } }
            else { self.pendingPaste = false }
        }
        DispatchQueue.main.asyncAfter(deadline:.now()+0.04) { deliver(12) }
    }
    func perform(_ action: ShelfState.Action) {
        switch action {
        case let .paste(ids,plain): paste(ids,plain:plain)
        case let .copy(ids): paste(ids,plain:false,copyOnly:true)
        case .close: hideShelf(restore:true)
        case .pause: pause()
        case .quit: quit()
        case .settings: settings()
        case .guide: guide()
        case let .preview(id): preview(id)
        case let .open(id):
            guard let p = try? library.payload(id) else { return }
            hideShelf(restore:false)
            if let link = p.webURL { NSWorkspace.shared.open(link) } else { for file in p.files { NSWorkspace.shared.open(file) } }
        case .newText: editText(nil)
        case let .edit(id): editText(id)
        case let .rename(id): rename(id)
        case let .boardEditor(board): editBoard(board)
        case let .deleteBoard(board): deleteBoard(board)
        case let .stack(ids): startStack(ids)
        case let .popStack(index): pasteStack(at:index)
        case .closeStack: closeStack()
        case .undoStack: if let previous = stackUndo { state.stack = previous; stackUndo = nil; armStackPaste() }
        case .pasteAll: pasteAll()
        case let .stackDropped(providers): stackDrop(providers)
        }
    }
}
