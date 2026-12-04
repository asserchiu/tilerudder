import AppKit
import Carbon

final class HotKeys {
    private var references: [EventHotKeyRef] = []
    private var handler: EventHandlerRef?
    var onAction: ((Action) -> Void)?
    private static let signature: OSType = 0x53554E41

    init() {
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let event = event, let context = context else { return OSStatus(eventNotHandledErr) }
            var identifier = EventHotKeyID()
            let status = GetEventParameter(event, EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &identifier)
            guard status == noErr, identifier.signature == HotKeys.signature,
                  identifier.id > 0, Int(identifier.id) <= Action.allCases.count else { return OSStatus(eventNotHandledErr) }
            let owner = Unmanaged<HotKeys>.fromOpaque(context).takeUnretainedValue()
            owner.onAction?(Action.allCases[Int(identifier.id) - 1])
            return noErr
        }, 1, &eventType, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }

    @discardableResult
    func register(settings: Settings) -> [String] {
        unregister()
        var failures: [String] = []
        for (index, action) in Action.allCases.enumerated() {
            let shortcut = settings.shortcut(for: action)
            var reference: EventHotKeyRef?
            let identifier = EventHotKeyID(signature: Self.signature, id: UInt32(index + 1))
            let result = RegisterEventHotKey(shortcut.keyCode, shortcut.modifiers, identifier,
                                            GetApplicationEventTarget(), 0, &reference)
            if result == noErr, let reference = reference { references.append(reference) }
            else { failures.append("\(action.title) (\(shortcut.display)): error \(result)") }
        }
        return failures
    }

    func unregister() {
        references.forEach { UnregisterEventHotKey($0) }
        references.removeAll()
    }

    deinit {
        unregister()
        if let handler = handler { RemoveEventHandler(handler) }
    }
}
