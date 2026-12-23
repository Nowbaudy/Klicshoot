import AppKit

let application = NSApplication.shared
let delegue = Application()
application.delegate = delegue
application.setActivationPolicy(.accessory)
application.run()
