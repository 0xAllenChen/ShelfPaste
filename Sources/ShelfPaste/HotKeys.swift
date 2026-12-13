import AppKit
import Carbon

final class HotKeys {
    enum Slot: UInt32 { case shelf = 1, stack, next, all }
    private var keys: [Slot: EventHotKeyRef] = [:]
    private var handler: EventHandlerRef?
    var onPress: (Slot) -> Void = { _ in }
    init() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _,event,context in
            guard let event, let context else { return OSStatus(eventNotHandledErr) }
            var id = EventHotKeyID()
            guard GetEventParameter(event, EventParamName(kEventParamDirectObject),EventParamType(typeEventHotKeyID),nil,
                                    MemoryLayout<EventHotKeyID>.size,nil,&id) == noErr,
                  id.signature == 0x53504c46, let slot = Slot(rawValue:id.id) else { return OSStatus(eventNotHandledErr) }
            Unmanaged<HotKeys>.fromOpaque(context).takeUnretainedValue().onPress(slot)
            return noErr
        },1,&spec,Unmanaged.passUnretained(self).toOpaque(),&handler)
    }
    func unregister(_ slot: Slot) { if let key = keys.removeValue(forKey:slot) { UnregisterEventHotKey(key) } }
    @discardableResult func register(_ slot: Slot, code: Int, modifiers: Int) -> Bool {
        unregister(slot)
        var key: EventHotKeyRef?
        let result = RegisterEventHotKey(UInt32(code),UInt32(modifiers),EventHotKeyID(signature:0x53504c46,id:slot.rawValue),
                                         GetApplicationEventTarget(),0,&key)
        if result == noErr, let key { keys[slot] = key; return true }
        return false
    }
    deinit {
        for key in keys.values { UnregisterEventHotKey(key) }
        if let handler { RemoveEventHandler(handler) }
    }
}
