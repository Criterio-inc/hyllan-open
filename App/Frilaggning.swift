import AppKit
import Karna

/// Visar det riktiga skrivbordet: fönstren åker åt sidan och mönstret tonar bort, så att objekten går att nå.
/// Mönstret kommer tillbaka när fönstren gör det, eller när man klickar på knappen längst ned.
final class Frilaggning {
    private(set) var pagar = false
    /// Anropas när mönstret ska läggas tillbaka.
    var vidSlut: (() -> Void)?

    private var knappar: [NSPanel] = []
    private var undan: [Int: CGRect] = [:]
    private var fannsFran: Set<Int> = []
    private var klocka: Timer?
    private var omgang = 0

    func borja() {
        guard !pagar else { return }
        pagar = true
        omgang += 1
        let denna = omgang
        let fore = Frilaggning.fonster()
        // Skrivbordet kan redan visas, till exempel med en gest. Då skulle samma kommando ta tillbaka fönstren.
        if !Undanskjutet.visas(fonster: Array(fore.values), skarmar: Frilaggning.skarmar()) { Frilaggning.vaxlaSkrivbordet() }
        visaKnappar()
        // Fönstren glider i ungefär en halv sekund.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            guard let self, self.pagar, self.omgang == denna else { return }
            let nu = Frilaggning.fonster()
            self.fannsFran = Set(nu.keys)
            self.undan = nu.filter { id, r in fore[id] != r || Undanskjutet.visas(fonster: [r], skarmar: Frilaggning.skarmar()) }
            let t = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in self?.kolla() }
            RunLoop.main.add(t, forMode: .common)
            self.klocka = t
        }
    }

    /// Slutar, och tar tillbaka fönstren om de fortfarande ligger åt sidan.
    func sluta(taTillbakaFonstren: Bool) {
        guard pagar else { return }
        if taTillbakaFonstren, Undanskjutet.visas(fonster: Array(Frilaggning.fonster().values), skarmar: Frilaggning.skarmar()) {
            Frilaggning.vaxlaSkrivbordet()
        }
        pagar = false
        klocka?.invalidate()
        klocka = nil
        undan = [:]
        knappar.forEach { $0.orderOut(nil) }
        knappar = []
        vidSlut?()
    }

    private func kolla() {
        let nu = Frilaggning.fonster()
        // Utan andra fönster finns inget som kan komma tillbaka. Då räcker det att ett nytt öppnas.
        let klart = undan.isEmpty ? !Set(nu.keys).isSubset(of: fannsFran)
            : Undanskjutet.harKommitTillbaka(undan: undan, nu: nu)
        if klart { sluta(taTillbakaFonstren: false) }
    }

    // MARK: Fönstren

    /// Vanliga fönster på skärmarna. Det här kräver inget lov, eftersom bara läget läses.
    private static func fonster() -> [Int: CGRect] {
        let jag = Int(ProcessInfo.processInfo.processIdentifier)
        let lista = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        var ut: [Int: CGRect] = [:]
        for f in lista {
            guard f[kCGWindowLayer as String] as? Int == 0, f[kCGWindowOwnerPID as String] as? Int != jag,
                  f[kCGWindowAlpha as String] as? Double ?? 1 > 0,
                  let id = f[kCGWindowNumber as String] as? Int, let b = f[kCGWindowBounds as String] as? NSDictionary,
                  let r = CGRect(dictionaryRepresentation: b), r.width >= 100, r.height >= 100 else { continue }
            ut[id] = r
        }
        return ut
    }

    private static func skarmar() -> [CGRect] {
        NSScreen.screens.compactMap {
            ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber).map { CGDisplayBounds($0.uint32Value) }
        }
    }

    /// Samma sak som macOS gör när man klickar på bakgrundsbilden. Det finns inget öppet anrop för det,
    /// så saknas det används Mission Control, som gör samma sak med argumentet 1.
    private static func vaxlaSkrivbordet() {
        typealias Anrop = @convention(c) (CFString, Int32) -> Int32
        let ram = dlopen("/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices", RTLD_LAZY)
        if let symbol = dlsym(ram, "CoreDockSendNotification") {
            _ = unsafeBitCast(symbol, to: Anrop.self)("com.apple.showdesktop.awake" as CFString, 0)
            return
        }
        let val = NSWorkspace.OpenConfiguration()
        val.arguments = ["1"]
        val.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: "/System/Applications/Mission Control.app"), configuration: val)
    }

    // MARK: Knappen

    private func visaKnappar() {
        knappar = NSScreen.screens.map { skarm in
            let knapp = Tillbakaknapp { [weak self] in self?.sluta(taTillbakaFonstren: true) }
            let yta = skarm.visibleFrame
            let p = NSPanel(contentRect: CGRect(x: yta.midX - knapp.frame.width / 2, y: yta.minY + 24,
                                                width: knapp.frame.width, height: knapp.frame.height),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            p.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 2)
            p.isOpaque = false
            p.backgroundColor = .clear
            p.hasShadow = true
            p.canHide = false
            p.hidesOnDeactivate = false
            p.isReleasedWhenClosed = false
            p.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
            p.contentView = knapp
            p.orderFrontRegardless()
            return p
        }
    }
}

private final class Tillbakaknapp: NSView {
    private static let titel = "Tillbaka till mönstret"
    private let klick: () -> Void
    private var over = false { didSet { needsDisplay = true } }
    private var text: NSAttributedString { Typsnitt.text(Tillbakaknapp.titel, Typsnitt.grotesk(14, 500), Ton.ljus) }

    init(_ klick: @escaping () -> Void) {
        self.klick = klick
        super.init(frame: .zero)
        frame.size = CGSize(width: ceil(text.size().width) + 44, height: 44)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel(Tillbakaknapp.titel)
    }

    required init?(coder: NSCoder) { fatalError("används inte") }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseEntered(with event: NSEvent) { over = true }
    override func mouseExited(with event: NSEvent) { over = false }
    override func mouseUp(with event: NSEvent) { if bounds.contains(convert(event.locationInWindow, from: nil)) { klick() } }
    override func accessibilityPerformPress() -> Bool { klick(); return true }

    override func draw(_ dirtyRect: NSRect) {
        (over ? Ton.app[1] : Ton.mork).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: bounds.height / 2, yRadius: bounds.height / 2).fill()
        let m = text.size()
        text.draw(at: CGPoint(x: (bounds.width - m.width) / 2, y: (bounds.height - m.height) / 2))
    }
}
