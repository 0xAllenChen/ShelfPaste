import AppKit
import Carbon
import SwiftUI
import Testing
@testable import ShelfPaste

private func isolatedLibrary() throws -> Library {
    try Library(at:FileManager.default.temporaryDirectory.appendingPathComponent("ShelfPasteTest-" + UUID().uuidString))
}

@Test func richTextAndFileListsRoundTrip() throws {
    let board = NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    let rich = try NSAttributedString(string:"测试",attributes:[.font:NSFont.boldSystemFont(ofSize:18)]).data(from:NSRange(location:0,length:2),documentAttributes:[.documentType:NSAttributedString.DocumentType.rtf])
    let item = Payload(items:[[NSPasteboard.PasteboardType.rtf.rawValue:rich,NSPasteboard.PasteboardType.string.rawValue:Data("测试".utf8)]])
    #expect(Payload.write([item],to:board,plain:false))
    #expect(Payload(reading:board) == item)
    #expect(Payload.write([item],to:board,plain:true))
    #expect(board.string(forType:.string) == "测试")
    #expect(board.data(forType:.rtf) == nil)
    let urls = ["file:///tmp/a.txt","file:///tmp/b.pdf"]
    let files = Payload(items:urls.map { [NSPasteboard.PasteboardType.fileURL.rawValue:Data($0.utf8)] })
    #expect(Payload.write([files],to:board,plain:false))
    let read = try #require(Payload(reading:board))
    #expect(read.files.map(\.absoluteString) == urls)
    #expect(read.kind == .file)
}
@Test func privatePasteboardsAreIgnored() {
    let board = NSPasteboard.withUniqueName(); defer { board.releaseGlobally() }
    for type in Payload.sensitiveTypes {
        let item = NSPasteboardItem(); item.setString("fixture",forType:.string); item.setString("",forType:.init(type))
        board.clearContents(); board.writeObjects([item])
        #expect(Payload(reading:board) == nil)
    }
}
@Test func numericColorLinkAndMultilineText() {
    #expect(Payload(text:"#B0A").kind == .color)
    #expect(Payload(text:"https://example.org/path").kind == .link)
    #expect(Payload(text:"https://example.org/\nnotes").kind == .text)
    let board = NSPasteboard.withUniqueName(); defer { board.releaseGlobally() }
    #expect(Payload.write([Payload(text:"甲"),Payload(text:"乙")],to:board,plain:false))
    #expect(board.string(forType:.string) == "甲\n乙")
}
@Test func pinboardsRetentionSearchAndRelaunch() throws {
    let lib = try isolatedLibrary(); defer { try? FileManager.default.removeItem(at:lib.directory) }
    let date = Date(timeIntervalSince1970:1000)
    let first = try lib.capture(Payload(text:"Old note"),source:"Notes",bundleID:"test.notes",now:date)
    let board = try lib.addBoard("项目",color:3); try lib.pin([first,first],to:board)
    let fresh = try lib.capture(Payload(text:"https://example.org"),source:"Safari",bundleID:"test.browser")
    #expect(try lib.capture(Payload(text:"https://example.org"),source:"Safari",bundleID:"test.browser") == fresh)
    try lib.expire(olderThan:Date(timeIntervalSince1970:2000))
    let restarted = try Library(at:lib.directory)
    #expect(restarted.results(board:nil,query:"",kind:nil,app:nil,since:nil).map(\.id) == [fresh])
    #expect(restarted.results(board:board,query:"",kind:nil,app:nil,since:nil).map(\.id) == [first])
    #expect(restarted.results(board:nil,query:"OLD",kind:.text,app:"Notes",since:nil).map(\.id) == [first])
    #expect(try restarted.payload(first).plain == "Old note")
}
@Test func undoEditAndDeletionPreserveLaterCopies() throws {
    let lib = try isolatedLibrary(); defer { try? FileManager.default.removeItem(at:lib.directory) }
    let first = try lib.capture(Payload(text:"original"),source:"App",bundleID:"a")
    let b = try lib.addBoard("Pinned",color:1); try lib.pin([first],to:b)
    let updated = try lib.replace(first,with:Payload(text:"revised"))
    #expect(lib.index.boards.last?.members == [updated])
    let later = try lib.capture(Payload(text:"later"),source:"App",bundleID:"a")
    try lib.undo()
    #expect(lib.index.clips.map(\.id) == [later,first])
    #expect(try lib.payload(first).plain == "original")
    try lib.remove([first],board:b)
    #expect(lib.index.boards.last?.members.isEmpty == true)
    #expect(lib.index.clips.contains(where:{ $0.id == first }))
    try lib.remove([first],board:nil); try lib.undo()
    #expect(try lib.payload(first).plain == "original")
}
@Test @MainActor func keyboardRangeAndBoardNavigation() throws {
    let lib = try isolatedLibrary(); defer { try? FileManager.default.removeItem(at:lib.directory) }
    for item in ["alpha","bravo","charlie"] { _ = try lib.capture(Payload(text:item),source:"App",bundleID:"a") }
    let state = ShelfState(lib)
    state.move(1,extend:true); #expect(state.selected.count == 2)
    state.move(1,extend:true); #expect(state.selected.count == 3)
    state.move(-1,extend:true); #expect(state.selected.count == 2)
    state.stepBoard(1); #expect(state.board == lib.index.boards[0].id)
    state.query = "BRAVO"; #expect(state.visible.map(\.text) == ["bravo"])
}
@Test @MainActor func imageAndShelfLayout() throws {
    let lib = try isolatedLibrary(); defer { try? FileManager.default.removeItem(at:lib.directory) }
    // An original landscape fixture makes the image card distinguishable from a color swatch.
    let ctx = try #require(CGContext(data:nil,width:600,height:400,bitsPerComponent:8,bytesPerRow:2400,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue))
    let sky = try #require(CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:[
        CGColor(srgbRed:0.98,green:0.79,blue:0.60,alpha:1),
        CGColor(srgbRed:0.49,green:0.70,blue:0.78,alpha:1)
    ] as CFArray,locations:[0,1]))
    ctx.drawLinearGradient(sky,start:CGPoint(x:0,y:120),end:CGPoint(x:0,y:400),options:[.drawsBeforeStartLocation])
    ctx.setFillColor(CGColor(srgbRed:1,green:0.91,blue:0.71,alpha:1))
    ctx.fillEllipse(in:CGRect(x:374,y:243,width:72,height:72))
    func ridge(_ color: CGColor, _ points: [CGPoint]) {
        ctx.beginPath(); ctx.move(to:.zero)
        ctx.addLines(between:points); ctx.addLine(to:CGPoint(x:600,y:0)); ctx.closePath()
        ctx.setFillColor(color); ctx.fillPath()
    }
    ridge(CGColor(srgbRed:0.46,green:0.57,blue:0.62,alpha:1),
          [CGPoint(x:0,y:145),CGPoint(x:104,y:214),CGPoint(x:156,y:195),CGPoint(x:267,y:279),CGPoint(x:390,y:180),CGPoint(x:481,y:233),CGPoint(x:600,y:171)])
    ridge(CGColor(srgbRed:0.23,green:0.40,blue:0.43,alpha:1),
          [CGPoint(x:0,y:117),CGPoint(x:121,y:175),CGPoint(x:215,y:147),CGPoint(x:306,y:188),CGPoint(x:427,y:107),CGPoint(x:545,y:168),CGPoint(x:600,y:151)])
    ridge(CGColor(srgbRed:0.10,green:0.25,blue:0.27,alpha:1),
          [CGPoint(x:0,y:73),CGPoint(x:98,y:126),CGPoint(x:228,y:79),CGPoint(x:353,y:106),CGPoint(x:472,y:55),CGPoint(x:600,y:112)])
    let image = try #require(ctx.makeImage())
    let png = try #require(NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:]))
    let now = Date()
    _ = try lib.capture(Payload(text:"#548C96"),source:"数码测色计",bundleID:"com.apple.DigitalColorMeter",now:now.addingTimeInterval(-780))
    _ = try lib.capture(Payload(text:"https://example.org/trail"),source:"Safari",bundleID:"com.apple.Safari",now:now.addingTimeInterval(-420))
    let id = try lib.capture(Payload(items:[[NSPasteboard.PasteboardType.png.rawValue:png]]),source:"预览",bundleID:"com.apple.Preview",now:now.addingTimeInterval(-180))
    #expect(lib.index.clips[0].detail == "600 × 400")
    #expect(lib.thumbnail(id) != nil)
    #expect(try lib.payload(id).imageData == png)
    _ = try lib.capture(Payload(text:"周末徒步\n\n下载离线地图\n带上风衣和水"),source:"备忘录",bundleID:"com.apple.Notes",now:now)
    let state = ShelfState(lib)
    let hosting = NSHostingView(rootView:ShelfView(state:state,library:lib,resize:{_,_ in}))
    let window = NSWindow(contentRect:NSRect(x:0,y:0,width:1102,height:332),styleMask:.borderless,backing:.buffered,defer:false)
    window.contentView = hosting; window.displayIfNeeded(); hosting.layoutSubtreeIfNeeded()
    #expect(hosting.bounds.width == 1102 && hosting.bounds.height == 332)
    func render(_ view: some View, width: CGFloat, height: CGFloat, to fileURL: URL) throws {
        let host = NSHostingView(rootView: view)
        let win = NSWindow(contentRect:NSRect(x:0,y:0,width:width,height:height),styleMask:.borderless,backing:.buffered,defer:false)
        win.isOpaque = false; win.backgroundColor = .clear
        win.contentView = host; win.displayIfNeeded(); host.layoutSubtreeIfNeeded()
        let rep = try #require(host.bitmapImageRepForCachingDisplay(in:host.bounds)); host.cacheDisplay(in:host.bounds,to:rep)
        let rendered = try #require(rep.representation(using:.png,properties:[:]))
        try rendered.write(to:fileURL)
    }
    if let path = ProcessInfo.processInfo.environment["SHELFPASTE_RENDER_PATH"] {
        let rep = try #require(hosting.bitmapImageRepForCachingDisplay(in:hosting.bounds)); hosting.cacheDisplay(in:hosting.bounds,to:rep)
        let rendered = try #require(rep.representation(using:.png,properties:[:]))
        try rendered.write(to:URL(fileURLWithPath:path))
    }
    if let dir = ProcessInfo.processInfo.environment["SHELFPASTE_PREVIEW_DIR"] {
        let base = URL(fileURLWithPath:dir,isDirectory:true)
        try render(ShelfView(state:state,library:lib,resize:{_,_ in}), width:1102, height:332, to:base.appendingPathComponent("Clipboard.png"))

        let previousQuick = UserDefaults.standard.object(forKey:"quickModifier")
        UserDefaults.standard.set(cmdKey,forKey:"quickModifier")
        defer {
            if let previousQuick { UserDefaults.standard.set(previousQuick,forKey:"quickModifier") }
            else { UserDefaults.standard.removeObject(forKey:"quickModifier") }
        }
        let searchState = ShelfState(lib)
        searchState.searching = true; searchState.quickKeys = true
        try render(ShelfView(state:searchState,library:lib,resize:{_,_ in}), width:1102, height:332, to:base.appendingPathComponent("Search.png"))

        let compactState = ShelfState(lib)
        try render(ShelfView(state:compactState,library:lib,resize:{_,_ in}), width:896, height:186, to:base.appendingPathComponent("Compact.png"))

        let stackState = ShelfState(lib)
        stackState.stackOpen = true
        stackState.stack = lib.index.clips.map(\.id)
        try render(StackView(state:stackState,library:lib,remove:{ _ in }), width:300, height:290, to:base.appendingPathComponent("Stack.png"))
    }
}

@Test func boardMovesAndInBoardOrdering() throws {
    let lib = try isolatedLibrary(); defer { try? FileManager.default.removeItem(at:lib.directory) }
    let a = try lib.capture(Payload(text:"A"),source:"App",bundleID:"a")
    let b = try lib.capture(Payload(text:"B"),source:"App",bundleID:"a")
    let first = lib.index.boards[0].id, second = try lib.addBoard("Second",color:2)
    try lib.pin([a,b],to:first); try lib.pin([a],to:second)
    #expect(lib.index.boards[0].members == [b])
    try lib.pin([b],to:second); try lib.moveClips([b],before:a,in:second); try lib.moveBoard(second,before:first)
    #expect(lib.index.boards[0].members == [b,a])
    try lib.unpin([b]); #expect(lib.index.boards[0].members == [a])
    #expect(lib.index.clips.contains(where:{ $0.id == b && $0.inHistory }))
}
@Test @MainActor func capturePauseReplayAndOwnWriteSuppression() throws {
    let board = NSPasteboard.withUniqueName(); defer { board.releaseGlobally() }
    let lib = try isolatedLibrary(); defer { try? FileManager.default.removeItem(at:lib.directory) }
    let suite = "ShelfPasteTest-" + UUID().uuidString
    let prefs = try #require(UserDefaults(suiteName:suite)); defer { prefs.removePersistentDomain(forName:suite) }
    let controller = AppController(defaults:prefs,clipboard:board)
    controller.library = lib; controller.state = ShelfState(lib); controller.lastCount = board.changeCount
    #expect(Payload.write([Payload(text:"First")],to:board,plain:false))
    controller.poll(); let first = try #require(lib.index.clips.first?.id)
    controller.pause(); #expect(Payload.write([Payload(text:"Paused")],to:board,plain:false)); controller.poll(); controller.pause()
    #expect(Payload.write([Payload(text:"Second")],to:board,plain:false)); controller.poll()
    #expect(lib.index.clips.map(\.text) == ["Second","First"])
    let second = try #require(lib.index.clips.first?.id)
    #expect(controller.write([first],plain:false))
    let replayed = lib.index
    controller.poll()
    #expect(board.string(forType:.string) == "First")
    #expect(lib.index.clips.map(\.id) == [first,second])
    #expect(lib.index == replayed)
    controller.state.stackOpen = true; controller.addToStack([first,second])
    controller.pasteStack(at:0); #expect(board.string(forType:.string) == "First")
    controller.pasteStack(at:0); #expect(board.string(forType:.string) == "Second"); #expect(!controller.state.stackOpen)
}

@Test @MainActor func recallPreservesPinOrderAndPayloadAcrossRelaunch() throws {
    let board = NSPasteboard.withUniqueName(); defer { board.releaseGlobally() }
    let lib = try isolatedLibrary(); defer { try? FileManager.default.removeItem(at:lib.directory) }
    let old = Date(timeIntervalSince1970: 1000)
    let a = try lib.capture(Payload(text:"A"),source:"Notes",bundleID:"notes",now:old)
    let b = try lib.capture(Payload(text:"B"),source:"Notes",bundleID:"notes",now:old)
    let pinboard = lib.index.boards[0].id
    try lib.pin([b,a], to:pinboard)
    try lib.rename(a, to:"My note")
    try lib.expire(olderThan:Date())
    let c = try lib.capture(Payload(text:"C"),source:"Mail",bundleID:"mail")
    let controller = AppController(clipboard:board)
    controller.library = lib; controller.state = ShelfState(lib)
    controller.state.showBoard(pinboard)
    controller.state.move(1,extend:false)
    #expect(board.string(forType:.string) == nil)
    #expect(controller.write([a,b],plain:true))
    #expect(board.string(forType:.string) == "A\nB")
    let saved = try Library(at:lib.directory)
    #expect(saved.index.clips.map(\.id) == [a,b,c])
    #expect(saved.index.clips.allSatisfy { $0.inHistory })
    #expect(saved.index.clips[0].date > old)
    #expect(saved.index.clips[0].name == "My note")
    #expect(saved.index.clips[0].source == "Notes")
    #expect(saved.index.boards[0].members == [b,a])
    #expect(try saved.payload(a) == Payload(text:"A"))
    #expect(!controller.write([c,UUID()],plain:false))
    #expect(lib.index == saved.index)
    #expect(board.string(forType:.string) == "A\nB")
}

@Test @MainActor func shelfEntranceRespectsReducedMotionAndKeepsFrame() throws {
    let rect = NSRect(x:0,y:0,width:800,height:320)
    let panel = ShelfPanel(contentRect:rect,styleMask:.borderless,backing:.buffered,defer:false)
    panel.contentView?.wantsLayer = true
    let layer = try #require(panel.contentView?.layer)
    panel.animateEntrance(reduceMotion:false)
    #expect(layer.animation(forKey:"shelfEntrance") != nil)
    #expect(panel.frame == rect)
    panel.animateEntrance(reduceMotion:true)
    #expect(layer.animation(forKey:"shelfEntrance") == nil)
    #expect(panel.frame == rect)
}

@Test @MainActor func openAccessibilitySettingsRoutesAndFallsBack() throws {
    let lib = try isolatedLibrary(); defer { try? FileManager.default.removeItem(at:lib.directory) }
    let suite = "ShelfPasteTest-" + UUID().uuidString
    let prefs = try #require(UserDefaults(suiteName:suite)); defer { prefs.removePersistentDomain(forName:suite) }
    let controller = AppController(defaults:prefs,clipboard:NSPasteboard.withUniqueName())
    controller.library = lib; controller.state = ShelfState(lib)
    defer { controller.accessibilityTimer?.invalidate() }

    var opened: [URL] = []
    var fallbackAppOpened = false
    let untrusted = controller.openAccessibilitySettings(
        prompt: { false },
        openURL: { url in opened.append(url); return true },
        openSettingsApp: { fallbackAppOpened = true }
    )
    #expect(!untrusted)
    #expect(!controller.state.accessibilityTrusted)
    #if APP_STORE
    #expect(opened.isEmpty)
    #expect(!fallbackAppOpened)
    #else
    #expect(opened == [AppController.accessibilitySettingsURLs[0]])
    #expect(!fallbackAppOpened)

    opened.removeAll()
    _ = controller.openAccessibilitySettings(
        prompt: { false },
        openURL: { url in opened.append(url); return false },
        openSettingsApp: { fallbackAppOpened = true }
    )
    #expect(opened == AppController.accessibilitySettingsURLs)
    #expect(fallbackAppOpened)

    opened.removeAll(); fallbackAppOpened = false
    let trusted = controller.openAccessibilitySettings(
        prompt: { true },
        openURL: { url in opened.append(url); return true },
        openSettingsApp: { fallbackAppOpened = true }
    )
    #expect(trusted)
    #expect(controller.state.accessibilityTrusted)
    #expect(opened.isEmpty)
    #expect(!fallbackAppOpened)
    #endif
}

@Test @MainActor func guideAndSettingsViewsLayout() throws {
    let lib = try isolatedLibrary(); defer { try? FileManager.default.removeItem(at:lib.directory) }
    let suite = "ShelfPasteTest-" + UUID().uuidString
    let prefs = try #require(UserDefaults(suiteName:suite)); defer { prefs.removePersistentDomain(forName:suite) }
    let controller = AppController(defaults:prefs,clipboard:NSPasteboard.withUniqueName())
    controller.library = lib; controller.state = ShelfState(lib)

    let guideHost = NSHostingView(rootView:GuideView(controller:controller,state:controller.state,close:{}))
    let guideSize = guideHost.fittingSize
    #expect(guideSize.width >= 560 && guideSize.height > 300)

    let settingsHost = NSHostingView(rootView:SettingsView(controller:controller,state:controller.state))
    let settingsSize = settingsHost.fittingSize
    #expect(settingsSize.width >= 520 && settingsSize.height >= 425)

    if let dir = ProcessInfo.processInfo.environment["SHELFPASTE_GUIDE_PREVIEW_DIR"] {
        let base = URL(fileURLWithPath:dir,isDirectory:true)
        for (name, view, w, h) in [
            ("Guide.png", AnyView(GuideView(controller:controller,state:controller.state,close:{}).background(Color(nsColor:.windowBackgroundColor))), guideSize.width, guideSize.height),
            ("Settings.png", AnyView(SettingsView(controller:controller,state:controller.state)), settingsSize.width, settingsSize.height)
        ] {
            let host = NSHostingView(rootView:view)
            let win = NSWindow(contentRect:NSRect(x:0,y:0,width:w,height:h),styleMask:[.titled,.closable],backing:.buffered,defer:false)
            win.contentView = host; win.displayIfNeeded(); host.layoutSubtreeIfNeeded()
            let rep = try #require(host.bitmapImageRepForCachingDisplay(in:host.bounds)); host.cacheDisplay(in:host.bounds,to:rep)
            let png = try #require(rep.representation(using:.png,properties:[:]))
            try png.write(to:base.appendingPathComponent(name))
        }
    }
}

@Test @MainActor func localizationAndLanguageSwitching() throws {
    #expect(L10n.resolve(.system, preferredLanguages: ["en-US"]) == .english)
    #expect(L10n.resolve(.system, preferredLanguages: ["zh-Hans-CN", "en-US"]) == .chineseSimplified)
    #expect(L10n.resolve(.system, preferredLanguages: ["fr-FR"]) == .english)
    #expect(L10n.resolve(.english, preferredLanguages: ["zh-Hans-CN"]) == .english)
    #expect(L10n.resolve(.chineseSimplified, preferredLanguages: ["en-US"]) == .chineseSimplified)

    let now = Date()
    #expect(copyTime(now, now: now, language: .english) == "Just now")
    #expect(copyTime(now, now: now, language: .chineseSimplified) == "刚刚")

    let textClip = Clip(Payload(text: "Hello"), source: "Notes", bundleID: "com.apple.Notes", date: now)
    #expect(textClip.title(for: .english) == "Text")
    #expect(textClip.title(for: .chineseSimplified) == "文本")
    #expect(textClip.localizedDetail(for: .english) == "5 characters")
    #expect(textClip.localizedDetail(for: .chineseSimplified) == "5 个字符")

    let singleChar = Clip(Payload(text: "A"), source: "Notes", bundleID: "com.apple.Notes", date: now)
    #expect(singleChar.localizedDetail(for: .english) == "1 character")

    let files = Payload(items: [
        [NSPasteboard.PasteboardType.fileURL.rawValue: Data("file:///tmp/a.txt".utf8)],
        [NSPasteboard.PasteboardType.fileURL.rawValue: Data("file:///tmp/b.txt".utf8)]
    ])
    let fileClip = Clip(files, source: "Finder", bundleID: "com.apple.finder", date: now)
    #expect(fileClip.localizedDetail(for: .english) == "2 files")
    #expect(fileClip.localizedDetail(for: .chineseSimplified) == "2 个文件")

    let lib = try isolatedLibrary(); defer { try? FileManager.default.removeItem(at:lib.directory) }
    let suite = "ShelfPasteTest-" + UUID().uuidString
    let prefs = try #require(UserDefaults(suiteName:suite)); defer { prefs.removePersistentDomain(forName:suite) }
    let controller = AppController(defaults:prefs,clipboard:NSPasteboard.withUniqueName())
    controller.library = lib; controller.state = ShelfState(lib, language: .english)

    controller.setLanguage(.english)
    #expect(controller.state.resolvedLanguage == .english)
    #expect(prefs.string(forKey: L10n.languageKey) == "en")

    let enSettings = NSHostingView(rootView: SettingsView(controller: controller, state: controller.state)).fittingSize
    #expect(enSettings.width >= 520 && enSettings.height >= 425)
    let enGuide = NSHostingView(rootView: GuideView(controller: controller, state: controller.state, close: {})).fittingSize
    #expect(enGuide.width >= 560 && enGuide.height > 300)

    controller.setLanguage(.chineseSimplified)
    #expect(controller.state.resolvedLanguage == .chineseSimplified)
    #expect(prefs.string(forKey: L10n.languageKey) == "zh-Hans")
}

@Test func shortcutPrintableTitleFiltersGarbledScalars() {
    #expect(Shortcut.printableTitle(forKeyCode: kVK_F5, characters: "\u{F708}") == "F5")
    #expect(Shortcut.printableTitle(forKeyCode: kVK_Delete, characters: "\u{7F}") == "⌫")
    #expect(Shortcut.printableTitle(forKeyCode: kVK_ForwardDelete, characters: "\u{F728}") == "⌦")
    #expect(Shortcut.printableTitle(forKeyCode: kVK_Space, characters: " ") == "Space")
    #expect(Shortcut.printableTitle(forKeyCode: kVK_ANSI_V, characters: "v") == "V")
    #expect(Shortcut.printableTitle(forKeyCode: 999, characters: "\u{F704}") == nil)
    #expect(Shortcut.printableTitle(forKeyCode: 999, characters: "\u{03}") == nil)
}

@Test func appIconIcnsAvoidsCorruptedLegacyPngSlots() throws {
    let repoRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
    let data = try Data(contentsOf: repoRoot.appendingPathComponent("Resources/AppIcon.icns"))
    #expect(data.count > 8)
    #expect(String(data: data.subdata(in: 0..<4), encoding: .ascii) == "icns")

    func uint32BE(_ offset: Int) -> Int {
        Int(data[offset]) << 24 | Int(data[offset + 1]) << 16 | Int(data[offset + 2]) << 8 | Int(data[offset + 3])
    }

    #expect(uint32BE(4) == data.count)
    var chunks: [String: Data] = [:]
    var offset = 8
    while offset < data.count {
        let tag = try #require(String(data: data.subdata(in: offset..<(offset + 4)), encoding: .ascii))
        let size = uint32BE(offset + 4)
        #expect(size >= 8 && offset + size <= data.count)
        chunks[tag] = data.subdata(in: (offset + 8)..<(offset + size))
        offset += size
    }
    #expect(offset == data.count)

    // Legacy icp4/icp5/icp6 PNG payloads render as garbled static at 16pt/32pt on macOS.
    #expect(chunks["icp4"] == nil)
    #expect(chunks["icp5"] == nil)
    #expect(chunks["icp6"] == nil)

    for argbTag in ["ic04", "ic05"] {
        let payload = try #require(chunks[argbTag])
        #expect(String(data: payload.prefix(4), encoding: .ascii) == "ARGB")
    }
    let pngMagic = Data([0x89, 0x50, 0x4E, 0x47])
    for pngTag in ["ic11", "ic12", "ic07", "ic13", "ic08", "ic14", "ic09", "ic10"] {
        let payload = try #require(chunks[pngTag])
        #expect(payload.prefix(4) == pngMagic)
    }
}
