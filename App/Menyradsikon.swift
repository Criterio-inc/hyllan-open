import AppKit

/// Appikonens motiv som mallbild för menyraden: två hyllplan med saker på.
enum Menyradsikon {
    static func bild() -> NSImage {
        let bild = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            NSColor.black.setStroke()
            NSColor.black.setFill()
            let plan = NSBezierPath()
            plan.lineWidth = 1.7
            plan.lineCapStyle = .round
            for y in [8.4, 15.6] as [CGFloat] {
                plan.move(to: CGPoint(x: 2.2, y: y))
                plan.line(to: CGPoint(x: 15.8, y: y))
            }
            plan.stroke()
            // Tre saker på övre planet, två på det nedre.
            let sida: CGFloat = 3.7
            for (x, y) in [(3.0, 3.4), (7.15, 3.4), (11.3, 3.4), (3.0, 10.6), (7.15, 10.6)] as [(CGFloat, CGFloat)] {
                NSBezierPath(roundedRect: CGRect(x: x, y: y, width: sida, height: sida), xRadius: 1, yRadius: 1).fill()
            }
            return true
        }
        bild.isTemplate = true
        bild.accessibilityDescription = "Hyllan"
        return bild
    }
}
