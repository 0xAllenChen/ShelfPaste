import SwiftUI
import AppKit

struct ShelfView: View {
    @ObservedObject var state: ShelfState
    @ObservedObject var library: Library
    @FocusState private var inSearch: Bool
    @ViewState private var targetBoard: UUID?
    var resize: (CGFloat, Bool) -> Void

    var body: some View {
        GeometryReader { geo in
            let compact = geo.size.height < 216
            VStack(spacing: 0) {
                Rectangle().fill(.clear).frame(height: 8).contentShape(Rectangle())
                    .onHover { inside in if inside { NSCursor.resizeUpDown.push() } else { NSCursor.pop() } }
                    .gesture(DragGesture(minimumDistance: 1,coordinateSpace: .global)
                        .onChanged { _ in resize(NSEvent.mouseLocation.y,false) }
                        .onEnded { _ in resize(NSEvent.mouseLocation.y,true) })
                    .accessibilityLabel("调整面板高度")
                toolbar.frame(height: compact ? 37 : 45)
                if state.visible.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: state.filtered ? "magnifyingglass" : (state.board == nil ? "clipboard" : "pin"))
                            .font(.system(size: compact ? 22 : 32,weight: .light)).foregroundStyle(.secondary)
                        Text(state.filtered ? "没有匹配的项目" : (state.board == nil ? "剪贴板历史为空" : "收藏板为空"))
                            .font(.headline)
                        if !compact {
                            Text(state.filtered ? "试试其他关键词或移除筛选条件。" : (state.board == nil ? "在任意应用中按 ⌘C 复制文本、图像或文件，它们会自动出现在这里。" : "将历史项目拖到上方的收藏板即可长期保存。"))
                                .font(.callout).foregroundStyle(.secondary)
                            if !state.filtered && state.board == nil {
                                Button("查看使用指南与快捷键…") { state.handle(.guide) }
                                    .buttonStyle(.link).font(.callout).padding(.top,2)
                            }
                        }
                    }.frame(maxWidth: .infinity,maxHeight: .infinity)
                } else {
                    let height = max(64,geo.size.height - (compact ? 62 : 80))
                    ScrollViewReader { proxy in
                        ScrollView(.horizontal) {
                            LazyHStack(alignment: .top, spacing: compact ? 12 : 18) {
                                ForEach(Array(state.visible.enumerated()), id: \.element.id) { n, clip in
                                    card(clip, n, height: height, compact: compact)
                                }
                            }.padding(.horizontal,20).padding(.vertical,7)
                        }.scrollIndicators(.hidden)
                            .onChange(of: state.focus) { _,id in if let id { withAnimation(.easeOut(duration: 0.12)) { proxy.scrollTo(id) } } }
                    }
                }
            }.background(Glass(material:.popover))
                .clipShape(RoundedRectangle(cornerRadius:12))
                .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(.primary.opacity(0.13),lineWidth:1))
        }
        .onChange(of: state.searchFocus) { _,value in inSearch = value }
        .onChange(of: inSearch) { _,value in state.searchFocus = value }
        .alert("ShelfPaste",isPresented: Binding(get:{ library.notice != nil },set:{ if !$0 { library.notice = nil } })) {
            Button("好") { library.notice = nil }
        } message: { Text(library.notice ?? "") }
    }

    @ViewBuilder private func card(_ clip: Clip, _ index: Int, height: CGFloat, compact: Bool) -> some View {
        ClipCard(clip:clip,library:library,quick:state.quickKeys && index < 9 ? index+1 : nil,compact:compact)
            .frame(width: compact ? max(144,height*1.65) : height, height:height)
            .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(.primary.opacity(0.10),lineWidth:1))
            .overlay(RoundedRectangle(cornerRadius:15).stroke(state.selection.contains(clip.id) ? Color.accentColor : .clear,lineWidth:3)
                .padding(-4))
            .contentShape(RoundedRectangle(cornerRadius:12))
            .onTapGesture(count:2) { state.select(clip.id); state.handle(.paste([clip.id], Shortcut.flags(NSEvent.modifierFlags) & UserDefaults.standard.integer(forKey:"plainModifier") != 0)) }
            .simultaneousGesture(TapGesture().onEnded {
                let flags = NSEvent.modifierFlags; state.select(clip.id,extend:flags.contains(.shift),toggle:flags.contains(.command))
            })
            .onDrag { state.dragProvider(clip.id) }
            .onDrop(of:state.board != nil && !state.filtered ? [ShelfState.dragType] : [],isTargeted:nil) { providers in
                guard let board = state.board else { return false }; return state.acceptDrop(providers,on:board,before:clip.id)
            }
            .contextMenu { contextMenu(clip) }
            .id(clip.id).accessibilityElement(children:.combine)
            .accessibilityLabel("\(clip.title)，\(clip.source)，\(clip.text.prefix(80))").accessibilityAddTraits(state.selection.contains(clip.id) ? .isSelected : [])
    }
    @ViewBuilder private func contextMenu(_ clip: Clip) -> some View {
        let ids = state.selection.contains(clip.id) ? state.selected : [clip.id]
        Button("粘贴") { state.handle(.paste(ids,false)) }
        Button("粘贴为纯文本") { state.handle(.paste(ids,true)) }
        Button("拷贝") { state.handle(.copy(ids)) }
        Divider()
        Button("快速查看") { state.handle(.preview(clip.id)) }
        if [.link,.file].contains(clip.kind) { Button("打开") { state.handle(.open(clip.id)) } }
        Button("重命名…") { state.handle(.rename(clip.id)) }
        if [.text,.link,.color,.image].contains(clip.kind) { Button("编辑…") { state.handle(.edit(clip.id)) } }
        Divider()
        Menu("固定到收藏板") {
            ForEach(library.index.boards) { b in Button { state.pin(ids,b.id) } label: {
                if b.members.contains(clip.id) { Label(b.name,systemImage:"checkmark") } else { Text(b.name) }
            } }
            if state.board == nil && library.index.boards.contains(where:{ $0.members.contains(clip.id) }) {
                Divider(); Button("取消固定") { state.attempt { try library.unpin(Set(ids)) } }
            }
        }
        Button("创建粘贴堆栈") { state.handle(.stack(ids)) }
        if state.filtered { Button("跳转到所在位置") {
            let board = clip.inHistory ? nil : library.index.boards.first(where: { $0.members.contains(clip.id) })?.id
            state.showBoard(board); state.select(clip.id)
        } }
        Divider()
        Button(state.board != nil && !state.filtered ? "从收藏板移除" : "从历史记录删除",role:.destructive) {
            state.attempt { try library.remove(Set(ids),board:state.filtered ? nil : state.board) }
        }
    }

    private var toolbar: some View {
        ZStack {
            HStack {
                Menu {
                    Button("新建文本项目…") { state.handle(.newText) }
                    Button("新建收藏板…") { state.handle(.boardEditor(nil)) }
                    Button("粘贴堆栈") { state.handle(.stack(state.selected)) }
                    Divider()
                    Button(state.paused ? "恢复记录" : "暂停记录") { state.handle(.pause) }
                    Button("使用指南与快捷键…") { state.handle(.guide) }
                    Button("设置…") { state.handle(.settings) }
                    Divider(); Button("退出 ShelfPaste") { state.handle(.quit) }
                } label: { Image(systemName:"ellipsis.circle").font(.system(size:17)) }
                    .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help("更多操作")
                Spacer()
                if state.paused { Image(systemName:"pause.circle.fill").help("已暂停记录") }
                if let warning = state.shortcutWarning {
                    Button { state.handle(.settings) } label:{ Image(systemName:"keyboard.badge.ellipsis") }.buttonStyle(.plain).help(warning)
                }
            }.padding(.horizontal,18)
            HStack(spacing:8) {
                if state.searching {
                    HStack(spacing:7) {
                        Image(systemName:"magnifyingglass").foregroundStyle(.secondary)
                        TextField("搜索剪贴板历史",text:$state.query).textFieldStyle(.plain).focused($inSearch)
                            .onSubmit { if !state.selected.isEmpty { state.handle(.paste(state.selected,false)) } }
                        Button { state.filterMenu.toggle() } label:{ Image(systemName:"line.3.horizontal.decrease.circle") }
                            .popover(isPresented:$state.filterMenu) { filters }
                        Button { state.clearSearch() } label:{ Image(systemName:"xmark.circle.fill").foregroundStyle(.secondary) }
                    }.padding(.horizontal,10).frame(width:330,height:29).background(.quaternary,in:Capsule())
                } else {
                    Button { state.searching = true; state.searchFocus = true } label:{ Image(systemName:"magnifyingglass") }.help("搜索  ⌘F")
                    Divider().frame(height:15)
                    ScrollView(.horizontal) {
                        HStack(spacing:4) {
                            tab("剪贴板历史",nil)
                            ForEach(library.index.boards) { b in
                                tab(b.name,b).contextMenu {
                                    Button("编辑收藏板…") { state.handle(.boardEditor(b)) }
                                    Button("删除收藏板…",role:.destructive) { state.handle(.deleteBoard(b)) }
                                }.onDrag { state.boardProvider(b.id) }.onDrop(of:[ShelfState.dragType,ShelfState.boardDragType],isTargeted: Binding(get:{ targetBoard == b.id },set:{ over in targetBoard = over ? b.id : nil })) {
                                    state.acceptDrop($0,on:b.id)
                                }
                            }
                        }
                    }.scrollIndicators(.hidden).fixedSize(horizontal:library.index.boards.count < 5,vertical:false)
                    Button { state.handle(.boardEditor(nil)) } label:{ Image(systemName:"plus") }.help("新建收藏板  ⇧⌘N")
                }
            }.frame(maxWidth: 720).padding(.horizontal,52).buttonStyle(.plain).font(.system(size:13,weight:.medium))
        }
    }
    private func tab(_ name: String,_ board: Board?) -> some View {
        Button { state.showBoard(board?.id) } label: {
            HStack(spacing:6) {
                if let board { Circle().fill(boardColors[board.color % boardColors.count]).frame(width:10,height:10) }
                else { Image(systemName:"clock.arrow.circlepath") }
                Text(name).lineLimit(1)
            }.padding(.horizontal,10).frame(height:27)
                .background(Capsule().fill(state.board == board?.id || targetBoard == board?.id ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear)))
        }
    }
    private var filters: some View {
        Form {
            Picker("内容类型",selection:$state.kind) {
                Text("全部").tag(nil as ClipKind?)
                ForEach(ClipKind.allCases,id:\.self) { Text($0.label).tag(Optional($0)) }
            }
            Picker("来源应用",selection:$state.app) {
                Text("全部").tag(nil as String?)
                ForEach(Set(library.index.clips.map(\.source)).sorted(),id:\.self) { Text($0).tag(Optional($0)) }
            }
            Picker("时间",selection:$state.days) {
                Text("任意时间").tag(nil as Int?)
                ForEach([1,7,30],id:\.self) { Text("最近 \($0) 天").tag(Optional($0)) }
            }
            Button("清除筛选") { state.kind = nil; state.app = nil; state.days = nil; state.filterMenu = false }
        }.formStyle(.grouped).frame(width:270,height:215)
    }
}

struct ClipCard: View {
    let clip: Clip
    let library: Library
    let quick: Int?
    let compact: Bool
    @Environment(\.colorScheme) var scheme
    var body: some View {
        VStack(spacing:0) {
            if !compact {
                HStack(spacing:8) {
                    VStack(alignment:.leading,spacing:2) {
                        Text(clip.title).font(.system(size:18,weight:.bold)).lineLimit(1)
                        TimelineView(.periodic(from:.now,by:60)) { context in Text(copyTime(clip.date,now:context.date)).font(.system(size:11)).lineLimit(1) }
                    }
                    Spacer(minLength:0)
                    if let icon = appIcon(clip.bundleID) { Image(nsImage:icon).resizable().interpolation(.high).frame(width:35,height:35).help(clip.source) }
                    else { Image(systemName:clip.kind.symbol).font(.title2) }
                }.foregroundStyle(.white).padding(.horizontal,14).frame(height:58).background(appTint(clip.bundleID))
            }
            ZStack {
                if clip.kind == .image || clip.kind == .pdf {
                    if let img = library.thumbnail(clip.id) { GeometryReader { geo in
                        Image(nsImage:img).resizable().aspectRatio(contentMode:.fill).frame(width:geo.size.width,height:geo.size.height).clipped()
                    } } else { Image(systemName:clip.kind.symbol).font(.largeTitle).foregroundStyle(.secondary) }
                } else if clip.kind == .color { swatch(clip.text) }
                else if clip.kind == .file {
                    VStack(spacing:8) {
                        Image(systemName:"doc.fill").font(.system(size:compact ? 28 : 44)).foregroundStyle(.secondary)
                        Text(clip.text).font(.callout).lineLimit(2).multilineTextAlignment(.center)
                    }.padding(12)
                } else {
                    VStack(alignment:.leading,spacing:7) {
                        if clip.kind == .link { Label(clip.detail,systemImage:"link").font(.system(size:14,weight:.semibold)).lineLimit(1) }
                        Text(String(clip.text.prefix(1800))).font(.system(size:compact ? 14 : (clip.text.count < 44 ? 21 : 15)))
                            .lineSpacing(2).frame(maxWidth:.infinity,alignment:.leading)
                        Spacer(minLength:0)
                    }.padding(14).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading).clipped()
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
            if !compact {
                Text(clip.detail).font(.system(size:11)).foregroundStyle(.secondary).lineLimit(1)
                    .padding(.horizontal,8).frame(maxWidth:.infinity).frame(height:25)
            }
        }.background(scheme == .dark ? Color(white:0.14) : Color(white:0.995))
            .clipShape(RoundedRectangle(cornerRadius:12))
            .overlay(alignment:.topTrailing) {
                if let quick { Text(Shortcut.glyphs(UserDefaults.standard.integer(forKey:"quickModifier")) + String(quick)).font(.system(size:13,weight:.bold,design:.rounded)).foregroundStyle(.white)
                    .padding(.horizontal,7).padding(.vertical,4).background(.black.opacity(0.77),in:Capsule()).padding(6) }
            }
    }
}
