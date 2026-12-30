import AppKit
import Carbon.HIToolbox
import Karna
import QuartzCore
import UniformTypeIdentifiers

protocol Monsterstyrning: AnyObject {
    /// Något har öppnats, så vyn kan läggas undan om den ligger ovanpå fönstren.
    func monsterKlart()
    func monsterAndrat()
    func monsterLaggTill()
    /// Klick på det gröna mellan cirklarna.
    func monsterFlyttaFonstren()
}

/// Hela mönstret på en skärm: bakgrunden, rubriken och cirklarna.
final class Monstervy: NSView {
    enum Lage: Equatable {
        case hem
        case mapp(String)
        case sok(String)
    }

    weak var styrning: Monsterstyrning?
    /// Sant när vyn ligger ovanpå fönstren och tar emot tangenter.
    let medTangenter: Bool
    var underlag = Underlag() { didSet { if underlag != oldValue { bygg() } } }
    var lage = Lage.hem { didSet { if lage != oldValue { vald = forvald; bygg() } } }
    /// Menyradens och Dockens höjd på skärmen.
    var kanter: (topp: CGFloat, botten: CGFloat) = (0, 0) { didSet { matt() } }

    private(set) var nat = Rutnat(storlek: CGSize(width: 1512, height: 982))
    private let bakgrund = Bakgrundsvy()
    private let rubrik = Rubrikvy()
    private var cirklar: [Ruta: Cirkelvy] = [:]
    private var vald: Int?

    init(medTangenter: Bool) {
        self.medTangenter = medTangenter
        super.init(frame: .zero)
        wantsLayer = true
        addSubview(bakgrund)
        addSubview(rubrik)
        bakgrund.klick = { [weak self] in self?.bakgrundsklick() }
        rubrik.klick = { [weak self] in self?.rubrikklick() }
    }

    required init?(coder: NSCoder) { fatalError("används inte") }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { medTangenter }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        matt()
    }

    private func matt() {
        guard bounds.width > 0 else { return }
        nat = Rutnat(storlek: bounds.size, topp: kanter.topp, botten: kanter.botten)
        cirklar.values.forEach { $0.removeFromSuperview() }
        cirklar = [:]
        bakgrund.frame = bounds
        rubrik.frame = nat.ram(nat.rubrikrutor[0]).union(nat.ram(nat.rubrikrutor[4]))
        bygg()
    }

    // MARK: Innehållet

    /// Apparna i den öppna mappen eller sökningen.
    private var lista: [Post] {
        switch lage {
        case .hem: return []
        case .mapp(let namn): return Array((underlag.grupper.first { $0.namn == namn }?.poster ?? []).prefix(Rutnat.listplatser))
        case .sok(let fraga): return Traffar.basta(fraga, bland: underlag.allaPoster, max: Rutnat.listplatser)
        }
    }

    /// I en sökning är den bästa träffen vald direkt. Annars väljs inget förrän man trycker på en piltangent.
    private var forvald: Int? {
        if case .sok = lage { return lista.isEmpty ? nil : 0 }
        return nil
    }

    private func bygg() {
        guard bounds.width > 0 else { return }
        var kvar = Set(cirklar.keys)
        var upptagna = Set(nat.rubrikrutor)

        func stall(_ ruta: Ruta, _ innehall: Innehall, vald: Bool = false, meny: (() -> NSMenu?)? = nil,
                   slapp: (([Any]) -> Void)? = nil, klick: ((NSEvent.ModifierFlags) -> Void)?) {
            let c: Cirkelvy
            if let finns = cirklar[ruta] {
                c = finns
                c.innehall = innehall
            } else {
                c = Cirkelvy(innehall, ram: nat.ram(ruta))
                cirklar[ruta] = c
                addSubview(c)
                let tona = CABasicAnimation(keyPath: "opacity")
                tona.fromValue = 0
                tona.duration = 0.18
                c.layer?.add(tona, forKey: "fram")
            }
            c.vald = vald
            c.klick = klick
            c.meny = meny
            c.slapp = slapp
            kvar.remove(ruta)
            // En tom plats är mönster tills musen kommer dit.
            if innehall != .tomPlats { upptagna.insert(ruta) }
        }

        for (ruta, m) in zip(nat.matare.suffix(underlag.matare.count), underlag.matare) {
            stall(ruta, .matare(m)) { [weak self] _ in self?.oppnaMatare(m) }
        }
        for (ruta, g) in zip(nat.mappar, underlag.grupper) {
            let oppen = lage == .mapp(g.namn)
            stall(ruta, .mapp(g, oppen: oppen)) { [weak self] _ in self?.lage = oppen ? .hem : .mapp(g.namn) }
        }
        if underlag.grupper.isEmpty {
            stall(nat.mappar[0], .nyMapp) { [weak self] _ in self?.styrning?.monsterLaggTill() }
        }
        if underlag.harGomman {
            stall(nat.gomman, .gomman, slapp: { Oppnare.skickaTillGomman($0) }) { [weak self] _ in
                if let url = URL(string: "gomman://flode") { NSWorkspace.shared.open(url) }
                self?.klart()
            }
        }
        stall(nat.skrivbord, .skrivbord(underlag.skrivbordAntal)) { [weak self] _ in
            Skrivbordsmapp.oppna()
            self?.klart()
        }

        if lage == .hem {
            for (i, (ruta, post)) in zip(nat.favoriter, underlag.favoriter).enumerated() {
                if let post {
                    stall(ruta, .app(post, ljus: (ruta.kol + ruta.rad - nat.block.kol - nat.block.rad) % 2 == 0),
                          vald: vald == i, meny: { [weak self] in self?.favoritmeny(i, post) }) { [weak self] in
                        self?.oppna(post, $0)
                    }
                } else {
                    stall(ruta, .tomPlats, vald: false) { [weak self] _ in self?.valjApp(plats: i) }
                }
            }
        } else {
            for (i, (ruta, post)) in zip(nat.lista, lista).enumerated() {
                stall(ruta, .app(post, ljus: (ruta.kol + ruta.rad - nat.block.kol - nat.block.rad) % 2 == 0),
                      vald: vald == i) { [weak self] in self?.oppna(post, $0) }
            }
        }
        for ruta in kvar {
            cirklar[ruta]?.removeFromSuperview()
            cirklar[ruta] = nil
        }
        bakgrund.visa(nat, utom: upptagna)
        rubrik.satt(rubriktexter())
    }

    private func rubriktexter() -> (String, String) {
        switch lage {
        case .hem:
            return (underlag.dag, underlag.mote)
        case .mapp(let namn):
            let antal = underlag.grupper.first { $0.namn == namn }?.poster.count ?? 0
            let fler = antal > Rutnat.listplatser ? ", de \(Rutnat.listplatser) första visas" : ""
            return (namn, "\(antal) \(antal == 1 ? "app" : "appar")\(fler). Klicka här för att gå tillbaka")
        case .sok(let fraga):
            return (fraga, lista.isEmpty ? "Ingen app heter så" : "Retur öppnar \(lista[min(vald ?? 0, lista.count - 1)].namn)")
        }
    }

    // MARK: Göra saker

    private func klart() {
        lage = .hem
        styrning?.monsterKlart()
    }

    private func oppna(_ post: Post, _ mod: NSEvent.ModifierFlags) {
        Oppnare.oppna(post, iFinder: mod.contains(.command))
        klart()
    }

    private func oppnaMatare(_ m: Matare) {
        switch m.namn {
        case "Claude": Oppnare.oppnaApp(id: "com.anthropic.claudefordesktop")
        case "Codex": Oppnare.oppnaApp(id: "com.openai.codex")
        default:
            if let url = URL(string: "x-apple.systempreferences:com.apple.Battery-Settings.extension") {
                NSWorkspace.shared.open(url)
            }
        }
        klart()
    }

    private func rubrikklick() {
        guard lage == .hem else { return tillbaka() }
        if Kalender.delad.harFragat {
            Oppnare.oppnaApp(id: "com.apple.iCal")
            klart()
        } else {
            Kalender.delad.fraga { [weak self] in self?.styrning?.monsterAndrat() }
        }
    }

    /// En öppen mapp stängs först. Annars åker fönstren undan eller tillbaka, eller så läggs vyn undan om den ligger ovanpå fönstren.
    private func bakgrundsklick() {
        if lage == .hem, !medTangenter { styrning?.monsterFlyttaFonstren() } else { tillbaka() }
    }

    private func tillbaka() {
        if lage != .hem { lage = .hem } else if medTangenter { styrning?.monsterKlart() }
    }

    private func favoritmeny(_ i: Int, _ post: Post) -> NSMenu {
        let meny = NSMenu()
        meny.addItem(Menyval("Byt app …") { [weak self] in self?.valjApp(plats: i) })
        meny.addItem(Menyval("Visa i Finder") { Oppnare.oppna(post, iFinder: true) })
        meny.addItem(.separator())
        let flytta: (Int) -> Void = { [weak self] till in
            Favoriter.byt(i, till)
            self?.styrning?.monsterAndrat()
        }
        if i > 0 { meny.addItem(Menyval("Flytta bakåt") { flytta(i - 1) }) }
        if i < Rutnat.antalFavoriter - 1 { meny.addItem(Menyval("Flytta framåt") { flytta(i + 1) }) }
        meny.addItem(Menyval("Byt rad") { flytta((i + Rutnat.favoritkolumner) % Rutnat.antalFavoriter) })
        meny.addItem(.separator())
        meny.addItem(Menyval("Ta bort härifrån") { [weak self] in
            Favoriter.satt(nil, plats: i)
            self?.styrning?.monsterAndrat()
        })
        return meny
    }

    private func valjApp(plats i: Int) {
        // Vyn ligger annars ovanpå rutan där man väljer.
        styrning?.monsterKlart()
        DispatchQueue.main.async { [weak self] in
            let ruta = NSOpenPanel()
            ruta.directoryURL = URL(fileURLWithPath: "/Applications")
            ruta.allowedContentTypes = [.application]
            ruta.message = "Välj appen som ska ligga i cirkeln"
            ruta.prompt = "Välj"
            NSApp.activate()
            guard ruta.runModal() == .OK, let url = ruta.url else { return }
            Favoriter.satt(url, plats: i)
            self?.styrning?.monsterAndrat()
        }
    }

    // MARK: Tangenter

    override func keyDown(with e: NSEvent) {
        let mod = e.modifierFlags.intersection([.command, .control, .option])
        let ihem = lage == .hem
        let antal = ihem ? Rutnat.antalFavoriter : lista.count
        let kolumner = ihem ? Rutnat.favoritkolumner : Rutnat.listkolumner
        func pil(_ steg: Steg) {
            vald = Traffar.flytta(vald, steg, antal: antal, kolumner: kolumner)
            bygg()
        }
        switch Int(e.keyCode) {
        case kVK_Escape: tillbaka()
        case kVK_LeftArrow: pil(.vanster)
        case kVK_RightArrow: pil(.hoger)
        case kVK_UpArrow: pil(.upp)
        case kVK_DownArrow: pil(.ner)
        case kVK_Return, kVK_ANSI_KeypadEnter:
            guard let i = vald else { return }
            let post = ihem ? underlag.favoriter[i] : lista.indices.contains(i) ? lista[i] : nil
            if let post { oppna(post, e.modifierFlags) }
        case kVK_Tab:
            // Går igenom mapparna i tur och ordning och sedan hem igen.
            let namn = underlag.grupper.map(\.namn)
            var i = -1
            if case .mapp(let n) = lage { i = namn.firstIndex(of: n) ?? -1 }
            let nytt = e.modifierFlags.contains(.shift) ? (i < 0 ? namn.count - 1 : i - 1) : i + 1
            lage = namn.indices.contains(nytt) ? .mapp(namn[nytt]) : .hem
        case kVK_Delete:
            guard case .sok(let fraga) = lage else { return }
            let kortare = String(fraga.dropLast())
            lage = kortare.isEmpty || mod.contains(.command) ? .hem : .sok(kortare)
        default:
            guard mod.isDisjoint(with: [.command, .control]), let tecken = e.characters else { return }
            skriv(tecken)
        }
    }

    func skriv(_ tecken: String) {
        let rena = String(String.UnicodeScalarView(tecken.unicodeScalars.filter {
            !CharacterSet.controlCharacters.contains($0) && !(0xF700...0xF8FF).contains($0.value)
        }))
        var fraga = ""
        if case .sok(let nu) = lage { fraga = nu }
        fraga += rena
        guard !fraga.trimmingCharacters(in: .whitespaces).isEmpty, fraga.count <= 40 else { return }
        lage = .sok(fraga)
    }
}

/// Ett menyval som kör en bit kod.
private final class Menyval: NSMenuItem {
    private let gor: () -> Void

    init(_ titel: String, _ gor: @escaping () -> Void) {
        self.gor = gor
        super.init(title: titel, action: #selector(kor), keyEquivalent: "")
        target = self
    }

    required init(coder: NSCoder) { fatalError("används inte") }
    @objc private func kor() { gor() }
}

/// Mönstret bakom cirklarna.
private final class Bakgrundsvy: NSView {
    var klick: (() -> Void)?
    private var nat: Rutnat?
    private var utom = Set<Ruta>()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
    }

    required init?(coder: NSCoder) { fatalError("används inte") }
    override var isFlipped: Bool { true }
    override var isOpaque: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseUp(with event: NSEvent) { klick?() }

    func visa(_ nat: Rutnat, utom: Set<Ruta>) {
        guard nat != self.nat || utom != self.utom else { return }
        self.nat = nat
        self.utom = utom
        let tona = CATransition()
        tona.type = .fade
        tona.duration = 0.18
        layer?.add(tona, forKey: "byt")
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        Ton.grund.setFill()
        bounds.fill()
        guard let nat else { return }
        for rad in 0..<nat.rader { for kol in 0..<nat.kolumner {
            let ruta = Ruta(kol, rad)
            guard !utom.contains(ruta) else { continue }
            Ton.monster(nat.ton(ruta)).setFill()
            let r = nat.ram(ruta), radie = nat.cell / 2
            let form = NSBezierPath()
            switch nat.form(ruta) {
            case .hel:
                form.appendOval(in: r)
            case .staende:
                form.appendArc(withCenter: CGPoint(x: r.midX, y: r.minY), radius: radie, startAngle: 0, endAngle: 180)
                form.close()
                form.move(to: CGPoint(x: r.minX, y: r.maxY))
                form.appendArc(withCenter: CGPoint(x: r.midX, y: r.maxY), radius: radie, startAngle: 180, endAngle: 360)
                form.close()
            case .liggande:
                form.appendArc(withCenter: CGPoint(x: r.minX, y: r.midY), radius: radie, startAngle: -90, endAngle: 90)
                form.close()
                form.move(to: CGPoint(x: r.maxX, y: r.maxY))
                form.appendArc(withCenter: CGPoint(x: r.maxX, y: r.midY), radius: radie, startAngle: 90, endAngle: 270)
                form.close()
            }
            form.fill()
        } }
    }
}

/// Dagen och nästa möte, eller namnet på mappen som är öppen.
private final class Rubrikvy: NSView {
    var klick: (() -> Void)?
    private var texter = ("", "")

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
    }

    required init?(coder: NSCoder) { fatalError("används inte") }
    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseUp(with event: NSEvent) { klick?() }
    override func accessibilityPerformPress() -> Bool { klick?(); return true }

    func satt(_ nya: (String, String)) {
        guard nya != texter else { return }
        texter = nya
        setAccessibilityLabel("\(nya.0). \(nya.1)")
        needsDisplay = true
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let s = bounds.height / 140
        let val: NSString.DrawingOptions = [.usesLineFragmentOrigin, .truncatesLastVisibleLine]
        Typsnitt.text(texter.0, Typsnitt.grotesk(42 * s), Ton.ljus, sparr: -1.2 * s)
            .draw(with: CGRect(x: 4 * s, y: 16 * s, width: bounds.width - 12 * s, height: 56 * s), options: val)
        Typsnitt.text(texter.1, Typsnitt.grotesk(16 * s), Ton.ljus.withAlphaComponent(0.85))
            .draw(with: CGRect(x: 5 * s, y: 76 * s, width: bounds.width - 12 * s, height: 26 * s), options: val)
    }
}
