import SwiftUI
import AppKit
import Quartz
#if !APP_STORE
import WebKit
#endif
import Carbon
import ServiceManagement

extension AppController {
    func input(_ title: String,initial: String,multiline: Bool = false, colors: NSPopUpButton? = nil) -> String? {
        let lang = currentLanguage
        let alert = NSAlert(); alert.messageText = title; alert.addButton(withTitle:L10n.save(lang)); alert.addButton(withTitle:L10n.cancel(lang))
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
        let lang = currentLanguage
        let colors = NSPopUpButton(); colors.addItems(withTitles:L10n.boardColorNames(lang))
        colors.selectItem(at:board?.color ?? (library.index.boards.count % boardColors.count))
        guard let name = input(board == nil ? L10n.newPinboard(lang) : L10n.editPinboard(lang),initial:board?.name ?? "",colors:colors)?.trimmingCharacters(in:.whitespacesAndNewlines), !name.isEmpty else { return }
        state.attempt {
            if let board { try library.changeBoard(board.id,name:name,color:colors.indexOfSelectedItem) }
            else { state.showBoard(try library.addBoard(name,color:colors.indexOfSelectedItem)) }
        }
    }
    func deleteBoard(_ board: Board) {
        let lang = currentLanguage
        let alert = NSAlert(); alert.messageText = L10n.deleteBoardTitle(board.name, lang)
        alert.informativeText = L10n.deleteBoardMessage(lang)
        alert.addButton(withTitle:L10n.cancel(lang)); alert.addButton(withTitle:L10n.delete(lang)); alert.window.level = .popUpMenu
        if alert.runModal() == .alertSecondButtonReturn {
            state.attempt { try library.removeBoard(board.id); if state.board == board.id { state.showBoard(nil) } }
        }
    }
    func rename(_ id: UUID) {
        let lang = currentLanguage
        guard let clip = library.index.clips.first(where:{ $0.id == id }), let name = input(L10n.renameItem(lang),initial:clip.title(for: lang)) else { return }
        state.attempt { try library.rename(id,to:name) }
    }
    func editText(_ id: UUID?) {
        let lang = currentLanguage
        let clip = library.index.clips.first(where:{ $0.id == id })
        if clip?.kind == .image, let id { editImage(id); return }
        guard clip == nil || [.text,.link,.color].contains(clip!.kind) else { return }
        guard let text = input(clip == nil ? L10n.newTextClip(lang) : L10n.editText(lang),initial:clip?.text ?? "",multiline:true), !text.isEmpty else { return }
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
        let lang = currentLanguage
        guard let p = try? library.payload(id),let bytes = p.imageData,let rep = NSBitmapImageRep(data:bytes),let cg = rep.cgImage else { return }
        let alert = NSAlert(); alert.messageText = L10n.editImage(lang)
        alert.addButton(withTitle:L10n.rotateLeft(lang)); alert.addButton(withTitle:L10n.extractText(lang)); alert.addButton(withTitle:L10n.cancel(lang)); alert.window.level = .popUpMenu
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
            guard let found, !found.isEmpty else { library.recognize(id); library.notice = L10n.ocrPendingNotice(lang); return }
            if let text = input(L10n.extractedText(lang),initial:found,multiline:true) {
                state.attempt { _ = try library.capture(Payload(text:text),source:"ShelfPaste",bundleID:Bundle.main.bundleIdentifier ?? "") }
            }
        }
    }
    func preview(_ id: UUID) {
        let lang = currentLanguage
        guard let payload = try? library.payload(id) else { return }
        if let link = payload.webURL {
            #if APP_STORE
            hideShelf(restore:false)
            NSWorkspace.shared.open(link)
            return
            #else
            let config = WKWebViewConfiguration(); config.websiteDataStore = .nonPersistent()
            let browser = WKWebView(frame:NSRect(x:0,y:0,width:740,height:490),configuration:config)
            let window = PreviewWindow(contentRect:browser.frame,styleMask:[.titled,.closable,.resizable],backing:.buffered,defer:false)
            window.title = link.host ?? L10n.linkPreview(lang); window.level = .popUpMenu; window.isReleasedWhenClosed = false
            window.contentView = browser; window.center()
            browser.load(URLRequest(url:link)); NSApp.runModal(for:window); browser.stopLoading(); window.orderOut(nil)
            return
            #endif
        }
        let view = QLPreviewView(frame:NSRect(x:0,y:0,width:660,height:440),style:.normal)!
        var temporary: URL?
        do {
            let url: URL
            #if !APP_STORE
            let directFile = payload.files.first
            #else
            let directFile: URL? = nil
            #endif
            if let file = directFile { url = file }
            else {
                let bytes: Data, ext: String
                if let pdf = payload.first(.pdf) { bytes = pdf; ext = "pdf" }
                else if let img = payload.imageData,let rep = NSBitmapImageRep(data:img),let png = rep.representation(using:.png,properties:[:]) { bytes = png; ext = "png" }
                else if let rtf = payload.first(.rtf) { bytes = rtf; ext = "rtf" }
                else { bytes = Data(payload.plain.utf8); ext = "txt" }
                let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ShelfPaste-" + UUID().uuidString)
                try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:false,attributes:[.posixPermissions:0o700])
                temporary = dir; url = dir.appendingPathComponent(L10n.previewFilename(lang)).appendingPathExtension(ext); try bytes.write(to:url)
            }
            defer { if let temporary { try? FileManager.default.removeItem(at:temporary) } }
            view.previewItem = url as NSURL
            let panel = PreviewWindow(contentRect:view.frame,styleMask:[.titled,.closable,.resizable],backing:.buffered,defer:false)
            panel.isReleasedWhenClosed = false; panel.level = .popUpMenu; panel.contentView = view
            panel.title = library.index.clips.first(where:{ $0.id == id })?.title(for: lang) ?? L10n.quickLook(lang)
            panel.center(); NSApp.runModal(for:panel); panel.orderOut(nil); view.close()
        } catch { library.notice = error.localizedDescription }
    }
    func showSettings() {
        refreshAccessibility()
        if let window = auxiliary {
            window.title = L10n.settingsTitle(currentLanguage)
            shelf?.orderOut(nil); NSApp.activate(ignoringOtherApps:true); window.makeKeyAndOrderFront(nil); return
        }
        let w = NSWindow(contentRect:NSRect(x:0,y:0,width:540,height:470),styleMask:[.titled,.closable],backing:.buffered,defer:false)
        w.title = L10n.settingsTitle(currentLanguage); w.isReleasedWhenClosed = false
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
    @AppStorage("direct") var direct = !AppDistribution.isAppStore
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
        let lang = state.resolvedLanguage
        let languageBinding = Binding<AppLanguage>(
            get: { state.language },
            set: { controller.setLanguage($0) }
        )
        let shortcutRows: [(String, Shortcut)] = [
            (L10n.t("Show Clipboard", "显示剪贴板", lang), Shortcut.shelf),
            (L10n.t("Open Paste Stack", "打开粘贴堆栈", lang), Shortcut.stack),
            (L10n.t("Previous Pinboard", "上一个收藏板", lang), Shortcut.previous),
            (L10n.t("Next Pinboard", "下一个收藏板", lang), Shortcut.next)
        ]
        TabView {
            Form {
                Picker(L10n.t("Language", "语言", lang), selection: languageBinding) {
                    ForEach(AppLanguage.allCases) { option in
                        Text(L10n.languageOption(option, lang)).tag(option)
                    }
                }
                Toggle(L10n.t("Open ShelfPaste at login", "登录时打开 ShelfPaste", lang),isOn:$login).onChange(of:login) { _,v in
                    do { if v { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } }
                    catch { login = SMAppService.mainApp.status == .enabled; NSAlert(error:error).runModal() }
                }
                Picker(L10n.t("Keep history", "保留历史记录", lang),selection:$retentionSelection) {
                    ForEach([1,7,30,90,365,0],id:\.self) { days in Text(L10n.retentionOption(days, lang)).tag(days) }
                }.onAppear { retentionSelection = keepDays }.onChange(of:retentionSelection) { _,new in
                    guard new != keepDays else { return }
                    if new > 0 && (keepDays == 0 || new < keepDays) {
                        let a = NSAlert(); a.messageText = L10n.shortenRetentionTitle(new, lang); a.informativeText = L10n.shortenRetentionMessage(lang)
                        a.addButton(withTitle:L10n.cancel(lang)); a.addButton(withTitle:L10n.change(lang))
                        guard a.runModal() == .alertSecondButtonReturn else { retentionSelection = keepDays; return }
                    }
                    keepDays = new; controller.nextPrune = .distantPast; controller.poll()
                }
                if AppDistribution.isAppStore {
                    Text(L10n.t(
                        "Press Return or double-click a card to copy it back to your clipboard, then press ⌘V in your active app.",
                        "选中卡片按 Return 或双击会将内容放回剪贴板，回到原应用按 ⌘V 即可粘贴。",
                        lang
                    )).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                } else {
                    Toggle(L10n.t("Direct paste to active app", "直接粘贴到原应用", lang),isOn:$direct).onChange(of:direct) { _,_ in controller.armStackPaste() }
                    if direct {
                        LabeledContent(L10n.t("Direct Paste permission", "直接粘贴权限", lang)) {
                            if state.accessibilityTrusted {
                                Label(L10n.t("Authorized", "已授权", lang),systemImage:"checkmark.circle.fill").foregroundStyle(.green)
                            } else {
                                Button(L10n.t("Open Permission Settings…", "打开授权设置…", lang)) { controller.openAccessibilitySettings() }
                            }
                        }
                        Text(L10n.t(
                            "Used only to simulate ⌘V for automatic pasting. Completely optional (without it, pressing Return copies to the clipboard so you can paste with ⌘V).\nOn macOS 14–26, this is in Privacy & Security → Accessibility; on newer macOS, Apple renamed it to System & App Protection Override.\nIf it is already checked after an update but still doesn't work, click “-” to remove the old entry and add ShelfPaste again.",
                            "仅用于模拟 ⌘V 自动粘贴，完全可选（未授权时回车会拷贝到剪贴板，切回原应用按 ⌘V 即可）。\nmacOS 14–26 位于「隐私与安全性 → 辅助功能」；新版 macOS 中已更名为「系统与 App 保护覆盖 / System & App Protection Override」，属系统正常改名。\n若更新应用后已勾选但仍未生效，请先点「-」移除旧条目再重新添加。",
                            lang
                        )).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                    }
                }
            }.tabItem { Label(L10n.t("General", "通用", lang),systemImage:"gearshape") }
            Form {
                ForEach(shortcutRows, id: \.1.name) { title, shortcut in
                    LabeledContent(title) { ShortcutRecorder(shortcut:shortcut,controller:controller,language:lang).frame(width:120,height:24).id(recorderGeneration) }
                }
                Picker(L10n.t("Quick Paste modifier", "快速粘贴修饰键", lang),selection:$quickModifier) { modifierChoices }
                    .onChange(of:quickModifier) { old,new in if new == plainModifier { plainModifier = old } }
                Picker(L10n.t("Plain Text modifier", "纯文本修饰键", lang),selection:$plainModifier) { modifierChoices }
                    .onChange(of:plainModifier) { old,new in if new == quickModifier { quickModifier = old } }
                if let warning = state.shortcutWarning { Text(warning).font(.callout).foregroundStyle(.orange) }
                Button(L10n.t("Restore Defaults", "恢复默认快捷键", lang)) {
                    Shortcut.all.forEach { $0.reset() }; quickModifier = cmdKey; plainModifier = shiftKey
                    controller.configureKeys(); recorderGeneration += 1
                }
            }
                .tabItem { Label(L10n.t("Shortcuts", "快捷键", lang),systemImage:"keyboard") }
            Form {
                Toggle(L10n.t("Recognize text in images for search", "识别图片中的文字以便搜索", lang),isOn:$ocr)
                Section(L10n.t("Ignore copies from these apps", "忽略这些应用的复制内容", lang)) {
                    ForEach(ignored,id:\.self) { bundle in
                        HStack { Text(NSWorkspace.shared.urlForApplication(withBundleIdentifier:bundle)?.deletingPathExtension().lastPathComponent ?? bundle)
                            Spacer(); Button { ignored.removeAll { $0 == bundle } } label:{ Image(systemName:"minus.circle") }.buttonStyle(.plain) }
                    }
                    Button(L10n.t("Add Application…", "添加应用…", lang)) {
                        let p = NSOpenPanel(); p.allowedContentTypes = [.applicationBundle]; p.directoryURL = URL(fileURLWithPath:"/Applications")
                        if p.runModal() == .OK, let url = p.url, let id = Bundle(url:url)?.bundleIdentifier, !ignored.contains(id) { ignored.append(id) }
                    }
                }
            }.onChange(of:ignored) { _,v in UserDefaults.standard.set(v,forKey:"ignoredApps") }
                .tabItem { Label(L10n.t("Privacy", "隐私", lang),systemImage:"hand.raised") }
        }.formStyle(.grouped).padding(12).frame(width:540,height:470)
            .onAppear { controller.refreshAccessibility() }
            .onReceive(NotificationCenter.default.publisher(for:NSWindow.didBecomeKeyNotification)) { _ in controller.refreshAccessibility() }
    }
}
