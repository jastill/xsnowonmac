import AppKit

// XSnowOnMac: falling snow, wind, Santa and trees on your Mac desktop,
// in the spirit of the classic X11 program xsnow.

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory) // menu bar only, no Dock icon
app.run()
