import AppKit
import Karna
import QuartzCore

/// Mönstrets färger. De är desamma i ljust och mörkt läge, som en bakgrundsbild.
enum Ton {
    static let grund = hex(0x2C4237)
    static let mork = hex(0x1D2E25)
    static let ljus = hex(0xF5F1E6)
    static let gron = hex(0xA9C497)
    static let orange = hex(0xE8743B)
    static let app = [hex(0x5B7866), hex(0x4E6B5A)]

    /// Rutornas färg, dämpad så att det som går att klicka på syns tydligast.
    static func monster(_ t: (hojd: CGFloat, skiftning: CGFloat)) -> NSColor {
        let a = blanda(hex(0x3B5548), hex(0x7F9774), t.hojd), b = blanda(hex(0x4A6659), hex(0x90A585), t.hojd)
        return blanda(blanda(a, b, t.skiftning), grund, 0.55)
    }

    static func hex(_ v: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
                blue: CGFloat(v & 0xFF) / 255, alpha: 1)
    }

    private static func blanda(_ a: NSColor, _ b: NSColor, _ t: CGFloat) -> NSColor {
        func m(_ x: CGFloat, _ y: CGFloat) -> CGFloat { x * (1 - t) + y * t }
        return NSColor(srgbRed: m(a.redComponent, b.redComponent), green: m(a.greenComponent, b.greenComponent),
                       blue: m(a.blueComponent, b.blueComponent), alpha: 1)
    }
}

enum Typsnitt {
    static func registrera() {
        guard let url = Bundle.main.url(forResource: "SpaceGrotesk", withExtension: "ttf") else { return }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }

    static func grotesk(_ storlek: CGFloat, _ vikt: CGFloat = 400) -> NSFont {
        let axel = 0x7767_6874 // 'wght'
        let d = NSFontDescriptor(fontAttributes: [.family: "Space Grotesk", .variation: [axel: vikt]])
        guard let f = NSFont(descriptor: d, size: storlek), f.familyName == "Space Grotesk" else {
            return .systemFont(ofSize: storlek, weight: vikt >= 500 ? .medium : .regular)
        }
        return f
    }

    static func text(_ s: String, _ font: NSFont, _ farg: NSColor, mitten: Bool = false, sparr: CGFloat = 0) -> NSAttributedString {
        let stycke = NSMutableParagraphStyle()
        stycke.lineBreakMode = .byTruncatingTail
        if mitten { stycke.alignment = .center }
        return NSAttributedString(string: s, attributes: [.font: font, .foregroundColor: farg,
                                                          .paragraphStyle: stycke, .kern: sparr])
    }
}

/// Det som ligger i en cirkel.
enum Innehall: Equatable {
    case app(Post, ljus: Bool)
    case tomPlats
    /// Visas när det inte finns några mappar än.
    case nyMapp
    case mapp(Grupp, oppen: Bool)
    case matare(Matare)
    case gomman
    case skrivbord(Int?)
}

/// En cirkel som går att klicka på. Den växer lite när musen är över.
final class Cirkelvy: NSView {
    var innehall: Innehall { didSet { if innehall != oldValue { byt() } } }
    var vald = false { didSet { if vald != oldValue { needsDisplay = true } } }
    var klick: ((NSEvent.ModifierFlags) -> Void)?
    var meny: (() -> NSMenu?)?
    var slapp: (([Any]) -> Void)? {
        didSet { slapp == nil ? unregisterDraggedTypes() : registerForDraggedTypes([.fileURL, .URL, .png, .tiff, .string]) }
    }
    private var over = false { didSet { if over != oldValue { rorelse() } } }
    private var nere = false

    init(_ innehall: Innehall, ram: CGRect) {
        self.innehall = innehall
        super.init(frame: ram)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
        layer?.masksToBounds = false
        tillganglighet()
    }

    required init?(coder: NSCoder) { fatalError("används inte") }

    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private var s: CGFloat { bounds.width / 140 }
    private var cirkel: CGRect { bounds.insetBy(dx: 3 * s, dy: 3 * s) }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let p = superview.map({ convert(point, from: $0) }) else { return nil }
        return hypot(p.x - bounds.midX, p.y - bounds.midY) <= cirkel.width / 2 ? self : nil
    }

    private func byt() {
        let tona = CATransition()
        tona.type = .fade
        tona.duration = 0.18
        layer?.add(tona, forKey: "byt")
        needsDisplay = true
        tillganglighet()
    }

    private func tillganglighet() {
        let namn: String
        switch innehall {
        case .app(let p, _): namn = p.namn
        case .tomPlats: namn = "Lägg till app"
        case .nyMapp: namn = "Skapa första mappen"
        case .mapp(let g, _): namn = "\(g.namn), \(g.poster.count) appar"
        case .matare(let m): namn = "\(m.namn) \(m.procent.map { "\($0) procent" } ?? "") \(m.under)"
        case .gomman: namn = "Gömman"
        case .skrivbord(let n): namn = "Skrivbordet" + (n.map { ", \($0) objekt" } ?? "")
        }
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel(namn)
    }

    override func accessibilityPerformPress() -> Bool { klick?([]); return klick != nil }

    // MARK: Rita

    override func draw(_ dirtyRect: NSRect) {
        let c = cirkel
        let form = NSBezierPath(ovalIn: c)
        switch innehall {
        case .app(let post, let ljus):
            Ton.app[ljus ? 0 : 1].setFill()
            form.fill()
            ritaApp(post, c)
        case .tomPlats:
            if over {
                Ton.ljus.withAlphaComponent(0.10).setFill()
                form.fill()
                ritaText("+", 34 * s, 300, Ton.ljus, mitt: c.midY - 4 * s)
                ritaText("Lägg till app", 11.5 * s, 500, Ton.ljus, mitt: c.midY + 25 * s)
            }
        case .nyMapp:
            Ton.ljus.setFill()
            form.fill()
            ritaText("+", 34 * s, 300, Ton.mork, mitt: c.midY - 14 * s)
            ritaText("Första mappen", 12.5 * s, 500, Ton.mork, mitt: c.midY + 17 * s)
            ritaText("välj appar", 11 * s, 400, Ton.mork.withAlphaComponent(0.8), mitt: c.midY + 34 * s)
        case .mapp(let grupp, let oppen):
            (oppen ? Ton.gron : Ton.ljus).setFill()
            form.fill()
            let visas = Array(grupp.poster.prefix(6))
            let (sida, lucka) = (22 * s, 4 * s)
            for (i, post) in visas.enumerated() {
                let x = c.midX - (3 * sida + 2 * lucka) / 2 + CGFloat(i % 3) * (sida + lucka)
                let y = c.midY - 35 * s + CGFloat(i / 3) * (sida + lucka)
                bild(Ikoner.bild(for: post), CGRect(x: x, y: y, width: sida, height: sida))
            }
            ritaText(grupp.namn, 12.5 * s, 500, Ton.mork, mitt: c.midY + 30 * s)
        case .matare(let m):
            Ton.mork.setFill()
            form.fill()
            let bana = c.insetBy(dx: 7 * s, dy: 7 * s)
            ring(bana, 1, Ton.ljus.withAlphaComponent(0.12))
            if let p = m.procent, p > 0 { ring(bana, CGFloat(p) / 100, m.larm ? Ton.orange : Ton.gron) }
            ritaText(m.procent.map { "\($0) %" } ?? "–", 29 * s, 500, Ton.ljus, mitt: c.midY - 17 * s, sparr: -0.6 * s)
            ritaText(m.namn, 12.5 * s, 500, Ton.ljus, mitt: c.midY + 10 * s)
            ritaText(m.under, 11 * s, 400, Ton.ljus.withAlphaComponent(0.75), mitt: c.midY + 27 * s)
        case .gomman:
            Ton.mork.setFill()
            form.fill()
            if let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: Oppnare.gommanId) {
                ritaBild(NSWorkspace.shared.icon(forFile: app.path), 48 * s, mitt: c.midY - 17 * s)
            }
            ritaText("Gömman", 12.5 * s, 500, Ton.ljus, mitt: c.midY + 20 * s)
            ritaText("släpp här", 11 * s, 400, Ton.ljus.withAlphaComponent(0.75), mitt: c.midY + 36 * s)
        case .skrivbord(let antal):
            Ton.mork.setFill()
            form.fill()
            if let antal {
                ritaText("\(antal)", 29 * s, 500, Ton.ljus, mitt: c.midY - 17 * s)
                ritaText("Skrivbordet", 12.5 * s, 500, Ton.ljus, mitt: c.midY + 10 * s)
                ritaText("objekt", 11 * s, 400, Ton.ljus.withAlphaComponent(0.75), mitt: c.midY + 27 * s)
            } else {
                ritaBild(NSWorkspace.shared.icon(for: .folder), 48 * s, mitt: c.midY - 13 * s)
                ritaText("Skrivbordet", 12.5 * s, 500, Ton.ljus, mitt: c.midY + 25 * s)
            }
        }
        if vald {
            Ton.ljus.setStroke()
            let ram = NSBezierPath(ovalIn: c.insetBy(dx: 1.5 * s, dy: 1.5 * s))
            ram.lineWidth = 3 * s
            ram.stroke()
        }
    }

    /// Korta namn står under ikonen. Långa får två rader, eller flyttas närmare mitten där cirkeln är bredare.
    private func ritaApp(_ post: Post, _ c: CGRect) {
        let font = Typsnitt.grotesk(12.5 * s, 500)
        func bredd(_ t: String) -> CGFloat { Typsnitt.text(t, font, Ton.ljus).size().width }
        if bredd(post.namn) <= 96 * s {
            ritaBild(Ikoner.bild(for: post), 60 * s, mitt: c.midY - 12 * s)
            ritaText(post.namn, 12.5 * s, 500, Ton.ljus, mitt: c.midY + 33 * s)
            return
        }
        ritaBild(Ikoner.bild(for: post), 50 * s, mitt: c.midY - 21 * s)
        let ord = post.namn.split(separator: " ").map(String.init)
        // Dela där raderna blir jämnast.
        let delat = (1..<max(ord.count, 1)).map { i in
            (ord[..<i].joined(separator: " "), ord[i...].joined(separator: " "))
        }.min { max(bredd($0.0), bredd($0.1)) < max(bredd($1.0), bredd($1.1)) }
        if let delat {
            ritaText(delat.0, 12 * s, 500, Ton.ljus, mitt: c.midY + 18 * s)
            ritaText(delat.1, 12 * s, 500, Ton.ljus, mitt: c.midY + 33 * s)
        } else {
            ritaText(post.namn, 12.5 * s, 500, Ton.ljus, mitt: c.midY + 20 * s)
        }
    }

    private func ring(_ yta: CGRect, _ del: CGFloat, _ farg: NSColor) {
        let bage = NSBezierPath()
        // Vyn är spegelvänd i höjdled, så ökande vinkel går medurs och -90 är rakt upp.
        bage.appendArc(withCenter: CGPoint(x: yta.midX, y: yta.midY), radius: yta.width / 2,
                       startAngle: -90, endAngle: -90 + 360 * min(del, 0.9999))
        bage.lineWidth = 6 * s
        bage.lineCapStyle = .round
        farg.setStroke()
        bage.stroke()
    }

    private func ritaBild(_ b: NSImage, _ sida: CGFloat, mitt: CGFloat) {
        bild(b, CGRect(x: bounds.midX - sida / 2, y: mitt - sida / 2, width: sida, height: sida))
    }

    private func bild(_ b: NSImage, _ yta: CGRect) {
        b.draw(in: yta, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true,
               hints: [.interpolation: NSImageInterpolation.high.rawValue])
    }

    /// En rad mitt i cirkeln. Bredden följer cirkeln på den höjden, så att texten aldrig går utanför.
    private func ritaText(_ s: String, _ storlek: CGFloat, _ vikt: CGFloat, _ farg: NSColor, mitt: CGFloat, sparr: CGFloat = 0) {
        let r = cirkel.width / 2 - 3.5 * self.s
        let avstand = abs(mitt - bounds.midY) + storlek * 0.4
        let halv = sqrt(max(r * r - avstand * avstand, 100))
        var rad = Typsnitt.text(s, Typsnitt.grotesk(storlek, vikt), farg, mitten: true, sparr: sparr)
        // Långa namn får mindre text innan de kortas.
        if rad.size().width > halv * 2 {
            let mindre = max(storlek * halv * 2 / rad.size().width, storlek * 0.74)
            rad = Typsnitt.text(s, Typsnitt.grotesk(mindre, vikt), farg, mitten: true, sparr: sparr)
        }
        let hojd = ceil(rad.size().height)
        rad.draw(with: CGRect(x: bounds.midX - halv, y: mitt - hojd / 2, width: halv * 2, height: hojd),
                 options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
    }

    // MARK: Mus

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }

    private func arInne(_ e: NSEvent) -> Bool {
        let p = convert(e.locationInWindow, from: nil)
        return hypot(p.x - bounds.midX, p.y - bounds.midY) <= cirkel.width / 2
    }

    override func mouseEntered(with e: NSEvent) { over = arInne(e) }
    override func mouseMoved(with e: NSEvent) { over = arInne(e) }
    override func mouseExited(with e: NSEvent) { over = false }
    override func mouseDown(with e: NSEvent) { nere = true; rorelse() }

    override func mouseUp(with e: NSEvent) {
        nere = false
        rorelse()
        if arInne(e) { klick?(e.modifierFlags) }
    }

    override func menu(for event: NSEvent) -> NSMenu? { meny?() }

    private func rorelse() {
        if innehall == .tomPlats { needsDisplay = true }
        guard let layer else { return }
        let skala: CGFloat = nere ? 0.96 : over ? 1.05 : 1
        // Lagrets ankare ligger i hörnet, så förstoringen utgår från mitten med två förflyttningar.
        var t = CATransform3DMakeTranslation(bounds.midX * (1 - skala), bounds.midY * (1 - skala), 0)
        t = CATransform3DScale(t, skala, skala, 1)
        let fjader = CASpringAnimation(keyPath: "transform")
        fjader.fromValue = layer.presentation()?.transform ?? layer.transform
        fjader.toValue = t
        fjader.damping = 18
        fjader.stiffness = 320
        fjader.duration = fjader.settlingDuration
        layer.transform = t
        if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { layer.add(fjader, forKey: "skala") }
    }

    // MARK: Släppa saker

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard slapp != nil else { return [] }
        over = true
        return .copy
    }

    override func draggingExited(_ sender: NSDraggingInfo?) { over = false }
    override func draggingEnded(_ sender: NSDraggingInfo) { over = false }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let saker = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self, NSImage.self, NSString.self]) ?? []
        guard let slapp, !saker.isEmpty else { return false }
        DispatchQueue.main.async { slapp(saker) }
        return true
    }
}
