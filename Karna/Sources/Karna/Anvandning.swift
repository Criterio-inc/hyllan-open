import Foundation

/// En mätning av ett abonnemang: hur stor del som är använd, när den gjordes och när gränsen nollställs.
public struct Matpunkt: Equatable, Codable, Sendable {
    public let anvant: Double
    public let tid: Date
    public let nollstalls: Date?
    public init(anvant: Double, tid: Date, nollstalls: Date?) {
        self.anvant = anvant; self.tid = tid; self.nollstalls = nollstalls
    }
}

/// Tolkar svaren från Claude Code och Codex.
public enum Anvandning {
    /// Raden för veckan i svaret på /usage:
    /// "Current week (all models): 13% used · resets Jan 5, 2027 at 5am (Europe/Stockholm)"
    public static func claude(iSvar text: String, nu: Date) -> Matpunkt? {
        let monster = #/Current week \(all models\):\s*(\d+(?:\.\d+)?)% used(?:[^\n]*?resets ([^\n(]+?)\s*\(([^)\n]+)\))?/#
        guard let traff = text.firstMatch(of: monster), let procent = Double(traff.1) else { return nil }
        let nollstalls = traff.2.flatMap { tid in
            traff.3.flatMap { TimeZone(identifier: String($0)) }.flatMap { klockslag(String(tid), zon: $0, nu: nu) }
        }
        return Matpunkt(anvant: procent / 100, tid: nu, nollstalls: nollstalls)
    }

    /// "Jan 5, 2027 at 5am", "Jan 5 at 5:30am" eller bara "5am". Saknas året eller dagen gäller nästa gång.
    static func klockslag(_ text: String, zon: TimeZone, nu: Date) -> Date? {
        var kalender = Calendar(identifier: .gregorian)
        kalender.timeZone = zon
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = kalender
        f.timeZone = zon
        f.defaultDate = kalender.startOfDay(for: nu)
        let former: [(String, Calendar.Component?)] = [
            ("MMM d, yyyy 'at' h:mma", nil), ("MMM d, yyyy 'at' ha", nil),
            ("MMM d 'at' h:mma", .year), ("MMM d 'at' ha", .year), ("h:mma", .day), ("ha", .day),
        ]
        for (form, steg) in former {
            f.dateFormat = form
            guard let d = f.date(from: text) else { continue }
            return d < nu ? steg.flatMap { kalender.date(byAdding: $0, value: 1, to: d) } ?? d : d
        }
        return nil
    }

    /// Svaret på account/rateLimits/read från Codex, en rad JSON per meddelande. Den längsta gränsen gäller.
    public static func codex(iSvar text: String, nu: Date) -> Matpunkt? {
        struct Grans: Decodable { let usedPercent: Double; let windowDurationMins: Double?; let resetsAt: Double? }
        struct Granser: Decodable { let primary: Grans?; let secondary: Grans? }
        struct Resultat: Decodable { let rateLimits: Granser }
        struct Svar: Decodable { let id: Int; let result: Resultat }
        for rad in text.split(separator: "\n") {
            guard let svar = try? JSONDecoder().decode(Svar.self, from: Data(rad.utf8)), svar.id == 2 else { continue }
            let granser = [svar.result.rateLimits.primary, svar.result.rateLimits.secondary].compactMap { $0 }
            guard let g = granser.max(by: { $0.windowDurationMins ?? 0 < $1.windowDurationMins ?? 0 }) else { return nil }
            return Matpunkt(anvant: g.usedPercent / 100, tid: nu, nollstalls: g.resetsAt.map { Date(timeIntervalSince1970: $0) })
        }
        return nil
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
