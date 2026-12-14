import AppKit
import SwiftUI
#if !APP_STORE
import ApplicationServices
#endif

struct WelcomeView: View {
    let controller: AppController
    @ObservedObject var state: ShelfState
    @AppStorage("keepDays") var days = 30
    @ViewState private var stage = 0
    var body: some View {
        let lang = state.resolvedLanguage
        let maxStage = AppDistribution.isAppStore ? 1 : 2
        let titles = [
            L10n.t("Open Your Clipboard", "打开你的剪贴板", lang),
            L10n.t("Keep Copy History", "保留复制历史", lang),
            L10n.t("Direct Paste (Optional)", "直接粘贴到原应用（可选）", lang)
        ]
        VStack(spacing:16) {
            if stage == 0, let url = Bundle.main.url(forResource:"Clipboard",withExtension:"png"),
               let preview = NSImage(contentsOf:url) {
                Button { NSWorkspace.shared.open(url) } label: {
                    Image(nsImage:preview).resizable().scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius:6))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.t("View full-size clipboard shelf preview", "查看剪贴板面板示例原图", lang))
                .help(L10n.t("View full-size preview", "查看示例原图", lang))
            } else {
                Image(nsImage:NSApplication.shared.applicationIconImage).resizable().frame(width:64,height:64)
            }
            Text(titles[stage]).font(.system(size:22,weight:.semibold))
            Group {
                if stage == 0 {
                    VStack(spacing:10) {
                        Text(AppDistribution.isAppStore
                            ? L10n.t(
                                "After copying in any app, press the shortcut or click the menu bar icon to open the bottom shelf. Press Return or double-click to copy back to your clipboard, then press ⌘V to paste.",
                                "在任意应用中复制内容后，按快捷键或点击顶部菜单栏图标即可唤出底部面板，按 Return 或双击放回剪贴板，再按 ⌘V 粘贴。",
                                lang
                            )
                            : L10n.t(
                                "After copying in any app, press the shortcut or click the menu bar icon to open the bottom shelf. Press Return or double-click to paste.",
                                "在任意应用中复制内容后，按快捷键或点击顶部菜单栏图标即可唤出底部面板，按 Return 或双击即可粘贴。",
                                lang
                            ))
                        ShortcutRecorder(shortcut:.shelf,controller:controller,language:lang).frame(width:120,height:26)
                        if let warning = state.shortcutWarning { Text(warning).font(.caption).foregroundStyle(.orange) }
                    }
                } else if stage == 1 {
                    VStack(spacing:10) {
                        Text(L10n.t(
                            "Choose how long to keep history. Items dragged to a pinboard above stay saved permanently.",
                            "选择历史保留时间。拖到上方收藏板的项目会长期保留，不受清理影响。",
                            lang
                        ))
                        Picker(L10n.t("Retention", "保留时间", lang),selection:$days) {
                            ForEach([1,7,30,90,365,0],id:\.self) { d in Text(L10n.retentionOption(d, lang)).tag(d) }
                        }.frame(width:210)
                    }
                } else {
                    VStack(spacing:12) {
                        Text(L10n.t(
                            "Once granted, pressing Return or double-clicking pastes directly at your active cursor.",
                            "开启权限后，按 Return 或双击可直接粘贴到原光标位置。",
                            lang
                        ))
                        if state.accessibilityTrusted {
                            Label(L10n.t("Authorized for Direct Paste", "已授权，可直接粘贴", lang),systemImage:"checkmark.circle.fill")
                                .font(.headline).foregroundStyle(.green)
                        } else {
                            Button(L10n.t("Open Permission Settings…", "打开授权设置…", lang)) { controller.openAccessibilitySettings() }
                        }
                        VStack(alignment:.leading,spacing:6) {
                            Text(L10n.t(
                                "1. macOS will open Accessibility (renamed “System & App Protection Override” on newer macOS versions — this is a standard system name).",
                                "1. 系统会打开「辅助功能」（新版 macOS 中已更名为「系统与 App 保护覆盖 / System & App Protection Override」），属正常系统名称。",
                                lang
                            )).fixedSize(horizontal:false,vertical:true)
                            Text(L10n.t(
                                "2. Find ShelfPaste in the list and enable it. This permission is only used to simulate ⌘V; the app runs 100% locally with no network access.",
                                "2. 在列表中找到 ShelfPaste 并允许；该权限仅用于模拟 ⌘V 粘贴，本应用完全本地运行、不联网。",
                                lang
                            )).fixedSize(horizontal:false,vertical:true)
                            Text(L10n.t(
                                "3. Completely optional: you can skip it and still use ShelfPaste — pressing Return copies the item so you can paste manually with ⌘V.",
                                "3. 此权限完全可选：跳过也能正常使用，选中卡片按回车会放回剪贴板，手动按 ⌘V 粘贴即可。",
                                lang
                            )).fixedSize(horizontal:false,vertical:true)
                        }
                        .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                        .padding(10).frame(maxWidth:.infinity,alignment:.leading)
                        .background(.quaternary.opacity(0.6),in:RoundedRectangle(cornerRadius:8))
                    }
                }
            }.frame(maxHeight:.infinity,alignment:.top).multilineTextAlignment(.center)
            HStack {
                if stage > 0 { Button(L10n.t("Back", "上一步", lang)) { stage -= 1 } }
                Spacer()
                Button(stage == maxStage ? L10n.t("Get Started", "开始使用", lang) : L10n.t("Continue", "继续", lang)) {
                    if stage == maxStage { controller.finishWelcome() } else { stage += 1 }
                }.keyboardShortcut(.defaultAction)
            }
        }.padding(24).frame(width:520,height:452)
            .onAppear { controller.refreshAccessibility() }
            .onReceive(NotificationCenter.default.publisher(for:NSApplication.didBecomeActiveNotification)) { _ in controller.refreshAccessibility() }
    }
}

struct GuideView: View {
    let controller: AppController
    @ObservedObject var state: ShelfState
    var close: () -> Void
    private func shortcuts(for lang: ResolvedLanguage) -> [(String, String)] {
        [
            (L10n.t("Show / hide shelf", "呼出 / 收起面板", lang), "\(Shortcut.shelf.description(for: lang)) / Esc"),
            (AppDistribution.isAppStore ? L10n.t("Copy / plain text", "拷贝 / 纯文本拷贝", lang) : L10n.t("Paste / plain text", "粘贴 / 纯文本粘贴", lang), "Return / ⇧Return"),
            (AppDistribution.isAppStore ? L10n.t("Quick-copy first 9", "快速拷贝前 9 项", lang) : L10n.t("Quick-paste first 9", "快速粘贴前 9 项", lang), "⌘1 – ⌘9"),
            (L10n.t("Search / toggle filters", "即时搜索 / 展开筛选", lang), L10n.t("Type / ⌘F", "直接输入 / ⌘F", lang)),
            (L10n.t("Quick Look / open", "快速预览 / 打开链接", lang), "\(L10n.spaceKey(lang)) / ⌘O"),
            (L10n.t("Switch / new pinboard", "切换 / 新建收藏板", lang), "\(Shortcut.previous.description(for: lang)) \(Shortcut.next.description(for: lang)) / ⇧⌘N"),
            (AppDistribution.isAppStore ? L10n.t("Open Paste Stack", "打开粘贴堆栈", lang) : L10n.t("Paste Stack / paste all", "粘贴堆栈 / 全部粘贴", lang), AppDistribution.isAppStore ? Shortcut.stack.description(for: lang) : "\(Shortcut.stack.description(for: lang)) / ⌃⌥⌘V"),
            (L10n.t("Pause / undo edit", "暂停记录 / 撤销编辑", lang), "⌘T / ⌘Z")
        ]
    }
    var body: some View {
        let lang = state.resolvedLanguage
        let rows = shortcuts(for: lang)
        VStack(alignment:.leading,spacing:14) {
            HStack(spacing:12) {
                Image(nsImage:NSApplication.shared.applicationIconImage).resizable().frame(width:44,height:44)
                VStack(alignment:.leading,spacing:2) {
                    Text(L10n.t("ShelfPaste Quick Guide", "ShelfPaste 使用指南", lang)).font(.title3.weight(.semibold))
                    Text(L10n.t("Get started with local clipboard management in 3 steps", "3 步快速上手本地剪贴板管理", lang)).font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
            }
            GroupBox(L10n.t("3-Step Quick Start", "3 步快速上手", lang)) {
                VStack(alignment:.leading,spacing:6) {
                    (Text("1. ")
                        + Text(L10n.t("Copy as usual", "正常复制", lang)).bold()
                        + Text(L10n.t(": Press ⌘C in any app to copy text, images, links, colors, or files. ShelfPaste saves them locally offline.", "：在任意应用中按 ⌘C 复制文本、图片、链接、色值或文件，ShelfPaste 会自动离线保存在本机。", lang)))
                    (Text("2. ")
                        + Text(L10n.t("Open the shelf", "呼出面板", lang)).bold()
                        + Text(L10n.t(": Press ", "：按 ", lang))
                        + Text(Shortcut.shelf.description(for: lang)).bold()
                        + Text(L10n.t(" or click the clipboard icon in the menu bar to show history cards.", " 或点击屏幕顶部菜单栏的剪贴板图标，展开底部历史卡片。", lang)))
                    (Text("3. ")
                        + Text(L10n.t("Pick & paste", "选择粘贴", lang)).bold()
                        + Text(AppDistribution.isAppStore
                            ? L10n.t(": Use ← / → and Return (or double-click / ⌘1–⌘9) to copy back to your clipboard, then press ⌘V. Drag cards onto a pinboard tab to keep them forever.", "：用 ← / → 选择并按 Return（或直接双击 / 按 ⌘1–⌘9）放回剪贴板，再按 ⌘V 粘贴；拖动卡片到上方收藏板标签可长期保存。", lang)
                            : L10n.t(": Use ← / → and Return (or double-click / ⌘1–⌘9) to paste. Drag cards onto a pinboard tab to keep them forever.", "：用 ← / → 选择并按 Return（或直接双击 / 按 ⌘1–⌘9）粘贴；拖动卡片到上方收藏板标签可长期保存。", lang)))
                }.font(.callout).frame(maxWidth:.infinity,alignment:.leading).padding(4)
            }
            GroupBox(L10n.t("Essential Shortcuts", "高频快捷键", lang)) {
                LazyVGrid(columns:[GridItem(.flexible(),spacing:12),GridItem(.flexible(),spacing:12)],alignment:.leading,spacing:7) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                        HStack {
                            Text(row.0).font(.callout)
                            Spacer(minLength:6)
                            Text(row.1).font(.system(.caption,design:.monospaced).weight(.medium))
                                .padding(.horizontal,6).padding(.vertical,2)
                                .background(.quaternary,in:RoundedRectangle(cornerRadius:5))
                        }
                    }
                }.padding(4)
            }
            if !AppDistribution.isAppStore {
                GroupBox(L10n.t("About Direct Paste Permission", "关于「系统与 App 保护覆盖 / 辅助功能」权限", lang)) {
                    VStack(alignment:.leading,spacing:7) {
                        Text(L10n.t(
                            "Direct Paste requires permission to send ⌘V. On macOS 14–26, this is in Privacy & Security → Accessibility; on newer macOS versions, Apple renamed it to System & App Protection Override.",
                            "直接粘贴功能需要系统允许发送 ⌘V。在 macOS 14–26 中该项位于「隐私与安全性 → 辅助功能」；在新版 macOS 中已更名为「系统与 App 保护覆盖 (System & App Protection Override)」，属系统正常命名变化。",
                            lang
                        )).font(.caption).foregroundStyle(.secondary)
                        HStack {
                            if state.accessibilityTrusted {
                                Label(L10n.t("Direct Paste authorized", "已授权直接粘贴", lang),systemImage:"checkmark.circle.fill").font(.callout).foregroundStyle(.green)
                            } else {
                                Button(L10n.t("Open Permission Settings…", "打开授权设置…", lang)) { controller.openAccessibilitySettings() }
                                Text(L10n.t("Optional: without it, press Return then ⌘V", "可选：不授权时选中回车后按 ⌘V 粘贴", lang)).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                    }.frame(maxWidth:.infinity,alignment:.leading).padding(4)
                }
            }
            HStack {
                Button(L10n.t("Open Settings…", "打开设置…", lang)) { close(); controller.showSettings() }
                Button(L10n.t("Show Onboarding Again", "重新查看引导", lang)) { close(); controller.welcome() }
                Spacer()
                Button(L10n.t("Done", "知道了", lang)) { close() }.keyboardShortcut(.defaultAction)
            }
        }.padding(20).frame(width:576)
            .onAppear { controller.refreshAccessibility() }
            .onReceive(NotificationCenter.default.publisher(for:NSApplication.didBecomeActiveNotification)) { _ in controller.refreshAccessibility() }
    }
}

extension AppController {
    func welcome() {
        refreshAccessibility()
        if let welcomeWindow {
            welcomeWindow.title = L10n.t("Welcome to ShelfPaste", "欢迎使用 ShelfPaste", currentLanguage)
            NSApp.activate(ignoringOtherApps:true); welcomeWindow.makeKeyAndOrderFront(nil); return
        }
        let window = NSWindow(contentRect:NSRect(x:0,y:0,width:520,height:452),styleMask:[.titled,.closable],backing:.buffered,defer:false)
        window.title = L10n.t("Welcome to ShelfPaste", "欢迎使用 ShelfPaste", currentLanguage); window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView:WelcomeView(controller:self,state:state))
        window.center(); welcomeWindow = window; NSApp.activate(ignoringOtherApps:true); window.makeKeyAndOrderFront(nil)
    }
    func showGuide() {
        refreshAccessibility()
        if let guideWindow {
            guideWindow.title = L10n.t("ShelfPaste Quick Guide", "ShelfPaste 使用指南", currentLanguage)
            shelf?.orderOut(nil); NSApp.activate(ignoringOtherApps:true); guideWindow.makeKeyAndOrderFront(nil); return
        }
        let window = NSWindow(contentRect:NSRect(x:0,y:0,width:576,height:530),styleMask:[.titled,.closable],backing:.buffered,defer:false)
        window.title = L10n.t("ShelfPaste Quick Guide", "ShelfPaste 使用指南", currentLanguage); window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView:GuideView(controller:self,state:state) { [weak window] in window?.close() })
        guideWindow = window; shelf?.orderOut(nil); NSApp.activate(ignoringOtherApps:true); window.center(); window.makeKeyAndOrderFront(nil)
    }
    func finishWelcome() {
        defaults.set(true,forKey:"didWelcome"); welcomeWindow?.close(); welcomeWindow = nil
        startRecording(); showShelf()
    }
    func startRecording() {
        lastCount = clipboard.changeCount
        timer = Timer(timeInterval:0.35,repeats:true) { [weak self] _ in self?.poll() }
        RunLoop.main.add(timer!,forMode:.common)
    }
}
