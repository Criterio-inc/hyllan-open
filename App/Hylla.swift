import AppKit
import Karna
import QuartzCore

/// Fönstret som panelen ligger i. Det tar emot tangenter utan att ta fokus från appen man jobbar i.
final class Hyllfonster: NSPanel {
    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isFloatingPanel = true
        // Efter isFloatingPanel, som annars sänker nivån igen. Panelen ska ligga över andra flytande fönster.
        level = .modalPanel
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = false
        isMovable = false
        isReleasedWhenClosed = false
        acceptsMouseMovedEvents = true
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// Visar och stänger panelen, och öppnar det man väljer.
final class Hylla: NSObject, PanelStyrning, NSWindowDelegate {
    /// Fliken vid skärmkanten.
    let flik = Kantflik()

    private let fonster = Hyllfonster()
    private let vy = PanelVy()
    private var klicklyssnare: Any?
    /// Appen som var framme när panelen kom upp, och om Hyllan behövde bli aktiv app för att få tangentbordet.
    private var forraApp: NSRunningApplication?
    private var blevAktiv = false
    /// Kanten panelen står vid när den kom fram via fliken. Annars nil.
    private var kant: Kantflik.Lage?
    private var bevakning: Timer?
    private var utanforSedan: Date?

    var syns: Bool { fonster.isVisible }

    override init() {
        super.init()
        vy.styrning = self
        fonster.contentView = vy
        fonster.delegate = self
        flik.vidBesok = { [weak self] in self?.visaVidKanten() }
        // Panelen ska inte stå kvar när skärmen släcks eller någon annan loggar in.
        let central = NSWorkspace.shared.notificationCenter
        for notis in [NSWorkspace.screensDidSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            central.addObserver(self, selector: #selector(stangVidVila), name: notis, object: nil)
        }
    }

    @objc private func stangVidVila() {
        dolj(lamnaTillbaka: false)
    }

    func vaxla() {
        if syns { stang() } else { visa() }
    }

    // MARK: Visa

    /// Mitt på skärmen där muspekaren är, med tangentbordet. Så kommer panelen fram med kortkommandot.
    func visa() {
        if kant != nil { dolj(lamnaTillbaka: false) }
        let mus = NSEvent.mouseLocation
        guard let skarm = NSScreen.screens.first(where: { $0.frame.contains(mus) }) ?? NSScreen.main else { return }
        let yta = skarm.visibleFrame
        vy.fastKant = nil
        let storlek = forbered(i: yta)
        let x = yta.midX - storlek.width / 2
        // Lite ovanför mitten, men aldrig utanför skärmen.
        let y = min(yta.midY - storlek.height / 2 + yta.height * 0.04, yta.maxY - storlek.height - 20)
        fonster.alphaValue = 1
        fonster.setFrame(CGRect(x: x.rounded(), y: max(y, yta.minY + 20).rounded(),
                                width: storlek.width, height: storlek.height), display: true)
        fonster.makeKeyAndOrderFront(nil)
        fonster.makeFirstResponder(vy)
        fonster.invalidateShadow()
        lyssnaEfterKlickUtanfor()

        // Panelen får normalt tangentbordet utan att Hyllan blir aktiv app. Har det inte hänt
        // efter en stund tar Hyllan det genom att bli aktiv.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            guard let self, self.syns, self.kant == nil else { return }
            if !self.fonster.isKeyWindow {
                self.blevAktiv = true
                NSApp.activate()
                self.fonster.makeKeyAndOrderFront(nil)
                self.fonster.makeFirstResponder(self.vy)
            }
            print("Hyllan: panelen visas \(self.fonster.isKeyWindow ? "med" : "utan") tangentbordet"
                + (self.blevAktiv ? ", som aktiv app" : ""))
        }
    }

    /// Vid skärmkanten, där fliken sitter. Så kommer panelen fram när musen förs till fliken.
    /// Den tar inte tangentbordet förrän man klickar i den. Annars skulle det man skriver i en
    /// annan app hamna i Hyllan när pekaren råkar vila mot kanten.
    func visaVidKanten() {
        let lage = Kantflik.lage
        guard !syns, lage != .av, let yta = Kantflik.yta else { return }
        vy.fastKant = lage
        let storlek = forbered(i: yta)
        // Dikt an mot kanten, som en låda. På högerkanten täcker den då också Gömmans flik,
        // så att inte båda kommer fram på en gång.
        let x = lage == .hoger ? yta.maxX - storlek.width : yta.minX
        let y = min(max(yta.midY - storlek.height / 2, yta.minY + 8), yta.maxY - storlek.height - 8)
        let ram = CGRect(x: x.rounded(), y: y.rounded(), width: storlek.width, height: storlek.height)

        kant = lage
        // Panelen glider in från kanten, över kulan. Kulan ställs undan när panelen är framme.
        fonster.setFrame(ram.offsetBy(dx: lage == .hoger ? 36 : -36, dy: 0), display: true)
        fonster.alphaValue = 0
        fonster.orderFrontRegardless()
        fonster.makeFirstResponder(vy)
        fonster.invalidateShadow()
        NSAnimationContext.runAnimationGroup({ sammanhang in
            sammanhang.duration = 0.18
            sammanhang.timingFunction = CAMediaTimingFunction(name: .easeOut)
            fonster.animator().setFrame(ram, display: true)
            fonster.animator().alphaValue = 1
        }, completionHandler: { [weak self] in
            guard let self, self.kant != nil else { return }
            self.flik.stallUndan(true)
        })
        lyssnaEfterKlickUtanfor()
        bevaka()
        print("Hyllan: panelen visas vid \(lage == .hoger ? "högerkanten" : "vänsterkanten")")
    }

    /// Läser mapparna på nytt och ger panelens storlek på den här skärmen.
    private func forbered(i yta: NSRect) -> CGSize {
        let framme = NSWorkspace.shared.frontmostApplication
        if framme?.processIdentifier != ProcessInfo.processInfo.processIdentifier { forraApp = framme }

        Ikoner.glom()
        vy.stallIn(grupper: Katalog.las(), maxRader: PanelVy.maxRader(forHojd: yta.height - 80))
        var storlek = vy.onskadStorlek
        storlek.width = min(storlek.width, yta.width - 40)
        return storlek
    }

    private func lyssnaEfterKlickUtanfor() {
        guard klicklyssnare == nil else { return }
        klicklyssnare = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.dolj(lamnaTillbaka: false)
        }
    }

    // MARK: Vid kanten

    /// Vid kanten stängs panelen när musen har varit utanför en kort stund.
    private func bevaka() {
        bevakning?.invalidate()
        utanforSedan = nil
        bevakning = Timer.scheduledTimer(withTimeInterval: 0.12, repeats: true) { [weak self] _ in
            self?.kontrollera()
        }
    }

    private func kontrollera() {
        guard syns, let kant, let yta = Kantflik.yta else { return }
        // Panelen med lite marginal, och remsan ut till skärmkanten där musen står när panelen kommer.
        var zon = fonster.frame.insetBy(dx: -12, dy: -12)
        if kant == .hoger {
            zon.size.width = yta.maxX + 2 - zon.minX
        } else {
            let hogerkant = zon.maxX
            zon.origin.x = yta.minX - 2
            zon.size.width = hogerkant - zon.origin.x
        }
        let inne = zon.contains(NSEvent.mouseLocation)
        // Den står kvar medan en musknapp är nere och medan man söker.
        let haller = NSEvent.pressedMouseButtons != 0 || !vy.fraga.isEmpty
        if inne || haller {
            utanforSedan = nil
        } else if let sedan = utanforSedan {
            if Date().timeIntervalSince(sedan) > 0.35 { dolj(lamnaTillbaka: true) }
        } else {
            utanforSedan = Date()
        }
    }

    // MARK: Stänga

    /// Esc och kortkommandot stänger, och tangentbordet går tillbaka dit det var.
    func stang() {
        dolj(lamnaTillbaka: true)
    }

    private func dolj(lamnaTillbaka: Bool) {
        if let lyssnare = klicklyssnare {
            NSEvent.removeMonitor(lyssnare)
            klicklyssnare = nil
        }
        bevakning?.invalidate()
        bevakning = nil
        utanforSedan = nil
        if syns { fonster.orderOut(nil) }
        fonster.alphaValue = 1
        if kant != nil {
            kant = nil
            flik.stallUndan(false)
        }
        // Bara om Hyllan tog tangentbordet som aktiv app. Annars har appen man kom från det redan.
        if blevAktiv, lamnaTillbaka { forraApp?.activate() }
        blevAktiv = false
    }

    func windowDidResignKey(_ notification: Notification) {
        dolj(lamnaTillbaka: false)
    }

    /// Sökfältets markör syns bara när panelen har tangentbordet.
    func windowDidBecomeKey(_ notification: Notification) {
        vy.needsDisplay = true
    }

    // MARK: PanelStyrning

    func oppna(_ post: Post, iFinder: Bool) {
        dolj(lamnaTillbaka: false)
        Oppnare.oppna(post, iFinder: iFinder)
    }

    func oppnaMappen() {
        dolj(lamnaTillbaka: false)
        let rot = Katalog.rot
        try? FileManager.default.createDirectory(at: rot, withIntermediateDirectories: true)
        NSWorkspace.shared.open(rot)
    }
}
