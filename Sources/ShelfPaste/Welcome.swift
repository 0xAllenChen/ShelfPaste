import AppKit
import SwiftUI
import ApplicationServices

struct WelcomeView: View {
    let controller: AppController
    @ObservedObject var state: ShelfState
    @AppStorage("keepDays") var days = 30
    @ViewState private var stage = 0
    @ViewState private var permitted = AXIsProcessTrusted()
    let titles = ["打开你的剪贴板","保留复制历史","直接粘贴到原应用"]
    var body: some View {
        VStack(spacing:18) {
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
                Image(nsImage:NSApplication.shared.applicationIconImage).resizable().frame(width:68,height:68)
            }
            Text(titles[stage]).font(.system(size:24,weight:.semibold))
            Group {
                if stage == 0 {
                    VStack(spacing:9) {
                        Text("按快捷键或点击菜单栏图标，随时找回复制过的内容。")
                        ShortcutRecorder(shortcut:.shelf,controller:controller).frame(width:118,height:26)
                        if let warning = state.shortcutWarning { Text(warning).font(.caption).foregroundStyle(.secondary) }
                    }
                } else if stage == 1 {
                    VStack(spacing:10) {
                        Text("选择历史保留时间。固定在收藏板中的项目会一直保留。")
                        Picker("保留时间",selection:$days) {
                            ForEach([1,7,30,90,365,0],id:\.self) { d in Text(d == 0 ? "永久" : "\(d) 天").tag(d) }
                        }.frame(width:190)
                    }
                } else {
                    VStack(spacing:10) {
                        Text("允许辅助功能后，回车或双击就能粘贴到原来的光标位置。")
                        Button(permitted ? "已允许辅助功能" : "允许辅助功能…") {
                            let args = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String:true] as CFDictionary
                            permitted = AXIsProcessTrustedWithOptions(args)
                        }.disabled(permitted)
                        Text("也可以先开始使用，再用 ⌘V 手动粘贴。").font(.caption).foregroundStyle(.secondary)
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
        }.padding(26).frame(width:490,height:392)
            .onReceive(NotificationCenter.default.publisher(for:NSApplication.didBecomeActiveNotification)) { _ in permitted = AXIsProcessTrusted() }
    }
}

extension AppController {
    func welcome() {
        if let welcomeWindow { NSApp.activate(ignoringOtherApps:true); welcomeWindow.makeKeyAndOrderFront(nil); return }
        let window = NSWindow(contentRect:NSRect(x:0,y:0,width:490,height:392),styleMask:[.titled,.closable],backing:.buffered,defer:false)
        window.title = "欢迎使用 ShelfPaste"; window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView:WelcomeView(controller:self,state:state))
        window.center(); welcomeWindow = window; NSApp.activate(ignoringOtherApps:true); window.makeKeyAndOrderFront(nil)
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
