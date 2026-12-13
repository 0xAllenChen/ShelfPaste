import AppKit
import SwiftUI
import ApplicationServices

struct WelcomeView: View {
    let controller: AppController
    @ObservedObject var state: ShelfState
    @AppStorage("keepDays") var days = 30
    @ViewState private var stage = 0
    let titles = ["打开你的剪贴板","保留复制历史","直接粘贴到原应用（可选）"]
    var body: some View {
        VStack(spacing:16) {
            if stage == 0, let url = Bundle.main.url(forResource:"Clipboard",withExtension:"png"),
               let preview = NSImage(contentsOf:url) {
                Button { NSWorkspace.shared.open(url) } label: {
                    Image(nsImage:preview).resizable().scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius:6))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("查看剪贴板面板示例原图")
                .help("查看示例原图")
            } else {
                Image(nsImage:NSApplication.shared.applicationIconImage).resizable().frame(width:64,height:64)
            }
            Text(titles[stage]).font(.system(size:22,weight:.semibold))
            Group {
                if stage == 0 {
                    VStack(spacing:10) {
                        Text("在任意应用中复制内容后，按快捷键或点击顶部菜单栏图标即可唤出底部面板，按 Return 或双击即可粘贴。")
                        ShortcutRecorder(shortcut:.shelf,controller:controller).frame(width:118,height:26)
                        if let warning = state.shortcutWarning { Text(warning).font(.caption).foregroundStyle(.orange) }
                    }
                } else if stage == 1 {
                    VStack(spacing:10) {
                        Text("选择历史保留时间。拖到上方收藏板的项目会长期保留，不受清理影响。")
                        Picker("保留时间",selection:$days) {
                            ForEach([1,7,30,90,365,0],id:\.self) { d in Text(d == 0 ? "永久" : "\(d) 天").tag(d) }
                        }.frame(width:190)
                    }
                } else {
                    VStack(spacing:12) {
                        Text("开启权限后，按 Return 或双击可直接粘贴到原光标位置。")
                        if state.accessibilityTrusted {
                            Label("已授权，可直接粘贴",systemImage:"checkmark.circle.fill")
                                .font(.headline).foregroundStyle(.green)
                        } else {
                            Button("打开授权设置…") { controller.openAccessibilitySettings() }
                        }
                        VStack(alignment:.leading,spacing:6) {
                            Text("1. 系统会打开「辅助功能」（新版 macOS 中已更名为「系统与 App 保护覆盖 / System & App Protection Override」），属正常系统名称。").fixedSize(horizontal:false,vertical:true)
                            Text("2. 在列表中找到 ShelfPaste 并允许；该权限仅用于模拟 ⌘V 粘贴，本应用完全本地运行、不联网。").fixedSize(horizontal:false,vertical:true)
                            Text("3. 此权限完全可选：跳过也能正常使用，选中卡片按回车会放回剪贴板，手动按 ⌘V 粘贴即可。").fixedSize(horizontal:false,vertical:true)
                        }
                        .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                        .padding(10).frame(maxWidth:.infinity,alignment:.leading)
                        .background(.quaternary.opacity(0.6),in:RoundedRectangle(cornerRadius:8))
                    }
                }
            }.frame(maxHeight:.infinity,alignment:.top).multilineTextAlignment(.center)
            HStack {
                if stage > 0 { Button("上一步") { stage -= 1 } }
                Spacer()
                Button(stage == 2 ? "开始使用" : "继续") {
                    if stage == 2 { controller.finishWelcome() } else { stage += 1 }
                }.keyboardShortcut(.defaultAction)
            }
        }.padding(24).frame(width:520,height:438)
            .onAppear { controller.refreshAccessibility() }
            .onReceive(NotificationCenter.default.publisher(for:NSApplication.didBecomeActiveNotification)) { _ in controller.refreshAccessibility() }
    }
}

struct GuideView: View {
    let controller: AppController
    @ObservedObject var state: ShelfState
    var close: () -> Void
    private var shortcuts: [(String, String)] {
        [
            ("呼出 / 收起面板", "\(Shortcut.shelf.description) / Esc"),
            ("粘贴 / 纯文本粘贴", "Return / ⇧Return"),
            ("快速粘贴前 9 项", "⌘1 – ⌘9"),
            ("即时搜索 / 展开筛选", "直接输入 / ⌘F"),
            ("快速预览 / 打开链接", "空格 / ⌘O"),
            ("切换 / 新建收藏板", "\(Shortcut.previous.description) \(Shortcut.next.description) / ⇧⌘N"),
            ("粘贴堆栈 / 全部粘贴", "\(Shortcut.stack.description) / ⌃⌥⌘V"),
            ("暂停记录 / 撤销编辑", "⌘T / ⌘Z")
        ]
    }
    var body: some View {
        VStack(alignment:.leading,spacing:14) {
            HStack(spacing:12) {
                Image(nsImage:NSApplication.shared.applicationIconImage).resizable().frame(width:44,height:44)
                VStack(alignment:.leading,spacing:2) {
                    Text("ShelfPaste 使用指南").font(.title3.weight(.semibold))
                    Text("3 步快速上手本地剪贴板管理").font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
            }
            GroupBox("3 步快速上手") {
                VStack(alignment:.leading,spacing:6) {
                    Text("1. **正常复制**：在任意应用中按 ⌘C 复制文本、图片、链接、色值或文件，ShelfPaste 会自动离线保存在本机。")
                    Text("2. **呼出面板**：按 **\(Shortcut.shelf.description)** 或点击屏幕顶部菜单栏的剪贴板图标，展开底部历史卡片。")
                    Text("3. **选择粘贴**：用 ← / → 选择并按 Return（或直接双击 / 按 ⌘1–⌘9）粘贴；拖动卡片到上方收藏板标签可长期保存。")
                }.font(.callout).frame(maxWidth:.infinity,alignment:.leading).padding(4)
            }
            GroupBox("高频快捷键") {
                LazyVGrid(columns:[GridItem(.flexible(),spacing:12),GridItem(.flexible(),spacing:12)],alignment:.leading,spacing:7) {
                    ForEach(shortcuts,id:\.0) { title, key in
                        HStack {
                            Text(title).font(.callout)
                            Spacer(minLength:6)
                            Text(key).font(.system(.caption,design:.monospaced).weight(.medium))
                                .padding(.horizontal,6).padding(.vertical,2)
                                .background(.quaternary,in:RoundedRectangle(cornerRadius:5))
                        }
                    }
                }.padding(4)
            }
            GroupBox("关于「系统与 App 保护覆盖 / 辅助功能」权限") {
                VStack(alignment:.leading,spacing:7) {
                    Text("直接粘贴功能需要系统允许发送 ⌘V。在 macOS 14–26 中该项位于「隐私与安全性 → 辅助功能」；在新版 macOS 中已更名为「系统与 App 保护覆盖 (System & App Protection Override)」，属系统正常命名变化。").font(.caption).foregroundStyle(.secondary)
                    HStack {
                        if state.accessibilityTrusted {
                            Label("已授权直接粘贴",systemImage:"checkmark.circle.fill").font(.callout).foregroundStyle(.green)
                        } else {
                            Button("打开授权设置…") { controller.openAccessibilitySettings() }
                            Text("可选：不授权时选中回车后按 ⌘V 粘贴").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).padding(4)
            }
            HStack {
                Button("打开设置…") { close(); controller.showSettings() }
                Button("重新查看引导") { close(); controller.welcome() }
                Spacer()
                Button("知道了") { close() }.keyboardShortcut(.defaultAction)
            }
        }.padding(20).frame(width:560)
            .onAppear { controller.refreshAccessibility() }
            .onReceive(NotificationCenter.default.publisher(for:NSApplication.didBecomeActiveNotification)) { _ in controller.refreshAccessibility() }
    }
}

extension AppController {
    func welcome() {
        refreshAccessibility()
        if let welcomeWindow { NSApp.activate(ignoringOtherApps:true); welcomeWindow.makeKeyAndOrderFront(nil); return }
        let window = NSWindow(contentRect:NSRect(x:0,y:0,width:520,height:438),styleMask:[.titled,.closable],backing:.buffered,defer:false)
        window.title = "欢迎使用 ShelfPaste"; window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView:WelcomeView(controller:self,state:state))
        window.center(); welcomeWindow = window; NSApp.activate(ignoringOtherApps:true); window.makeKeyAndOrderFront(nil)
    }
    func showGuide() {
        refreshAccessibility()
        if let guideWindow {
            shelf?.orderOut(nil); NSApp.activate(ignoringOtherApps:true); guideWindow.makeKeyAndOrderFront(nil); return
        }
        let window = NSWindow(contentRect:NSRect(x:0,y:0,width:560,height:515),styleMask:[.titled,.closable],backing:.buffered,defer:false)
        window.title = "ShelfPaste 使用指南"; window.isReleasedWhenClosed = false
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
