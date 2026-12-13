import AppKit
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
    let ctx = try #require(CGContext(data:nil,width:120,height:80,bitsPerComponent:8,bytesPerRow:480,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue))
    ctx.setFillColor(NSColor.systemIndigo.cgColor); ctx.fill(CGRect(x:0,y:0,width:120,height:80))
    let image = try #require(ctx.makeImage())
    let png = try #require(NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:]))
    let id = try lib.capture(Payload(items:[[NSPasteboard.PasteboardType.png.rawValue:png]]),source:"预览",bundleID:"com.apple.Preview")
    #expect(lib.index.clips[0].detail == "120 × 80")
    #expect(lib.thumbnail(id) != nil)
    #expect(try lib.payload(id).imageData == png)
    _ = try lib.capture(Payload(text:"#548C96"),source:"数码测色计",bundleID:"com.apple.DigitalColorMeter")
    _ = try lib.capture(Payload(text:"https://developer.apple.com/swift"),source:"Safari",bundleID:"com.apple.Safari")
    _ = try lib.capture(Payload(text:"周一设计评审\n\n确认搜索和粘贴流程，整理下一版的交互细节。"),source:"备忘录",bundleID:"com.apple.Notes")
    let state = ShelfState(lib)
    let hosting = NSHostingView(rootView:ShelfView(state:state,library:lib,resize:{_,_ in}))
    let window = NSWindow(contentRect:NSRect(x:0,y:0,width:1180,height:332),styleMask:.borderless,backing:.buffered,defer:false)
    window.contentView = hosting; window.displayIfNeeded(); hosting.layoutSubtreeIfNeeded()
    #expect(hosting.bounds.width == 1180 && hosting.bounds.height == 332)
    if let path = ProcessInfo.processInfo.environment["SHELFPASTE_RENDER_PATH"] {
        let rep = try #require(hosting.bitmapImageRepForCachingDisplay(in:hosting.bounds)); hosting.cacheDisplay(in:hosting.bounds,to:rep)
        let rendered = try #require(rep.representation(using:.png,properties:[:]))
        try rendered.write(to:URL(fileURLWithPath:path))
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
    #expect(controller.write([first],plain:false)); controller.poll()
    #expect(board.string(forType:.string) == "First")
    #expect(lib.index.clips.map(\.text) == ["Second","First"])
    controller.state.stackOpen = true; controller.addToStack([first,lib.index.clips[0].id])
    controller.pasteStack(at:0); #expect(board.string(forType:.string) == "First")
    controller.pasteStack(at:0); #expect(board.string(forType:.string) == "Second"); #expect(!controller.state.stackOpen)
}
