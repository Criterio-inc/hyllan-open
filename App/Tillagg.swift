import AppKit
import Karna
import UniformTypeIdentifiers

/// Lägger appar i mapparna i Dockmappar, som alias. Apparna själva rörs inte.
enum Tillagg {
    struct Utfall {
        var tillagda: [String] = []
        var fannsRedan: [String] = []
        var fel: [String] = []
    }

    private static let senasteNyckel = "senasteMapp"

    /// Mappen som är förvald: den man lade till i senast, annars den första.
    static var forvaldMapp: String? {
        let mappar = Katalog.las().map(\.namn)
        if let senaste = UserDefaults.standard.string(forKey: senasteNyckel), mappar.contains(senaste) { return senaste }
        return mappar.first
    }

    // MARK: Lägga till

    /// Lägger ett alias per app i mappen. En app som redan ligger där hoppas över.
    static func laggTill(_ appar: [URL], iMappen mappnamn: String) -> Utfall {
        var utfall = Utfall()
        let fm = FileManager.default
        let mapp = Katalog.rot.appendingPathComponent(mappnamn, isDirectory: true)
        do {
            try fm.createDirectory(at: mapp, withIntermediateDirectories: true)
        } catch {
            utfall.fel.append("Mappen \(mappnamn) gick inte att skapa: \(error.localizedDescription)")
            return utfall
        }
        let befintliga = (try? fm.contentsOfDirectory(at: mapp, includingPropertiesForKeys: nil,
                                                      options: [.skipsHiddenFiles])) ?? []
        var upptagnaNamn = Set(befintliga.map { nyckel(Namn.visning(avFilnamn: $0.lastPathComponent)) })
        var upptagnaMal = Set(befintliga.map { Katalog.mal(for: Post(namn: "", fil: $0.path)).standardizedFileURL.path })

        for app in appar {
            let kalla = app.standardizedFileURL
            let namn = visningsnamn(for: kalla)
            guard fm.fileExists(atPath: kalla.path) else {
                utfall.fel.append("\(namn) finns inte på \(kalla.path).")
                continue
            }
            if upptagnaMal.contains(kalla.path) || upptagnaNamn.contains(nyckel(namn)) {
                utfall.fannsRedan.append(namn)
                continue
            }
            do {
                let bokmarke = try kalla.bookmarkData(options: .suitableForBookmarkFile,
                                                      includingResourceValuesForKeys: nil, relativeTo: nil)
                try URL.writeBookmarkData(bokmarke, to: mapp.appendingPathComponent(namn))
                upptagnaNamn.insert(nyckel(namn))
                upptagnaMal.insert(kalla.path)
                utfall.tillagda.append(namn)
            } catch {
                utfall.fel.append("\(namn) gick inte att lägga till: \(error.localizedDescription)")
            }
        }
        if !utfall.tillagda.isEmpty { UserDefaults.standard.set(mappnamn, forKey: senasteNyckel) }
        return utfall
    }

    /// Appens namn så som Finder visar det, till exempel Kalkylator för Calculator.app.
    private static func visningsnamn(for app: URL) -> String {
        let visat = FileManager.default.displayName(atPath: app.path)
        let namn = Namn.visning(avFilnamn: visat.isEmpty ? app.lastPathComponent : visat)
        // Ett snedstreck i Finder är ett kolon i filnamnet.
        return namn.replacingOccurrences(of: "/", with: ":")
    }

    private static func nyckel(_ namn: String) -> String {
        namn.precomposedStringWithCanonicalMapping.lowercased()
    }

    // MARK: Fråga

    /// Låter en välja appar och mapp. Nil om man avbryter.
    static func fraga() -> (appar: [URL], mapp: String)? {
        // Finns ingen mapp än skapas den första av laggTill.
        let finns = Katalog.las().map(\.namn)
        let mappar = finns.isEmpty ? ["Appar"] : finns
        let panel = NSOpenPanel()
        panel.title = "Lägg till app i Hyllan"
        panel.message = "Välj en eller flera appar som ska ligga i Hyllan."
        panel.prompt = "Lägg till"
        panel.directoryURL = URL(fileURLWithPath: "/Applications", isDirectory: true)
        panel.allowedContentTypes = [.applicationBundle]
        panel.allowsMultipleSelection = true
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.treatsFilePackagesAsDirectories = false

        let etikett = NSTextField(labelWithString: "Lägg i mappen:")
        etikett.sizeToFit()
        let val = NSPopUpButton(frame: .zero, pullsDown: false)
        val.addItems(withTitles: mappar)
        if let forvald = forvaldMapp { val.selectItem(withTitle: forvald) }
        val.sizeToFit()
        let hojd = max(val.frame.height, etikett.frame.height) + 20
        let rad = NSView(frame: NSRect(x: 0, y: 0, width: etikett.frame.width + val.frame.width + 44, height: hojd))
        etikett.setFrameOrigin(NSPoint(x: 16, y: (hojd - etikett.frame.height) / 2))
        val.setFrameOrigin(NSPoint(x: etikett.frame.maxX + 8, y: (hojd - val.frame.height) / 2))
        rad.addSubview(etikett)
        rad.addSubview(val)
        panel.accessoryView = rad
        panel.isAccessoryViewDisclosed = true

        NSApp.activate()
        guard panel.runModal() == .OK, !panel.urls.isEmpty, let mapp = val.titleOfSelectedItem else { return nil }
        return (panel.urls, mapp)
    }

    // MARK: Besked

    /// Det som behöver sägas efteråt. Nil när allt lades till utan anmärkning.
    static func besked(_ utfall: Utfall, mapp: String) -> (rubrik: String, text: String)? {
        guard !utfall.fannsRedan.isEmpty || !utfall.fel.isEmpty else { return nil }
        let rubrik: String
        switch utfall.tillagda.count {
        case 0: rubrik = "Inget lades till"
        case 1: rubrik = "\(utfall.tillagda[0]) ligger nu i \(mapp)"
        default: rubrik = "\(utfall.tillagda.count) appar ligger nu i \(mapp)"
        }
        var rader: [String] = []
        if !utfall.fannsRedan.isEmpty {
            rader.append("\(uppraknat(utfall.fannsRedan)) låg redan i \(mapp).")
        }
        rader.append(contentsOf: utfall.fel)
        return (rubrik, rader.joined(separator: "\n"))
    }

    /// En rad per händelse, för loggen och för den som kör Hyllan från Terminal.
    static func rader(_ utfall: Utfall, mapp: String) -> [String] {
        utfall.tillagda.map { "Hyllan: \($0) ligger nu i \(mapp)" }
            + utfall.fannsRedan.map { "Hyllan: \($0) låg redan i \(mapp)" }
            + utfall.fel.map { "Hyllan: \($0)" }
    }

    private static func uppraknat(_ namn: [String]) -> String {
        guard namn.count > 1 else { return namn.first ?? "" }
        return namn.dropLast().joined(separator: ", ") + " och " + namn[namn.count - 1]
    }
}
