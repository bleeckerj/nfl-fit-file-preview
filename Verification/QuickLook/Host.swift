import AppKit

// The runner loads the embedded extension without opening any route documents in the host.
@main
enum VerificationHost {
    static func main() { NSApplication.shared.run() }
}
