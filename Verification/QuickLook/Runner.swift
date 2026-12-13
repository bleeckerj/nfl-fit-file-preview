import AppKit
import QuickLookUI
import UniformTypeIdentifiers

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
let file = URL(fileURLWithPath: CommandLine.arguments[1])
print("Quick Look content type: \(UTType(filenameExtension: file.pathExtension)?.identifier ?? "unknown")")
preview.previewItem = file as NSURL
preview.refreshPreviewItem()
print("Offscreen Quick Look verification started; no desktop input is used.")
fflush(stdout)
let duration = CommandLine.arguments.dropFirst(2).first.flatMap(Double.init) ?? 60
DispatchQueue.main.asyncAfter(deadline: .now() + duration) {
    preview.close()
    window.orderOut(nil)
    print("Offscreen Quick Look verification closed.")
    fflush(stdout)
    exit(0)
}
app.run()
