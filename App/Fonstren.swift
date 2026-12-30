import AppKit

/// Skjuter undan alla fönster så att mönstret syns, och tar tillbaka dem nästa gång.
/// Det är samma sak som macOS gör när man klickar på bakgrundsbilden.
enum Fonstren {
    static func vaxla() {
        // Det finns inget öppet anrop för det. Saknas det här används Mission Control,
        // som gör samma sak med argumentet 1.
        typealias Anrop = @convention(c) (CFString, Int32) -> Int32
        let ram = dlopen("/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices", RTLD_LAZY)
        if let symbol = dlsym(ram, "CoreDockSendNotification") {
            _ = unsafeBitCast(symbol, to: Anrop.self)("com.apple.showdesktop.awake" as CFString, 0)
            return
        }
        let val = NSWorkspace.OpenConfiguration()
        val.arguments = ["1"]
        val.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: "/System/Applications/Mission Control.app"), configuration: val)
    }
}
