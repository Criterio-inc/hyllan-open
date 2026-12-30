import XCTest
@testable import Karna

final class MonsterTests: XCTestCase {
    private let skarmar: [(CGSize, CGFloat, CGFloat)] = [
        (CGSize(width: 1512, height: 982), 38, 75), (CGSize(width: 1800, height: 1169), 38, 75),
        (CGSize(width: 3440, height: 1440), 30, 80), (CGSize(width: 1147, height: 745), 38, 60),
        (CGSize(width: 1920, height: 1080), 25, 0),
    ]

    func testBlocketFarPlatsMellanMenyradOchDock() {
        for (s, topp, botten) in skarmar {
            let n = Rutnat(storlek: s, topp: topp, botten: botten)
            for r in n.rubrikrutor + n.matare + n.favoriter + n.mappar + n.lista + [n.gomman, n.skrivbord] {
                let ram = n.ram(r)
                XCTAssertGreaterThanOrEqual(ram.minX, 0, "\(s)")
                XCTAssertLessThanOrEqual(ram.maxX, s.width, "\(s)")
                XCTAssertGreaterThanOrEqual(ram.minY, topp, "\(s)")
                XCTAssertLessThanOrEqual(ram.maxY, s.height - botten + 0.5, "\(s)")
            }
            let v = n.ram(n.block).minX, h = s.width - n.ram(Ruta(n.block.kol + 8, 0)).maxX
            XCTAssertEqual(v, h, accuracy: 1.5, "blocket ska stå mitt på \(s)")
        }
    }

    func testPlatsernaKrockarInte() {
        let n = Rutnat(storlek: CGSize(width: 1512, height: 982), topp: 38)
        let hem = n.rubrikrutor + n.matare + n.favoriter + n.mappar + [n.gomman, n.skrivbord]
        XCTAssertEqual(Set(hem).count, hem.count)
        let mapp = n.rubrikrutor + n.matare + n.lista + n.mappar + [n.gomman, n.skrivbord]
        XCTAssertEqual(Set(mapp).count, mapp.count)
        XCTAssertEqual(n.kolumner, 9)
        XCTAssertEqual(n.rader, 6)
    }

    func testTraffarOchPilar() {
        let p = ["Cold Tide", "Claude", "Kalkyl", "Chatt Backup", "Claude"].enumerated()
            .map { Post(namn: $1, fil: "/\($0)") }
        XCTAssertEqual(Traffar.basta("cl", bland: p, max: 9).map(\.namn), ["Claude"])
        XCTAssertEqual(Traffar.basta("k", bland: p, max: 9).first?.namn, "Kalkyl")
        XCTAssertEqual(Traffar.basta("c", bland: p, max: 2).count, 2)
        XCTAssertEqual(Traffar.flytta(nil, .ner, antal: 8, kolumner: 6), 0)
        XCTAssertEqual(Traffar.flytta(1, .ner, antal: 8, kolumner: 6), 7)
        XCTAssertEqual(Traffar.flytta(4, .ner, antal: 8, kolumner: 6), 4)
        XCTAssertNil(Traffar.flytta(0, .ner, antal: 0, kolumner: 6))
    }

    func testAnvandning() {
        let json = Data(#"{"claude.weekly":[{"used":0.29,"at":100},{"used":0,"at":400},{"used":0.1,"at":700}],"x":[]}"#.utf8)
        let h = Anvandning.tolka(json)
        XCTAssertEqual(h["claude.weekly"]?.last?.anvant, 0.1)
        let noll = Anvandning.senastNollstalld(h["claude.weekly"]!)
        XCTAssertEqual(noll, Date(timeIntervalSinceReferenceDate: 400))
        let nu = Date(timeIntervalSinceReferenceDate: 1000)
        XCTAssertEqual(Anvandning.nasta(efter: noll, period: 700, nu: nu), Date(timeIntervalSinceReferenceDate: 1100))
        XCTAssertNil(Anvandning.nasta(efter: noll, period: 500, nu: nu))
        XCTAssertNil(Anvandning.nasta(efter: nil, period: 500, nu: nu))
        XCTAssertTrue(Anvandning.tolka(Data("skräp".utf8)).isEmpty)
        XCTAssertNil(Anvandning.senastNollstalld([]))
    }

    func testCodexLogg() {
        let rad = #"{"rate_limits":{"limit_id":"codex","primary":{"used_percent":61.0,"resets_at":111},"secondary":null}}"#
        let sista = rad.replacingOccurrences(of: "111", with: "1799739265")
        XCTAssertEqual(Anvandning.codexNollstallning(iLogg: rad + "\n" + sista), Date(timeIntervalSince1970: 1_799_739_265))
        XCTAssertNil(Anvandning.codexNollstallning(iLogg: "{}"))
    }

    func testTexter() {
        XCTAssertEqual(Tidtext.langd(5 * 86400 + 19 * 3600 + 120), "5 d 19 h")
        XCTAssertEqual(Tidtext.langd(3 * 3600 + 12 * 60), "3 h 12 min")
        XCTAssertEqual(Tidtext.langd(59), "0 min")
        let utc = TimeZone(identifier: "UTC")!
        let nu = Date(timeIntervalSince1970: 1_798_621_400) // 2026-12-30 09:03:20 UTC
        XCTAssertEqual(Tidtext.dag(nu, zon: utc), "Onsdag 30 december")
        let tio = nu.addingTimeInterval(56 * 60 + 40)
        let m = Mote(titel: "Styrgrupp", start: tio, slut: tio.addingTimeInterval(3600))
        XCTAssertEqual(Mote.rad([m], nu: nu, zon: utc), "10.00 Styrgrupp, om 57 min")
        XCTAssertEqual(Mote.rad([m], nu: tio.addingTimeInterval(60), zon: utc), "Styrgrupp, till 11.00")
        XCTAssertEqual(Mote.rad([], nu: nu, zon: utc), "Inga fler möten i dag")
    }

    func testUndanskjutnaFonster() {
        let skarmar = [CGRect(x: 0, y: 0, width: 3440, height: 1440), CGRect(x: -1512, y: 0, width: 1512, height: 982)]
        // Uppmätta lägen före och efter att macOS visar skrivbordet.
        let fore = [1: CGRect(x: 1226, y: 30, width: 767, height: 895), 2: CGRect(x: 2092, y: 42, width: 1322, height: 1299),
                    3: CGRect(x: -727, y: 41, width: 719, height: 933), 4: CGRect(x: 326, y: 421, width: 560, height: 540)]
        let undan = [1: CGRect(x: 1826, y: 1428, width: 767, height: 895), 2: CGRect(x: 3428, y: 42, width: 1322, height: 1299),
                     3: CGRect(x: -12, y: 45, width: 719, height: 933), 4: CGRect(x: -867, y: 433, width: 560, height: 540)]
        XCTAssertFalse(Undanskjutet.visas(fonster: Array(fore.values), skarmar: skarmar))
        XCTAssertTrue(Undanskjutet.visas(fonster: Array(undan.values), skarmar: skarmar))
        XCTAssertFalse(Undanskjutet.visas(fonster: [], skarmar: skarmar))
        XCTAssertTrue(Undanskjutet.harKommitTillbaka(undan: undan, nu: fore))
        XCTAssertFalse(Undanskjutet.harKommitTillbaka(undan: undan, nu: undan))
        XCTAssertFalse(Undanskjutet.harKommitTillbaka(undan: undan, nu: [1: undan[1]!, 9: fore[2]!]))
        XCTAssertFalse(Undanskjutet.harKommitTillbaka(undan: undan, nu: [:]))
    }
}
