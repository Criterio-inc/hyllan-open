import AppKit
import Karna

/// Hur mycket som är kvar av Claude och Codex.
///
/// Hyllan frågar tjänsternas egna program på datorn och läser svaret. De sköter inloggningen och nätet själva,
/// så Hyllan ser aldrig några lösenord eller nycklar. Saknas programmet visas ingen ring.
enum Abonnemang {
    /// Skickas på huvudtråden när en ny siffra har kommit.
    static let nySiffra = Notification.Name("se.critero.hyllan.abonnemang")
    /// Av i provbilder och kommandon, så att bara den app som är igång frågar.
    static var hamtar = false

    private static let paus: TimeInterval = 15 * 60
    private static let pausEfterFel: TimeInterval = 5 * 60
    private static var nasta = Date.distantPast
    private static let ko = DispatchQueue(label: "se.critero.hyllan.abonnemang", qos: .utility, attributes: .concurrent)

    static func las(nu: Date) -> [Matare] {
        if hamtar, nu >= nasta { hamta() }
        return Tjanst.allCases.compactMap { matare($0, sparad($0), nu: nu) }
    }

    private static func matare(_ tjanst: Tjanst, _ p: Matpunkt?, nu: Date) -> Matare? {
        // Den som inte använder tjänsten ska inte se en tom ring.
        guard let p, tjanst.program != nil else { return nil }
        let kvar = max(0, min(100, Int(((1 - p.anvant) * 100).rounded())))
        let alder = nu.timeIntervalSince(p.tid)
        // En gammal siffra ska aldrig se ut som en färsk.
        let under = alder > 45 * 60 ? "för \(Tidtext.langd(alder)) sedan"
            : p.nollstalls.flatMap { $0 > nu ? Tidtext.langd($0.timeIntervalSince(nu)) : nil } ?? "kvar"
        return Matare(namn: tjanst.rawValue, procent: kvar, under: under, larm: kvar <= 20)
    }

    // MARK: Hämta

    private static func hamta() {
        nasta = Date().addingTimeInterval(paus)
        for tjanst in Tjanst.allCases where tjanst.program != nil {
            ko.async {
                let svar = fraga(tjanst)
                DispatchQueue.main.async {
                    guard let svar else {
                        nasta = min(nasta, Date().addingTimeInterval(pausEfterFel))
                        return
                    }
                    spara(svar, tjanst)
                    NotificationCenter.default.post(name: nySiffra, object: nil)
                }
            }
        }
    }

    /// Frågar tjänstens program och väntar på svaret. Tar några sekunder, så inte på huvudtråden.
    static func fraga(_ tjanst: Tjanst) -> Matpunkt? {
        guard let program = tjanst.program else { return nil }
        switch tjanst {
        case .claude:
            let text = Kommando.kor(program, [
                "-p", "/usage", "--output-format", "text", "--tools", "", "--setting-sources", "",
                "--strict-mcp-config", "--no-session-persistence",
            ])
            return Anvandning.claude(iSvar: text, nu: Date())
        case .codex:
            // Codex svarar på en fråga i taget, en rad per meddelande.
            let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
            let text = Kommando.kor(program, ["app-server"], skriv: """
            {"id":1,"method":"initialize","params":{"clientInfo":{"name":"hyllan","title":"Hyllan","version":"\(version)"}}}
            {"method":"initialized"}
            {"id":2,"method":"account/rateLimits/read"}

            """, klarNar: { $0.contains("\n{\"id\":2,") && $0.hasSuffix("\n") })
            return Anvandning.codex(iSvar: text, nu: Date())
        }
    }

    // MARK: Spara

    private static func sparad(_ tjanst: Tjanst) -> Matpunkt? {
        UserDefaults.standard.data(forKey: "abonnemang.\(tjanst.rawValue)")
            .flatMap { try? JSONDecoder().decode(Matpunkt.self, from: $0) }
    }

    private static func spara(_ p: Matpunkt, _ tjanst: Tjanst) {
        UserDefaults.standard.set(try? JSONEncoder().encode(p), forKey: "abonnemang.\(tjanst.rawValue)")
    }
}

enum Tjanst: String, CaseIterable {
    case claude = "Claude", codex = "Codex"

    /// Programmet som svarar. Det första som finns av de vanliga platserna.
    var program: String? {
        let hem = NSHomeDirectory()
        let mappar = Kommando.mappar
        let platser: [String]
        switch self {
        case .claude:
            platser = mappar.map { "\($0)/claude" } + ["\(hem)/.claude/local/claude"]
        case .codex:
            let iAppen = ["Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex", "Contents/Resources/codex"]
            platser = mappar.map { "\($0)/codex" }
                + ["/Applications/ChatGPT.app", "/Applications/Codex.app"].flatMap { app in iAppen.map { "\(app)/\($0)" } }
        }
        return platser.first { FileManager.default.isExecutableFile(atPath: $0) }
    }
}

/// Kör ett program i bakgrunden och samlar det som skrivs ut.
private enum Kommando {
    static var mappar: [String] {
        let hem = NSHomeDirectory()
        return ["\(hem)/.local/bin", "/opt/homebrew/bin", "/usr/local/bin", "\(hem)/.npm-global/bin", "\(hem)/.bun/bin"]
    }

    /// Programmet avbryts när `klarNar` är sant, eller efter en halv minut.
    static func kor(_ program: String, _ argument: [String], skriv: String? = nil,
                    klarNar: ((String) -> Bool)? = nil) -> String {
        let p = Process(), ut = Pipe(), in_ = Pipe()
        p.executableURL = URL(fileURLWithPath: program)
        p.arguments = argument
        p.standardOutput = ut
        p.standardError = FileHandle.nullDevice
        p.standardInput = skriv == nil ? FileHandle.nullDevice : in_
        p.qualityOfService = .utility
        // En egen tom mapp, så att programmen inte läser något ur användarens mappar.
        let mapp = FileManager.default.temporaryDirectory.appendingPathComponent("abonnemang")
        try? FileManager.default.createDirectory(at: mapp, withIntermediateDirectories: true)
        p.currentDirectoryURL = mapp
        var miljo = ProcessInfo.processInfo.environment
        miljo["PATH"] = (mappar + ["/usr/bin", "/bin", "/usr/sbin", "/sbin"]).joined(separator: ":")
        miljo["DISABLE_AUTOUPDATER"] = "1"
        p.environment = miljo
        guard (try? p.run()) != nil else { return "" }

        let stopp = DispatchWorkItem { if p.isRunning { p.terminate() } }
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 30, execute: stopp)
        if let skriv {
            // Har programmet redan slutat ska skrivningen misslyckas, inte stoppa Hyllan.
            _ = fcntl(in_.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
            try? in_.fileHandleForWriting.write(contentsOf: Data(skriv.utf8))
        }
        var data = Data()
        while case let bit = ut.fileHandleForReading.availableData, !bit.isEmpty {
            data.append(bit)
            if let klarNar, klarNar(String(decoding: data, as: UTF8.self)) { break }
        }
        stopp.cancel()
        if p.isRunning, klarNar != nil { p.terminate() }
        p.waitUntilExit()
        return String(decoding: data, as: UTF8.self)
    }
}
