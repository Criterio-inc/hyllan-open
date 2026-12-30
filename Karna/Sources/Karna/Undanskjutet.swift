import CoreGraphics

/// Avgör om macOS visar skrivbordet, utifrån var fönstren ligger. Y räknas uppifrån och ned.
public enum Undanskjutet {
    /// När skrivbordet visas skjuts fönstren åt sidan tills bara en smal remsa syns på skärmen.
    public static func visas(fonster: [CGRect], skarmar: [CGRect]) -> Bool {
        guard !fonster.isEmpty else { return false }
        let remsor = fonster.filter { f in
            skarmar.contains { s in
                let synligt = s.intersection(f)
                return !synligt.isEmpty && min(synligt.width, synligt.height) <= 20
            }
        }
        return remsor.count * 2 >= fonster.count
    }

    /// Sant när minst hälften av fönstren har lämnat platsen de sköts undan till. Stängda fönster räknas inte.
    public static func harKommitTillbaka(undan: [Int: CGRect], nu: [Int: CGRect]) -> Bool {
        let kvar = undan.filter { nu[$0.key] != nil }
        guard !kvar.isEmpty else { return false }
        let flyttade = kvar.filter { id, r in
            let n = nu[id]!
            return abs(n.minX - r.minX) > 3 || abs(n.minY - r.minY) > 3
        }
        return flyttade.count * 2 >= kvar.count
    }
}
