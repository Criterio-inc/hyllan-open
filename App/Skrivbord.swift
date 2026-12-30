import AppKit
import EventKit
import Karna

/// Fönstret som ligger på skrivbordet, ovanför bakgrundsbilden och ikonerna men under alla andra fönster.
private final class Skrivbordsfonster: NSPanel {
    init(vy: NSView) {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        backgroundColor = Ton.grund
        isOpaque = true
        hasShadow = false
        canHide = false
        hidesOnDeactivate = false
        isMovable = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        contentView = vy
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Mönstret på alla skärmar, och samma vy ovanpå fönstren när man trycker kortkommandot.
final class Skrivbord: NSObject, Monsterstyrning, NSWindowDelegate {
    private static let nyckel = "skrivbordsvy"

    static var paslagen: Bool {
        get { UserDefaults.standard.object(forKey: nyckel) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: nyckel) }
    }

    private var fonster: [CGDirectDisplayID: (fonster: Skrivbordsfonster, vy: Monstervy)] = [:]
    private let ovanpa = Hyllfonster()
    private let ovanvy = Monstervy(medTangenter: true)
    /// Öppnar rutan där man väljer appar till en mapp.
    var laggTill: (() -> Void)?
    private let frilaggning = Frilaggning()
    private var klocka: Timer?
    private var forraApp: NSRunningApplication?
    private var blevAktiv = false

    var syns: Bool { ovanpa.isVisible }

    override init() {
        super.init()
        ovanvy.styrning = self
        ovanpa.contentView = ovanvy
        ovanpa.hasShadow = false
        ovanpa.delegate = self
        frilaggning.vidSlut = { [weak self] in self?.laggTillbaka() }
        let c = NotificationCenter.default
        c.addObserver(self, selector: #selector(skarmarnaAndrades), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        c.addObserver(self, selector: #selector(monsterAndrat), name: .EKEventStoreChanged, object: nil)
        c.addObserver(self, selector: #selector(monsterAndrat), name: .NSCalendarDayChanged, object: nil)
        let w = NSWorkspace.shared.notificationCenter
        w.addObserver(self, selector: #selector(monsterAndrat), name: NSWorkspace.didWakeNotification, object: nil)
        w.addObserver(self, selector: #selector(gomUtanFokus), name: NSWorkspace.screensDidSleepNotification, object: nil)
    }

    /// Visar eller tar bort skrivbordsvyn efter inställningen.
    func uppdatera() {
        klocka?.invalidate()
        klocka = nil
        guard Skrivbord.paslagen else {
            gomUtanFokus()
            frilaggning.sluta(taTillbakaFonstren: true)
            fonster.values.forEach { $0.fonster.orderOut(nil) }
            fonster = [:]
            return
        }
        let t = Timer(timeInterval: 60, repeats: true) { [weak self] _ in self?.monsterAndrat() }
        t.tolerance = 5
        RunLoop.main.add(t, forMode: .common)
        klocka = t
        skarmarnaAndrades()
    }

    @objc private func skarmarnaAndrades() {
        guard Skrivbord.paslagen else { return }
        gomUtanFokus()
        frilaggning.sluta(taTillbakaFonstren: false)
        var kvar = Set(fonster.keys)
        for skarm in NSScreen.screens {
            guard let id = Skrivbord.id(skarm) else { continue }
            kvar.remove(id)
            let par = fonster[id] ?? {
                let vy = Monstervy(medTangenter: false)
                vy.styrning = self
                return (Skrivbordsfonster(vy: vy), vy)
            }()
            fonster[id] = par
            par.fonster.setFrame(skarm.frame, display: false)
            par.vy.kanter = Skrivbord.kanter(skarm)
            par.fonster.orderFrontRegardless()
        }
        for id in kvar { fonster.removeValue(forKey: id)?.fonster.orderOut(nil) }
        monsterAndrat()
    }

    @objc func monsterAndrat() {
        guard Thread.isMainThread else { return DispatchQueue.main.async { self.monsterAndrat() } }
        guard Skrivbord.paslagen else { return }
        let nytt = Underlag.las()
        for (id, par) in fonster {
            // Dock kan ha flyttats eller börjat gömma sig sedan sist.
            if let skarm = NSScreen.screens.first(where: { Skrivbord.id($0) == id }) {
                let k = Skrivbord.kanter(skarm)
                if k != par.vy.kanter { par.vy.kanter = k }
            }
            par.vy.underlag = nytt
        }
        ovanvy.underlag = nytt
    }

    private static func id(_ skarm: NSScreen) -> CGDirectDisplayID? {
        (skarm.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }

    private static func kanter(_ skarm: NSScreen) -> (topp: CGFloat, botten: CGFloat) {
        (skarm.frame.maxY - skarm.visibleFrame.maxY, skarm.visibleFrame.minY - skarm.frame.minY)
    }

    // MARK: Ovanpå fönstren

    func vaxla() { syns ? gom() : visa() }

    func visa() {
        let mus = NSEvent.mouseLocation
        guard !syns, let skarm = NSScreen.screens.first(where: { $0.frame.contains(mus) }) ?? NSScreen.main else { return }
        let framme = NSWorkspace.shared.frontmostApplication
        if framme?.processIdentifier != ProcessInfo.processInfo.processIdentifier { forraApp = framme }
        ovanpa.setFrame(skarm.frame, display: false)
        ovanvy.kanter = Skrivbord.kanter(skarm)
        ovanvy.lage = .hem
        monsterAndrat()
        ovanpa.alphaValue = 0
        ovanpa.makeKeyAndOrderFront(nil)
        ovanpa.makeFirstResponder(ovanvy)
        NSAnimationContext.runAnimationGroup {
            $0.duration = 0.16
            ovanpa.animator().alphaValue = 1
        }
        // Får fönstret inte tangentbordet av sig självt tar Hyllan det genom att bli aktiv app.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            guard let self, self.syns else { return }
            if !self.ovanpa.isKeyWindow {
                self.blevAktiv = true
                NSApp.activate()
                self.ovanpa.makeKeyAndOrderFront(nil)
                self.ovanpa.makeFirstResponder(self.ovanvy)
            }
            print("Hyllan: mönstret visas ovanpå \(self.ovanpa.isKeyWindow ? "med" : "utan") tangentbordet")
        }
    }

    func gom() { dolj(lamnaTillbaka: true) }
    @objc private func gomUtanFokus() { dolj(lamnaTillbaka: false) }

    private func dolj(lamnaTillbaka: Bool) {
        guard syns else { return }
        ovanpa.orderOut(nil)
        ovanpa.alphaValue = 1
        ovanvy.lage = .hem
        if blevAktiv, lamnaTillbaka { forraApp?.activate() }
        blevAktiv = false
    }

    func windowDidResignKey(_ notification: Notification) { gomUtanFokus() }

    // MARK: Monsterstyrning

    func monsterKlart() { gomUtanFokus() }
    func monsterLaggTill() { laggTill?() }

    func monsterVisaSkrivbordet() {
        guard Skrivbord.paslagen, !frilaggning.pagar else { return }
        frilaggning.borja()
        tona(till: 0) { [weak self] in
            // Fönstren tas bort helt, så att klick och släpp går till Finder.
            guard let self, self.frilaggning.pagar else { return }
            self.fonster.values.forEach { $0.fonster.orderOut(nil) }
        }
    }

    /// Byter mellan mönstret och det riktiga skrivbordet.
    func vaxlaFrilagt() {
        frilaggning.pagar ? frilaggning.sluta(taTillbakaFonstren: true) : monsterVisaSkrivbordet()
    }

    private func laggTillbaka() {
        fonster.values.forEach { $0.fonster.orderFrontRegardless() }
        tona(till: 1)
        monsterAndrat()
    }

    private func tona(till alfa: CGFloat, klart: (() -> Void)? = nil) {
        NSAnimationContext.runAnimationGroup({
            $0.duration = 0.25
            fonster.values.forEach { $0.fonster.animator().alphaValue = alfa }
        }, completionHandler: klart)
    }
}
