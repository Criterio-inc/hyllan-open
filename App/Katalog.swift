import AppKit
import Karna

/// Läser mapparna i Dockmappar och reder ut vad varje alias pekar på.
enum Katalog {
    /// Mappen med grupperna. Går att byta med `defaults write se.critero.hyllan mapp <sökväg>`.
    static var rot: URL {
        if let egen = UserDefaults.standard.string(forKey: "mapp"), !egen.isEmpty {
            return URL(fileURLWithPath: (egen as NSString).expandingTildeInPath, isDirectory: true)
        }
        return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Dockmappar", isDirectory: true)
    }

    /// En grupp per mapp, i samma ordning som mapparna ligger i dockan.
    static func las() -> [Grupp] {
        let fm = FileManager.default
        let nycklar: Set<URLResourceKey> = [.isDirectoryKey, .isPackageKey]
        guard let mappar = try? fm.contentsOfDirectory(at: rot, includingPropertiesForKeys: Array(nycklar),
                                                       options: [.skipsHiddenFiles]) else { return [] }
        var grupper: [Grupp] = []
        for mapp in mappar {
            let v = try? mapp.resourceValues(forKeys: nycklar)
            guard v?.isDirectory == true, v?.isPackage != true else { continue }
            let filer = (try? fm.contentsOfDirectory(at: mapp, includingPropertiesForKeys: nil,
                                                     options: [.skipsHiddenFiles])) ?? []
            let poster = filer
                .map { Post(namn: Namn.visning(avFilnamn: $0.lastPathComponent), fil: $0.path) }
                .sorted { Namn.kommerFore($0.namn, $1.namn) }
            grupper.append(Grupp(namn: mapp.lastPathComponent.precomposedStringWithCanonicalMapping, poster: poster))
        }
        return Uppstallning.ordna(grupper, onskad: onskadOrdning)
    }

    /// Det som aliaset eller länken pekar på. Går det inte att reda ut blir svaret filen själv.
    static func mal(for post: Post) -> URL {
        let fil = URL(fileURLWithPath: post.fil)
        guard let v = try? fil.resourceValues(forKeys: [.isAliasFileKey, .isSymbolicLinkKey]) else { return fil }
        if v.isSymbolicLink == true { return fil.resolvingSymlinksInPath() }
        if v.isAliasFile == true,
           let mal = try? URL(resolvingAliasFileAt: fil, options: [.withoutUI, .withoutMounting]) {
            return mal
        }
        return fil
    }

    /// Egen ordning (`defaults write se.critero.hyllan gruppordning -array …`) går före dockans.
    private static var onskadOrdning: [String] {
        if let egen = UserDefaults.standard.stringArray(forKey: "gruppordning"), !egen.isEmpty { return egen }
        return dockensOrdning()
    }

    private static func dockensOrdning() -> [String] {
        guard let andra = UserDefaults(suiteName: "com.apple.dock")?.array(forKey: "persistent-others")
            as? [[String: Any]] else { return [] }
        let rotsokvag = rot.standardizedFileURL.path
        return andra.compactMap { bricka in
            guard let data = bricka["tile-data"] as? [String: Any],
                  let fil = data["file-data"] as? [String: Any],
                  let text = fil["_CFURLString"] as? String,
                  let url = URL(string: text), url.isFileURL else { return nil }
            let mapp = url.standardizedFileURL
            guard mapp.deletingLastPathComponent().path == rotsokvag else { return nil }
            return mapp.lastPathComponent.precomposedStringWithCanonicalMapping
        }
    }
}

/// Appikonerna, hämtade en gång per visning.
enum Ikoner {
    private static var minne: [String: NSImage] = [:]

    static func bild(for post: Post) -> NSImage {
        if let bild = minne[post.fil] { return bild }
        let bild = NSWorkspace.shared.icon(forFile: Katalog.mal(for: post).path)
        minne[post.fil] = bild
        return bild
    }

    static func glom() { minne.removeAll() }
}
