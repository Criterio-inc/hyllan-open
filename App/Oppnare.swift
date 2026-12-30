import AppKit
import Karna

/// Öppnar det man valt och delar med sig till Gömman.
enum Oppnare {
    static let gommanId = "se.critero.gomman"

    static func oppna(_ post: Post, iFinder: Bool = false) {
        let mal = Katalog.mal(for: post)
        if iFinder {
            NSWorkspace.shared.activateFileViewerSelecting([mal])
        } else if mal.pathExtension.lowercased() == "app" {
            NSWorkspace.shared.openApplication(at: mal, configuration: NSWorkspace.OpenConfiguration()) { _, fel in
                guard let fel else { return }
                DispatchQueue.main.async { visaFel(post, fel) }
            }
        } else {
            NSWorkspace.shared.open(mal)
        }
    }

    static func oppnaApp(id: String) {
        guard let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { return NSSound.beep() }
        NSWorkspace.shared.openApplication(at: app, configuration: NSWorkspace.OpenConfiguration())
    }

    static func skickaTillGomman(_ saker: [Any]) {
        NSApp.activate()
        if let gomman = NSSharingService.sharingServices(forItems: saker).first(where: {
            $0.title.localizedCaseInsensitiveContains("Gömman") || $0.title.localizedCaseInsensitiveContains("Gomman")
        }) {
            gomman.perform(withItems: saker)
            return
        }
        let larm = NSAlert()
        larm.messageText = "Gömman syns inte i Dela-menyn"
        larm.informativeText = "Öppna Gömman en gång, så att macOS hittar den, och försök igen."
        larm.addButton(withTitle: "Öppna Gömman")
        larm.addButton(withTitle: "Avbryt")
        if larm.runModal() == .alertFirstButtonReturn { oppnaApp(id: gommanId) }
    }

    private static func visaFel(_ post: Post, _ fel: Error) {
        let larm = NSAlert()
        larm.messageText = "\(post.namn) gick inte att öppna"
        larm.informativeText = fel.localizedDescription
        larm.addButton(withTitle: "OK")
        larm.addButton(withTitle: "Visa i Finder")
        NSApp.activate()
        if larm.runModal() == .alertSecondButtonReturn {
            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: post.fil)])
        }
    }
}
