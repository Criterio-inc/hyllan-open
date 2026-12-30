import AppKit
import Carbon.HIToolbox

/// Ett kortkommando som det sparas: tangentkod, Carbon-modifierare och hur det ser ut.
struct Tangentval: Codable, Equatable {
    var kod: UInt32
    var modifierare: UInt32
    var tecken: String

    /// ⌃Mellanslag. ⌥Mellanslag är upptaget av ChatGPT och ⌘Mellanslag av Spotlight.
    static let standard = Tangentval(kod: UInt32(kVK_Space), modifierare: UInt32(controlKey), tecken: "Mellanslag")

    private static let nyckel = "kortkommando"

    static var sparat: Tangentval {
        get {
            guard let data = UserDefaults.standard.data(forKey: nyckel),
                  let val = try? JSONDecoder().decode(Tangentval.self, from: data) else { return .standard }
            return val
        }
        set { UserDefaults.standard.set(try? JSONEncoder().encode(newValue), forKey: nyckel) }
    }

    init(kod: UInt32, modifierare: UInt32, tecken: String) {
        self.kod = kod
        self.modifierare = modifierare
        self.tecken = tecken
    }

    /// Ur en tangenttryckning. Kräver ⌘, ⌃ eller ⌥, annars krockar det med vanligt skrivande.
    init?(handelse e: NSEvent) {
        let mod = e.modifierFlags.intersection([.command, .control, .option, .shift])
        guard !mod.intersection([.command, .control, .option]).isEmpty else { return nil }
        var carbon: UInt32 = 0
        if mod.contains(.command) { carbon |= UInt32(cmdKey) }
        if mod.contains(.shift) { carbon |= UInt32(shiftKey) }
        if mod.contains(.option) { carbon |= UInt32(optionKey) }
        if mod.contains(.control) { carbon |= UInt32(controlKey) }
        let tecken = Tangentval.namn(for: Int(e.keyCode)) ?? e.charactersIgnoringModifiers?.lowercased() ?? "?"
        self.init(kod: UInt32(e.keyCode), modifierare: carbon, tecken: tecken)
    }

    private static func namn(for kod: Int) -> String? {
        let tabell: [Int: String] = [
            kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6",
            kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12",
            kVK_Space: "Mellanslag", kVK_Return: "↩", kVK_Tab: "⇥",
        ]
        return tabell[kod]
    }

    /// Till exempel "⌃Mellanslag" eller "⇧⌘9".
    var visning: String {
        var s = ""
        if modifierare & UInt32(controlKey) != 0 { s += "⌃" }
        if modifierare & UInt32(optionKey) != 0 { s += "⌥" }
        if modifierare & UInt32(shiftKey) != 0 { s += "⇧" }
        if modifierare & UInt32(cmdKey) != 0 { s += "⌘" }
        return s + (tecken.count == 1 ? tecken.uppercased() : tecken)
    }

    /// För menyns tangentvisning. Bara enkla tecken och mellanslag går att visa där.
    var menytecken: String {
        if kod == UInt32(kVK_Space) { return " " }
        return tecken.count == 1 ? tecken : ""
    }

    var menymodifierare: NSEvent.ModifierFlags {
        var m: NSEvent.ModifierFlags = []
        if modifierare & UInt32(cmdKey) != 0 { m.insert(.command) }
        if modifierare & UInt32(shiftKey) != 0 { m.insert(.shift) }
        if modifierare & UInt32(optionKey) != 0 { m.insert(.option) }
        if modifierare & UInt32(controlKey) != 0 { m.insert(.control) }
        return m
    }
}

/// Ett globalt kortkommando via Carbon. Det kräver ingen behörighet för hjälpmedel.
final class Kortkommando {
    private var ref: EventHotKeyRef?
    private var hanterare: EventHandlerRef?
    private var atgard: (() -> Void)?

    @discardableResult
    func registrera(_ val: Tangentval, atgard: @escaping () -> Void) -> Bool {
        avregistrera()
        self.atgard = atgard
        var typ = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let jag = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(GetApplicationEventTarget(), { _, _, data in
            guard let data else { return noErr }
            let k = Unmanaged<Kortkommando>.fromOpaque(data).takeUnretainedValue()
            DispatchQueue.main.async { k.atgard?() }
            return noErr
        }, 1, &typ, jag, &hanterare)
        let id = EventHotKeyID(signature: OSType(0x4859_4C4C), id: 1) // 'HYLL'
        return RegisterEventHotKey(val.kod, val.modifierare, id, GetApplicationEventTarget(), 0, &ref) == noErr
    }

    func avregistrera() {
        if let ref { UnregisterEventHotKey(ref) }
        if let hanterare { RemoveEventHandler(hanterare) }
        ref = nil
        hanterare = nil
    }
}

/// Ett litet fönster som väntar på det nya kortkommandot.
final class Kortkommandofonster: NSWindowController, NSWindowDelegate {
    private let klar: (Tangentval?) -> Void
    private var lyssnare: Any?

    init(nuvarande: Tangentval, klar: @escaping (Tangentval?) -> Void) {
        self.klar = klar
        let f = NSPanel(contentRect: CGRect(x: 0, y: 0, width: 360, height: 150),
                        styleMask: [.titled, .closable], backing: .buffered, defer: false)
        f.title = "Kortkommando för Hyllan"
        f.isReleasedWhenClosed = false
        f.level = .floating
        super.init(window: f)

        let rubrik = NSTextField(labelWithString: "Tryck det nya kortkommandot")
        rubrik.font = .systemFont(ofSize: 14, weight: .semibold)
        let nu = NSTextField(labelWithString: "Nu: \(nuvarande.visning)   ·   Esc avbryter")
        nu.textColor = .secondaryLabelColor
        let aterstall = NSButton(title: "Återställ till \(Tangentval.standard.visning)", target: self,
                                 action: #selector(aterstall))
        let stapel = NSStackView(views: [rubrik, nu, aterstall])
        stapel.orientation = .vertical
        stapel.spacing = 12
        stapel.edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
        f.contentView = stapel
        f.center()
        f.delegate = self

        lyssnare = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
            guard let self, e.window === self.window else { return e }
            if Int(e.keyCode) == kVK_Escape { self.avsluta(nil); return nil }
            if let val = Tangentval(handelse: e) { self.avsluta(val); return nil }
            NSSound.beep()
            return nil
        }
    }

    required init?(coder: NSCoder) { fatalError("används inte") }

    func visa() {
        NSApp.activate()
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
    }

    @objc private func aterstall() { avsluta(.standard) }

    func windowWillClose(_ notification: Notification) {
        if lyssnare != nil { avsluta(nil) }
    }

    private func avsluta(_ val: Tangentval?) {
        guard let l = lyssnare else { return }
        NSEvent.removeMonitor(l)
        lyssnare = nil
        window?.close()
        klar(val)
    }
}
