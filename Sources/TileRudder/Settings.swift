import AppKit
import Carbon

struct Shortcut: Codable, Equatable {
    var keyCode: UInt32
    var modifiers: UInt32

    var display: String {
        var result = ""
        if modifiers & UInt32(controlKey) != 0 { result += "⌃" }
        if modifiers & UInt32(optionKey) != 0 { result += "⌥" }
        if modifiers & UInt32(shiftKey) != 0 { result += "⇧" }
        if modifiers & UInt32(cmdKey) != 0 { result += "⌘" }
        return result + keyName
    }

    private var keyName: String {
        let keys: [UInt32: String] = [0:"A",1:"S",2:"D",3:"F",4:"H",5:"G",6:"Z",7:"X",8:"C",9:"V",
            11:"B",12:"Q",13:"W",14:"E",15:"R",16:"Y",17:"T",18:"1",19:"2",20:"3",21:"4",22:"6",
            23:"5",24:"=",25:"9",26:"7",27:"−",28:"8",29:"0",30:"]",31:"O",32:"U",33:"[",34:"I",
            35:"P",37:"L",38:"J",39:"'",40:"K",41:";",42:"\\",43:",",44:"/",45:"N",46:"M",47:".",
            36:"Return",48:"Tab",49:"Space",50:"`",51:"Delete",53:"Esc",76:"Enter",
            117:"Forward Delete",115:"Home",119:"End",116:"Page Up",121:"Page Down",
            123:"←",124:"→",125:"↓",126:"↑"]
        return keys[keyCode] ?? "Key \(keyCode)"
    }

    var menuKeyEquivalent: String {
        switch keyCode {
        case 123: return String(UnicodeScalar(NSLeftArrowFunctionKey)!)
        case 124: return String(UnicodeScalar(NSRightArrowFunctionKey)!)
        case 125: return String(UnicodeScalar(NSDownArrowFunctionKey)!)
        case 126: return String(UnicodeScalar(NSUpArrowFunctionKey)!)
        case 49: return " "
        case 36: return "\r"
        case 76: return "\u{3}"
        case 48: return "\t"
        case 51: return "\u{8}"
        case 53: return "\u{1b}"
        case 117: return String(UnicodeScalar(NSDeleteFunctionKey)!)
        case 115: return String(UnicodeScalar(NSHomeFunctionKey)!)
        case 119: return String(UnicodeScalar(NSEndFunctionKey)!)
        case 116: return String(UnicodeScalar(NSPageUpFunctionKey)!)
        case 121: return String(UnicodeScalar(NSPageDownFunctionKey)!)
        case 27: return "-"
        default: return keyName.count == 1 ? keyName.lowercased() : ""
        }
    }

    var menuModifierMask: NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if modifiers & UInt32(controlKey) != 0 { flags.insert(.control) }
        if modifiers & UInt32(optionKey) != 0 { flags.insert(.option) }
        if modifiers & UInt32(shiftKey) != 0 { flags.insert(.shift) }
        if modifiers & UInt32(cmdKey) != 0 { flags.insert(.command) }
        return flags
    }

    static func defaults(for action: Action) -> Shortcut {
        let normal = UInt32(controlKey | optionKey | cmdKey)
        let key: UInt32
        switch action {
        case .left, .previousMonitor: key = 123
        case .right, .nextMonitor: key = 124
        case .up: key = 126
        case .down: key = 125
        case .upperLeft: key = 32
        case .upperRight: key = 34
        case .lowerLeft: key = 38
        case .lowerRight: key = 40
        case .maximize: key = 46
        case .center: key = 8
        case .undo: key = 44
        case .panel: key = 49
        }
        return Shortcut(keyCode: key, modifiers: action == .previousMonitor || action == .nextMonitor
            ? UInt32(controlKey | optionKey) : normal)
    }

    init(keyCode: UInt32, modifiers: UInt32) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    init(event: NSEvent) {
        keyCode = UInt32(event.keyCode)
        modifiers = 0
        if event.modifierFlags.contains(.control) { modifiers |= UInt32(controlKey) }
        if event.modifierFlags.contains(.option) { modifiers |= UInt32(optionKey) }
        if event.modifierFlags.contains(.shift) { modifiers |= UInt32(shiftKey) }
        if event.modifierFlags.contains(.command) { modifiers |= UInt32(cmdKey) }
    }
}

final class Settings {
    private let defaults: UserDefaults
    var shortcutAvailability: ShortcutAvailability {
        didSet { save(shortcutAvailability, key: "shortcutAvailability") }
    }
    var center: CenterPreset {
        didSet { save(center, key: "center") }
    }
    var presets: [CenterPreset] {
        didSet { save(presets, key: "presets") }
    }
    var shortcuts: [String: Shortcut] {
        didSet { save(shortcuts, key: "shortcuts") }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        func read<T: Decodable>(_ key: String, fallback: T) -> T {
            guard let data = defaults.data(forKey: key),
                  let value = try? JSONDecoder().decode(T.self, from: data) else { return fallback }
            return value
        }
        shortcutAvailability = read("shortcutAvailability", fallback: ShortcutAvailability())
        let saved = read("center", fallback: CenterPreset.standard)
        center = saved.isValid ? saved : .standard
        presets = read("presets", fallback: CenterPreset.defaults).filter(\.isValid)
        shortcuts = read("shortcuts", fallback: [:])
    }

    func shortcut(for action: Action) -> Shortcut { shortcuts[action.rawValue] ?? .defaults(for: action) }

    private func save<T: Encodable>(_ value: T, key: String) {
        if let data = try? JSONEncoder().encode(value) { defaults.set(data, forKey: key) }
    }
}

// A deadline survives sleep and relaunch; recording never changes the user's choice.
struct ShortcutAvailability: Codable {
    var disabled = false
    var pauseUntil: Date?

    func remainingSeconds(at now: Date) -> Int {
        max(0, Int(ceil((pauseUntil ?? now).timeIntervalSince(now))))
    }

    func allowsShortcuts(at now: Date, recording: Bool = false) -> Bool {
        !disabled && !recording && remainingSeconds(at: now) == 0
    }
}
