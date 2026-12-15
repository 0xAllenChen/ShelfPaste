import SwiftUI
import AppKit

struct ShelfView: View {
    @ObservedObject var state: ShelfState
    @ObservedObject var library: Library
    @FocusState private var inSearch: Bool
    @ViewState private var targetBoard: UUID?
    @ViewState private var recallCandidate: UUID?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var resize: (CGFloat, Bool) -> Void

    var body: some View {
        let lang = state.resolvedLanguage
        GeometryReader { geo in
            let compact = geo.size.height < 216
            VStack(spacing: 0) {
                Rectangle().fill(.clear).frame(height: 8).contentShape(Rectangle())
                    .onHover { inside in if inside { NSCursor.resizeUpDown.push() } else { NSCursor.pop() } }
                    .gesture(DragGesture(minimumDistance: 1,coordinateSpace: .global)
                        .onChanged { _ in resize(NSEvent.mouseLocation.y,false) }
                        .onEnded { _ in resize(NSEvent.mouseLocation.y,true) })
                    .accessibilityLabel(L10n.t("Resize shelf height", "调整面板高度", lang))
                toolbar.frame(height: compact ? 37 : 45)
                if state.visible.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: state.filtered ? "magnifyingglass" : (state.board == nil ? "clipboard" : "pin"))
                            .font(.system(size: compact ? 22 : 32,weight: .light)).foregroundStyle(.secondary)
                        Text(state.filtered ? L10n.t("No Matching Items", "没有匹配的项目", lang) : (state.board == nil ? L10n.t("Clipboard History Is Empty", "剪贴板历史为空", lang) : L10n.t("Pinboard Is Empty", "收藏板为空", lang)))
                            .font(.headline)
                        if !compact {
                            Text(state.filtered ? L10n.t("Try a different search term or clear the filters.", "试试其他关键词或移除筛选条件。", lang) : (state.board == nil ? L10n.t("Press ⌘C in any app to copy text, images, or files and they will appear here automatically.", "在任意应用中按 ⌘C 复制文本、图像或文件，它们会自动出现在这里。", lang) : L10n.t("Drag items from history onto a pinboard above to keep them permanently.", "将历史项目拖到上方的收藏板即可长期保存。", lang)))
                                .font(.callout).foregroundStyle(.secondary)
                            if !state.filtered && state.board == nil {
                                Button(L10n.t("View Quick Guide & Shortcuts…", "查看使用指南与快捷键…", lang)) { state.handle(.guide) }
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
                            .onChange(of: [state.focus, state.visible.first?.id]) { _,_ in
                                guard let id = state.focus else { return }
                                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.15)) { proxy.scrollTo(id) }
                            }
                    }.id(state.presentationID)
                }
            }.background(Glass(material:.popover))
                .clipShape(RoundedRectangle(cornerRadius:12))
                .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(.primary.opacity(0.13),lineWidth:1))
        }
        .onChange(of: state.searchFocus) { _,value in inSearch = value }
        .onChange(of: inSearch) { _,value in state.searchFocus = value }
        .alert("ShelfPaste",isPresented: Binding(get:{ library.notice != nil },set:{ if !$0 { library.notice = nil } })) {
            Button(L10n.ok(lang)) { library.notice = nil }
        } message: { Text(library.notice ?? "") }
    }

    @ViewBuilder private func card(_ clip: Clip, _ index: Int, height: CGFloat, compact: Bool) -> some View {
        let lang = state.resolvedLanguage
        ClipCard(clip:clip,library:library,quick:state.quickKeys && index < 9 ? index+1 : nil,compact:compact,language:lang)
            .frame(width: compact ? max(144,height*1.65) : height, height:height)
            .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(.primary.opacity(0.10),lineWidth:1))
            .overlay(RoundedRectangle(cornerRadius:15).stroke(state.selection.contains(clip.id) ? Color.accentColor : .clear,lineWidth:3)
                .padding(-4))
            .contentShape(RoundedRectangle(cornerRadius:12))
            // Highlight immediately, but wait for the double-click recognizer
            // before moving a card away from the pointer.
            .gesture(TapGesture(count: 2).exclusively(before: TapGesture()).onEnded { tap in
                switch tap {
                case .first:
                    let plain = Shortcut.flags(NSEvent.modifierFlags) & UserDefaults.standard.integer(forKey:"plainModifier") != 0
                    state.handle(.paste([clip.id], plain))
                case .second:
                    guard recallCandidate == clip.id, state.focus == clip.id, state.selection == [clip.id] else { return }
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { state.handle(.recall(clip.id)) }
                }
            })
            .simultaneousGesture(TapGesture().onEnded {
                let flags = NSEvent.modifierFlags
                recallCandidate = flags.intersection([.command, .shift]).isEmpty ? clip.id : nil
                state.select(clip.id,extend:flags.contains(.shift),toggle:flags.contains(.command))
            })
            .onDrag { state.dragProvider(clip.id) }
            .onDrop(of:state.board != nil && !state.filtered ? [ShelfState.dragType] : [],isTargeted:nil) { providers in
                guard let board = state.board else { return false }; return state.acceptDrop(providers,on:board,before:clip.id)
            }
            .contextMenu { contextMenu(clip) }
            .id(clip.id).accessibilityElement(children:.combine)
            .accessibilityLabel(L10n.t("\(clip.title(for: lang)), \(clip.source), \(clip.text.prefix(80))", "\(clip.title(for: lang))，\(clip.source)，\(clip.text.prefix(80))", lang)).accessibilityAddTraits(state.selection.contains(clip.id) ? .isSelected : [])
    }
    @ViewBuilder private func contextMenu(_ clip: Clip) -> some View {
        let lang = state.resolvedLanguage
        let ids = state.selection.contains(clip.id) ? state.selected : [clip.id]
        if AppDistribution.isAppStore {
            Button(L10n.copy(lang)) { state.handle(.copy(ids)) }
            Button(L10n.t("Copy as Plain Text", "拷贝为纯文本", lang)) { state.handle(.paste(ids,true)) }
        } else {
            Button(L10n.paste(lang)) { state.handle(.paste(ids,false)) }
            Button(L10n.t("Paste as Plain Text", "粘贴为纯文本", lang)) { state.handle(.paste(ids,true)) }
            Button(L10n.copy(lang)) { state.handle(.copy(ids)) }
        }
        Divider()
        Button(L10n.quickLook(lang)) { state.handle(.preview(clip.id)) }
        if clip.kind == .link || (!AppDistribution.isAppStore && clip.kind == .file) {
            Button(L10n.t("Open", "打开", lang)) { state.handle(.open(clip.id)) }
        }
        Button(L10n.t("Rename…", "重命名…", lang)) { state.handle(.rename(clip.id)) }
        if [.text,.link,.color,.image].contains(clip.kind) { Button(L10n.t("Edit…", "编辑…", lang)) { state.handle(.edit(clip.id)) } }
        Divider()
        Menu(L10n.t("Pin to Pinboard", "固定到收藏板", lang)) {
            ForEach(library.index.boards) { b in Button { state.pin(ids,b.id) } label: {
                if b.members.contains(clip.id) { Label(b.name,systemImage:"checkmark") } else { Text(b.name) }
            } }
            if state.board == nil && library.index.boards.contains(where:{ $0.members.contains(clip.id) }) {
                Divider(); Button(L10n.t("Unpin", "取消固定", lang)) { state.attempt { try library.unpin(Set(ids)) } }
            }
        }
        Button(L10n.t("Create Paste Stack", "创建粘贴堆栈", lang)) { state.handle(.stack(ids)) }
        if state.filtered { Button(L10n.t("Reveal in Location", "跳转到所在位置", lang)) {
            let board = clip.inHistory ? nil : library.index.boards.first(where: { $0.members.contains(clip.id) })?.id
            state.showBoard(board); state.select(clip.id)
        } }
        Divider()
        Button(state.board != nil && !state.filtered ? L10n.t("Remove from Pinboard", "从收藏板移除", lang) : L10n.t("Delete from History", "从历史记录删除", lang),role:.destructive) {
            state.attempt { try library.remove(Set(ids),board:state.filtered ? nil : state.board) }
        }
    }

    private var toolbar: some View {
        let lang = state.resolvedLanguage
        return ZStack {
            HStack {
                Menu {
                    Button(L10n.t("New Text Clip…", "新建文本项目…", lang)) { state.handle(.newText) }
                    Button(L10n.t("New Pinboard…", "新建收藏板…", lang)) { state.handle(.boardEditor(nil)) }
                    Button(L10n.pasteStack(lang)) { state.handle(.stack(state.selected)) }
                    Divider()
                    Button(state.paused ? L10n.resumeRecording(lang) : L10n.pauseRecording(lang)) { state.handle(.pause) }
                    Button(L10n.guideMenuItem(lang)) { state.handle(.guide) }
                    Button(L10n.settingsMenuItem(lang)) { state.handle(.settings) }
                    Divider(); Button(L10n.quitApp(lang)) { state.handle(.quit) }
                } label: { Image(systemName:"ellipsis.circle").font(.system(size:17)) }
                    .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help(L10n.t("More Actions", "更多操作", lang))
                Spacer()
                if state.paused { Image(systemName:"pause.circle.fill").help(L10n.t("Recording Paused", "已暂停记录", lang)) }
                if let warning = state.shortcutWarning {
                    Button { state.handle(.settings) } label:{ Image(systemName:"keyboard.badge.ellipsis") }.buttonStyle(.plain).help(warning)
                }
            }.padding(.horizontal,18)
            HStack(spacing:8) {
                if state.searching {
                    HStack(spacing:7) {
                        Image(systemName:"magnifyingglass").foregroundStyle(.secondary)
                        TextField(L10n.t("Search clipboard history", "搜索剪贴板历史", lang),text:$state.query).textFieldStyle(.plain).focused($inSearch)
                            .onSubmit { if !state.selected.isEmpty { state.handle(.paste(state.selected,false)) } }
                        Button { state.filterMenu.toggle() } label:{ Image(systemName:"line.3.horizontal.decrease.circle") }
                            .popover(isPresented:$state.filterMenu) { filters }
                        Button { state.clearSearch() } label:{ Image(systemName:"xmark.circle.fill").foregroundStyle(.secondary) }
                    }.padding(.horizontal,10).frame(width:330,height:29).background(.quaternary,in:Capsule())
                } else {
                    Button { state.searching = true; state.searchFocus = true } label:{ Image(systemName:"magnifyingglass") }.help(L10n.t("Search  ⌘F", "搜索  ⌘F", lang))
                    Divider().frame(height:15)
                    ScrollView(.horizontal) {
                        HStack(spacing:4) {
                            tab(L10n.clipboardHistory(lang),nil)
                            ForEach(library.index.boards) { b in
                                tab(b.name,b).contextMenu {
                                    Button(L10n.t("Edit Pinboard…", "编辑收藏板…", lang)) { state.handle(.boardEditor(b)) }
                                    Button(L10n.t("Delete Pinboard…", "删除收藏板…", lang),role:.destructive) { state.handle(.deleteBoard(b)) }
                                }.onDrag { state.boardProvider(b.id) }.onDrop(of:[ShelfState.dragType,ShelfState.boardDragType],isTargeted: Binding(get:{ targetBoard == b.id },set:{ over in targetBoard = over ? b.id : nil })) {
                                    state.acceptDrop($0,on:b.id)
                                }
                            }
                        }
                    }.scrollIndicators(.hidden).fixedSize(horizontal:library.index.boards.count < 5,vertical:false)
                    Button { state.handle(.boardEditor(nil)) } label:{ Image(systemName:"plus") }.help(L10n.t("New Pinboard  ⇧⌘N", "新建收藏板  ⇧⌘N", lang))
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
        let lang = state.resolvedLanguage
        return Form {
            Picker(L10n.t("Content Type", "内容类型", lang),selection:$state.kind) {
                Text(L10n.t("All", "全部", lang)).tag(nil as ClipKind?)
                ForEach(ClipKind.allCases,id:\.self) { Text($0.label(for: lang)).tag(Optional($0)) }
            }
            Picker(L10n.t("Source App", "来源应用", lang),selection:$state.app) {
                Text(L10n.t("All", "全部", lang)).tag(nil as String?)
                ForEach(Set(library.index.clips.map(\.source)).sorted(),id:\.self) { Text($0).tag(Optional($0)) }
            }
            Picker(L10n.t("Date", "时间", lang),selection:$state.days) {
                Text(L10n.t("Any Time", "任意时间", lang)).tag(nil as Int?)
                ForEach([1,7,30],id:\.self) { Text(L10n.recentDays($0, lang)).tag(Optional($0)) }
            }
            Button(L10n.t("Clear Filters", "清除筛选", lang)) { state.kind = nil; state.app = nil; state.days = nil; state.filterMenu = false }
        }.formStyle(.grouped).frame(width:285,height:215)
    }
}

struct ClipCard: View {
    let clip: Clip
    let library: Library
    let quick: Int?
    let compact: Bool
    var language: ResolvedLanguage = L10n.current()
    @Environment(\.colorScheme) var scheme
    var body: some View {
        let detail = clip.localizedDetail(for: language)
        VStack(spacing:0) {
            if !compact {
                HStack(spacing:8) {
                    VStack(alignment:.leading,spacing:2) {
                        Text(clip.title(for: language)).font(.system(size:18,weight:.bold)).lineLimit(1)
                        TimelineView(.periodic(from:.now,by:60)) { context in Text(copyTime(clip.date,now:context.date,language:language)).font(.system(size:11)).lineLimit(1) }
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
                        if clip.kind == .link { Label(detail,systemImage:"link").font(.system(size:14,weight:.semibold)).lineLimit(1) }
                        Text(String(clip.text.prefix(1800))).font(.system(size:compact ? 14 : (clip.text.count < 44 ? 21 : 15)))
                            .lineSpacing(2).frame(maxWidth:.infinity,alignment:.leading)
                        Spacer(minLength:0)
                    }.padding(14).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading).clipped()
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
            if !compact {
                Text(detail).font(.system(size:11)).foregroundStyle(.secondary).lineLimit(1)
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
