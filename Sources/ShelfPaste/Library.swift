import AppKit
import Combine
import Vision

struct Board: Codable, Equatable, Identifiable {
    var id = UUID()
    var name: String
    var color: Int
    var members: [UUID] = []
}

struct LibraryIndex: Codable, Equatable {
    var clips: [Clip] = []
    var boards: [Board] = [Board(name: L10n.defaultBoardImportant(), color: 0), Board(name: L10n.defaultBoardFrequent(), color: 1)]
}

final class Library: ObservableObject {
    let directory: URL
    private let indexURL: URL
    @Published private(set) var index: LibraryIndex
    @Published var notice: String?
    private var lastChange: LibraryIndex?
    private let thumbnails = NSCache<NSUUID, NSImage>()
    private let visionQueue = DispatchQueue(label: "ShelfPaste.ocr", qos: .utility)
    private var pendingOCR = Set<UUID>()

    init(at directory: URL) throws {
        self.directory = directory
        indexURL = directory.appendingPathComponent("library.json")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        if FileManager.default.fileExists(atPath: indexURL.path) {
            index = try JSONDecoder().decode(LibraryIndex.self, from: Data(contentsOf: indexURL))
        } else { index = LibraryIndex() }
        thumbnails.countLimit = 90
        sweep()
    }

    func file(_ id: UUID, _ ext: String) -> URL { directory.appendingPathComponent(id.uuidString).appendingPathExtension(ext) }
    func payload(_ id: UUID) throws -> Payload { try PropertyListDecoder().decode(Payload.self, from: Data(contentsOf: file(id,"clip"))) }
    func thumbnail(_ id: UUID) -> NSImage? {
        if let image = thumbnails.object(forKey: id as NSUUID) { return image }
        guard let image = NSImage(contentsOf: file(id,"png")) else { return nil }
        thumbnails.setObject(image, forKey: id as NSUUID)
        return image
    }
    private func save(_ next: LibraryIndex, undoable: Bool = false) throws {
        guard next != index else { return }
        try JSONEncoder().encode(next).write(to: indexURL, options: .atomic)
        if undoable { lastChange = index; undoBaseline = Set(next.clips.map(\.id)) }
        index = next
    }
    private func sweep() {
        let keep = Set(index.clips.map(\.id) + (lastChange?.clips.map(\.id) ?? []))
        for url in (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? [] {
            if ["clip", "png"].contains(url.pathExtension), let id = UUID(uuidString: url.deletingPathExtension().lastPathComponent), !keep.contains(id) {
                try? FileManager.default.removeItem(at: url)
            }
        }
    }
    @discardableResult func capture(_ payload: Payload, source: String, bundleID: String, now: Date = Date()) throws -> UUID {
        var next = index
        var clip = Clip(payload, source: source, bundleID: bundleID, date: now)
        if let i = next.clips.firstIndex(where: { $0.hash == clip.hash }) {
            let previous = next.clips.remove(at: i)
            clip.id = previous.id; clip.name = previous.name; clip.recognizedText = previous.recognizedText
        } else {
            try PropertyListEncoder().encode(payload).write(to: file(clip.id,"clip"), options: .atomic)
            if let thumbnail = payload.thumbnail { try thumbnail.write(to: file(clip.id,"png"), options: .atomic) }
        }
        next.clips.insert(clip, at: 0)
        try save(next)
        return clip.id
    }
    func promote(_ ids: [UUID], now: Date = Date()) throws {
        let selected = Set(ids)
        var moving: [UUID: Clip] = [:]
        var next = index
        next.clips.removeAll { clip in
            guard selected.contains(clip.id) else { return false }
            moving[clip.id] = clip
            return true
        }
        // Keep clipboard order, including selections from manually sorted pinboards.
        let recent = ids.compactMap { id -> Clip? in
            guard var clip = moving.removeValue(forKey: id) else { return nil }
            clip.date = now
            clip.inHistory = true
            return clip
        }
        next.clips.insert(contentsOf: recent, at: 0)
        try save(next)
    }
    func recognize(_ id: UUID) {
        guard let clip = index.clips.first(where: { $0.id == id }), clip.kind == .image, clip.recognizedText == nil,
              pendingOCR.insert(id).inserted else { return }
        let url = file(id,"clip")
        visionQueue.async { [weak self] in
            let result: String? = autoreleasepool {
                guard let payload = try? PropertyListDecoder().decode(Payload.self, from: Data(contentsOf: url)),
                      let data = payload.imageData else { return nil }
                let request = VNRecognizeTextRequest()
                request.recognitionLevel = .accurate
                request.automaticallyDetectsLanguage = true
                guard (try? VNImageRequestHandler(data: data).perform([request])) != nil else { return nil }
                return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
            }
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.pendingOCR.remove(id)
                guard let result, let i = self.index.clips.firstIndex(where: { $0.id == id }) else { return }
                var next = self.index; next.clips[i].recognizedText = result
                do { try self.save(next) } catch { self.notice = error.localizedDescription }
            }
        }
    }
    func results(board: UUID?, query: String, kind: ClipKind?, app: String?, since: Date?, language: ResolvedLanguage = L10n.current()) -> [Clip] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let searching = !q.isEmpty || kind != nil || app != nil || since != nil
        var clips: [Clip]
        if !searching, let board, let group = index.boards.first(where: { $0.id == board }) {
            let byID = Dictionary(uniqueKeysWithValues: index.clips.map { ($0.id,$0) })
            clips = group.members.compactMap { byID[$0] }
        } else { clips = searching ? index.clips : index.clips.filter(\.inHistory) }
        return clips.filter { clip in
            (kind == nil || kind == clip.kind) && (app == nil || app == clip.source) && (since == nil || clip.date >= since!) &&
            (q.isEmpty || [clip.title(for: language),clip.source,clip.text,clip.localizedDetail(for: language),clip.detail,clip.recognizedText ?? ""].contains { $0.localizedStandardContains(q) })
        }
    }
    func addBoard(_ name: String, color: Int) throws -> UUID {
        let board = Board(name: name,color: color)
        var next = index; next.boards.append(board); try save(next, undoable: true); return board.id
    }
    func changeBoard(_ id: UUID, name: String, color: Int) throws {
        var next = index
        guard let i = next.boards.firstIndex(where: { $0.id == id }) else { return }
        next.boards[i].name = name; next.boards[i].color = color; try save(next, undoable: true)
    }
    func removeBoard(_ id: UUID) throws {
        var next = index; next.boards.removeAll { $0.id == id }
        try savePruned(next, undoable: true)
    }
    func pin(_ ids: [UUID], to id: UUID) throws {
        var next = index
        guard let i = next.boards.firstIndex(where: { $0.id == id }) else { return }
        let valid = Set(next.clips.map(\.id))
        let moving = Set(ids)
        for j in next.boards.indices where j != i { next.boards[j].members.removeAll(where:moving.contains) }
        for clip in ids where valid.contains(clip) && !next.boards[i].members.contains(clip) { next.boards[i].members.append(clip) }
        try save(next, undoable: true)
    }
    func unpin(_ ids: Set<UUID>) throws {
        var next = index
        for i in next.boards.indices { next.boards[i].members.removeAll(where:ids.contains) }
        try savePruned(next,undoable:true)
    }
    func moveBoard(_ id: UUID, before target: UUID) throws {
        guard id != target else { return }
        var next = index
        guard let from = next.boards.firstIndex(where:{ $0.id == id }),
              let to = next.boards.firstIndex(where:{ $0.id == target }) else { return }
        next.boards.insert(next.boards.remove(at:from),at:to)
        try save(next,undoable:true)
    }
    func moveClips(_ ids: [UUID], before target: UUID, in board: UUID) throws {
        guard !ids.contains(target) else { return }
        var next = index
        guard let i = next.boards.firstIndex(where:{ $0.id == board }) else { return }
        var members = next.boards[i].members
        let moving = ids.filter(members.contains)
        members.removeAll(where:Set(moving).contains)
        guard let to = members.firstIndex(of:target) else { return }
        members.insert(contentsOf:moving,at:to)
        next.boards[i].members = members
        try save(next,undoable:true)
    }
    func rename(_ id: UUID, to name: String) throws {
        var next = index
        guard let i = next.clips.firstIndex(where: { $0.id == id }) else { return }
        next.clips[i].name = name.isEmpty ? nil : name; try save(next, undoable: true)
    }
    func replace(_ id: UUID, with payload: Payload) throws -> UUID {
        guard let i = index.clips.firstIndex(where: { $0.id == id }) else { throw CocoaError(.fileNoSuchFile) }
        let previous = index.clips[i]
        var updated = Clip(payload, source: previous.source, bundleID: previous.bundleID, date: previous.date)
        updated.name = previous.name; updated.inHistory = previous.inHistory
        try PropertyListEncoder().encode(payload).write(to: file(updated.id,"clip"), options: .atomic)
        if let thumbnail = payload.thumbnail { try thumbnail.write(to: file(updated.id,"png"), options: .atomic) }
        var next = index; next.clips[i] = updated
        for b in next.boards.indices { next.boards[b].members = next.boards[b].members.map { $0 == id ? updated.id : $0 } }
        try save(next, undoable: true); sweep()
        return updated.id
    }
    func remove(_ ids: Set<UUID>, board: UUID?) throws {
        var next = index
        if let board, let i = next.boards.firstIndex(where: { $0.id == board }) {
            next.boards[i].members.removeAll(where: ids.contains)
        } else {
            for i in next.clips.indices where ids.contains(next.clips[i].id) { next.clips[i].inHistory = false }
        }
        try savePruned(next, undoable: true)
    }
    func expire(olderThan cutoff: Date) throws {
        var next = index
        for i in next.clips.indices where next.clips[i].date < cutoff { next.clips[i].inHistory = false }
        try savePruned(next, undoable: false)
    }
    private func savePruned(_ value: LibraryIndex, undoable: Bool) throws {
        var next = value
        let pinned = Set(next.boards.flatMap(\.members))
        next.clips.removeAll { !$0.inHistory && !pinned.contains($0.id) }
        guard next != index else { return }
        try save(next, undoable: undoable); sweep()
    }
    func undo() throws {
        guard let previous = lastChange else { return }
        // Preserve copies made after the edit while restoring records affected by it.
        let later = index.clips.filter { current in !previous.clips.contains(where: { $0.id == current.id }) }
        var next = previous
        if let changedAt = undoBaseline {
            next.clips.insert(contentsOf: later.filter { !changedAt.contains($0.id) }, at: 0)
        }
        try save(next); lastChange = nil; undoBaseline = nil; sweep()
    }
    private var undoBaseline: Set<UUID>?
}
