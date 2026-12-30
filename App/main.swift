import AppKit

setvbuf(stdout, nil, _IOLBF, 0)

let app = NSApplication.shared
let delegat = AppDelegat()
app.delegate = delegat
app.setActivationPolicy(.accessory)
app.run()
