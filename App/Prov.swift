import AppKit
import Carbon.HIToolbox
import Karna

/// Ritar panelen till en bild utan att visa den, så att utseendet går att granska.
///   Hyllan --prov ut.png [--ljust | --morkt] [--kant hoger] [--sok text] [--tangenter kl,ner,hoger,tabb,backsteg,esc]
/// Tangenterna går samma väg som riktiga tryckningar. Det som inte är ett tangentnamn skrivs som text.
enum Prov {
    static func rendera(till fil: String, argument: [String]) {
        func varde(_ flagga: String) -> String? {
            guard let i = argument.firstIndex(of: flagga), i + 1 < argument.count else { return nil }
            return argument[i + 1]
        }

        if let monster = varde("--monster") { return renderaMonster(till: fil, storlek: monster, varde: varde) }
        let vy = PanelVy()
        if argument.contains("--ljust") { vy.appearance = NSAppearance(named: .aqua) }
        if argument.contains("--morkt") { vy.appearance = NSAppearance(named: .darkAqua) }
        if let kant = varde("--kant") { vy.fastKant = Kantflik.Lage(rawValue: kant) }
        vy.stallIn(grupper: Katalog.las(), maxRader: PanelVy.maxRader(forHojd: 900))
        vy.frame = CGRect(origin: .zero, size: vy.onskadStorlek)
        if let sok = varde("--sok") { vy.satt(fraga: sok) }
        tryck(varde("--tangenter"), i: vy)

        skriv(vy, till: fil, skala: 2)
    }

    /// Tangenterna går samma väg som riktiga tryckningar.
    private static func tryck(_ lista: String?, i vy: NSView) {
        let koder: [String: Int] = ["ner": kVK_DownArrow, "upp": kVK_UpArrow, "hoger": kVK_RightArrow,
                                    "vanster": kVK_LeftArrow, "tabb": kVK_Tab, "esc": kVK_Escape,
                                    "backsteg": kVK_Delete]
        for del in (lista ?? "").split(separator: ",") {
            let kod = koder[String(del)]
            let tecken = kod == nil ? String(del) : ""
            if let tryck = NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil,
                characters: tecken, charactersIgnoringModifiers: tecken, isARepeat: false,
                keyCode: UInt16(kod ?? kVK_ANSI_A)) {
                vy.keyDown(with: tryck)
            }
        }
    }

    /// Hyllan --prov ut.png --monster 1512x982 [--mapp namn] [--sok text] [--dock höjd] [--skala 1] [--tangenter …] [--exempel] [--klick x,y]
    /// --exempel visar påhittade siffror och möten, för bilder som ska visas för andra.
    private static func renderaMonster(till fil: String, storlek: String, varde: (String) -> String?) {
        let matt = storlek.split(separator: "x").compactMap { Double($0) }
        guard matt.count == 2 else { print("Hyllan: skriv måtten som 1512x982"); exit(1) }
        // --klick x,y provar skrivbordsvyn, som inte tar emot tangenter.
        let klick = (varde("--klick") ?? "").split(separator: ",").compactMap { Double($0) }
        let vy = Monstervy(medTangenter: klick.count != 2)
        let svar = Provstyrning()
        vy.styrning = svar
        vy.kanter = (matt[0] < 2000 ? 38 : 30, Double(varde("--dock") ?? "") ?? 0)
        vy.frame = CGRect(x: 0, y: 0, width: matt[0], height: matt[1])
        var underlag = Underlag.las()
        if CommandLine.arguments.contains("--exempel") {
            underlag.dag = "Tisdag 12 maj"
            underlag.mote = "10.00 Frukostmöte, om 25 min"
            underlag.matare = [Matare(namn: "Claude", procent: 72, under: "3 d 4 h"),
                               Matare(namn: "Codex", procent: 18, under: "1 d 6 h", larm: true),
                               Matare(namn: "Batteri", procent: 84, under: "inkopplad")]
            underlag.skrivbordAntal = 7
        }
        vy.underlag = underlag
        if let mapp = varde("--mapp") { vy.lage = .mapp(mapp) }
        if let sok = varde("--sok") { vy.skriv(sok) }
        tryck(varde("--tangenter"), i: vy)
        if klick.count == 2, let traff = vy.hitTest(CGPoint(x: klick[0], y: klick[1])),
           let e = NSEvent.mouseEvent(with: .leftMouseUp, location: .zero, modifierFlags: [], timestamp: 0,
                                      windowNumber: 0, context: nil, eventNumber: 0, clickCount: 1, pressure: 0) {
            traff.mouseUp(with: e)
            print("Hyllan: klick på \(type(of: traff)) gav \(svar.senast)")
        }
        print("Hyllan: läge \(vy.lage)")
        skriv(vy, till: fil, skala: Int(varde("--skala") ?? "") ?? 2)
    }

    private static func skriv(_ vy: NSView, till fil: String, skala: Int) {
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(vy.bounds.width) * skala, pixelsHigh: Int(vy.bounds.height) * skala,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
        else {
            print("Hyllan: provbilden gick inte att skapa")
            exit(1)
        }
        rep.size = vy.bounds.size
        vy.cacheDisplay(in: vy.bounds, to: rep)
        do {
            try rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: fil))
            print("Hyllan: provbild \(Int(vy.bounds.width))×\(Int(vy.bounds.height)) punkter i \(fil)")
        } catch {
            print("Hyllan: \(error.localizedDescription)")
            exit(1)
        }
    }
}

/// Tar emot det som vyn ber om i ett prov, utan att göra något.
private final class Provstyrning: Monsterstyrning {
    var senast = "inget"
    func monsterKlart() { senast = "klart" }
    func monsterAndrat() { senast = "ändrat" }
    func monsterLaggTill() { senast = "lägg till" }
    func monsterVisaSkrivbordet() { senast = "visa skrivbordet" }
}
