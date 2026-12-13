import AppKit
import Carbon

extension AppController {
    func keyEvent(_ e: NSEvent) -> NSEvent? {
        guard shelf.isKeyWindow, NSApp.modalWindow == nil else { return e }
        if e.type == .flagsChanged { state.quickKeys = Shortcut.flags(e.modifierFlags) & defaults.integer(forKey:"quickModifier") != 0; return e }
        if e.type == .scrollWheel {
            if abs(e.scrollingDeltaY) > abs(e.scrollingDeltaX),
               let view = shelf.contentView, let hit = view.hitTest(view.convert(e.locationInWindow,from:nil)),
               let scroll = hit.enclosingScrollView, let doc = scroll.documentView, doc.frame.width > scroll.bounds.width {
                let origin = scroll.contentView.bounds.origin
                let speed: CGFloat = e.hasPreciseScrollingDeltas ? 1 : 22
                scroll.contentView.scroll(to:NSPoint(x:max(0,min(doc.frame.width-scroll.contentView.bounds.width,origin.x-e.scrollingDeltaY*speed)),y:origin.y))
                scroll.reflectScrolledClipView(scroll.contentView); return nil
            }
            return e
        }
        guard e.type == .keyDown else { return e }
        let cmd = e.modifierFlags.contains(.command), shift = e.modifierFlags.contains(.shift)
        let code = Int(e.keyCode), key = e.charactersIgnoringModifiers?.lowercased() ?? ""
        let editing = state.searching && state.searchFocus
        if let editor = shelf.firstResponder as? NSTextView, editor.hasMarkedText() { return e }
        if code == kVK_Escape {
            if state.filterMenu { state.filterMenu = false }
            else if state.searching { state.clearSearch() } else { hideShelf(restore:true) }; return nil
        }
        let modifiers = Shortcut.flags(e.modifierFlags)
        let quick = defaults.integer(forKey:"quickModifier"), plain = defaults.integer(forKey:"plainModifier")
        if modifiers == quick || modifiers == quick|plain {
            if let n = Int(key), (1...9).contains(n), n <= state.visible.count { paste([state.visible[n-1].id],plain:modifiers & plain != 0); return nil }
        }
        if Shortcut.previous.matches(e) { state.stepBoard(-1); return nil }
        if Shortcut.next.matches(e) { state.stepBoard(1); return nil }
        if code == kVK_Return || code == kVK_ANSI_KeypadEnter { paste(state.selected,plain:modifiers & plain != 0); return nil }
        if cmd {
            if code == kVK_UpArrow || code == kVK_DownArrow {
                if let clip = code == kVK_UpArrow ? state.visible.first : state.visible.last { state.select(clip.id) }; return nil
            }
            switch key {
            case "f":
                if state.searching && state.searchFocus { state.filterMenu.toggle() }
                else { state.searching = true; state.searchFocus = true }
            case "a" where !editing: state.selection = Set(state.visible.map(\.id))
            case "c" where !editing: paste(state.selected,plain:false,copyOnly:true)
            case "z" where !editing: state.attempt { try library.undo() }
            case "n": shift ? editBoard(nil) : editText(nil)
            case "e": if let id = state.focus { editText(id) }
            case "r": if let id = state.focus { rename(id) }
            case "o": if let id = state.focus { perform(.open(id)) }
            case ",": settings()
            case "/", "?": guide()
            case "t": pause()
            default: return e
            }; return nil
        }
        if code == kVK_Tab && state.searching { state.searchFocus.toggle(); return nil }
        if editing {
            if code == kVK_DownArrow { state.searchFocus = false; return nil }
            return e
        }
        switch code {
        case kVK_LeftArrow,kVK_RightArrow: state.move(code == kVK_LeftArrow ? -1 : 1,extend:shift)
        case kVK_Delete,kVK_ForwardDelete: state.deleteSelected()
        case kVK_Space: if let id = state.focus { preview(id) }
        default:
            guard !e.modifierFlags.contains(.control), !key.isEmpty, key.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) && $0.value < 0xF700 }) else { return e }
            state.searching = true; state.searchFocus = true
            DispatchQueue.main.async {
                if let editor = self.shelf.firstResponder as? NSTextView { editor.interpretKeyEvents([e]) }
                else { self.state.query += e.characters ?? key }
            }
        }
        return nil
    }
}
