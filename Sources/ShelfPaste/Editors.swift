import SwiftUI
import AppKit
import Quartz
import WebKit
import Carbon
import ServiceManagement

extension AppController {
    func input(_ title: String,initial: String,multiline: Bool = false, colors: NSPopUpButton? = nil) -> String? {
        let alert = NSAlert(); alert.messageText = title; alert.addButton(withTitle:"保存"); alert.addButton(withTitle:"取消")
        let width: CGFloat = multiline ? 430 : 280
        let stack = NSStackView(); stack.orientation = .vertical; stack.alignment = .leading
        let view: NSView
        let value: () -> String
        if multiline {
            let scroll = NSTextView.scrollableTextView()
            let text = scroll.documentView as! NSTextView
            scroll.frame.size = NSSize(width:width,height:180)
            text.font = .systemFont(ofSize:14); text.isRichText = false; text.string = initial; text.allowsUndo = true
            if let font = text.font { text.typingAttributes = [.font:font] }
            stack.addArrangedSubview(scroll); scroll.heightAnchor.constraint(equalToConstant:180).isActive = true
            view = text; value = { text.string }
        } else {
            let field = NSTextField(string:initial); stack.addArrangedSubview(field); view = field; value = { field.stringValue }
        }
        stack.arrangedSubviews[0].widthAnchor.constraint(equalToConstant:width).isActive = true
        if let colors { stack.addArrangedSubview(colors) }
        stack.frame.size = NSSize(width:width,height:(multiline ? 180 : 24) + (colors == nil ? 0 : 36))
        alert.accessoryView = stack; alert.window.level = .popUpMenu; alert.window.initialFirstResponder = view
        return alert.runModal() == .alertFirstButtonReturn ? value() : nil
    }
    func editBoard(_ board: Board?) {
        let colors = NSPopUpButton(); colors.addItems(withTitles:["红色","橙色","黄色","绿色","青色","蓝色","紫色","粉色"])
        colors.selectItem(at:board?.color ?? (library.index.boards.count % boardColors.count))
        guard let name = input(board == nil ? "新建收藏板" : "编辑收藏板",initial:board?.name ?? "",colors:colors)?.trimmingCharacters(in:.whitespacesAndNewlines), !name.isEmpty else { return }
        state.attempt {
            if let board { try library.changeBoard(board.id,name:name,color:colors.indexOfSelectedItem) }
            else { state.showBoard(try library.addBoard(name,color:colors.indexOfSelectedItem)) }
        }
    }
    func deleteBoard(_ board: Board) {
        let alert = NSAlert(); alert.messageText = "删除“\(board.name)”？"
        alert.informativeText = "仍在剪贴板历史或其他收藏板中的项目会保留。"
        alert.addButton(withTitle:"取消"); alert.addButton(withTitle:"删除"); alert.window.level = .popUpMenu
        if alert.runModal() == .alertSecondButtonReturn {
            state.attempt { try library.removeBoard(board.id); if state.board == board.id { state.showBoard(nil) } }
        }
    }
    func rename(_ id: UUID) {
        guard let clip = library.index.clips.first(where:{ $0.id == id }), let name = input("重命名项目",initial:clip.title) else { return }
        state.attempt { try library.rename(id,to:name) }
    }
    func editText(_ id: UUID?) {
        let clip = library.index.clips.first(where:{ $0.id == id })
        if clip?.kind == .image, let id { editImage(id); return }
        guard clip == nil || [.text,.link,.color].contains(clip!.kind) else { return }
        guard let text = input(clip == nil ? "新建文本项目" : "编辑文本",initial:clip?.text ?? "",multiline:true), !text.isEmpty else { return }
        state.attempt {
            let new: UUID
            if let id { new = try library.replace(id,with:Payload(text:text)) }
            else {
                new = try library.capture(Payload(text:text),source:"ShelfPaste",bundleID:Bundle.main.bundleIdentifier ?? "")
                if let board = state.board { try library.pin([new],to:board) }
            }
            state.refresh(); state.select(new)
        }
    }
    func editImage(_ id: UUID) {
        guard let p = try? library.payload(id),let bytes = p.imageData,let rep = NSBitmapImageRep(data:bytes),let cg = rep.cgImage else { return }
        let alert = NSAlert(); alert.messageText = "编辑图像"
        alert.addButton(withTitle:"向左旋转"); alert.addButton(withTitle:"提取文本"); alert.addButton(withTitle:"取消"); alert.window.level = .popUpMenu
        let result = alert.runModal()
        if result == .alertFirstButtonReturn {
            guard let ctx = CGContext(data:nil,width:cg.height,height:cg.width,bitsPerComponent:8,bytesPerRow:0,
                                      space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
            ctx.translateBy(x:CGFloat(cg.height),y:0); ctx.rotate(by:.pi/2)
            ctx.draw(cg,in:CGRect(x:0,y:0,width:cg.width,height:cg.height))
            if let out = ctx.makeImage(),let data = NSBitmapImageRep(cgImage:out).representation(using:.png,properties:[:]) {
                state.attempt { let new = try library.replace(id,with:Payload(items:[[NSPasteboard.PasteboardType.png.rawValue:data]])); state.refresh(); state.select(new); if defaults.bool(forKey:"useOCR") { library.recognize(new) } }
            }
        } else if result == .alertSecondButtonReturn {
            let found = library.index.clips.first(where:{ $0.id == id })?.recognizedText
            guard let found, !found.isEmpty else { library.recognize(id); library.notice = "尚无可提取的文字，识别完成后可再试。"; return }
            if let text = input("提取的文本",initial:found,multiline:true) {
                state.attempt { _ = try library.capture(Payload(text:text),source:"ShelfPaste",bundleID:Bundle.main.bundleIdentifier ?? "") }
            }
        }
    }
    func preview(_ id: UUID) {
        guard let payload = try? library.payload(id) else { return }
        if let link = payload.webURL {
            let config = WKWebViewConfiguration(); config.websiteDataStore = .nonPersistent()
            let browser = WKWebView(frame:NSRect(x:0,y:0,width:740,height:490),configuration:config)
            let window = PreviewWindow(contentRect:browser.frame,styleMask:[.titled,.closable,.resizable],backing:.buffered,defer:false)
            window.title = link.host ?? "链接预览"; window.level = .popUpMenu; window.isReleasedWhenClosed = false
            window.contentView = browser; window.center()
            browser.load(URLRequest(url:link)); NSApp.runModal(for:window); browser.stopLoading(); window.orderOut(nil)
            return
        }
        let view = QLPreviewView(frame:NSRect(x:0,y:0,width:660,height:440),style:.normal)!
        var temporary: URL?
        do {
            let url: URL
            if let file = payload.files.first { url = file }
            else {
                let bytes: Data, ext: String
                if let pdf = payload.first(.pdf) { bytes = pdf; ext = "pdf" }
                else if let img = payload.imageData,let rep = NSBitmapImageRep(data:img),let png = rep.representation(using:.png,properties:[:]) { bytes = png; ext = "png" }
                else if let rtf = payload.first(.rtf) { bytes = rtf; ext = "rtf" }
                else { bytes = Data(payload.plain.utf8); ext = "txt" }
                let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ShelfPaste-" + UUID().uuidString)
                try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:false,attributes:[.posixPermissions:0o700])
                temporary = dir; url = dir.appendingPathComponent("预览").appendingPathExtension(ext); try bytes.write(to:url)
            }
            defer { if let temporary { try? FileManager.default.removeItem(at:temporary) } }
            view.previewItem = url as NSURL
            let panel = PreviewWindow(contentRect:view.frame,styleMask:[.titled,.closable,.resizable],backing:.buffered,defer:false)
            panel.isReleasedWhenClosed = false; panel.level = .popUpMenu; panel.contentView = view
            panel.title = library.index.clips.first(where:{ $0.id == id })?.title ?? "快速查看"
            panel.center(); NSApp.runModal(for:panel); panel.orderOut(nil); view.close()
        } catch { library.notice = error.localizedDescription }
    }
    func showSettings() {
        refreshAccessibility()
        if let window = auxiliary {
            shelf?.orderOut(nil); NSApp.activate(ignoringOtherApps:true); window.makeKeyAndOrderFront(nil); return
        }
        let w = NSWindow(contentRect:NSRect(x:0,y:0,width:520,height:425),styleMask:[.titled,.closable],backing:.buffered,defer:false)
        w.title = "ShelfPaste 设置"; w.isReleasedWhenClosed = false
        w.contentView = NSHostingView(rootView:SettingsView(controller:self,state:state))
        auxiliary = w; shelf?.orderOut(nil); NSApp.activate(ignoringOtherApps:true); w.center(); w.makeKeyAndOrderFront(nil)
    }
}
final class PreviewWindow: NSPanel {
    override func close() { NSApp.stopModal(); super.close() }
    override func cancelOperation(_ sender: Any?) { close() }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == kVK_Space || event.keyCode == kVK_Escape { close() } else { super.keyDown(with:event) }
    }
}

struct SettingsView: View {
    let controller: AppController
    @ObservedObject var state: ShelfState
    @AppStorage("direct") var direct = true
    @AppStorage("keepDays") var keepDays = 30
    @AppStorage("quickModifier") var quickModifier = cmdKey
    @AppStorage("plainModifier") var plainModifier = shiftKey
    @ViewState var recorderGeneration = 0
    @AppStorage("useOCR") var ocr = true
    @ViewState var ignored = UserDefaults.standard.stringArray(forKey:"ignoredApps") ?? []
    @ViewState var login = SMAppService.mainApp.status == .enabled
    @ViewState var retentionSelection = 30
    private var modifierChoices: some View {
        ForEach([(cmdKey,"⌘ Command"),(optionKey,"⌥ Option"),(controlKey,"⌃ Control"),(shiftKey,"⇧ Shift")],id:\.0) { Text($0.1).tag($0.0) }
    }
    var body: some View {
        TabView {
            Form {
                Toggle("登录时打开 ShelfPaste",isOn:$login).onChange(of:login) { _,v in
                    do { if v { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } }
                    catch { login = SMAppService.mainApp.status == .enabled; NSAlert(error:error).runModal() }
                }
                Picker("保留历史记录",selection:$retentionSelection) {
                    ForEach([1,7,30,90,365,0],id:\.self) { days in Text(days == 0 ? "永久" : "\(days) 天").tag(days) }
                }.onAppear { retentionSelection = keepDays }.onChange(of:retentionSelection) { _,new in
                    guard new != keepDays else { return }
                    if new > 0 && (keepDays == 0 || new < keepDays) {
                        let a = NSAlert(); a.messageText = "将历史记录缩短至 \(new) 天？"; a.informativeText = "超期历史将被清理，收藏板中的项目会保留。"
                        a.addButton(withTitle:"取消"); a.addButton(withTitle:"更改")
                        guard a.runModal() == .alertSecondButtonReturn else { retentionSelection = keepDays; return }
                    }
                    keepDays = new; controller.nextPrune = .distantPast; controller.poll()
                }
                Toggle("直接粘贴到原应用",isOn:$direct).onChange(of:direct) { _,_ in controller.armStackPaste() }
                if direct {
                    LabeledContent("直接粘贴权限") {
                        if state.accessibilityTrusted {
                            Label("已授权",systemImage:"checkmark.circle.fill").foregroundStyle(.green)
                        } else {
                            Button("打开授权设置…") { controller.openAccessibilitySettings() }
                        }
                    }
                    Text("仅用于模拟 ⌘V 自动粘贴，完全可选（未授权时回车会拷贝到剪贴板，切回原应用按 ⌘V 即可）。\nmacOS 14–26 位于「隐私与安全性 → 辅助功能」；新版 macOS 中已更名为「系统与 App 保护覆盖 / System & App Protection Override」，属系统正常改名。\n若更新应用后已勾选但仍未生效，请先点「-」移除旧条目再重新添加。").font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                }
            }.tabItem { Label("通用",systemImage:"gearshape") }
            Form {
                ForEach(Array(zip(["显示剪贴板","打开粘贴堆栈","上一个收藏板","下一个收藏板"], Shortcut.all)),id:\.0) { title, shortcut in
                    LabeledContent(title) { ShortcutRecorder(shortcut:shortcut,controller:controller).frame(width:115,height:24).id(recorderGeneration) }
                }
                Picker("快速粘贴修饰键",selection:$quickModifier) { modifierChoices }
                    .onChange(of:quickModifier) { old,new in if new == plainModifier { plainModifier = old } }
                Picker("纯文本修饰键",selection:$plainModifier) { modifierChoices }
                    .onChange(of:plainModifier) { old,new in if new == quickModifier { quickModifier = old } }
                if let warning = state.shortcutWarning { Text(warning).font(.callout).foregroundStyle(.orange) }
                Button("恢复默认快捷键") {
                    Shortcut.all.forEach { $0.reset() }; quickModifier = cmdKey; plainModifier = shiftKey
                    controller.configureKeys(); recorderGeneration += 1
                }
            }
                .tabItem { Label("快捷键",systemImage:"keyboard") }
            Form {
                Toggle("识别图片中的文字以便搜索",isOn:$ocr)
                Section("忽略这些应用的复制内容") {
                    ForEach(ignored,id:\.self) { bundle in
                        HStack { Text(NSWorkspace.shared.urlForApplication(withBundleIdentifier:bundle)?.deletingPathExtension().lastPathComponent ?? bundle)
                            Spacer(); Button { ignored.removeAll { $0 == bundle } } label:{ Image(systemName:"minus.circle") }.buttonStyle(.plain) }
                    }
                    Button("添加应用…") {
                        let p = NSOpenPanel(); p.allowedContentTypes = [.applicationBundle]; p.directoryURL = URL(fileURLWithPath:"/Applications")
                        if p.runModal() == .OK, let url = p.url, let id = Bundle(url:url)?.bundleIdentifier, !ignored.contains(id) { ignored.append(id) }
                    }
                }
            }.onChange(of:ignored) { _,v in UserDefaults.standard.set(v,forKey:"ignoredApps") }
                .tabItem { Label("隐私",systemImage:"hand.raised") }
        }.formStyle(.grouped).padding(12).frame(width:520,height:425)
            .onAppear { controller.refreshAccessibility() }
            .onReceive(NotificationCenter.default.publisher(for:NSWindow.didBecomeKeyNotification)) { _ in controller.refreshAccessibility() }
    }
}
