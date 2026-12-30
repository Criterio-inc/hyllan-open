import AppKit
import Karna
import ServiceManagement

final class AppDelegat: NSObject, NSApplicationDelegate {
    /// Ett andra exemplar skickar den här notisen till det som redan är igång.
    static let visaNotis = Notification.Name("se.critero.hyllan.visa")
    static let visaVidKantenNotis = Notification.Name("se.critero.hyllan.visa-kant")
    static let gomNotis = Notification.Name("se.critero.hyllan.gom")
    static let skrivbordNotis = Notification.Name("se.critero.hyllan.skrivbord")
    static let laggTillNotis = Notification.Name("se.critero.hyllan.lagg-till")

    private var statusrad: NSStatusItem!
    private let kortkommando = Kortkommando()
    private let hylla = Hylla()
    private let skrivbord = Skrivbord()
    private var skrivbordsval: NSMenuItem!
    private var visaMenyval: NSMenuItem!
    private var inloggningsval: NSMenuItem!
    private var flikmeny: NSMenu!
    private var kortkommandofonster: Kortkommandofonster?
    private let harSattInloggningNyckel = "harSattInloggning"

    func applicationDidFinishLaunching(_ notification: Notification) {
        Typsnitt.registrera()
        let arg = CommandLine.arguments
        if let i = arg.firstIndex(of: "--prov"), i + 1 < arg.count {
            Prov.rendera(till: arg[i + 1], argument: arg)
            exit(0)
        }
        // Hyllan --abonnemang frågar Claude och Codex och skriver ut svaren.
        if arg.contains("--abonnemang") {
            for tjanst in Tjanst.allCases {
                let start = Date()
                let svar = Abonnemang.fraga(tjanst)
                let tog = String(format: "%.1f s", Date().timeIntervalSince(start))
                let text = svar.map { p in
                    "\(Int((p.anvant * 100).rounded())) % använt, nollställs om "
                        + (p.nollstalls.map { Tidtext.langd($0.timeIntervalSinceNow) } ?? "okänt")
                } ?? (tjanst.program == nil ? "programmet finns inte" : "inget svar")
                print("\(tjanst.rawValue): \(text) (\(tog), \(tjanst.program ?? "-"))")
            }
            exit(0)
        }
        // Hyllan --lagg-till <app> [fler appar] [--grupp <mapp>] lägger till direkt och avslutar.
        // Utan sökväg öppnas rutan där man väljer.
        var villLaggaTill = false
        if let i = arg.firstIndex(of: "--lagg-till") {
            let sokvagar = arg[(i + 1)...].prefix { !$0.hasPrefix("-") }
            if sokvagar.isEmpty {
                villLaggaTill = true
            } else {
                var mapp = Tillagg.forvaldMapp ?? "Appar"
                if let g = arg.firstIndex(of: "--grupp"), g + 1 < arg.count { mapp = arg[g + 1] }
                let utfall = Tillagg.laggTill(sokvagar.map { URL(fileURLWithPath: $0) }, iMappen: mapp)
                Tillagg.rader(utfall, mapp: mapp).forEach { print($0) }
                exit(utfall.fel.isEmpty ? 0 : 1)
            }
        }
        let vidKanten = arg.contains("--visa-kant")
        let notis = arg.contains("--gom") ? Self.gomNotis : arg.contains("--skrivbordet") ? Self.skrivbordNotis : villLaggaTill ? Self.laggTillNotis : vidKanten ? Self.visaVidKantenNotis : Self.visaNotis
        if lamnaOverTillAnnatExemplar(med: notis) { exit(0) }

        Favoriter.fyllForstaGangen()
        valkomna()
        byggMenyrad()
        skrivbord.laggTill = { [weak self] in self?.laggTillApp() }
        hylla.flik.uppdatera()
        Abonnemang.hamtar = true
        skrivbord.uppdatera()
        print("Hyllan: skrivbordsvyn är \(Skrivbord.paslagen ? "på" : "av")")
        print("Hyllan: fliken vid skärmkanten: \(Kantflik.lage.rawValue)")
        registreraKortkommando(Tangentval.sparat)
        print("Hyllan: start vid inloggning är \(SMAppService.mainApp.status == .enabled ? "på" : "av")")
        let central = DistributedNotificationCenter.default()
        central.addObserver(self, selector: #selector(visaFranNotis), name: Self.visaNotis, object: nil)
        central.addObserver(self, selector: #selector(visaVidKantenFranNotis), name: Self.visaVidKantenNotis, object: nil)
        central.addObserver(self, selector: #selector(skrivbordFranNotis), name: Self.skrivbordNotis, object: nil)
        central.addObserver(self, selector: #selector(gomFranNotis), name: Self.gomNotis, object: nil)
        central.addObserver(self, selector: #selector(laggTillApp), name: Self.laggTillNotis, object: nil)
        if villLaggaTill {
            laggTillApp()
        } else if vidKanten {
            hylla.visaVidKanten()
        } else if arg.contains("--visa") {
            visa()
        }
    }

    /// Kortkommandot visar mönstret när skrivbordsvyn är på, annars spalterna.
    private func visa() {
        if Skrivbord.paslagen { skrivbord.visa() } else { hylla.visa() }
    }

    private func vaxla() {
        if Skrivbord.paslagen { skrivbord.vaxla() } else { hylla.vaxla() }
    }

    /// Hyllan ska bara finnas i ett exemplar. Startas den en gång till visas panelen i det första.
    private func lamnaOverTillAnnatExemplar(med notis: Notification.Name) -> Bool {
        guard let id = Bundle.main.bundleIdentifier else { return false }
        let jag = ProcessInfo.processInfo.processIdentifier
        let andra = NSRunningApplication.runningApplications(withBundleIdentifier: id)
            .filter { $0.processIdentifier != jag }
        guard !andra.isEmpty else { return false }
        DistributedNotificationCenter.default().postNotificationName(
            notis, object: nil, userInfo: nil, deliverImmediately: true)
        return true
    }

    @objc private func visaFranNotis() {
        visa()
    }

    @objc private func skrivbordFranNotis() { Fonstren.vaxla() }

    @objc private func gomFranNotis() {
        if skrivbord.syns { skrivbord.gom() }
        if hylla.syns { hylla.stang() }
    }

    @objc private func visaVidKantenFranNotis() {
        hylla.visaVidKanten()
    }

    // MARK: Menyraden

    private func byggMenyrad() {
        statusrad = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusrad.button?.image = Menyradsikon.bild()
        let meny = NSMenu()
        visaMenyval = NSMenuItem(title: "Visa Hyllan", action: #selector(visaFranMeny), keyEquivalent: "")
        visaMenyval.target = self
        meny.addItem(visaMenyval)
        let mapp = NSMenuItem(title: "Öppna Dockmappar", action: #selector(oppnaMappen), keyEquivalent: "")
        mapp.target = self
        meny.addItem(mapp)
        let laggTill = NSMenuItem(title: "Lägg till app …", action: #selector(laggTillApp), keyEquivalent: "")
        laggTill.target = self
        meny.addItem(laggTill)
        meny.addItem(.separator())
        let byt = NSMenuItem(title: "Byt kortkommando …", action: #selector(bytKortkommando), keyEquivalent: "")
        byt.target = self
        meny.addItem(byt)
        skrivbordsval = NSMenuItem(title: "Mönstret på skrivbordet", action: #selector(vaxlaSkrivbord), keyEquivalent: "")
        skrivbordsval.target = self
        meny.addItem(skrivbordsval)
        let flikval = NSMenuItem(title: "Flik vid skärmkanten", action: nil, keyEquivalent: "")
        flikmeny = NSMenu()
        for (titel, lage) in [("Höger kant", Kantflik.Lage.hoger), ("Vänster kant", .vanster), ("Ingen flik", .av)] {
            let val = NSMenuItem(title: titel, action: #selector(valjFlik(_:)), keyEquivalent: "")
            val.target = self
            val.representedObject = lage.rawValue
            flikmeny.addItem(val)
        }
        flikval.submenu = flikmeny
        meny.addItem(flikval)
        inloggningsval = NSMenuItem(title: "Starta vid inloggning", action: #selector(vaxlaInloggning), keyEquivalent: "")
        inloggningsval.target = self
        meny.addItem(inloggningsval)
        meny.addItem(.separator())
        let om = NSMenuItem(title: "Om Hyllan", action: #selector(visaOm), keyEquivalent: "")
        om.target = self
        meny.addItem(om)
        meny.addItem(NSMenuItem(title: "Avsluta Hyllan", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        meny.delegate = self
        statusrad.menu = meny
    }

    @objc private func visaFranMeny() {
        // Låt menyn tona bort först, annars tar den tangenterna från panelen.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in self?.visa() }
    }

    @objc private func oppnaMappen() {
        hylla.oppnaMappen()
    }

    /// Välj appar och mapp i en ruta. Apparna läggs som alias i mappen, och sedan visas Hyllan
    /// så att man ser dem på plats.
    @objc private func laggTillApp() {
        // Efter att menyn har stängts, så att rutan inte kommer upp under den.
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if self.hylla.syns { self.hylla.stang() }
            if self.skrivbord.syns { self.skrivbord.gom() }
            let jag = ProcessInfo.processInfo.processIdentifier
            let fore = NSWorkspace.shared.frontmostApplication.flatMap { $0.processIdentifier == jag ? nil : $0 }
            var tillagt = false
            if let val = Tillagg.fraga() {
                let utfall = Tillagg.laggTill(val.appar, iMappen: val.mapp)
                Tillagg.rader(utfall, mapp: val.mapp).forEach { print($0) }
                tillagt = !utfall.tillagda.isEmpty
                if let besked = Tillagg.besked(utfall, mapp: val.mapp) {
                    let larm = NSAlert()
                    larm.messageText = besked.rubrik
                    larm.informativeText = besked.text
                    NSApp.activate()
                    larm.runModal()
                }
            }
            // Tillbaka till appen man kom från. Hyllan har inget eget fönster att stanna i.
            fore?.activate()
            guard tillagt else { return }
            self.skrivbord.monsterAndrat()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in self?.visa() }
        }
    }

    @objc private func vaxlaSkrivbord() {
        Skrivbord.paslagen.toggle()
        skrivbord.uppdatera()
    }

    @objc private func valjFlik(_ val: NSMenuItem) {
        guard let namn = val.representedObject as? String, let lage = Kantflik.Lage(rawValue: namn) else { return }
        Kantflik.lage = lage
        hylla.flik.uppdatera()
    }

    @objc private func visaOm() {
        NSApp.activate()
        NSApp.orderFrontStandardAboutPanel(nil)
    }

    // MARK: Kortkommandot

    @discardableResult
    private func registreraKortkommando(_ val: Tangentval) -> Bool {
        let ok = kortkommando.registrera(val) { [weak self] in self?.vaxla() }
        print("Hyllan: kortkommandot \(val.visning) \(ok ? "är registrerat" : "gick inte att registrera")")
        visaMenyval.keyEquivalent = val.menytecken
        visaMenyval.keyEquivalentModifierMask = val.menymodifierare
        visaMenyval.title = val.menytecken.isEmpty ? "Visa Hyllan (\(val.visning))" : "Visa Hyllan"
        return ok
    }

    @objc private func bytKortkommando() {
        let gammalt = Tangentval.sparat
        // Det gamla får inte fånga tryckningen medan man väljer.
        kortkommando.avregistrera()
        let f = Kortkommandofonster(nuvarande: gammalt) { [weak self] nytt in
            guard let self else { return }
            self.kortkommandofonster = nil
            guard let nytt, nytt != gammalt else {
                self.registreraKortkommando(gammalt)
                return
            }
            if self.registreraKortkommando(nytt) {
                Tangentval.sparat = nytt
            } else {
                self.registreraKortkommando(gammalt)
                let larm = NSAlert()
                larm.messageText = "\(nytt.visning) går inte att använda"
                larm.informativeText = "En annan app eller macOS använder redan det kortkommandot. Hyllan behåller \(gammalt.visning)."
                NSApp.activate()
                larm.runModal()
            }
        }
        kortkommandofonster = f
        f.visa()
    }

    // MARK: Inloggning

    /// Första starten: fråga innan något läggs över skrivbordet eller startar av sig självt.
    private func valkomna() {
        let spar = UserDefaults.standard
        guard !spar.bool(forKey: harSattInloggningNyckel) else { return }
        let larm = NSAlert()
        larm.messageText = "Ska Hyllan ligga på skrivbordet?"
        larm.informativeText = """
            Då täcker den bakgrundsbilden och ikonerna där, men ändrar dem inte. \
            Du kan när som helst ta bort den med Mönstret på skrivbordet i menyraden. \
            Klicka mellan cirklarna för att flytta undan alla fönster.

            Annars kommer Hyllan fram när du trycker \(Tangentval.sparat.visning).
            """
        larm.addButton(withTitle: "Lägg på skrivbordet")
        larm.addButton(withTitle: "Bara med kortkommando")
        // Start vid inloggning kräver att appen ligger på sin plats, inte på skivavbilden.
        let installerad = Bundle.main.bundleURL.path.hasPrefix("/Applications/")
        let inloggning = NSButton(checkboxWithTitle: "Starta Hyllan vid inloggning", target: nil, action: nil)
        inloggning.state = .on
        inloggning.sizeToFit()
        if installerad { larm.accessoryView = inloggning }
        NSApp.activate()
        Skrivbord.paslagen = larm.runModal() == .alertFirstButtonReturn
        guard installerad else { return }
        spar.set(true, forKey: harSattInloggningNyckel)
        if inloggning.state == .on { try? SMAppService.mainApp.register() }
    }

    @objc private func vaxlaInloggning() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSApp.activate()
            NSAlert(error: error).runModal()
        }
    }
}

extension AppDelegat: NSMenuDelegate {
    func menuWillOpen(_ menu: NSMenu) {
        inloggningsval.state = SMAppService.mainApp.status == .enabled ? .on : .off
        skrivbordsval.state = Skrivbord.paslagen ? .on : .off
        for val in flikmeny.items {
            val.state = (val.representedObject as? String) == Kantflik.lage.rawValue ? .on : .off
        }
    }
}
