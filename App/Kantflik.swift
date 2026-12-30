import AppKit

/// Fliken vid skärmkanten: en halv droppe i grönt glas. För musen dit så glider den ut och
/// blir en hel kula, och sedan kommer Hyllan fram vid kanten. Den är gjord som Gömmans flik
/// och sitter strax under den på högerkanten. Själva droppen finns i Droppe.swift.
final class Kantflik {
    enum Lage: String {
        case hoger, vanster, av
    }

    private static let nyckel = "kantflik"
    /// Gömmans droppe står mitt på kanten. Hyllans står under den med den här luckan emellan,
    /// så att musen aldrig väcker båda på en gång.
    private static let lucka: CGFloat = 14
    /// Husets gröna, lite ljusare för att lysa igenom glaset.
    private static let glasfarg = NSColor(srgbRed: 0x45 / 255, green: 0xA5 / 255, blue: 0x6E / 255, alpha: 1)

    /// Av från början. Den som vill ha fliken slår på den i menyn.
    static var lage: Lage {
        get { Lage(rawValue: UserDefaults.standard.string(forKey: nyckel) ?? "") ?? .av }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: nyckel) }
    }

    /// Skärmen med menyraden, utan menyrad och Dock. Där sitter fliken.
    static var yta: NSRect? {
        NSScreen.screens.first?.visibleFrame
    }

    /// Anropas när kulan har glidit ut och musen är kvar, eller när någon klickar på den.
    var vidBesok: (() -> Void)?

    private var panel: Flikpanel?
    /// Fliken är undanställd medan Hyllan står framme vid kanten.
    private var undanstalld = false

    init() {
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.uppdatera() }
    }

    /// Visar, flyttar eller döljer fliken efter inställningen. Droppen går alltid tillbaka
    /// till halv när den visas.
    func uppdatera() {
        let lage = Kantflik.lage
        guard lage != .av, !undanstalld, let yta = Kantflik.yta else {
            panel?.orderOut(nil)
            return
        }
        let panel = self.panel ?? skapa()
        self.panel = panel
        let sida: CGFloat = lage == .hoger ? 1 : -1
        // Droppens mitt i höjdled: under Gömmans på högerkanten, mitt på kanten till vänster.
        let mitt = lage == .hoger ? yta.midY - Droppflik.diameter - Kantflik.lucka : yta.midY
        var ram = Droppflik.vilram(i: yta, mitt: mitt, sida: sida)
        ram.origin.y = max(ram.origin.y, yta.minY)
        panel.setFrame(ram, display: true)
        if let droppe = panel.contentView as? Droppflik {
            droppe.sida = sida
            droppe.vila()
        }
        panel.orderFrontRegardless()
    }

    /// Fliken ställs undan medan Hyllan står framme vid kanten. När den kommer tillbaka
    /// tonas droppen fram.
    func stallUndan(_ undan: Bool) {
        let varUndan = undanstalld
        undanstalld = undan
        uppdatera()
        if varUndan, !undan, panel?.isVisible == true {
            (panel?.contentView as? Droppflik)?.tonaFram()
        }
    }

    private func skapa() -> Flikpanel {
        let panel = Flikpanel(
            contentRect: NSRect(x: 0, y: 0, width: Droppflik.breddVila, height: Droppflik.hojd),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        let droppe = Droppflik(farg: Kantflik.glasfarg)
        droppe.vidOppna = { [weak self] in self?.vidBesok?() }
        panel.contentView = droppe
        return panel
    }
}

private final class Flikpanel: NSPanel {
    override var canBecomeKey: Bool { false }
}
