import Foundation

public enum Sokning {
    private static let neutral = Locale(identifier: "en_US")

    /// Gemener utan accenter, så att "vaxt" hittar "Växtbörsen".
    public static func nyckel(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: neutral)
            .lowercased()
            .trimmingCharacters(in: .whitespaces)
    }

    /// Hur väl frågan träffar namnet. Högre är bättre, nil är ingen träff.
    /// Början av namnet går före början av ett ord, som går före en träff mitt i.
    public static func poang(fraga: String, namn: String) -> Int? {
        let q = nyckel(fraga)
        guard !q.isEmpty else { return 0 }
        let n = nyckel(namn)
        if n.hasPrefix(q) { return 1000 - min(n.count, 200) }
        let ord = n.split(whereSeparator: { !$0.isLetter && !$0.isNumber })
        if let i = ord.firstIndex(where: { $0.hasPrefix(q) }) { return 800 - min(i, 50) }
        if let traff = n.range(of: q) {
            return 600 - min(n.distance(from: n.startIndex, to: traff.lowerBound), 200)
        }
        guard q.count >= 2 else { return nil }
        if String(ord.compactMap(\.first)).hasPrefix(q) { return 500 }
        if q.count >= 3, let spann = foljd(q, i: n), spann <= q.count + 3 { return 300 - spann }
        return nil
    }

    /// Frågans tecken i rätt ordning men med luckor. Svaret är hur långt de sträcker sig.
    private static func foljd(_ q: String, i n: String) -> Int? {
        var kvar = Substring(q)
        var forsta: Int?
        var sista = 0
        for (i, tecken) in n.enumerated() {
            guard let nasta = kvar.first else { break }
            if tecken == nasta {
                if forsta == nil { forsta = i }
                sista = i
                kvar = kvar.dropFirst()
            }
        }
        guard kvar.isEmpty, let forsta else { return nil }
        return sista - forsta + 1
    }
}
