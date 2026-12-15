import AppKit
#if !APP_STORE
import ApplicationServices
#endif
import Combine
import UniformTypeIdentifiers

final class ShelfState: ObservableObject {
    let library: Library
    @Published var board: UUID?
    @Published var query = "" { didSet { if query != oldValue { refresh() } } }
    @Published var kind: ClipKind? { didSet { if kind != oldValue { refresh() } } }
    @Published var app: String? { didSet { if app != oldValue { refresh() } } }
    @Published var days: Int? { didSet { if days != oldValue { refresh() } } }
    @Published var searching = false
    @Published var searchFocus = false
    @Published var filterMenu = false
    @Published var focus: UUID?
    @Published var selection = Set<UUID>()
    @Published var visible: [Clip] = []
    @Published var presentationID = UUID()
    @Published var quickKeys = false
    @Published var paused = false
    @Published var stack: [UUID] = []
    @Published var stackOpen = false
    @Published var reverseStack = false
    @Published var stackPlain = false
    @Published var shortcutWarning: String?
    #if APP_STORE
    @Published var accessibilityTrusted = false
    #else
    @Published var accessibilityTrusted = AXIsProcessTrusted()
    #endif
    @Published var language: AppLanguage = L10n.preference()
    var resolvedLanguage: ResolvedLanguage { L10n.resolve(language) }
    private var anchor: UUID?
    private var observer: AnyCancellable?
    var handle: (Action) -> Void = { _ in }
    enum Action {
        case recall(UUID), paste([UUID], Bool), copy([UUID]), preview(UUID), edit(UUID), rename(UUID), open(UUID), newText
        case boardEditor(Board?), deleteBoard(Board), settings, guide, stack([UUID]), close, pause, quit
        case popStack(Int), closeStack, undoStack, pasteAll, stackDropped([NSItemProvider])
    }
    init(_ library: Library, language: AppLanguage = L10n.preference()) {
        self.library = library
        self.language = language
        observer = library.$index.dropFirst().sink { [weak self] _ in DispatchQueue.main.async { self?.refresh() } }
        refresh()
    }
    var filtered: Bool { !query.isEmpty || kind != nil || app != nil || days != nil }
    var selected: [UUID] { visible.map(\.id).filter(selection.contains) }
    func refresh() {
        visible = library.results(board: board, query: query, kind: kind, app: app, since: days.flatMap { Calendar.current.date(byAdding: .day,value: -$0,to: Date()) }, language: resolvedLanguage)
        let ids = Set(visible.map(\.id)); selection.formIntersection(ids)
        if focus.map(ids.contains) != true { focus = visible.first?.id }
        if selection.isEmpty, let focus { selection = [focus] }
    }
    func showBoard(_ id: UUID?) {
        board = id; clearSearch(); focus = nil; selection = []; anchor = nil; refresh()
    }
    func clearSearch() { query = ""; kind = nil; app = nil; days = nil; searching = false; searchFocus = false; filterMenu = false }
    func stepBoard(_ delta: Int) {
        let ids: [UUID?] = [nil] + library.index.boards.map { Optional($0.id) }
        let i = ids.firstIndex(of: board) ?? 0
        showBoard(ids[(i + delta + ids.count) % ids.count])
    }
    func select(_ id: UUID, extend: Bool = false, toggle: Bool = false) {
        guard let pos = visible.firstIndex(where: { $0.id == id }) else { return }
        if extend, let start = anchor ?? focus, let i = visible.firstIndex(where: { $0.id == start }) {
            anchor = start; selection = Set(visible[min(i,pos)...max(i,pos)].map(\.id))
        } else if toggle {
            if selection.contains(id) { selection.remove(id) } else { selection.insert(id) }
            anchor = id
        } else { selection = [id]; anchor = id }
        focus = id; searchFocus = false
    }
    func move(_ delta: Int, extend: Bool) {
        guard !visible.isEmpty else { return }
        let current = visible.firstIndex(where: { $0.id == focus }) ?? 0
        select(visible[max(0,min(visible.count-1,current+delta))].id, extend: extend)
    }
    func attempt(_ action: () throws -> Void) {
        do { try action(); refresh() } catch { library.notice = error.localizedDescription }
    }
    func pin(_ ids: [UUID], _ board: UUID) { attempt { try library.pin(ids,to:board) } }
    func deleteSelected() { let ids = selection; attempt { try library.remove(ids,board: filtered ? nil : board) } }
    func dragProvider(_ id: UUID) -> NSItemProvider {
        let provider = NSItemProvider()
        let ids = selection.contains(id) ? selected : [id]
        provider.registerDataRepresentation(forTypeIdentifier: Self.dragType, visibility: .ownProcess) { done in
            done(try? JSONEncoder().encode(ids),nil); return nil
        }
        if let payload = try? library.payload(id), let item = payload.items.first {
            for (type,data) in item {
                provider.registerDataRepresentation(forTypeIdentifier: type, visibility: .all) { done in done(data,nil); return nil }
            }
        }
        return provider
    }
    static let boardDragType = "com.openallen.shelfpaste.board"
    func boardProvider(_ id: UUID) -> NSItemProvider {
        let provider = NSItemProvider()
        provider.registerDataRepresentation(forTypeIdentifier:Self.boardDragType,visibility:.ownProcess) { done in
            done(Data(id.uuidString.utf8),nil); return nil
        }
        return provider
    }
    static let dragType = "com.openallen.shelfpaste.items"
    func acceptDrop(_ providers: [NSItemProvider], on board: UUID, before target: UUID? = nil) -> Bool {
        if target == nil, let provider = providers.first(where:{ $0.hasItemConformingToTypeIdentifier(Self.boardDragType) }) {
            provider.loadDataRepresentation(forTypeIdentifier:Self.boardDragType) { [weak self] data,_ in
                guard let data, let value = String(data:data,encoding:.utf8), let id = UUID(uuidString:value) else { return }
                DispatchQueue.main.async { guard let self else { return }; self.attempt { try self.library.moveBoard(id,before:board) } }
            }
            return true
        }
        guard let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(Self.dragType) }) else { return false }
        provider.loadDataRepresentation(forTypeIdentifier: Self.dragType) { [weak self] data,_ in
            guard let data, let ids = try? JSONDecoder().decode([UUID].self,from:data) else { return }
            DispatchQueue.main.async {
                guard let self else { return }
                if let target { self.attempt { try self.library.moveClips(ids,before:target,in:board) } }
                else { self.pin(ids,board) }
            }
        }
        return true
    }
}
