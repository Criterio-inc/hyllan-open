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

    private func tid(_ iso: String) -> Date { ISO8601DateFormatter().date(from: iso)! }

    func testClaudeSvar() {
        let nu = tid("2026-12-30T14:00:00Z")
        let svar = """
        You are currently using your subscription to power your Claude Code usage

        Current session: 4% used · resets 6:59pm (Europe/Stockholm)
        Current week (all models): 13% used · resets Jan 5, 2027 at 5am (Europe/Stockholm)
        Current week (Fable): 0% used · resets Jan 5, 2027 at 5am (Europe/Stockholm)
        """
        XCTAssertEqual(Anvandning.claude(iSvar: svar, nu: nu),
                       Matpunkt(anvant: 0.13, tid: nu, nollstalls: tid("2027-01-05T04:00:00Z")))
        // Utan nollställning, och med en form vi inte känner igen, gäller siffran ändå.
        XCTAssertEqual(Anvandning.claude(iSvar: "Current week (all models): 0% used", nu: nu),
                       Matpunkt(anvant: 0, tid: nu, nollstalls: nil))
        XCTAssertEqual(Anvandning.claude(iSvar: "Current week (all models): 7% used · resets soon (Europe/Stockholm)", nu: nu),
                       Matpunkt(anvant: 0.07, tid: nu, nollstalls: nil))
        XCTAssertNil(Anvandning.claude(iSvar: "Not logged in · Please run /login", nu: nu))
        XCTAssertNil(Anvandning.claude(iSvar: "", nu: nu))
    }

    func testKlockslag() {
        let nu = tid("2026-12-30T14:00:00Z"), zon = TimeZone(identifier: "Europe/Stockholm")!
        XCTAssertEqual(Anvandning.klockslag("Jan 5 at 5:30am", zon: zon, nu: nu), tid("2027-01-05T04:30:00Z"))
        XCTAssertEqual(Anvandning.klockslag("Dec 31 at 12pm", zon: zon, nu: nu), tid("2026-12-31T11:00:00Z"))
        XCTAssertEqual(Anvandning.klockslag("6:59pm", zon: zon, nu: nu), tid("2026-12-30T17:59:00Z"))
        XCTAssertEqual(Anvandning.klockslag("5am", zon: zon, nu: nu), tid("2026-12-31T04:00:00Z"))
    }

    func testCodexSvar() {
        let nu = tid("2026-12-30T14:00:00Z")
        let start = #"{"id":1,"result":{"userAgent":"hyllan"}}"# + "\n" + #"{"method":"skills/changed","params":{}}"# + "\n"
        let manad = #"{"usedPercent":80,"windowDurationMins":43200,"resetsAt":1799739266}"#
        let kort = #"{"usedPercent":3,"windowDurationMins":300,"resetsAt":1798650000}"#
        let ratt = Matpunkt(anvant: 0.8, tid: nu, nollstalls: Date(timeIntervalSince1970: 1_799_739_266))
        XCTAssertEqual(Anvandning.codex(iSvar: start + #"{"id":2,"result":{"rateLimits":{"primary":\#(manad),"secondary":null}}}"#, nu: nu), ratt)
        XCTAssertEqual(Anvandning.codex(iSvar: #"{"id":2,"result":{"rateLimits":{"primary":\#(kort),"secondary":\#(manad)}}}"#, nu: nu), ratt)
        XCTAssertNil(Anvandning.codex(iSvar: #"{"id":2,"error":{"code":-32600,"message":"not logged in"}}"#, nu: nu))
        XCTAssertNil(Anvandning.codex(iSvar: start, nu: nu))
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
}
