import Foundation

public enum Uppstallning {
    /// Grupperna i önskad ordning. De som inte nämns kommer efteråt i bokstavsordning.
    public static func ordna(_ grupper: [Grupp], onskad: [String]) -> [Grupp] {
        let nycklar = onskad.map(Sokning.nyckel)
        func plats(_ g: Grupp) -> Int { nycklar.firstIndex(of: Sokning.nyckel(g.namn)) ?? Int.max }
        return grupper.sorted { a, b in
            let (pa, pb) = (plats(a), plats(b))
            return pa != pb ? pa < pb : Namn.kommerFore(a.namn, b.namn)
        }
    }

    /// En spalt per grupp. En grupp med fler rader än som får plats fortsätter i nästa spalt.
    public static func spalter(_ grupper: [Grupp], maxRader: Int) -> [Spalt] {
        let tak = max(maxRader, 1)
        var ut: [Spalt] = []
        for g in grupper {
            if g.poster.count <= tak {
                ut.append(Spalt(rubrik: g.namn, antal: g.poster.count, poster: g.poster))
                continue
            }
            var start = 0
            while start < g.poster.count {
                let slut = min(start + tak, g.poster.count)
                ut.append(Spalt(rubrik: g.namn, antal: g.poster.count,
                                poster: Array(g.poster[start..<slut]), fortsattning: start > 0))
                start = slut
            }
        }
        return ut
    }

    /// Bara det som träffar frågan. Spalterna står kvar på sina platser, även de som blir tomma.
    /// `basta` är den bästa träffen, eller den första posten när frågan är tom.
    public static func filtrera(_ spalter: [Spalt], fraga: String) -> (spalter: [Spalt], basta: Post?) {
        guard !Sokning.nyckel(fraga).isEmpty else {
            return (spalter, spalter.first { !$0.poster.isEmpty }?.poster.first)
        }
        var basta: (post: Post, poang: Int)?
        let ut = spalter.map { spalt -> Spalt in
            var kvar = spalt
            kvar.poster = spalt.poster.filter { post in
                guard let poang = Sokning.poang(fraga: fraga, namn: post.namn) else { return false }
                if poang > (basta?.poang ?? Int.min) { basta = (post, poang) }
                return true
            }
            return kvar
        }
        return (ut, basta?.post)
    }
}
