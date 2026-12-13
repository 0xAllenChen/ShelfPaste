import SwiftUI
import AppKit
import Carbon

extension AppController {
    func startStack(_ ids: [UUID]) {
        let front = NSWorkspace.shared.frontmostApplication
        if shelf.isVisible { hideShelf(restore:true) }
        else if let front,front != .current { target = front }
        if !state.stackOpen {
            state.stack = []; state.stackOpen = true; stackUndo = nil; state.reverseStack = false; state.stackPlain = false
        }
        if stackPanel == nil {
            let panel = NSPanel(contentRect:NSRect(x:0,y:0,width:275,height:235),styleMask:[.nonactivatingPanel,.borderless],backing:.buffered,defer:false)
            panel.isFloatingPanel = true; panel.level = .floating; panel.isOpaque = false; panel.backgroundColor = .clear
            panel.hasShadow = true; panel.hidesOnDeactivate = false; panel.isMovableByWindowBackground = true
            panel.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary]; panel.isReleasedWhenClosed = false
            panel.contentView = NSHostingView(rootView:StackView(state:state,library:library,remove:{ [weak self] i in self?.removeStack(i) }))
            if let screen = NSScreen.screens.first(where:{ $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main {
                panel.setFrameTopLeftPoint(NSPoint(x:screen.visibleFrame.maxX-291,y:screen.visibleFrame.maxY-18))
            }
            stackPanel = panel
        }
        stackPanel?.orderFrontRegardless()
        if !ids.isEmpty { addToStack(ids) }
        else if AXIsProcessTrusted(),let app = target,app != .current { postShortcut(CGKeyCode(kVK_ANSI_C),to:app) }
    }
    func addToStack(_ ids: [UUID]) {
        if state.reverseStack { state.stack.insert(contentsOf:ids,at:0) } else { state.stack.append(contentsOf:ids) }
        armStackPaste()
    }
    func armStackPaste() {
        keys.unregister(.next); keys.unregister(.all)
        guard let state, state.stackOpen,!state.stack.isEmpty,AXIsProcessTrusted(),defaults.bool(forKey:"direct") else { return }
        if !keys.register(.next,code:kVK_ANSI_V,modifiers:cmdKey) { library.notice = "⌘V 已被占用。可双击堆栈项目粘贴。" }
        keys.register(.all,code:kVK_ANSI_V,modifiers:controlKey|optionKey|cmdKey)
    }
    func closeStack() {
        stackPanel?.orderOut(nil); keys.unregister(.next); keys.unregister(.all)
        state.stackOpen = false; state.stack = []; stackUndo = nil
    }
    func removeStack(_ i: Int) {
        guard state.stack.indices.contains(i) else { return }
        stackUndo = state.stack; state.stack.remove(at:i); armStackPaste()
    }
    func pasteStack(at i: Int) {
        guard state.stack.indices.contains(i),!stackPassThrough else { return }
        let front = NSWorkspace.shared.frontmostApplication
        let app = front != .current ? front : lastExternal
        guard write([state.stack[i]],plain:state.stackPlain) else { return }
        removeStack(i)
        if defaults.bool(forKey:"direct"),AXIsProcessTrusted(),let app {
            stackPassThrough = true; postShortcut(CGKeyCode(kVK_ANSI_V),to:app)
            DispatchQueue.main.asyncAfter(deadline:.now()+0.09) { self.stackPassThrough = false }
        }
        if state.stack.isEmpty { closeStack() }
    }
    func pasteAll() {
        guard !state.stack.isEmpty else { return }
        let front = NSWorkspace.shared.frontmostApplication
        guard write(state.stack,plain:state.stackPlain) else { return }
        closeStack()
        if AXIsProcessTrusted(),defaults.bool(forKey:"direct"),let app = front != .current ? front : lastExternal { postShortcut(CGKeyCode(kVK_ANSI_V),to:app) }
    }
    func stackDrop(_ providers: [NSItemProvider]) {
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(ShelfState.dragType) {
                provider.loadDataRepresentation(forTypeIdentifier:ShelfState.dragType) { data,_ in
                    guard let data,let ids = try? JSONDecoder().decode([UUID].self,from:data) else { return }
                    DispatchQueue.main.async { if self.state.stackOpen { self.addToStack(ids) } }
                }
            } else if let type = ([NSPasteboard.PasteboardType.fileURL,.png,.tiff,.URL,.string]).first(where:{ provider.hasItemConformingToTypeIdentifier($0.rawValue) }) {
                provider.loadDataRepresentation(forTypeIdentifier:type.rawValue) { data,_ in
                    guard let data else { return }
                    DispatchQueue.main.async {
                        guard self.state.stackOpen else { return }
                        self.state.attempt {
                            let id = try self.library.capture(Payload(items:[[type.rawValue:data]]),source:"拖入的项目",bundleID:"")
                            self.addToStack([id])
                        }
                    }
                }
            }
        }
    }
}

struct StackView: View {
    @ObservedObject var state: ShelfState
    @ObservedObject var library: Library
    var remove: (Int) -> Void
    @ViewState var dragging: Int?
    var body: some View {
        VStack(spacing:0) {
            HStack {
                Image(systemName:"square.3.layers.3d"); Text("粘贴堆栈").font(.headline)
                Spacer()
                Button { state.handle(.undoStack) } label:{ Image(systemName:"arrow.uturn.backward") }.help("撤销")
                Menu {
                    Button("全部粘贴") { state.handle(.pasteAll) }
                    Button("反转顺序") { state.stack.reverse(); state.reverseStack.toggle() }
                    Toggle("粘贴为纯文本",isOn:$state.stackPlain)
                } label:{ Image(systemName:"ellipsis.circle") }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                Button { state.handle(.closeStack) } label:{ Image(systemName:"xmark.circle.fill") }
            }.padding(12)
            Divider()
            if state.stack.isEmpty {
                VStack(spacing:8) { Image(systemName:"square.on.square.dashed").font(.title)
                    Text("复制项目以加入堆栈").font(.callout) }.foregroundStyle(.secondary).frame(maxHeight:.infinity)
            } else {
                ScrollView {
                    VStack(spacing:2) {
                        ForEach(Array(state.stack.enumerated()),id:\.offset) { i,id in
                            if let clip = library.index.clips.first(where:{ $0.id == id }) {
                                HStack {
                                    if let image = library.thumbnail(id) { Image(nsImage:image).resizable().scaledToFill().frame(width:34,height:32).clipped().cornerRadius(4) }
                                    else { Image(systemName:clip.kind.symbol).frame(width:34).foregroundStyle(appTint(clip.bundleID)) }
                                    VStack(alignment:.leading) { Text(clip.name ?? (clip.text.isEmpty ? clip.kind.label : clip.text)).lineLimit(1)
                                        Text(clip.source).font(.caption).foregroundStyle(.secondary) }
                                    Spacer(); Button { remove(i) } label:{ Image(systemName:"xmark").font(.caption) }
                                }.padding(7).contentShape(Rectangle()).onTapGesture(count:2) { state.handle(.popStack(i)) }
                                .onDrag { dragging = i; let p = state.dragProvider(id); p.registerDataRepresentation(forTypeIdentifier:"io.github.0xallenchen.shelfpaste.stackrow",visibility:.ownProcess) { done in done(Data(),nil); return nil }; return p }
                                .onDrop(of:["io.github.0xallenchen.shelfpaste.stackrow"],isTargeted:nil) { _ in
                                    guard let start = dragging,state.stack.indices.contains(start) else { return false }
                                    let value = state.stack.remove(at:start); state.stack.insert(value,at:min(i,state.stack.count)); dragging = nil; return true
                                }
                            }
                        }
                    }.padding(5)
                }
                if !state.accessibilityTrusted || !UserDefaults.standard.bool(forKey:"direct") {
                    Text("双击拷贝一项，再到目标应用按 ⌘V").font(.caption).foregroundStyle(.secondary).padding(6)
                }
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity).background(Glass(material:.popover))
            .clipShape(RoundedRectangle(cornerRadius:14)).buttonStyle(.plain)
            .onDrop(of:[ShelfState.dragType,"public.file-url","public.image","public.url","public.text"],isTargeted:nil) { p in state.handle(.stackDropped(p)); return true }
    }
}
