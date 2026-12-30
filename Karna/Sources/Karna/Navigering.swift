import Foundation

/// En plats i panelen: vilken spalt och vilken rad i den.
public struct Plats: Equatable, Sendable {
    public var spalt: Int
    public var rad: Int

    public init(spalt: Int, rad: Int) {
        self.spalt = spalt
        self.rad = rad
    }
}

public enum Steg: Sendable {
    case upp, ner, vanster, hoger, nastaSpalt, forraSpalt
}

/// Flyttar markeringen med tangenterna. `rader` är antalet rader i varje spalt.
public enum Navigering {
    public static func forsta(rader: [Int]) -> Plats? {
        rader.firstIndex { $0 > 0 }.map { Plats(spalt: $0, rad: 0) }
    }

    public static func flytta(_ plats: Plats?, _ steg: Steg, rader: [Int]) -> Plats? {
        guard let start = forsta(rader: rader) else { return nil }
        guard let p = plats, rader.indices.contains(p.spalt), p.rad >= 0, p.rad < rader[p.spalt] else { return start }
        switch steg {
        case .ner:
            // Sista raden fortsätter överst i nästa spalt, så att pil ner går igenom allt.
            if p.rad + 1 < rader[p.spalt] { return Plats(spalt: p.spalt, rad: p.rad + 1) }
            guard let s = granne(till: p.spalt, steg: 1, rader: rader) else { return Plats(spalt: p.spalt, rad: 0) }
            return Plats(spalt: s, rad: 0)
        case .upp:
            if p.rad > 0 { return Plats(spalt: p.spalt, rad: p.rad - 1) }
            guard let s = granne(till: p.spalt, steg: -1, rader: rader) else {
                return Plats(spalt: p.spalt, rad: rader[p.spalt] - 1)
            }
            return Plats(spalt: s, rad: rader[s] - 1)
        case .hoger, .vanster:
            guard let s = granne(till: p.spalt, steg: steg == .hoger ? 1 : -1, rader: rader) else { return p }
            return Plats(spalt: s, rad: min(p.rad, rader[s] - 1))
        case .nastaSpalt, .forraSpalt:
            guard let s = granne(till: p.spalt, steg: steg == .nastaSpalt ? 1 : -1, rader: rader) else { return p }
            return Plats(spalt: s, rad: 0)
        }
    }

    /// Närmaste spalt med något i, åt ena hållet och runt hörnet.
    private static func granne(till fran: Int, steg: Int, rader: [Int]) -> Int? {
        let n = rader.count
        guard n > 1 else { return nil }
        for k in 1..<n {
            let i = ((fran + steg * k) % n + n) % n
            if rader[i] > 0 { return i }
        }
        return nil
    }
}
