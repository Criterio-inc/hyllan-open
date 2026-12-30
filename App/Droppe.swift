import AppKit

/// En droppe i färgat glas: genomskinlig i mitten, färgen samlad mot kanten, ett vitt
/// blänk upptill och ljus som samlas nedtill. Den ritas som en hel cirkel. Vid en
/// skärmkant läggs den så att halva hamnar utanför fönstret.
final class Droppvy: NSView {
    var farg: NSColor {
        didSet { needsDisplay = true }
    }
    /// Sidan av cirkeln som syns: -1 för vänstra halvan, 1 för högra. Blänket ritas där.
    var synligSida: CGFloat = -1 {
        didSet { needsDisplay = true }
    }
    /// Hur tät färgen är, 1 är normalt.
    var tathet: CGFloat = 1 {
        didSet { needsDisplay = true }
    }

    init(farg: NSColor) {
        self.farg = farg
        super.init(frame: .zero)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
    }

    required init?(coder: NSCoder) { fatalError("används inte") }

    override var isOpaque: Bool { false }
    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        let (farg, sida, tathet) = (self.farg, synligSida, self.tathet)
        visaSomBild { ctx, yta in
            Droppe.rita(i: ctx, cirkel: Droppe.cirkel(i: yta), farg: farg, synligSida: sida, tathet: tathet)
        }
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        needsDisplay = true
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        needsDisplay = true
    }
}

/// Skuggan under droppen. Vyn ska vara större än cirkeln, med `luft` punkter runt om.
final class Droppskugga: NSView {
    var luft: CGFloat = 6 {
        didSet { needsDisplay = true }
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
    }

    required init?(coder: NSCoder) { fatalError("används inte") }

    override var isOpaque: Bool { false }
    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        let luft = self.luft
        visaSomBild { ctx, yta in
            let cirkel = Droppe.cirkel(i: yta.insetBy(dx: luft, dy: luft))
            ctx.saveGState()
            // Bara det som faller utanför cirkeln ritas, så att droppen förblir genomskinlig.
            ctx.addRect(yta)
            ctx.addEllipse(in: cirkel)
            ctx.clip(using: .evenOdd)
            ctx.setShadow(offset: CGSize(width: 0, height: -1.5), blur: luft * 0.8,
                          color: NSColor.black.withAlphaComponent(0.38).cgColor)
            ctx.setFillColor(NSColor.black.cgColor)
            ctx.fillEllipse(in: cirkel)
            ctx.restoreGState()
        }
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        needsDisplay = true
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        needsDisplay = true
    }
}

private extension NSView {
    /// Ritar hela vyn till en bild som lagret visar. AppKit ritar annars bara den del av en
    /// vy som ligger inne i fönstret, och droppen ska finnas hel också när halva ligger
    /// utanför. Då kan den dessutom flyttas utan att ritas om.
    func visaSomBild(_ rita: @escaping (CGContext, CGRect) -> Void) {
        guard let layer, bounds.width > 0, bounds.height > 0 else { return }
        let yta = CGRect(origin: .zero, size: bounds.size)
        let skala = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
        let bild = NSImage(size: yta.size, flipped: false) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            rita(ctx, yta)
            return true
        }
        layer.contentsScale = skala
        layer.contents = bild.layerContents(forContentsScale: skala)
    }
}

enum Droppe {
    static func cirkel(i yta: CGRect) -> CGRect {
        let d = min(yta.width, yta.height)
        return CGRect(x: yta.midX - d / 2, y: yta.midY - d / 2, width: d, height: d)
    }

    static func rita(i ctx: CGContext, cirkel: CGRect, farg: NSColor, synligSida: CGFloat, tathet: CGFloat) {
        let r = cirkel.width / 2
        let mitt = CGPoint(x: cirkel.midX, y: cirkel.midY)
        let rymd = CGColorSpace(name: CGColorSpace.sRGB)!
        let bas = farg.usingColorSpace(.sRGB) ?? farg

        /// Färgen dragen mot vitt (ljus > 0) eller svart (ljus < 0).
        func ton(_ ljus: CGFloat, _ alfa: CGFloat) -> CGColor {
            let mot: CGFloat = ljus >= 0 ? 1 : 0
            let k = abs(ljus)
            return CGColor(colorSpace: rymd, components: [
                bas.redComponent + (mot - bas.redComponent) * k,
                bas.greenComponent + (mot - bas.greenComponent) * k,
                bas.blueComponent + (mot - bas.blueComponent) * k,
                min(alfa, 1),
            ])!
        }
        func vit(_ alfa: CGFloat) -> CGColor { CGColor(colorSpace: rymd, components: [1, 1, 1, alfa])! }
        func svart(_ alfa: CGFloat) -> CGColor { CGColor(colorSpace: rymd, components: [0, 0, 0, alfa])! }
        func toning(_ farger: [CGColor], _ lagen: [CGFloat]) -> CGGradient {
            CGGradient(colorsSpace: rymd, colors: farger as CFArray, locations: lagen)!
        }

        ctx.saveGState()
        ctx.addEllipse(in: cirkel)
        ctx.clip()

        // Kroppen: nästan klar i mitten, färgen tätnar mot kanten som i en lins.
        ctx.drawRadialGradient(
            toning([ton(0.2, 0.06 * tathet), ton(0.08, 0.20 * tathet), ton(-0.04, 0.54 * tathet), ton(-0.25, 0.80 * tathet)],
                   [0, 0.5, 0.86, 1]),
            startCenter: mitt, startRadius: 0, endCenter: mitt, endRadius: r, options: [])

        // Överdelen är mörkare. Ljuset som går in där bryts nedåt.
        ctx.drawLinearGradient(
            toning([svart(0.20), svart(0.05), svart(0)], [0, 0.28, 0.5]),
            start: CGPoint(x: mitt.x, y: cirkel.maxY), end: CGPoint(x: mitt.x, y: cirkel.minY), options: [])

        // Ljuset samlas nedtill, i droppens egen färg.
        ctx.setBlendMode(.plusLighter)
        let samling = CGPoint(x: mitt.x + synligSida * 0.30 * r, y: mitt.y - 0.58 * r)
        ctx.drawRadialGradient(
            toning([ton(0.55, 0.85), ton(0.25, 0.40), ton(0, 0)], [0, 0.45, 1]),
            startCenter: samling, startRadius: 0, endCenter: samling, endRadius: 0.78 * r, options: [])
        ctx.setBlendMode(.normal)
        ctx.restoreGState()

        // Kantljuset: starkt upptill, svagt på sidan, tydligt igen nedtill.
        ctx.saveGState()
        ctx.addEllipse(in: cirkel.insetBy(dx: 0.9, dy: 0.9))
        ctx.setLineWidth(1.3)
        ctx.replacePathWithStrokedPath()
        ctx.clip()
        ctx.drawLinearGradient(
            toning([vit(0.90), vit(0.30), vit(0.10), vit(0.55)], [0, 0.3, 0.6, 1]),
            start: CGPoint(x: mitt.x + synligSida * 0.5 * r, y: cirkel.maxY),
            end: CGPoint(x: mitt.x + synligSida * 0.2 * r, y: cirkel.minY), options: [])
        ctx.restoreGState()

        // Blänket: en mjuk vit båge uppe på den synliga sidan, och en liten skarp prick.
        ctx.saveGState()
        ctx.addEllipse(in: cirkel)
        ctx.clip()
        let blank = CGPoint(x: mitt.x + synligSida * 0.46 * r, y: mitt.y + 0.50 * r)
        ctx.translateBy(x: blank.x, y: blank.y)
        ctx.rotate(by: synligSida * -0.78)
        ctx.scaleBy(x: 1, y: 0.46)
        ctx.drawRadialGradient(
            toning([vit(0.95), vit(0.55), vit(0)], [0, 0.4, 1]),
            startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 0.34 * r, options: [])
        ctx.restoreGState()

        ctx.saveGState()
        let prick = CGPoint(x: mitt.x + synligSida * 0.70 * r, y: mitt.y + 0.16 * r)
        ctx.drawRadialGradient(
            toning([vit(0.85), vit(0)], [0, 1]),
            startCenter: prick, startRadius: 0, endCenter: prick, endRadius: 0.09 * r, options: [])
        ctx.restoreGState()
    }
}

/// Fliken vid skärmkanten. I vila syns halva droppen. När musen kommer dit glider den ut
/// och blir en hel kula, ljuset sveper över glaset och kanten tänds. Sedan sägs det till,
/// så att det som ligger bakom kan öppnas. Vyn ska vara fönstrets innehåll. Den gör själv
/// fönstret bredare medan kulan är ute.
final class Droppflik: NSView {
    static let diameter: CGFloat = 52
    /// Luft runt droppen, så att skuggan får plats.
    static let luft: CGFloat = 6
    /// Så långt från kanten står den hela kulan.
    static let utstick: CGFloat = 6
    /// Plats åt den lilla fjädringen när kulan glider ut.
    private static let fjadring: CGFloat = 4
    static let breddVila = diameter / 2 + luft
    static let breddUte = diameter + luft + utstick + fjadring
    static let hojd = diameter + 2 * luft

    /// Rörelsens längd i sekunder: ut, in, ljusets svep och när det bakom öppnas.
    private static let tidUt = 0.60
    private static let tidIn = 0.32
    private static let tidSvep = 0.62
    private static let tidOppna = 0.50
    /// Gör rörelsen långsammare. Bara till för att granska den bild för bild.
    static var takt: Double = 1

    /// Kulan är ute och musen är kvar. Nu ska det bakom öppnas.
    var vidOppna: (() -> Void)?
    /// Kanten fliken sitter på: 1 för skärmens högerkant, -1 för vänsterkanten.
    var sida: CGFloat = 1
    /// Var musen är, i skärmens mått. Går att byta ut när rörelsen provas utan mus.
    var musplats: () -> NSPoint = { NSEvent.mouseLocation }

    private let kula = NSView()
    private let skugga = Droppskugga()
    private let droppe: Droppvy
    /// Ljuset som sveper över glaset och kanten som tänds, i egna lager överst.
    private let glans = NSView()
    private let svep = CAGradientLayer()
    private let ring = CAShapeLayer()

    /// Hur långt ute kulan är: 0 i vila, 1 när hela kulan syns. Fjädringen går en aning över 1.
    private var lage: CGFloat = 0
    /// Dit kulan är på väg: ute eller tillbaka i vila.
    private var ute = false
    /// Räknas upp vid varje rörelse, så att en avbruten rörelse inte hinner göra något efteråt.
    private var omgang = 0
    /// Kulan flyttas bild för bild i takt med skärmen.
    private var lank: CADisplayLink?
    private var rorelse: (fran: CGFloat, till: CGFloat, start: CFTimeInterval, langd: Double)?

    init(farg: NSColor) {
        droppe = Droppvy(farg: farg)
        super.init(frame: NSRect(x: 0, y: 0, width: Droppflik.breddVila, height: Droppflik.hojd))
        wantsLayer = true
        let d = Droppflik.diameter
        kula.frame = NSRect(x: 0, y: 0, width: Droppflik.hojd, height: Droppflik.hojd)
        skugga.luft = Droppflik.luft
        skugga.frame = kula.bounds
        kula.addSubview(skugga)
        let inre = kula.bounds.insetBy(dx: Droppflik.luft, dy: Droppflik.luft)
        droppe.tathet = 1.15
        if #available(macOS 26.0, *) {
            // Systemets klara glas bryter det som ligger bakom. Droppen ligger i glaset.
            let glas = NSGlassEffectView(frame: inre)
            glas.style = .clear
            glas.cornerRadius = d / 2
            glas.contentView = droppe
            kula.addSubview(glas)
        } else {
            droppe.frame = inre
            kula.addSubview(droppe)
        }

        let lager = CALayer()
        glans.layer = lager
        glans.wantsLayer = true
        glans.frame = inre
        let rund = CAShapeLayer()
        rund.path = CGPath(ellipseIn: CGRect(x: 0, y: 0, width: d, height: d), transform: nil)
        lager.mask = rund
        let vit = { (alfa: CGFloat) in NSColor.white.withAlphaComponent(alfa).cgColor }
        // Ett brett, svagt ljus med en smal och klarare kärna.
        svep.colors = [vit(0), vit(0.10), vit(0.42), vit(0.10), vit(0)]
        svep.locations = [0, 0.34, 0.5, 0.66, 1]
        svep.startPoint = CGPoint(x: 0, y: 0.5)
        svep.endPoint = CGPoint(x: 1, y: 0.5)
        svep.bounds = CGRect(x: 0, y: 0, width: d * 0.7, height: d * 1.9)
        lager.addSublayer(svep)
        ring.path = CGPath(ellipseIn: CGRect(x: 0.75, y: 0.75, width: d - 1.5, height: d - 1.5), transform: nil)
        ring.fillColor = nil
        ring.strokeColor = vit(0.45)
        ring.lineWidth = 1
        ring.opacity = 0
        lager.addSublayer(ring)
        kula.addSubview(glans)

        addSubview(kula)
        addTrackingArea(NSTrackingArea(
            rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect],
            owner: self, userInfo: nil))
    }

    required init?(coder: NSCoder) { fatalError("används inte") }

    /// Fönstrets ram i vila: halva droppen mot kanten, med mitten på höjden `mitt`.
    static func vilram(i yta: NSRect, mitt: CGFloat, sida: CGFloat) -> NSRect {
        NSRect(x: sida > 0 ? yta.maxX - breddVila : yta.minX, y: mitt - hojd / 2, width: breddVila, height: hojd)
    }

    /// Tillbaka till halv droppe, utan rörelse. Anropas när fönstret har placerats eller visas igen.
    func vila() {
        omgang += 1
        ute = false
        stanna()
        stallFonster(brett: false)
        // Kulan följer skärmkanten när fönstret blir bredare eller smalare.
        kula.autoresizingMask = sida > 0 ? [.minXMargin] : [.maxXMargin]
        droppe.synligSida = -sida
        stall(0)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        svep.removeAllAnimations()
        svep.setAffineTransform(CGAffineTransform(rotationAngle: -0.35 * sida))
        svep.position = CGPoint(x: svepets(start: true), y: Droppflik.diameter / 2)
        ring.removeAllAnimations()
        ring.opacity = 0
        CATransaction.commit()
    }

    /// Droppen tonas fram. Används när den kommer tillbaka efter att det bakom har stängts.
    func tonaFram() {
        guard let window else { return }
        window.alphaValue = 0
        NSAnimationContext.runAnimationGroup { sammanhang in
            sammanhang.duration = 0.3 * Droppflik.takt
            window.animator().alphaValue = 1
        }
    }

    /// Visar kulan ute en stund utan att öppna något. Till för att prova rörelsen.
    func visaUt(i sekunder: TimeInterval) {
        glidUt()
        let denna = omgang
        efter(Droppflik.tidOppna + sekunder) { [weak self] in
            guard let self, self.omgang == denna else { return }
            self.glidIn()
        }
    }

    /// Det som dras till fliken öppnar också det som ligger bakom.
    func taEmot(_ typer: [NSPasteboard.PasteboardType]) {
        registerForDraggedTypes(typer)
    }

    // MARK: Rörelsen

    private func efter(_ sekunder: Double, _ gor: @escaping @MainActor () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + sekunder * Droppflik.takt) {
            MainActor.assumeIsolated { gor() }
        }
    }

    /// Ut som en mjuk fjäder: stilla start, fram på en tredjedel av tiden, en aning förbi och till ro.
    private static func fjader(_ t: Double) -> Double {
        1 - exp(-7.5 * t) * (cos(7 * t) + 7.5 / 7 * sin(7 * t))
    }

    /// In med mjuk start och mjukt slut.
    private static func mjuk(_ t: Double) -> Double {
        t * t * (3 - 2 * t)
    }

    private func stall(_ nytt: CGFloat) {
        lage = nytt
        let stracka = nytt * (Droppflik.utstick + Droppflik.diameter / 2)
        let mitt = sida > 0 ? bounds.maxX - stracka : bounds.minX + stracka
        kula.setFrameOrigin(NSPoint(x: mitt - kula.frame.width / 2, y: bounds.midY - kula.frame.height / 2))
    }

    private func ror(till mal: CGFloat, langd: Double) {
        rorelse = (lage, mal, CACurrentMediaTime(), langd * Droppflik.takt)
        guard lank == nil else { return }
        let ny = displayLink(target: self, selector: #selector(steg(_:)))
        ny.add(to: .main, forMode: .common)
        lank = ny
    }

    @objc private func steg(_ lank: CADisplayLink) {
        guard let r = rorelse else { return stanna() }
        let t = min(max((CACurrentMediaTime() - r.start) / r.langd, 0), 1)
        if t >= 1 {
            stanna()
            if r.till == 0 { stallFonster(brett: false) }
            stall(r.till)
        } else {
            let k = r.till > r.fran ? Droppflik.fjader(t) : Droppflik.mjuk(t)
            stall(r.fran + (r.till - r.fran) * k)
        }
    }

    private func stanna() {
        lank?.invalidate()
        lank = nil
        rorelse = nil
    }

    /// Ljusets svep börjar utanför kulan på den sida som kommer först och slutar utanför på den andra.
    private func svepets(start: Bool) -> CGFloat {
        let d = Droppflik.diameter
        return (sida > 0) == start ? -d * 0.55 : d * 1.55
    }

    /// Fönstret är bara så brett som den synliga halvan när droppen vilar. Då täcker det
    /// inget annat vid skärmkanten.
    private func stallFonster(brett: Bool) {
        guard let window else { return }
        var ram = window.frame
        let bredd = brett ? Droppflik.breddUte : Droppflik.breddVila
        guard ram.width != bredd else { return }
        if sida > 0 { ram.origin.x = ram.maxX - bredd }
        ram.size.width = bredd
        window.setFrame(ram, display: true)
    }

    private func glidUt() {
        guard !ute else { return }
        ute = true
        omgang += 1
        stallFonster(brett: true)
        stall(lage)
        ror(till: 1, langd: Droppflik.tidUt)
        // Ljuset sveper över glaset medan kulan kommer, och kanten tänds.
        let resa = CABasicAnimation(keyPath: "position.x")
        resa.fromValue = svepets(start: true)
        resa.toValue = svepets(start: false)
        resa.duration = Droppflik.tidSvep * Droppflik.takt
        resa.beginTime = svep.convertTime(CACurrentMediaTime(), from: nil) + 0.04 * Droppflik.takt
        resa.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        svep.add(resa, forKey: "svep")
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.3 * Droppflik.takt)
        ring.opacity = 1
        CATransaction.commit()
    }

    private func glidIn() {
        guard ute else { return }
        ute = false
        omgang += 1
        ror(till: 0, langd: Droppflik.tidIn)
        svep.removeAllAnimations()
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.2 * Droppflik.takt)
        ring.opacity = 0
        CATransaction.commit()
    }

    /// Musen på droppen: kulan glider ut, och om musen är kvar när den är framme öppnas
    /// det som ligger bakom. Har musen gått vidare glider kulan tillbaka.
    private func musenKom() {
        glidUt()
        let denna = omgang
        efter(Droppflik.tidOppna) { [weak self] in
            guard let self, self.omgang == denna, self.ute else { return }
            if self.musenArKvar {
                self.vidOppna?()
            } else {
                self.glidIn()
            }
        }
    }

    private var musenArKvar: Bool {
        guard let window else { return false }
        return window.frame.insetBy(dx: -2, dy: -2).contains(musplats())
    }

    /// Den synliga halvan i vila, med två punkters marginal. Bara där väcker musen droppen.
    private var vilyta: NSRect {
        let r = Droppflik.diameter / 2
        return NSRect(x: sida > 0 ? bounds.maxX - r - 2 : bounds.minX, y: bounds.midY - r - 2,
                      width: r + 2, height: Droppflik.diameter + 4)
    }

    private func prova(_ event: NSEvent) {
        guard !ute, vilyta.contains(convert(event.locationInWindow, from: nil)) else { return }
        musenKom()
    }

    // MARK: Mus och drag

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// Musen och det som dras ska nå fliken, inte glaset som ligger i den.
    override func hitTest(_ point: NSPoint) -> NSView? {
        super.hitTest(point) == nil ? nil : self
    }

    override func mouseEntered(with event: NSEvent) { prova(event) }
    override func mouseMoved(with event: NSEvent) { prova(event) }
    override func mouseExited(with event: NSEvent) {
        // När fönstret byter bredd kan det komma ett falskt besked om att musen har gått.
        if !musenArKvar { glidIn() }
    }
    override func mouseDown(with event: NSEvent) { vidOppna?() }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        vidOppna?()
        return .copy
    }
}
