import AppKit

@main
@MainActor
final class CavaCursor: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let tracker = Tracker()
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let toggle = NSMenuItem(title: "Hide Dog", action: #selector(CavaCursor.toggleDog(_:)), keyEquivalent: "")

    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)

        // Launch Services normally reuses our process. Also reject direct launches
        // of another copy of the executable, allowing the oldest process to win.
        let me = NSRunningApplication.current
        if let id = Bundle.main.bundleIdentifier {
            let copies = NSRunningApplication.runningApplications(withBundleIdentifier: id)
            for other in copies where other != me && !other.isTerminated {
                if let theirs = other.launchDate, let ours = me.launchDate, theirs != ours {
                    if theirs < ours { return }
                } else if other.processIdentifier < me.processIdentifier { return }
            }
        }

        let delegate = CavaCursor()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let icon = NSImage(named: NSImage.Name(Style.menuArt))
        icon?.isTemplate = true
        item.button?.image = icon
        item.button?.setAccessibilityLabel("CavaCursor")
        tracker.statusButton = item.button

        let menu = NSMenu()
        menu.delegate = self
        toggle.target = self
        menu.addItem(toggle)
        let quit = NSMenuItem(title: "Quit CavaCursor", action: #selector(quitApp(_:)), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)
        item.menu = menu
        tracker.start()
    }

    func menuWillOpen(_ menu: NSMenu) { tracker.menuOpen = true }
    func menuDidClose(_ menu: NSMenu) { tracker.menuOpen = false }

    @objc private func toggleDog(_ sender: NSMenuItem) {
        if tracker.enabled { tracker.stop() } else { tracker.start() }
        toggle.title = tracker.enabled ? "Hide Dog" : "Show Dog"
    }

    @objc private func quitApp(_ sender: NSMenuItem) { NSApp.terminate(sender) }

    func applicationWillTerminate(_ notification: Notification) {
        tracker.stop()
    }
}
