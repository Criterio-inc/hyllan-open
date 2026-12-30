import AppKit
import Carbon.HIToolbox
import Karna

/// Det panelen ber om: öppna något, öppna mappen eller stänga.
protocol PanelStyrning: AnyObject {
    func oppna(_ post: Post, iFinder: Bool)
    func oppnaMappen()
    func stang()
}

/// Hela panelen ritas här: sökfältet, en spalt per mapp och raden med tangenter.
final class PanelVy: NSView {
    weak var styrning: PanelStyrning?

    private enum Matt {
        static let kantX: CGFloat = 20
        static let kantTopp: CGFloat = 18
        static let kantBotten: CGFloat = 12
        static let sokHojd: CGFloat = 40
        static let efterSok: CGFloat = 14
        static let rubrikHojd: CGFloat = 22
        static let radHojd: CGFloat = 34
        static let spaltMin: CGFloat = 170
        static let spaltMax: CGFloat = 300
        /// Det en rad behöver utöver namnet: kant, ikon, lucka och kant.
        static let radFast: CGFloat = 54
        static let spaltLucka: CGFloat = 14
        static let foreFot: CGFloat = 10
        static let fotHojd: CGFloat = 31
        static let ikon: CGFloat = 26
        static let radie: CGFloat = 20
        static let fast = kantTopp + sokHojd + efterSok + rubrikHojd + foreFot + fotHojd + kantBotten
        static let spaltTopp = kantTopp + sokHojd + efterSok
    }

    /// Alla spalter, och det som är kvar av dem när man söker.
    private var hela: [Spalt] = []
    private var spalter: [Spalt] = []
    /// Varje spalts bredd när alla namn får stå hela.
    private var bredder: [CGFloat] = []
    private var markering: Plats?
    private var radytor: [(yta: CGRect, plats: Plats)] = []
    private var trycktPa: Plats?
    private(set) var fraga = ""
    /// Skärmkanten panelen står mot när den kommit fram via fliken. Hörnen mot kanten är då raka.
    var fastKant: Kantflik.Lage? {
        didSet { needsDisplay = true }
    }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    // MARK: Innehåll

    /// Så många rader som ryms i en spalt när panelen får vara `hojd` hög.
    static func maxRader(forHojd hojd: CGFloat) -> Int {
        max(6, Int((hojd - Matt.fast) / Matt.radHojd))
    }

    func stallIn(grupper: [Grupp], maxRader: Int) {
        hela = Uppstallning.spalter(grupper, maxRader: maxRader)
        matBredder()
        fraga = ""
        raknaOm()
    }

    func satt(fraga ny: String) {
        guard ny != fraga else { return }
        fraga = ny
        raknaOm()
    }

    /// Storleken med alla appar synliga. Den ändras inte när man söker.
    var onskadStorlek: CGSize {
        let rader = max(hela.map(\.poster.count).max() ?? 0, 5)
        let luckor = CGFloat(max(bredder.count - 1, 0)) * Matt.spaltLucka
        let bredd = max(2 * Matt.kantX + bredder.reduce(0, +) + luckor, 460)
        return CGSize(width: bredd, height: Matt.fast + CGFloat(rader) * Matt.radHojd)
    }

    private var arTom: Bool { hela.allSatisfy { $0.poster.isEmpty } }

    private var vald: Post? {
        guard let m = markering, spalter.indices.contains(m.spalt),
              spalter[m.spalt].poster.indices.contains(m.rad) else { return nil }
        return spalter[m.spalt].poster[m.rad]
    }

    private func raknaOm() {
        let (kvar, basta) = Uppstallning.filtrera(hela, fraga: fraga)
        spalter = kvar
        markering = nil
        if let basta {
            for (s, spalt) in spalter.enumerated() {
                if let r = spalt.poster.firstIndex(of: basta) {
                    markering = Plats(spalt: s, rad: r)
                    break
                }
            }
        }
        laggUt()
        needsDisplay = true
    }

    /// Varje spalt blir så bred som sitt längsta namn behöver, så att namnen står hela.
    private func matBredder() {
        let namnfont = NSFont.systemFont(ofSize: 13)
        let rubrikfont = NSFont.systemFont(ofSize: 12, weight: .medium)
        bredder = hela.map { spalt in
            let namn = spalt.poster
                .map { ($0.namn as NSString).size(withAttributes: [.font: namnfont]).width }.max() ?? 0
            let rubrik = ("\(spalt.rubrik)   \(spalt.antal) av \(spalt.antal)" as NSString)
                .size(withAttributes: [.font: rubrikfont]).width
            let behov = max(ceil(namn) + Matt.radFast, ceil(rubrik) + 18)
            return min(max(behov, Matt.spaltMin), Matt.spaltMax)
        }
    }

    /// Var spalterna står. Ryms de inte i panelen krymper alla lika mycket.
    private func spaltytor() -> [(x: CGFloat, bredd: CGFloat)] {
        let summa = bredder.reduce(0, +)
        let plats = bounds.width - 2 * Matt.kantX - CGFloat(max(bredder.count - 1, 0)) * Matt.spaltLucka
        guard summa > 0, plats > 0 else { return [] }
        let skala = plats / summa
        var x = Matt.kantX
        return bredder.map { bredd in
            defer { x += bredd * skala + Matt.spaltLucka }
            return (x, bredd * skala)
        }
    }

    private func laggUt() {
        radytor.removeAll()
        let topp = Matt.spaltTopp + Matt.rubrikHojd
        for (s, spalt) in spaltytor().enumerated() where s < spalter.count {
            for r in spalter[s].poster.indices {
                let yta = CGRect(x: spalt.x, y: topp + CGFloat(r) * Matt.radHojd, width: spalt.bredd, height: Matt.radHojd)
                radytor.append((yta, Plats(spalt: s, rad: r)))
            }
        }
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        laggUt()
    }

    // MARK: Ritning

    override func draw(_ dirtyRect: NSRect) {
        effectiveAppearance.performAsCurrentDrawingAppearance { self.rita() }
    }

    private func rita() {
        let form = panelform(bounds.insetBy(dx: 0.5, dy: 0.5))
        Farg.panel.setFill()
        form.fill()
        Farg.kant.setStroke()
        form.lineWidth = 1
        form.stroke()

        ritaSok()
        if arTom {
            ritaBesked("Hyllan är tom", "Lägg mappar med alias i Dockmappar, så står apparna här.")
        } else {
            ritaSpalter()
            if vald == nil, !fraga.isEmpty {
                ritaBesked("Inga träffar på \u{201D}\(fraga)\u{201D}", "Esc rensar sökningen.")
            }
        }
        ritaFot()
    }

    /// Panelens kontur. Runda hörn, utom på sidan som står mot skärmkanten.
    private func panelform(_ r: CGRect) -> NSBezierPath {
        let v: CGFloat = fastKant == .vanster ? 0 : Matt.radie
        let h: CGFloat = fastKant == .hoger ? 0 : Matt.radie
        let form = NSBezierPath()
        form.move(to: CGPoint(x: r.minX + v, y: r.minY))
        form.line(to: CGPoint(x: r.maxX - h, y: r.minY))
        if h > 0 { form.appendArc(from: CGPoint(x: r.maxX, y: r.minY), to: CGPoint(x: r.maxX, y: r.minY + h), radius: h) }
        form.line(to: CGPoint(x: r.maxX, y: r.maxY - h))
        if h > 0 { form.appendArc(from: CGPoint(x: r.maxX, y: r.maxY), to: CGPoint(x: r.maxX - h, y: r.maxY), radius: h) }
        form.line(to: CGPoint(x: r.minX + v, y: r.maxY))
        if v > 0 { form.appendArc(from: CGPoint(x: r.minX, y: r.maxY), to: CGPoint(x: r.minX, y: r.maxY - v), radius: v) }
        form.line(to: CGPoint(x: r.minX, y: r.minY + v))
        if v > 0 { form.appendArc(from: CGPoint(x: r.minX, y: r.minY), to: CGPoint(x: r.minX + v, y: r.minY), radius: v) }
        form.close()
        return form
    }

    private func ritaSok() {
        let falt = CGRect(x: Matt.kantX, y: Matt.kantTopp, width: bounds.width - 2 * Matt.kantX, height: Matt.sokHojd)
        Farg.falt.setFill()
        NSBezierPath(roundedRect: falt, xRadius: 11, yRadius: 11).fill()

        let stil = NSImage.SymbolConfiguration(pointSize: 15, weight: .medium)
            .applying(NSImage.SymbolConfiguration(paletteColors: [Farg.svag]))
        if let lupp = NSImage(systemSymbolName: "magnifyingglass", accessibilityDescription: nil)?
            .withSymbolConfiguration(stil) {
            let s = lupp.size
            lupp.draw(in: CGRect(x: falt.minX + 13, y: falt.midY - s.height / 2, width: s.width, height: s.height),
                      from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        }

        let x = falt.minX + 40
        let rad = fraga.isEmpty
            ? text("Sök app", 15, farg: Farg.svag)
            : text(fraga, 15, farg: Farg.text)
        let bredd = min(ceil(rad.size().width), falt.maxX - x - 14)
        rita(rad, i: CGRect(x: x, y: falt.minY, width: bredd + 1, height: falt.height))

        // Markören står efter det man skrivit, eller först när fältet är tomt. Den syns bara
        // när panelen har tangentbordet, alltså inte när den kommit fram via fliken vid kanten.
        guard window?.isKeyWindow ?? true else { return }
        let markorX = fraga.isEmpty ? x - 2 : x + bredd + 2
        Farg.ring.setFill()
        NSBezierPath(roundedRect: CGRect(x: markorX, y: falt.midY - 9, width: 1.5, height: 18),
                     xRadius: 0.75, yRadius: 0.75).fill()
    }

    private func ritaSpalter() {
        let ytor = spaltytor()
        for (s, spalt) in spalter.enumerated() where s < ytor.count {
            let (x, bredd) = ytor[s]
            let tom = spalt.poster.isEmpty
            let rubrik = NSMutableAttributedString(
                attributedString: text(spalt.fortsattning ? "\(spalt.rubrik), forts." : spalt.rubrik, 12,
                                       vikt: .medium, farg: tom ? Farg.blek : Farg.svag))
            if !spalt.fortsattning {
                let antal = fraga.isEmpty ? "\(spalt.antal)" : "\(spalt.poster.count) av \(spalt.antal)"
                rubrik.append(text("   \(antal)", 12, farg: Farg.blek))
            }
            rita(rubrik, i: CGRect(x: x + 8, y: Matt.spaltTopp, width: bredd - 16, height: 16))
        }

        for (yta, plats) in radytor {
            let post = spalter[plats.spalt].poster[plats.rad]
            if plats == markering {
                let ruta = yta.insetBy(dx: 0.75, dy: 0.75)
                let form = NSBezierPath(roundedRect: ruta, xRadius: 9, yRadius: 9)
                Farg.vald.setFill()
                form.fill()
                Farg.ring.setStroke()
                form.lineWidth = 1.5
                form.stroke()
            }
            let ikonyta = CGRect(x: yta.minX + 8, y: yta.midY - Matt.ikon / 2, width: Matt.ikon, height: Matt.ikon)
            Ikoner.bild(for: post).draw(in: ikonyta, from: .zero, operation: .sourceOver, fraction: 1,
                                        respectFlipped: true, hints: [.interpolation: NSImageInterpolation.high.rawValue])
            let namnX = ikonyta.maxX + 10
            rita(text(post.namn, 13, farg: Farg.text),
                 i: CGRect(x: namnX, y: yta.minY, width: yta.maxX - namnX - 8, height: yta.height))
        }
    }

    /// Två rader mitt i panelen, när det inte finns något att visa.
    private func ritaBesked(_ rubrik: String, _ under: String) {
        let topp = Matt.spaltTopp + Matt.rubrikHojd
        let botten = bounds.height - Matt.kantBotten - Matt.fotHojd - Matt.foreFot
        let mitt = (topp + botten) / 2
        let yta = CGRect(x: Matt.kantX + 20, y: 0, width: bounds.width - 2 * Matt.kantX - 40, height: 22)
        rita(text(rubrik, 15, vikt: .medium, farg: Farg.text, centrerad: true), i: yta.offsetBy(dx: 0, dy: mitt - 24))
        rita(text(under, 13, farg: Farg.svag, centrerad: true), i: yta.offsetBy(dx: 0, dy: mitt + 2))
    }

    private func ritaFot() {
        let topp = bounds.height - Matt.kantBotten - Matt.fotHojd
        Farg.kant.setFill()
        NSBezierPath(rect: CGRect(x: Matt.kantX, y: topp, width: bounds.width - 2 * Matt.kantX, height: 1)).fill()

        let tips: [(tangent: String, vad: String)]
        if arTom {
            tips = [("\u{21B5}", "öppna Dockmappar"), ("esc", "stäng")]
        } else {
            tips = [("\u{21B5}", "öppna"), ("\u{2190} \u{2192}", "byt spalt"), ("esc", fraga.isEmpty ? "stäng" : "rensa")]
        }
        let mitt = topp + 1 + 10 + 10
        var x = bounds.width - Matt.kantX
        for tipset in tips.reversed() {
            let vad = text(tipset.vad, 12, farg: Farg.svag)
            let vadBredd = ceil(vad.size().width)
            x -= vadBredd
            rita(vad, i: CGRect(x: x, y: mitt - 10, width: vadBredd + 1, height: 20))

            let tangent = text(tipset.tangent, 11, farg: Farg.text)
            let tangentBredd = ceil(tangent.size().width)
            x -= 6 + tangentBredd + 12
            let knapp = CGRect(x: x, y: mitt - 9, width: tangentBredd + 12, height: 18)
            Farg.falt.setFill()
            NSBezierPath(roundedRect: knapp, xRadius: 5, yRadius: 5).fill()
            rita(tangent, i: CGRect(x: knapp.minX + 6, y: knapp.minY, width: tangentBredd + 1, height: knapp.height))
            x -= 18
        }
    }

    private func text(_ strang: String, _ storlek: CGFloat, vikt: NSFont.Weight = .regular, farg: NSColor,
                      centrerad: Bool = false) -> NSAttributedString {
        let stycke = NSMutableParagraphStyle()
        stycke.lineBreakMode = .byTruncatingTail
        if centrerad { stycke.alignment = .center }
        return NSAttributedString(string: strang, attributes: [
            .font: NSFont.systemFont(ofSize: storlek, weight: vikt),
            .foregroundColor: farg,
            .paragraphStyle: stycke,
        ])
    }

    /// En rad text, mitt i ytans höjd. Det som inte får plats kortas med tre punkter.
    private func rita(_ rad: NSAttributedString, i yta: CGRect) {
        let hojd = ceil(rad.size().height)
        rad.draw(with: CGRect(x: yta.minX, y: yta.midY - hojd / 2, width: yta.width, height: hojd),
                 options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
    }

    // MARK: Tangenter

    override func keyDown(with e: NSEvent) {
        let mod = e.modifierFlags.intersection([.command, .control, .option, .shift])
        switch Int(e.keyCode) {
        case kVK_Escape:
            if fraga.isEmpty { styrning?.stang() } else { satt(fraga: "") }
        case kVK_Return, kVK_ANSI_KeypadEnter:
            oppnaVald(iFinder: mod.contains(.command))
        case kVK_DownArrow: flytta(.ner)
        case kVK_UpArrow: flytta(.upp)
        case kVK_LeftArrow: flytta(.vanster)
        case kVK_RightArrow: flytta(.hoger)
        case kVK_Tab: flytta(mod.contains(.shift) ? .forraSpalt : .nastaSpalt)
        case kVK_Delete:
            if mod.contains(.command) || mod.contains(.option) {
                satt(fraga: "")
            } else if !fraga.isEmpty {
                satt(fraga: String(fraga.dropLast()))
            }
        default:
            guard !mod.contains(.command), !mod.contains(.control), let tecken = e.characters else { return }
            skriv(tecken)
        }
    }

    /// ⌘↩ visar appen i Finder och ⌘V klistrar in i sökfältet.
    override func performKeyEquivalent(with e: NSEvent) -> Bool {
        guard e.type == .keyDown, e.modifierFlags.contains(.command) else { return false }
        switch Int(e.keyCode) {
        case kVK_Return, kVK_ANSI_KeypadEnter:
            oppnaVald(iFinder: true)
            return true
        case kVK_ANSI_V:
            if let klipp = NSPasteboard.general.string(forType: .string) { skriv(klipp) }
            return true
        case kVK_Delete:
            satt(fraga: "")
            return true
        default:
            return false
        }
    }

    private func oppnaVald(iFinder: Bool) {
        if let post = vald {
            styrning?.oppna(post, iFinder: iFinder)
        } else if arTom {
            styrning?.oppnaMappen()
        }
    }

    private func flytta(_ steg: Steg) {
        markering = Navigering.flytta(markering, steg, rader: spalter.map(\.poster.count))
        needsDisplay = true
    }

    private func skriv(_ tecken: String) {
        // Piltangenter och F-tangenter kommer som tecken i ett privat område. De ska inte in i frågan.
        let rena = tecken.unicodeScalars.filter {
            !CharacterSet.controlCharacters.contains($0) && !CharacterSet.newlines.contains($0)
                && !(0xF700...0xF8FF).contains($0.value)
        }
        var nytt = String(String.UnicodeScalarView(rena))
        if fraga.isEmpty { nytt = String(nytt.drop { $0 == " " }) }
        guard !nytt.isEmpty, fraga.count + nytt.count <= 60 else { return }
        satt(fraga: fraga + nytt)
    }

    // MARK: Mus

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }

    private func plats(vid e: NSEvent) -> Plats? {
        let punkt = convert(e.locationInWindow, from: nil)
        return radytor.first { $0.yta.contains(punkt) }?.plats
    }

    override func mouseMoved(with e: NSEvent) {
        guard let traff = plats(vid: e), traff != markering else { return }
        markering = traff
        needsDisplay = true
    }

    override func mouseDown(with e: NSEvent) {
        trycktPa = plats(vid: e)
        if let trycktPa {
            markering = trycktPa
            needsDisplay = true
        }
    }

    override func mouseUp(with e: NSEvent) {
        defer { trycktPa = nil }
        guard let slappt = plats(vid: e), slappt == trycktPa else { return }
        markering = slappt
        oppnaVald(iFinder: e.modifierFlags.contains(.command))
    }
}
