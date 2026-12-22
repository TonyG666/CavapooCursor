import AppKit
import QuartzCore

@MainActor
final class Tracker: NSObject {
    private let panel = DogPanel.make()
    private let cursor = CursorReader()
    weak var statusButton: NSStatusBarButton?
    private var zoom: CGFloat = 0
    private var usingDefault = false
    private var settingsTimer: Timer?
    private var settlingReads = 0
    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var link: CADisplayLink?
    private var display: NSScreen?
    private var lastMouse: CGPoint?
    private var quietFrames = 0
    private(set) var enabled = false

    // Local event monitors do not run inside AppKit's own nested menu tracking loop.
    var menuOpen = false {
        didSet { if menuOpen { wake() } }
    }

    func start() {
        guard !enabled else { return }
        enabled = true
        let events: NSEvent.EventTypeMask = [
            .mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged,
            .leftMouseDown, .rightMouseDown, .otherMouseDown,
            .leftMouseUp, .rightMouseUp, .otherMouseUp, .scrollWheel
        ]
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: events) { [weak self] _ in
            self?.wake()
        }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: events) { [weak self] event in
            self?.wake()
            return event
        }

        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(pointerSizeChanged(_:)),
                              name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
        for name in [NSWorkspace.activeSpaceDidChangeNotification, NSWorkspace.didWakeNotification,
                     NSWorkspace.screensDidWakeNotification, NSWorkspace.didActivateApplicationNotification] {
            workspace.addObserver(self, selector: #selector(workspaceChanged(_:)), name: name, object: nil)
        }
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged(_:)),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        workspaceChanged(nil)
    }

    func stop() {
        enabled = false
        settingsTimer?.invalidate()
        settingsTimer = nil
        settlingReads = 0
        panel.orderOut(nil)
        link?.invalidate()
        link = nil
        display = nil
        lastMouse = nil
        if let globalMonitor { NSEvent.removeMonitor(globalMonitor) }
        if let localMonitor { NSEvent.removeMonitor(localMonitor) }
        globalMonitor = nil
        localMonitor = nil
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        NotificationCenter.default.removeObserver(self)
    }

    private func wake() {
        guard enabled else { return }
        quietFrames = 0
        if link?.isPaused != false { refresh() }
    }

    @objc private func workspaceChanged(_ note: Notification?) {
        sampleSettings(nil)
        refresh()
    }

    @objc private func pointerSizeChanged(_ note: Notification) {
        settlingReads = 4
        sampleSettings(nil)
    }

    // No display link or mouse event is needed for changes made via keyboard.
    // Keep sampling briefly after leaving Settings to allow a delayed commit.
    @objc private func sampleSettings(_ timer: Timer?) {
        guard enabled else { return }
        let setting = PointerSize.read()
        let next = setting ?? 1
        if zoom != next || usingDefault != (setting == nil) {
            zoom = next
            usingDefault = setting == nil
            let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
            let suffix = usingDefault ? " (default)" : ""
            statusButton?.toolTip = "CavaCursor \(version) · Pointer size \(Int((zoom * 100).rounded()))%\(suffix)"
            update(at: NSEvent.mouseLocation)
        }
        let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        if front == "com.apple.systempreferences" || front == "com.apple.SystemSettings" {
            settlingReads = 4
        } else if settlingReads > 0 {
            settlingReads -= 1
        }
        if settlingReads > 0 && settingsTimer == nil {
            let watch = Timer(timeInterval: 0.2, target: self, selector: #selector(sampleSettings(_:)),
                              userInfo: nil, repeats: true)
            RunLoop.main.add(watch, forMode: .common)
            settingsTimer = watch
        } else if settlingReads == 0 {
            settingsTimer?.invalidate()
            settingsTimer = nil
        }
    }

    @objc private func screensChanged(_ note: Notification) {
        display = nil
        link?.invalidate()
        link = nil
        workspaceChanged(nil)
    }

    private func refresh() {
        guard enabled else { return }
        quietFrames = 0
        update(at: NSEvent.mouseLocation)
        link?.isPaused = false
    }

    @objc private func tick(_ sender: CADisplayLink) {
        // A single fresh sample for this refresh, even with a high polling-rate mouse.
        let point = NSEvent.mouseLocation
        quietFrames = point == lastMouse ? quietFrames + 1 : 0
        if quietFrames <= 4 { update(at: point) }
        // A few final frames let the app under the pointer finish updating its cursor.
        if quietFrames >= 4 && !menuOpen && globalMonitor != nil { sender.isPaused = true }
    }

    private func update(at point: CGPoint) {
        lastMouse = point
        // AppKit y points up: use the top/left inclusive screen edges at shared borders.
        func contains(_ screen: NSScreen) -> Bool {
            let f = screen.frame
            return point.x >= f.minX && point.x < f.maxX && point.y > f.minY && point.y <= f.maxY
        }
        if display.map(contains) != true {
            let screens = NSScreen.screens
            // Accept an exact outer bottom edge when no adjoining display owns it.
            guard let next = screens.first(where: contains) ?? screens.first(where: { $0.frame.contains(point) }) else {
                if panel.isVisible { panel.orderOut(nil) }
                return
            }
            if display !== next {
                display = next
                link?.invalidate()
                let nextLink = next.displayLink(target: self, selector: #selector(tick(_:)))
                nextLink.add(to: .main, forMode: .common)
                link = nextLink
            }
        }
        guard let display else { return }
        let scale = display.backingScaleFactor
        guard let frame = Placement.frame(mouse: point, screen: display.frame, scale: scale,
                cursor: cursor.current(), dog: panel.dog.sprite(for: scale, zoom: zoom).outline,
                pointerScale: zoom) else {
            if panel.isVisible { panel.orderOut(nil) }
            return
        }
        if panel.frame.size != frame.size {
            panel.setFrame(frame, display: false, animate: false)
            panel.dog.setFrameSize(frame.size)
            panel.dog.setBoundsSize(frame.size)
            panel.dog.needsDisplay = true
            panel.displayIfNeeded()
        } else if panel.frame.origin != frame.origin {
            panel.setFrameOrigin(frame.origin)
        }
        if !panel.isVisible { panel.orderFrontRegardless() }
    }
}
