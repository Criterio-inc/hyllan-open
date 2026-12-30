import Foundation

/// En mätning av ett abonnemang: hur stor del som är använd och när den gjordes.
public struct Matpunkt: Equatable, Sendable {
    public let anvant: Double
    public let tid: Date
    public init(anvant: Double, tid: Date) { self.anvant = anvant; self.tid = tid }
}

/// Läser det som CodexIsland och Codex redan har sparat på datorn. Inga nätanrop och inga inloggningar.
public enum Anvandning {
    /// CodexIslands historik är JSON: {"claude.weekly": [{"used": 0.1, "at": sekunder sedan 2001}], …}
    public static func tolka(_ data: Data) -> [String: [Matpunkt]] {
        struct Rad: Decodable { let used: Double; let at: Double }
        guard let allt = try? JSONDecoder().decode([String: [Rad]].self, from: data) else { return [:] }
        return allt.mapValues { rader in
            rader.map { Matpunkt(anvant: $0.used, tid: Date(timeIntervalSinceReferenceDate: $0.at)) }
                .sorted { $0.tid < $1.tid }
        }
    }

    /// När användningen senast föll tillbaka till nära noll. Då började en ny period.
    public static func senastNollstalld(_ punkter: [Matpunkt]) -> Date? {
        for (fore, efter) in zip(punkter, punkter.dropFirst()).reversed()
        where fore.anvant - efter.anvant >= 0.02 && efter.anvant <= 0.05 {
            return efter.tid
        }
        return nil
    }

    /// Nästa nollställning. Har den passerat utan att vi sett en ny period vet vi inte, och då blir svaret nil.
    public static func nasta(efter senaste: Date?, period: TimeInterval, nu: Date) -> Date? {
        guard let nasta = senaste?.addingTimeInterval(period), nasta > nu else { return nil }
        return nasta
    }

    /// Sista "resets_at" för huvudgränsen i en av Codex loggar.
    public static func codexNollstallning(iLogg text: String) -> Date? {
        guard let gransen = text.range(of: "\"rate_limits\":{", options: .backwards),
              let falt = text.range(of: "\"resets_at\":", range: gransen.upperBound..<text.endIndex) else { return nil }
        let siffror = text[falt.upperBound...].prefix { $0.isNumber }
        return Double(siffror).map { Date(timeIntervalSince1970: $0) }
    }
}

public enum Tidtext {
    private static let svenska = Locale(identifier: "sv_SE")

    /// "5 d 19 h", "3 h 12 min" eller "12 min".
    public static func langd(_ sekunder: TimeInterval) -> String {
        let minuter = max(0, Int(sekunder / 60))
        let (d, h, m) = (minuter / 1440, minuter / 60 % 24, minuter % 60)
        if d > 0 { return h > 0 ? "\(d) d \(h) h" : "\(d) d" }
        if h > 0 { return m > 0 ? "\(h) h \(m) min" : "\(h) h" }
        return "\(m) min"
    }

    /// "Onsdag 30 december"
    public static func dag(_ datum: Date, zon: TimeZone = .current) -> String {
        let f = DateFormatter()
        f.locale = svenska
        f.timeZone = zon
        f.dateFormat = "EEEE d MMMM"
        let s = f.string(from: datum)
        return s.prefix(1).uppercased() + s.dropFirst()
    }

    public static func klocka(_ datum: Date, zon: TimeZone = .current) -> String {
        let f = DateFormatter()
        f.locale = svenska
        f.timeZone = zon
        f.dateFormat = "HH.mm"
        return f.string(from: datum)
    }
}

public struct Mote: Equatable, Sendable {
    public let titel: String
    public let start: Date
    public let slut: Date
    public init(titel: String, start: Date, slut: Date) { self.titel = titel; self.start = start; self.slut = slut }

    /// Raden under dagens datum. Ett möte som börjar inom en kvart går före det som pågår.
    public static func rad(_ moten: [Mote], nu: Date, zon: TimeZone = .current) -> String {
        let kommande = moten.filter { $0.start > nu }.min { $0.start < $1.start }
        let pagar = moten.filter { $0.start <= nu && $0.slut > nu }.min { $0.slut < $1.slut }
        if let k = kommande, pagar == nil || k.start.timeIntervalSince(nu) <= 15 * 60 {
            // Avrundas uppåt, så att 09.03.20 till 10.00 blir 57 minuter och inte 56.
            let minuter = (k.start.timeIntervalSince(nu) / 60).rounded(.up)
            return "\(Tidtext.klocka(k.start, zon: zon)) \(k.titel), om \(Tidtext.langd(minuter * 60))"
        }
        if let p = pagar { return "\(p.titel), till \(Tidtext.klocka(p.slut, zon: zon))" }
        return "Inga fler möten i dag"
    }
}
