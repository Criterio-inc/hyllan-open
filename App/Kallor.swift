import AppKit
import EventKit
import IOKit.ps
import Karna

/// En ring i mönstret.
struct Matare: Equatable {
    var namn: String
    /// Nil när det inte finns någon siffra att visa.
    var procent: Int?
    var under: String
    var larm = false
}

/// Allt som mönstret visar, läst vid ett tillfälle.
struct Underlag: Equatable {
    var dag = ""
    var mote = ""
    var matare: [Matare] = []
    var favoriter: [Post?] = []
    var grupper: [Grupp] = []
    var harGomman = false
    var skrivbordAntal: Int?

    static func las() -> Underlag {
        let nu = Date()
        return Underlag(
            dag: Tidtext.dag(nu), mote: Kalender.delad.rad(nu: nu),
            matare: Abonnemang.las(nu: nu) + [Batteri.las()].compactMap { $0 },
            favoriter: Favoriter.las(), grupper: Katalog.las(),
            harGomman: NSWorkspace.shared.urlForApplication(withBundleIdentifier: Oppnare.gommanId) != nil,
            skrivbordAntal: Skrivbordsmapp.antal())
    }

    /// Alla appar som går att söka fram.
    var allaPoster: [Post] { favoriter.compactMap { $0 } + grupper.flatMap(\.poster) }
}

/// De tio apparna till vänster. Sparas som sökvägar, och en tom sträng är en tom plats.
enum Favoriter {
    private static let nyckel = "favoriter"

    /// Första gången fylls platserna med apparna i användarens egen Dock, sedan med några som följer med macOS.
    static func fyllForstaGangen() {
        guard UserDefaults.standard.stringArray(forKey: nyckel) == nil else { return }
        sokvagar = fran_borjan()
    }

    private static func fran_borjan() -> [String] {
        let dock = (UserDefaults(suiteName: "com.apple.dock")?.array(forKey: "persistent-apps") as? [[String: Any]] ?? [])
            .compactMap { bricka -> String? in
                guard let data = bricka["tile-data"] as? [String: Any],
                      let fil = data["file-data"] as? [String: Any],
                      let text = fil["_CFURLString"] as? String,
                      let url = URL(string: text), url.isFileURL else { return nil }
                return url.standardizedFileURL.path
            }
        let vanliga = ["/Applications/Safari.app"]
            + ["Mail", "Calendar", "Messages", "Notes", "Photos", "Reminders", "Maps", "Music", "System Settings"]
            .map { "/System/Applications/\($0).app" }
        var sedda: Set<String> = ["Hyllan.app", "Apps.app", "Launchpad.app"]
        return Array((dock + vanliga)
            .filter { FileManager.default.fileExists(atPath: $0) }
            .filter { sedda.insert(($0 as NSString).lastPathComponent).inserted }
            .prefix(Rutnat.antalFavoriter))
    }

    private static var sokvagar: [String] {
        get {
            let s = UserDefaults.standard.stringArray(forKey: nyckel) ?? fran_borjan()
            return Array((s + Array(repeating: "", count: Rutnat.antalFavoriter)).prefix(Rutnat.antalFavoriter))
        }
        set { UserDefaults.standard.set(newValue, forKey: nyckel) }
    }

    static func las() -> [Post?] {
        sokvagar.map { s in
            guard !s.isEmpty, FileManager.default.fileExists(atPath: s) else { return nil }
            return Post(namn: kortnamn(s), fil: s)
        }
    }

    static func satt(_ url: URL?, plats i: Int) {
        guard sokvagar.indices.contains(i) else { return }
        sokvagar[i] = url?.path ?? ""
    }

    static func byt(_ a: Int, _ b: Int) {
        guard sokvagar.indices.contains(a), sokvagar.indices.contains(b) else { return }
        sokvagar.swapAt(a, b)
    }

    /// Namnet Finder visar, utan företaget framför: Teams, Word och Chrome.
    private static func kortnamn(_ sokvag: String) -> String {
        var namn = Namn.visning(avFilnamn: FileManager.default.displayName(atPath: sokvag))
        for foretag in ["Microsoft ", "Google "] where namn.hasPrefix(foretag) { namn.removeFirst(foretag.count) }
        return namn
    }
}

enum Batteri {
    static func las() -> Matare? {
        let info = IOPSCopyPowerSourcesInfo().takeRetainedValue()
        let lista = IOPSCopyPowerSourcesList(info).takeRetainedValue() as [CFTypeRef]
        for kalla in lista {
            guard let d = IOPSGetPowerSourceDescription(info, kalla)?.takeUnretainedValue() as? [String: Any],
                  d[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let nu = d[kIOPSCurrentCapacityKey] as? Int, let max = d[kIOPSMaxCapacityKey] as? Int, max > 0
            else { continue }
            let procent = nu * 100 / max
            let inkopplad = d[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue
            let laddar = d[kIOPSIsChargingKey] as? Bool == true
            let minuter = d[kIOPSTimeToEmptyKey] as? Int ?? -1
            let under = laddar ? "laddar" : inkopplad ? "inkopplad"
                : minuter > 0 ? "\(Tidtext.langd(Double(minuter) * 60)) kvar" : "på batteri"
            return Matare(namn: "Batteri", procent: procent, under: under, larm: !inkopplad && procent <= 20)
        }
        return nil
    }
}

/// Nästa möte ur Kalender. macOS frågar om lov först när man klickar på raden.
final class Kalender {
    static let delad = Kalender()
    private let butik = EKEventStore()

    var harFragat: Bool { EKEventStore.authorizationStatus(for: .event) != .notDetermined }
    private var harLov: Bool { EKEventStore.authorizationStatus(for: .event) == .fullAccess }

    func rad(nu: Date) -> String {
        guard harFragat else { return "Klicka här för att se nästa möte" }
        guard harLov else { return "" }
        let start = Calendar.current.startOfDay(for: nu)
        guard let slut = Calendar.current.date(byAdding: .day, value: 1, to: start) else { return "" }
        let moten = butik.events(matching: butik.predicateForEvents(withStart: start, end: slut, calendars: nil))
            .filter { !$0.isAllDay && $0.status != .canceled }
            .map { Mote(titel: $0.title ?? "Möte", start: $0.startDate, slut: $0.endDate) }
        return Mote.rad(moten, nu: nu)
    }

    func fraga(_ klar: @escaping () -> Void) {
        NSApp.activate()
        butik.requestFullAccessToEvents { _, _ in DispatchQueue.main.async(execute: klar) }
    }
}

/// Det som ligger löst på skrivbordet. Räknas först när man har klickat på cirkeln en gång,
/// så att macOS fråga om lov kommer när man förstår varför.
enum Skrivbordsmapp {
    private static let nyckel = "raknarSkrivbordet"
    static var url: URL { FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Desktop") }

    static func antal() -> Int? {
        guard UserDefaults.standard.bool(forKey: nyckel) else { return nil }
        return try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil,
                                                            options: [.skipsHiddenFiles]).count
    }

    static func oppna() {
        UserDefaults.standard.set(true, forKey: nyckel)
        NSWorkspace.shared.open(url)
    }
}
