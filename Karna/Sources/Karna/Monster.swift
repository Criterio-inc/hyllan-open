import CoreGraphics
import Foundation

/// En ruta i mönstret.
public struct Ruta: Hashable, Sendable {
    public var kol: Int
    public var rad: Int
    public init(_ kol: Int, _ rad: Int) { self.kol = kol; self.rad = rad }
}

/// Formen i en ruta som bara är mönster.
public enum Form: Sendable { case hel, staende, liggande }

/// Rutnätet på en skärm. Y räknas uppifrån och ned.
/// Innehållet ligger i ett block om 9 × 5 rutor mitt på skärmen, resten är mönster.
public struct Rutnat: Equatable, Sendable {
    public static let blockbredd = 9
    public static let blockhojd = 5
    public static let storstaCell: CGFloat = 176

    public let cell: CGFloat
    public let kolumner: Int
    public let rader: Int
    public let origo: CGPoint
    /// Blockets övre vänstra ruta.
    public let block: Ruta

    /// `topp` är menyradens höjd och `botten` det som Dock tar längst ned.
    public init(storlek: CGSize, topp: CGFloat = 0, botten: CGFloat = 0) {
        let hojd = max(storlek.height - topp, 1)
        // Blocket ska alltid få plats ovanför Dock.
        let cell = max(40, min(storlek.width / 10.5, hojd / 6.3, (hojd - botten) / 5.4, Rutnat.storstaCell).rounded(.down))
        // Lika många rutor på var sida om blocket, så att det hamnar mitt på skärmen.
        var kolumner = max(Rutnat.blockbredd, Int((storlek.width - 0.6 * cell) / cell))
        if (kolumner - Rutnat.blockbredd) % 2 != 0 { kolumner -= 1 }
        let rader = max(Rutnat.blockhojd, Int((hojd - 0.2 * cell) / cell))
        self.cell = cell
        self.kolumner = kolumner
        self.rader = rader
        // Mitt i höjdled, men högre upp om Dock annars skulle täcka blocket.
        let blockrad = (rader - Rutnat.blockhojd) / 2
        let mitt = topp + (hojd - CGFloat(rader) * cell) / 2
        let hogst = storlek.height - botten - CGFloat(blockrad + Rutnat.blockhojd) * cell
        origo = CGPoint(x: ((storlek.width - CGFloat(kolumner) * cell) / 2).rounded(), y: min(mitt, hogst).rounded())
        block = Ruta((kolumner - Rutnat.blockbredd) / 2, blockrad)
    }

    public func ram(_ r: Ruta) -> CGRect {
        CGRect(x: origo.x + CGFloat(r.kol) * cell, y: origo.y + CGFloat(r.rad) * cell, width: cell, height: cell)
    }

    private func iBlocket(_ kol: Int, _ rad: Int) -> Ruta { Ruta(block.kol + kol, block.rad + rad) }

    // MARK: Platserna i blocket

    public static let antalFavoriter = 10
    public static let favoritkolumner = 5
    public static let listkolumner = 6
    public static let listplatser = 24

    public var rubrikrutor: [Ruta] { (0..<5).map { iBlocket($0, 0) } }
    public var matare: [Ruta] { (6..<9).map { iBlocket($0, 0) } }
    public var favoriter: [Ruta] { (0..<10).map { iBlocket($0 % 5, 2 + $0 / 5) } }
    /// De fyra första mapparna bildar en fyrkant. Fler mappar läggs runt om.
    public var mappar: [Ruta] {
        [(6, 2), (7, 2), (6, 3), (7, 3), (6, 1), (7, 1), (8, 1), (6, 4), (7, 4), (8, 4)].map { iBlocket($0.0, $0.1) }
    }
    public var gomman: Ruta { iBlocket(8, 2) }
    public var skrivbord: Ruta { iBlocket(8, 3) }
    /// En öppnad mapp eller en sökning tar de sex vänstra kolumnerna under rubriken.
    public var lista: [Ruta] { (0..<Rutnat.listplatser).map { iBlocket($0 % 6, 1 + $0 / 6) } }

    // MARK: Mönstret

    private static let former: [[Character]] = ["vvFhhvvhh", "FvvFhFFvh", "FvvFvhhvh", "vhhFFhhFh",
                                                "vvvvFhvvh", "hvhFhhFhh", "vFhvhFvhv", "FhvvFhhvF"].map(Array.init)

    public func form(_ r: Ruta) -> Form {
        func rest(_ a: Int, _ n: Int) -> Int { ((a % n) + n) % n }
        switch Rutnat.former[rest(r.rad - block.rad, 8)][rest(r.kol - block.kol, 9)] {
        case "F": return .hel
        case "v": return .staende
        default: return .liggande
        }
    }

    /// Hur ljus rutan är, från 0 överst till 1 nederst, och en liten egen skiftning mellan 0 och 0,8.
    public func ton(_ r: Ruta) -> (hojd: CGFloat, skiftning: CGFloat) {
        let k = (((r.kol - block.kol) * 7 + (r.rad - block.rad) * 3) % 5 + 5) % 5
        return ((CGFloat(r.rad) + 0.5) / CGFloat(rader), CGFloat(k) / 5)
    }
}

public enum Traffar {
    /// De bästa träffarna först. Samma namn visas bara en gång.
    public static func basta(_ fraga: String, bland poster: [Post], max antal: Int) -> [Post] {
        var sedda = Set<String>()
        return poster
            .compactMap { p in Sokning.poang(fraga: fraga, namn: p.namn).map { (p, $0) } }
            .sorted { $0.1 != $1.1 ? $0.1 > $1.1 : Namn.kommerFore($0.0.namn, $1.0.namn) }
            .filter { sedda.insert(Sokning.nyckel($0.0.namn)).inserted }
            .prefix(antal).map(\.0)
    }

    /// Piltangenterna i ett rutnät där sista raden kan vara kortare.
    public static func flytta(_ i: Int?, _ steg: Steg, antal: Int, kolumner: Int) -> Int? {
        guard antal > 0 else { return nil }
        guard let i, (0..<antal).contains(i) else { return 0 }
        let nytt: Int
        switch steg {
        case .hoger, .nastaSpalt: nytt = i + 1
        case .vanster, .forraSpalt: nytt = i - 1
        case .ner: nytt = i + kolumner
        case .upp: nytt = i - kolumner
        }
        return (0..<antal).contains(nytt) ? nytt : i
    }
}
