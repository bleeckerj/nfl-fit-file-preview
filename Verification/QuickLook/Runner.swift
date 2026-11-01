import AppKit
import QuickLookUI

let app = NSApplication.shared
app.setActivationPolicy(.prohibited)
let window = NSWindow(contentRect: NSRect(x: -20000, y: -20000, width: 900, height: 620),
                      styleMask: [.borderless], backing: .buffered, defer: false)
window.isReleasedWhenClosed = false
window.ignoresMouseEvents = true
window.alphaValue = 0
let preview = QLPreviewView(frame: NSRect(x: 0, y: 0, width: 900, height: 620), style: .normal)!
preview.shouldCloseWithWindow = false
window.contentView = preview
window.orderBack(nil)
preview.previewItem = URL(fileURLWithPath: CommandLine.arguments[1]) as NSURL
preview.refreshPreviewItem()
print("Offscreen Quick Look verification started; no desktop input is used.")
fflush(stdout)
DispatchQueue.main.asyncAfter(deadline: .now() + 60) {
    preview.close()
    window.orderOut(nil)
    print("Offscreen Quick Look verification closed.")
    fflush(stdout)
    exit(0)
}
app.run()
