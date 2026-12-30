import XCTest
@testable import Karna

private func poster(_ namn: String...) -> [Post] {
    namn.map { Post(namn: $0, fil: "/tmp/\($0)") }
}

final class NamnTests: XCTestCase {
    func testTarBortAppOchAlias() {
        XCTAssertEqual(Namn.visning(avFilnamn: "Sparkboard.app"), "Sparkboard")
        XCTAssertEqual(Namn.visning(avFilnamn: "Min Backup alias"), "Min Backup")
        XCTAssertEqual(Namn.visning(avFilnamn: "Glimt.app alias"), "Glimt.app")
        XCTAssertEqual(Namn.visning(avFilnamn: "AI-utbildning | Bilder"), "AI-utbildning | Bilder")
    }

    func testEttNamnSomBaraArAliasStarKvar() {
        XCTAssertEqual(Namn.visning(avFilnamn: " alias"), "alias")
    }

    func testSammansattaTeckenBlirEttTecken() {
        let uppdelat = "Va\u{308}xtbo\u{308}rsen"
        XCTAssertEqual(Namn.visning(avFilnamn: uppdelat), "Växtbörsen")
        XCTAssertEqual(Namn.visning(avFilnamn: uppdelat).count, 10)
    }

    func testSvenskOrdning() {
        let sorterat = ["Östen", "Zebra", "Åke", "anbud", "Ärlig", "App 10", "App 2"].sorted(by: Namn.kommerFore)
        XCTAssertEqual(sorterat, ["anbud", "App 2", "App 10", "Zebra", "Åke", "Ärlig", "Östen"])
    }
}

final class SokningTests: XCTestCase {
    func testTomFragaTrafferAllt() {
        XCTAssertEqual(Sokning.poang(fraga: "", namn: "Infofilm"), 0)
        XCTAssertEqual(Sokning.poang(fraga: "   ", namn: "Infofilm"), 0)
    }

    func testUtanPrickarOchVersaler() {
        XCTAssertNotNil(Sokning.poang(fraga: "vaxt", namn: "Växtbörsen"))
        XCTAssertNotNil(Sokning.poang(fraga: "VÄXT", namn: "Växtbörsen"))
        XCTAssertNotNil(Sokning.poang(fraga: "forandring", namn: "Förändringskompassen"))
    }

    func testBorjanGarForeOrdSomGarForeMitten() throws {
        let borjan = try XCTUnwrap(Sokning.poang(fraga: "kl", namn: "Klang.ai"))
        let ord = try XCTUnwrap(Sokning.poang(fraga: "kl", namn: "Critero Klassare"))
        let mitten = try XCTUnwrap(Sokning.poang(fraga: "la", namn: "Critero Klassare"))
        XCTAssertGreaterThan(borjan, ord)
        XCTAssertGreaterThan(ord, mitten)
    }

    func testKortareNamnVinnerVidSammaBorjan() throws {
        let kort = try XCTUnwrap(Sokning.poang(fraga: "critero k", namn: "Critero Klassare"))
        let lang = try XCTUnwrap(Sokning.poang(fraga: "critero k", namn: "Critero Klassare Demo"))
        XCTAssertGreaterThan(kort, lang)
    }

    func testInitialer() {
        XCTAssertEqual(Sokning.poang(fraga: "ck", namn: "Critero Klassare"), 500)
        XCTAssertEqual(Sokning.poang(fraga: "pc", namn: "Photo Converter"), 500)
    }

    func testTeckenMedLuckor() {
        XCTAssertNotNil(Sokning.poang(fraga: "sldst", namn: "SlideStage"))
        XCTAssertNil(Sokning.poang(fraga: "xyz", namn: "SlideStage"))
        XCTAssertNil(Sokning.poang(fraga: "cup", namn: "Civila Uppdrag"), "för långt mellan tecknen")
    }

    func testEnBokstavKraverBorjanAvOrdEllerTraffIText() {
        XCTAssertNotNil(Sokning.poang(fraga: "q", namn: "Quake 3"))
        XCTAssertNil(Sokning.poang(fraga: "q", namn: "Infofilm"))
    }
}

final class UppstallningTests: XCTestCase {
    private let grupper = [
        Grupp(namn: "Bilder", poster: poster("Intranät")),
        Grupp(namn: "Egna verktyg", poster: poster("Kassabok", "Infofilm", "SlideStage")),
        Grupp(namn: "Kontor", poster: poster("Sparkboard", "Växtbörsen")),
        Grupp(namn: "Arkiv", poster: []),
    ]

    func testOnskadOrdningForstSedanBokstavsordning() {
        let ordnade = Uppstallning.ordna(grupper, onskad: ["egna verktyg", "Kontor", "Finns inte"])
        XCTAssertEqual(ordnade.map(\.namn), ["Egna verktyg", "Kontor", "Arkiv", "Bilder"])
    }

    func testEnSpaltPerGrupp() {
        let spalter = Uppstallning.spalter(grupper, maxRader: 10)
        XCTAssertEqual(spalter.map(\.rubrik), ["Bilder", "Egna verktyg", "Kontor", "Arkiv"])
        XCTAssertEqual(spalter.map(\.antal), [1, 3, 2, 0])
        XCTAssertFalse(spalter.contains { $0.fortsattning })
    }

    func testLangGruppFortsatterINastaSpalt() {
        let spalter = Uppstallning.spalter([grupper[1]], maxRader: 2)
        XCTAssertEqual(spalter.map { $0.poster.map(\.namn) }, [["Kassabok", "Infofilm"], ["SlideStage"]])
        XCTAssertEqual(spalter.map(\.fortsattning), [false, true])
        XCTAssertEqual(spalter.map(\.antal), [3, 3])
    }

    func testFiltreraBehallerSpalternaOchValjerBastaTraffen() {
        let spalter = Uppstallning.spalter(grupper, maxRader: 10)
        let (kvar, basta) = Uppstallning.filtrera(spalter, fraga: "s")
        XCTAssertEqual(kvar.count, spalter.count)
        XCTAssertEqual(kvar.map { $0.poster.map(\.namn) }, [[], ["Kassabok", "SlideStage"], ["Sparkboard", "Växtbörsen"], []])
        XCTAssertEqual(basta?.namn, "SlideStage")
    }

    func testTomFragaGerForstaPosten() {
        let spalter = Uppstallning.spalter(Uppstallning.ordna(grupper, onskad: ["Arkiv"]), maxRader: 10)
        let (kvar, basta) = Uppstallning.filtrera(spalter, fraga: "")
        XCTAssertEqual(kvar, spalter)
        XCTAssertEqual(basta?.namn, "Intranät")
    }

    func testIngenTraff() {
        let (kvar, basta) = Uppstallning.filtrera(Uppstallning.spalter(grupper, maxRader: 10), fraga: "qqq")
        XCTAssertTrue(kvar.allSatisfy { $0.poster.isEmpty })
        XCTAssertNil(basta)
    }
}

final class NavigeringTests: XCTestCase {
    private let rader = [3, 0, 2, 1]

    func testForstaHopparOverTommaSpalter() {
        XCTAssertEqual(Navigering.forsta(rader: [0, 0, 2]), Plats(spalt: 2, rad: 0))
        XCTAssertNil(Navigering.forsta(rader: [0, 0]))
        XCTAssertNil(Navigering.forsta(rader: []))
    }

    func testNerGarIgenomAlltOchRuntHornet() {
        var p: Plats? = Plats(spalt: 0, rad: 0)
        var besokta: [Plats] = []
        for _ in 0..<6 {
            p = Navigering.flytta(p, .ner, rader: rader)
            besokta.append(p!)
        }
        XCTAssertEqual(besokta, [
            Plats(spalt: 0, rad: 1), Plats(spalt: 0, rad: 2), Plats(spalt: 2, rad: 0),
            Plats(spalt: 2, rad: 1), Plats(spalt: 3, rad: 0), Plats(spalt: 0, rad: 0),
        ])
    }

    func testUppFranOverstaRadenGarTillForraSpaltensSista() {
        XCTAssertEqual(Navigering.flytta(Plats(spalt: 2, rad: 0), .upp, rader: rader), Plats(spalt: 0, rad: 2))
        XCTAssertEqual(Navigering.flytta(Plats(spalt: 0, rad: 0), .upp, rader: rader), Plats(spalt: 3, rad: 0))
    }

    func testSidledesBehallerRadenSaLangtDetGar() {
        XCTAssertEqual(Navigering.flytta(Plats(spalt: 0, rad: 2), .hoger, rader: rader), Plats(spalt: 2, rad: 1))
        XCTAssertEqual(Navigering.flytta(Plats(spalt: 2, rad: 1), .hoger, rader: rader), Plats(spalt: 3, rad: 0))
        XCTAssertEqual(Navigering.flytta(Plats(spalt: 0, rad: 1), .vanster, rader: rader), Plats(spalt: 3, rad: 0))
    }

    func testTabbBorjarOverstINastaSpalt() {
        XCTAssertEqual(Navigering.flytta(Plats(spalt: 0, rad: 2), .nastaSpalt, rader: rader), Plats(spalt: 2, rad: 0))
        XCTAssertEqual(Navigering.flytta(Plats(spalt: 2, rad: 1), .forraSpalt, rader: rader), Plats(spalt: 0, rad: 0))
    }

    func testEnEndaSpalt() {
        XCTAssertEqual(Navigering.flytta(Plats(spalt: 0, rad: 1), .ner, rader: [2]), Plats(spalt: 0, rad: 0))
        XCTAssertEqual(Navigering.flytta(Plats(spalt: 0, rad: 0), .upp, rader: [2]), Plats(spalt: 0, rad: 1))
        XCTAssertEqual(Navigering.flytta(Plats(spalt: 0, rad: 1), .hoger, rader: [2]), Plats(spalt: 0, rad: 1))
    }

    func testOgiltigEllerSaknadPlatsBorjarOm() {
        XCTAssertEqual(Navigering.flytta(nil, .ner, rader: rader), Plats(spalt: 0, rad: 0))
        XCTAssertEqual(Navigering.flytta(Plats(spalt: 1, rad: 0), .ner, rader: rader), Plats(spalt: 0, rad: 0))
        XCTAssertEqual(Navigering.flytta(Plats(spalt: 9, rad: 9), .upp, rader: rader), Plats(spalt: 0, rad: 0))
        XCTAssertNil(Navigering.flytta(Plats(spalt: 0, rad: 0), .ner, rader: [0, 0]))
    }
}
