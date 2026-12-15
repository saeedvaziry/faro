import AppKit
import Carbon.HIToolbox

struct Shortcut: Codable, Equatable {
    let code: UInt32
    let modifiers: UInt32
    let key: String
    static let standard = Shortcut(code: UInt32(kVK_ANSI_U), modifiers: UInt32(controlKey | optionKey), key: "U")

    var label: String {
        [(controlKey, "⌃"), (optionKey, "⌥"), (shiftKey, "⇧"), (cmdKey, "⌘")]
            .compactMap { modifiers & UInt32($0.0) != 0 ? $0.1 : nil }.joined() + key
    }

    @MainActor static func capture(_ event: NSEvent) -> Shortcut? {
        let flags = event.modifierFlags
        guard !flags.intersection([.command, .option, .control]).isEmpty,
              let value = event.charactersIgnoringModifiers?.uppercased(), value.count == 1,
              value == " " || value.first?.isLetter == true || value.first?.isNumber == true else { return nil }
        var mods: UInt32 = 0
        if flags.contains(.control) { mods |= UInt32(controlKey) }
        if flags.contains(.option) { mods |= UInt32(optionKey) }
        if flags.contains(.shift) { mods |= UInt32(shiftKey) }
        if flags.contains(.command) { mods |= UInt32(cmdKey) }
        return Shortcut(code: UInt32(event.keyCode), modifiers: mods, key: value == " " ? "Space" : value)
    }
}

@MainActor final class HotKey {
    private var reference: EventHotKeyRef?
    private let action: () -> Void

    init(action: @escaping () -> Void) {
        self.action = action
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, data in
            guard let data else { return OSStatus(eventNotHandledErr) }
            let object = Unmanaged<HotKey>.fromOpaque(data).takeUnretainedValue()
            MainActor.assumeIsolated { object.action() }
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), nil)
    }

    func register(_ shortcut: Shortcut?) -> Bool {
        if let reference { UnregisterEventHotKey(reference) }
        reference = nil
        guard let shortcut else { return true }
        return RegisterEventHotKey(shortcut.code, shortcut.modifiers,
                                   EventHotKeyID(signature: 0x41495553, id: 1),
                                   GetApplicationEventTarget(), 0, &reference) == noErr
    }
}
