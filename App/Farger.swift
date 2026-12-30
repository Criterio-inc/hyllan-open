import AppKit

/// Tegel, familjen för Criteros egna verktyg.
extension NSColor {
    static let tegel = NSColor(srgbRed: 0xA9 / 255, green: 0x52 / 255, blue: 0x3A / 255, alpha: 1)
    static let benvitt = NSColor(srgbRed: 0xF5 / 255, green: 0xF1 / 255, blue: 0xE6 / 255, alpha: 1)

    /// Husets gröna ur Criteros designsystem: #3d6e50 i ljust läge och #4a8a62 i mörkt.
    static let husgron = NSColor(name: nil) { utseende in
        utseende.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0x4A / 255, green: 0x8A / 255, blue: 0x62 / 255, alpha: 1)
            : NSColor(srgbRed: 0x3D / 255, green: 0x6E / 255, blue: 0x50 / 255, alpha: 1)
    }
}

/// Panelens färger. Varje färg har ett värde för ljust och ett för mörkt läge.
enum Farg {
    static let panel = par(rgb(0xFAF8F2), rgb(0x262220))
    static let kant = par(rgb(0x2B2724, 0.10), rgb(0xFFFFFF, 0.09))
    static let text = par(rgb(0x2B2724), rgb(0xF1ECE1))
    static let svag = par(rgb(0x7B736B), rgb(0xA69D92))
    static let blek = par(rgb(0x7B736B, 0.6), rgb(0xA69D92, 0.6))
    static let falt = par(rgb(0x2B2724, 0.06), rgb(0xFFFFFF, 0.07))
    static let vald = par(rgb(0xA9523A, 0.15), rgb(0xBE6448, 0.34))
    static let ring = par(rgb(0xA9523A, 0.60), rgb(0xD68064, 0.85))

    private static func par(_ ljus: NSColor, _ mork: NSColor) -> NSColor {
        NSColor(name: nil) { $0.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? mork : ljus }
    }

    private static func rgb(_ hex: UInt32, _ alfa: CGFloat = 1) -> NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: alfa)
    }
}
