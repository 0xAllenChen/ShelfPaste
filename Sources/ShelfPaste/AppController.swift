import AppKit
import SwiftUI
import Carbon
#if !APP_STORE
import ApplicationServices
#endif

enum AppDistribution {
    #if APP_STORE
    static let isAppStore = true
    #else
    static let isAppStore = false
    #endif
}

final class ShelfPanel: NSPanel {
    override var canBecomeKey: Bool { true }

    func animateEntrance(reduceMotion: Bool) {
        guard let view = contentView, let layer = view.layer else { return }
        layer.removeAnimation(forKey: "shelfEntrance")
        guard !reduceMotion else { return }

        // Animate only the presentation layer so immediate dismissal or resizing
        // never leaves the window at an intermediate position.
        let slide = CABasicAnimation(keyPath: "position.y")
        slide.isAdditive = true
        let distance = min(view.bounds.height * 0.55, 180)
        slide.fromValue = view.superview?.isFlipped == true ? distance : -distance
        slide.toValue = 0
        slide.duration = 0.24
        slide.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.8, 0.25, 1)
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 0
        fade.toValue = 1
        fade.duration = 0.15
        let entrance = CAAnimationGroup()
        entrance.animations = [slide, fade]
        entrance.duration = slide.duration
        layer.add(entrance, forKey: "shelfEntrance")
    }
}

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

    var currentLanguage: ResolvedLanguage {
        state?.resolvedLanguage ?? L10n.current(defaults: defaults)
    }

    func setLanguage(_ language: AppLanguage) {
        defaults.set(language.rawValue, forKey: L10n.languageKey)
        if state?.language != language { state?.language = language }
        refreshLocalizedChrome()
    }

    func refreshLocalizedChrome() {
        let lang = currentLanguage
        setupMenu()
        shelf?.title = L10n.shelfTitle(lang)
        auxiliary?.title = L10n.settingsTitle(lang)
        welcomeWindow?.title = L10n.t("Welcome to ShelfPaste", "欢迎使用 ShelfPaste", lang)
        guideWindow?.title = L10n.t("ShelfPaste Quick Guide", "ShelfPaste 使用指南", lang)
        if state != nil {
            configureKeys()
            state.refresh()
        } else {
            updateStatus()
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        defaults.register(defaults:["keepDays":30,"height":332,"direct":!AppDistribution.isAppStore,"shelfModifiers":cmdKey|shiftKey,
                                    "stackModifiers":cmdKey|shiftKey,"quickModifier":cmdKey,"plainModifier":shiftKey,"paused":false,"useOCR":true,
                                    L10n.languageKey:AppLanguage.system.rawValue])
        do {
            let support = try FileManager.default.url(for:.applicationSupportDirectory,in:.userDomainMask,appropriateFor:nil,create:true)
            library = try Library(at:support.appendingPathComponent("ShelfPaste",isDirectory:true))
        } catch { let alert = NSAlert(error:error); alert.runModal(); NSApp.terminate(nil); return }
        state = ShelfState(library, language: L10n.preference(defaults: defaults)); state.paused = defaults.bool(forKey:"paused")
        state.handle = { [weak self] action in self?.perform(action) }
        setupMenu()
        shelf = ShelfPanel(contentRect:.zero,styleMask:[.borderless],backing:.buffered,defer:false)
        shelf.animationBehavior = .none
        shelf.isFloatingPanel = true; shelf.level = .popUpMenu; shelf.backgroundColor = .clear; shelf.isOpaque = false
        shelf.hasShadow = true; shelf.isReleasedWhenClosed = false; shelf.hidesOnDeactivate = false
        shelf.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle]
        shelf.title = L10n.shelfTitle(currentLanguage)
        shelf.contentView = NSHostingView(rootView:ShelfView(state:state,library:library,resize:{ [weak self] y,end in self?.resize(y,end) }))
        shelf.contentView?.wantsLayer = true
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
        let lang = currentLanguage
        let bar = NSMenu(), app = NSMenu(), edit = NSMenu()
        let a = NSMenuItem(); a.submenu = app; bar.addItem(a)
        app.addItem(withTitle:L10n.quitApp(lang),action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let e = NSMenuItem(); e.submenu = edit; bar.addItem(e); edit.title = L10n.editMenu(lang)
        for (title,action,key) in [(L10n.undo(lang),"undo:","z"),(L10n.cut(lang),"cut:","x"),(L10n.copy(lang),"copy:","c"),(L10n.paste(lang),"paste:","v"),(L10n.selectAll(lang),"selectAll:","a")] {
            edit.addItem(withTitle:title,action:Selector(action),keyEquivalent:key)
        }
        NSApp?.mainMenu = bar
    }
    func configureKeys() {
        let shelfOK = keys.register(.shelf,code:Shortcut.shelf.currentKey,modifiers:Shortcut.shelf.currentModifiers)
        let stackOK = keys.register(.stack,code:Shortcut.stack.currentKey,modifiers:Shortcut.stack.currentModifiers)
        state.shortcutWarning = L10n.shortcutConflict(shelfFailed: !shelfOK, stackFailed: !stackOK, currentLanguage)
        updateStatus()
    }
    func updateStatus() {
        let lang = currentLanguage
        let image = NSImage(systemSymbolName:state.paused ? "pause.circle" : "clipboard",accessibilityDescription:"ShelfPaste")
        image?.isTemplate = true
        status?.button?.image = image
        status?.button?.toolTip = state.shortcutWarning ?? (state.paused ? L10n.statusPaused(lang) : L10n.shelfTitle(lang))
    }
    @objc func statusClick() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            let lang = currentLanguage
            let menu = NSMenu()
            for (title,sel) in [(L10n.clipboardHistory(lang),#selector(showShelf)),(L10n.guideMenuItem(lang),#selector(guide)),(L10n.settingsMenuItem(lang),#selector(settings)),(state.paused ? L10n.resumeRecording(lang) : L10n.pauseRecording(lang),#selector(pause)),(L10n.quitApp(lang),#selector(quit))] {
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
        state.presentationID = UUID()
        let height = min(max(136,defaults.double(forKey:"height")),screen.frame.height*0.8)
        shelf.setFrame(NSRect(x:screen.frame.minX,y:screen.frame.minY,width:screen.frame.width,height:height),display:true)
        if !shelf.isVisible {
            shelf.animateEntrance(reduceMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
        }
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
        #if APP_STORE
        if state?.accessibilityTrusted == true { state?.accessibilityTrusted = false }
        return false
        #else
        let trusted = AXIsProcessTrusted()
        if state?.accessibilityTrusted != trusted { state?.accessibilityTrusted = trusted }
        if trusted {
            accessibilityTimer?.invalidate(); accessibilityTimer = nil
            armStackPaste()
        }
        return trusted
        #endif
    }

    func watchAccessibility() {
        #if !APP_STORE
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
        #endif
    }

    #if APP_STORE
    @discardableResult
    func openAccessibilitySettings(
        prompt: () -> Bool = { false },
        openURL: (URL) -> Bool = { _ in false },
        openSettingsApp: () -> Void = {}
    ) -> Bool {
        if state?.accessibilityTrusted == true { state?.accessibilityTrusted = false }
        return false
    }
    #else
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
    #endif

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
            lastCount = clipboard.changeCount
            // Our own pasteboard changes skip poll(). Reuse the original records,
            // even when the clipboard holds a plain-text or combined representation.
            do { try library.promote(ids) } catch { library.notice = error.localizedDescription }
            return true
        } catch { library.notice = error.localizedDescription; return false }
    }
    func postShortcut(_ code: CGKeyCode, to app: NSRunningApplication) {
        #if !APP_STORE
        guard !app.isTerminated else { return }
        let source = CGEventSource(stateID:.privateState)
        for down in [true,false] {
            let event = CGEvent(keyboardEventSource:source,virtualKey:code,keyDown:down)
            event?.flags = .maskCommand; event?.postToPid(app.processIdentifier)
        }
        #endif
    }
    func paste(_ ids: [UUID],plain: Bool,copyOnly: Bool = false) {
        guard !ids.isEmpty, !pendingPaste, write(ids,plain:plain) else { return }
        let destination = target; hideShelf(restore:true)
        #if !APP_STORE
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
        #else
        _ = destination
        #endif
    }
    func perform(_ action: ShelfState.Action) {
        switch action {
        case let .recall(id):
            guard shelf.isVisible, !pendingPaste, write([id], plain:false) else { return }
            state.refresh()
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
            if let link = p.webURL { NSWorkspace.shared.open(link) }
            else {
                #if !APP_STORE
                for file in p.files { NSWorkspace.shared.open(file) }
                #else
                _ = write([id],plain:false)
                #endif
            }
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
