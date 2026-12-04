// Claude Badge — shows a colored badge in the window of the active Claude Desktop app
// (or any other app you configure), so you always know which profile you are working in.
//
// - Appears with a short glow when you switch to a configured app; hides for other apps.
// - Default position: horizontally centered in the title bar; stays centered on resize.
// - Draggable: dropped near the window center it snaps to the center, otherwise it sticks
//   to the nearer side edge. It is always clamped inside the window.
// - Does not chase the window: hidden while the window moves, shown again once it rests.
// - Menu bar: a pill in the same color shows the last active configured app while it has
//   a visible window; click it for the menu. Can be turned off ("Show in Menu Bar").
// - Right-click: reload / open configuration, reset position, launch at login, quit.
//
// Needs no Accessibility permission: window frames come from CGWindowListCopyWindowInfo,
// which reports window bounds without special privileges. No network access.
// Optional "Center on Active Pane": with Accessibility permission, a centered badge sits
// over the pane you work in (artifact panel, or the area right of the sidebar) instead of
// the window center. Off by default; without the permission nothing changes.
//
// Configuration: ~/.config/claude-badge/variants.json
//   { "variants": [ { "bundleId": "com.anthropic.claudefordesktop",
//                     "name": "Claude", "color": "#D97757" } ] }

import Cocoa
import ServiceManagement

// MARK: - Configuration

struct Variant {
    let name: String
    let color: NSColor
}

extension NSColor {
    convenience init(hex: Int) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xff) / 255,
            green: CGFloat((hex >> 8) & 0xff) / 255,
            blue: CGFloat(hex & 0xff) / 255,
            alpha: 1
        )
    }

    /// Parses "#RRGGBB" or "RRGGBB".
    convenience init?(hexString: String) {
        var s = hexString.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, s.allSatisfy(\.isHexDigit), let value = Int(s, radix: 16) else { return nil }
        self.init(hex: value)
    }
}

enum Config {
    private struct File: Decodable {
        struct Entry: Decodable {
            let bundleId: String
            let name: String
            let color: String
        }
        let variants: [Entry]
    }

    /// Used when no configuration file exists or it cannot be read: the official Claude app.
    static let fallback: [String: Variant] = [
        "com.anthropic.claudefordesktop": Variant(name: "Claude", color: NSColor(hex: 0xD97757)),
    ]

    /// Written by "Open Configuration…" when no file exists yet (same as the fallback).
    static let defaultFileContents = """
    {
      "variants": [
        { "bundleId": "com.anthropic.claudefordesktop", "name": "Claude", "color": "#D97757" }
      ]
    }

    """

    /// Fixed path, so the app (started by launchd without shell variables) and the
    /// install scripts always agree on it.
    static var url: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/claude-badge/variants.json")
    }

    static func load() -> [String: Variant] {
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch CocoaError.fileReadNoSuchFile {
            NSLog("Claude Badge: no configuration at \(url.path). Using the default configuration.")
            return fallback
        } catch {
            NSLog("Claude Badge: cannot read \(url.path): \(error). Using the default configuration.")
            return fallback
        }
        do {
            let file = try JSONDecoder().decode(File.self, from: data)
            var result: [String: Variant] = [:]
            for entry in file.variants {
                guard let color = NSColor(hexString: entry.color) else {
                    NSLog("Claude Badge: invalid color \"\(entry.color)\" for \(entry.bundleId), skipped")
                    continue
                }
                result[entry.bundleId] = Variant(name: entry.name, color: color)
            }
            return result.isEmpty ? fallback : result
        } catch {
            NSLog("Claude Badge: invalid JSON in \(url.path): \(error). Using the default configuration.")
            return fallback
        }
    }
}

// MARK: - Badge view

final class BadgeView: NSView {
    private var text = NSAttributedString()
    private var color = NSColor.gray
    static let height: CGFloat = 26
    static let paddingX: CGFloat = 12

    override var mouseDownCanMoveWindow: Bool { true }
    override var isFlipped: Bool { true }

    func configure(_ variant: Variant) -> NSSize {
        color = variant.color
        text = NSAttributedString(
            string: "●  \(variant.name)",
            attributes: [
                .font: NSFont.systemFont(ofSize: 12, weight: .semibold),
                .foregroundColor: NSColor.white,
            ]
        )
        wantsLayer = true
        layer?.cornerRadius = BadgeView.height / 2
        layer?.masksToBounds = true
        layer?.borderColor = NSColor.white.withAlphaComponent(0.9).cgColor
        needsDisplay = true
        return NSSize(width: ceil(text.size().width) + 2 * BadgeView.paddingX, height: BadgeView.height)
    }

    override func draw(_ dirtyRect: NSRect) {
        color.setFill()
        bounds.fill()
        let size = text.size()
        text.draw(at: NSPoint(x: BadgeView.paddingX, y: (bounds.height - size.height) / 2))
    }

    /// Short glow: a white border that fades out.
    func pulse() {
        guard let layer else { return }
        let anim = CABasicAnimation(keyPath: "borderWidth")
        anim.fromValue = 3
        anim.toValue = 0
        anim.duration = 0.7
        anim.timingFunction = CAMediaTimingFunction(name: .easeOut)
        layer.add(anim, forKey: "pulse")
    }
}

// MARK: - Menu bar pill

enum MenuBarPill {
    /// Pill image for the status item: colored capsule, white dot and name.
    static func image(for variant: Variant) -> NSImage {
        let text = NSAttributedString(
            string: variant.name,
            attributes: [
                .font: NSFont.systemFont(ofSize: 11, weight: .semibold),
                .foregroundColor: NSColor.white,
            ]
        )
        let textSize = text.size()
        let height: CGFloat = 18, dot: CGFloat = 6, pad: CGFloat = 8, gap: CGFloat = 5
        let width = ceil(pad + dot + gap + textSize.width + pad)
        let image = NSImage(size: NSSize(width: width, height: height), flipped: false) { rect in
            variant.color.setFill()
            NSBezierPath(roundedRect: rect, xRadius: height / 2, yRadius: height / 2).fill()
            NSColor.white.setFill()
            NSBezierPath(ovalIn: NSRect(x: pad, y: (height - dot) / 2, width: dot, height: dot)).fill()
            text.draw(at: NSPoint(x: pad + dot + gap, y: (height - textSize.height) / 2))
            return true
        }
        image.isTemplate = false
        image.accessibilityDescription = variant.name
        return image
    }
}

// MARK: - Pane locator (optional, needs Accessibility permission)

/// Finds the horizontal range of the pane you mainly work in, inside a Claude Desktop window:
/// the panel on the right (artifact, code) if one is open, otherwise the main area right of the
/// sidebar. Reads the app's accessibility tree; returns nil whenever it cannot tell, so the
/// caller falls back to the window center. Works on a private queue: accessibility calls are
/// synchronous requests to the other app and must not block the main thread.
final class PaneLocator {
    /// Pane range relative to the window's left edge, valid for a window of this width.
    struct Pane: Equatable {
        let minX: CGFloat
        let maxX: CGFloat
        let windowWidth: CGFloat
        var midX: CGFloat { (minX + maxX) / 2 }
    }

    private let queue = DispatchQueue(label: "de.oldentech.claude-badge.pane-locator")
    /// Main thread only: a lookup is running.
    private var busy = false
    /// Queue only: apps already asked to expose their web content tree.
    private var enabledPIDs = Set<pid_t>()
    /// Queue only: the main-area element found last, re-used while it still fits the window.
    private var cachedPrimary: (pid: pid_t, element: AXUIElement)?

    /// Upper bounds, so a huge or unusual tree can never stall the lookup.
    private static let maxDepth = 40
    private static let maxVisits = 600
    /// DOM class Claude Desktop gives its main area (everything right of the sidebar).
    private static let primaryClass = "dframe-pane-primary"

    static var isTrusted: Bool { AXIsProcessTrusted() }

    /// Looks up the pane of the window with `bounds` (CoreGraphics coordinates) of app `pid`
    /// and calls `completion` on the main thread. Skipped while a lookup is still running.
    func locate(pid: pid_t, bounds: CGRect, completion: @escaping (Pane?) -> Void) {
        guard !busy else { return }
        busy = true
        queue.async {
            let pane = self.find(pid: pid, bounds: bounds)
            DispatchQueue.main.async {
                self.busy = false
                completion(pane)
            }
        }
    }

    func forget() {
        queue.async { self.cachedPrimary = nil }
    }

    private func find(pid: pid_t, bounds: CGRect) -> Pane? {
        guard PaneLocator.isTrusted else { return nil }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.25)
        if enabledPIDs.insert(pid).inserted {
            // Chromium-based apps such as Claude Desktop build their web accessibility tree
            // only when an assistive app asks for it.
            AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        }

        let window = bounds.insetBy(dx: -2, dy: -2)
        var primary: AXUIElement?
        if let cached = cachedPrimary, cached.pid == pid,
           let f = PaneLocator.frame(cached.element), f.width > 0, window.contains(f) {
            primary = cached.element
        } else {
            cachedPrimary = nil
            let windows = PaneLocator.value(app, kAXWindowsAttribute) as? [AXUIElement] ?? []
            if let axWindow = windows.first(where: { PaneLocator.frame($0).map { PaneLocator.same($0, bounds) } ?? false }) {
                var visits = 0
                primary = PaneLocator.search(axWindow, depth: 0, visits: &visits, bounds: bounds) {
                    PaneLocator.classes($0).contains(PaneLocator.primaryClass)
                }
            }
            if let primary { cachedPrimary = (pid, primary) }
        }
        guard let primary, let primaryFrame = PaneLocator.frame(primary) else { return nil }

        // A region that starts clearly right of the main area's left edge is a side panel
        // (artifact, code, file viewer). The search stops at the first, outermost one.
        var visits = 0
        var panel: AXUIElement?
        for child in PaneLocator.children(primary) {
            panel = PaneLocator.search(child, depth: 0, visits: &visits, bounds: bounds) { element in
                guard PaneLocator.value(element, kAXSubroleAttribute) as? String == "AXLandmarkRegion",
                      let f = PaneLocator.frame(element)
                else { return false }
                return f.minX > primaryFrame.minX + 100 && f.width >= 200
            }
            if panel != nil { break }
        }
        let target = panel.flatMap(PaneLocator.frame) ?? primaryFrame
        let minX = max(target.minX, bounds.minX), maxX = min(target.maxX, bounds.maxX)
        guard maxX - minX >= 100 else { return nil }
        return Pane(minX: minX - bounds.minX, maxX: maxX - bounds.minX, windowWidth: bounds.width)
    }

    /// Depth-first search that only enters elements spanning most of the window height:
    /// the panes do, while messages, toolbars and buttons do not.
    private static func search(_ element: AXUIElement, depth: Int, visits: inout Int, bounds: CGRect,
                               match: (AXUIElement) -> Bool) -> AXUIElement? {
        visits += 1
        guard depth <= maxDepth, visits <= maxVisits, let f = frame(element),
              f.height >= bounds.height * 0.5, f.width >= 100
        else { return nil }
        if match(element) { return element }
        // The chat message list holds no panes.
        if value(element, kAXSubroleAttribute) as? String == "AXApplicationGroup" { return nil }
        for child in children(element) {
            if let found = search(child, depth: depth + 1, visits: &visits, bounds: bounds, match: match) {
                return found
            }
        }
        return nil
    }

    private static func value(_ element: AXUIElement, _ attribute: String) -> AnyObject? {
        var result: AnyObject?
        return AXUIElementCopyAttributeValue(element, attribute as CFString, &result) == .success ? result : nil
    }

    private static func children(_ element: AXUIElement) -> [AXUIElement] {
        value(element, kAXChildrenAttribute) as? [AXUIElement] ?? []
    }

    private static func classes(_ element: AXUIElement) -> [String] {
        value(element, "AXDOMClassList") as? [String] ?? []
    }

    /// Element frame in global top-left coordinates, the same space as CGWindowList bounds.
    private static func frame(_ element: AXUIElement) -> CGRect? {
        guard let p = value(element, kAXPositionAttribute), let s = value(element, kAXSizeAttribute),
              CFGetTypeID(p) == AXValueGetTypeID(), CFGetTypeID(s) == AXValueGetTypeID()
        else { return nil }
        var origin = CGPoint.zero, size = CGSize.zero
        guard AXValueGetValue(p as! AXValue, .cgPoint, &origin),
              AXValueGetValue(s as! AXValue, .cgSize, &size)
        else { return nil }
        return CGRect(origin: origin, size: size)
    }

    private static func same(_ a: CGRect, _ b: CGRect) -> Bool {
        abs(a.minX - b.minX) <= 2 && abs(a.minY - b.minY) <= 2
            && abs(a.width - b.width) <= 2 && abs(a.height - b.height) <= 2
    }
}

// MARK: - Controller

final class Controller: NSObject, NSWindowDelegate, NSMenuDelegate {
    private let panel: NSPanel
    private let view = BadgeView()
    private var timer: Timer?
    private var menuBarTimer: Timer?
    private var variants = Config.load()

    // Menu bar pill: last active configured app, shown while it has a visible window.
    private var statusItem: NSStatusItem?
    /// Last configured app that was frontmost; written only by activate().
    private var lastActiveID: String?
    private var menuBarShownID: String?
    private static let showMenuBarKey = "showMenuBar"
    private var showMenuBar: Bool {
        get { UserDefaults.standard.object(forKey: Controller.showMenuBarKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: Controller.showMenuBarKey) }
    }

    private var pid: pid_t?
    private var lastBounds: CGRect?

    // Center on Active Pane (optional, needs Accessibility permission).
    private let paneLocator = PaneLocator()
    /// Last pane found per app process, relative to its window.
    private var panes: [pid_t: PaneLocator.Pane] = [:]
    private var lastPaneLookup: TimeInterval = 0
    /// Moves of the badge before this time are ours (animations), not drags by the user.
    private var ignoreMovesUntil: TimeInterval = 0
    private static let centerOnPaneKey = "centerOnPane"
    private var centerOnPane: Bool {
        get { UserDefaults.standard.bool(forKey: Controller.centerOnPaneKey) }
        set { UserDefaults.standard.set(newValue, forKey: Controller.centerOnPaneKey) }
    }

    /// Where a centered badge is centered: the active pane if known, else the window center.
    private func centerX(in bounds: CGRect) -> CGFloat {
        guard centerOnPane, let pid, let pane = panes[pid], abs(pane.windowWidth - bounds.width) < 1,
              PaneLocator.isTrusted
        else { return bounds.midX }
        return bounds.minX + pane.midX
    }
    /// Monotonic time (system uptime) of the last window frame change.
    private var lastChange: TimeInterval = 0
    /// Set while the user drags the badge; the drop is handled in tick().
    private var userDragging = false
    private var hiddenForMove = false
    private var isProgrammaticMove = false

    /// What the badge is attached to horizontally. Raw values are persisted.
    enum Anchor: Int {
        case left = 0, right = 1, center = 2
    }

    /// Badge position relative to the window (CoreGraphics coordinates, y points down).
    /// `dx`: for .left/.right the distance of the near badge edge to that window edge (>= 0),
    ///       for .center the offset of the badge center from the window center (positive = right).
    /// `dy`: distance of the badge top from the window top.
    struct Placement {
        var dx: CGFloat
        var dy: CGFloat
        var anchor: Anchor
    }

    /// Centered in the title bar (26 pt badge in the ~42 pt Claude Desktop header).
    private static let defaultPlacement = Placement(dx: 0, dy: 8, anchor: .center)
    /// Dropped this close to the window center, the badge snaps to the exact center.
    private static let centerSnap: CGFloat = 40
    /// Minimum distance to the window edge when clamping.
    private static let margin: CGFloat = 4

    // Stored per app, key e.g. "placement.com.anthropic.claudefordesktop".
    private var bundleID: String?
    private var placementKey: String? { bundleID.map { "placement.\($0)" } }

    private var placement: Placement {
        guard let key = placementKey,
              let s = UserDefaults.standard.array(forKey: key) as? [Double], s.count == 3
        else { return Controller.defaultPlacement }
        // Values come from user defaults, which anyone can edit: reject non-finite or odd ones.
        guard s.allSatisfy({ $0.isFinite && abs($0) < 100_000 }),
              let raw = Int(exactly: s[2]), let anchor = Anchor(rawValue: raw)
        else { return Controller.defaultPlacement }
        return Placement(dx: s[0], dy: s[1], anchor: anchor)
    }

    private func store(_ p: Placement) {
        guard let key = placementKey else { return }
        UserDefaults.standard.set([Double(p.dx), Double(p.dy), Double(p.anchor.rawValue)], forKey: key)
    }

    /// Near the center: snap to the center. Otherwise attach to the nearer side edge.
    private func makePlacement(left: CGFloat, top: CGFloat, width: CGFloat, in bounds: CGRect) -> Placement {
        let dy = max(0, top - bounds.minY)
        let fromCenter = left + width / 2 - centerX(in: bounds)
        if abs(fromCenter) <= Controller.centerSnap {
            return Placement(dx: 0, dy: dy, anchor: .center)
        }
        if fromCenter > 0 {
            return Placement(dx: max(0, bounds.maxX - (left + width)), dy: dy, anchor: .right)
        }
        return Placement(dx: max(0, left - bounds.minX), dy: dy, anchor: .left)
    }

    override init() {
        panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 120, height: BadgeView.height),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        super.init()

        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.isMovableByWindowBackground = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.contentView = view
        panel.delegate = self

        let menu = NSMenu()
        menu.delegate = self
        view.menu = menu

        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(appActivated(_:)),
            name: NSWorkspace.didActivateApplicationNotification,
            object: nil
        )

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )

        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in self?.tick() }
        menuBarTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            self?.updateMenuBar()
        }

        refreshFrontmost(pulse: true)

        // Turned on, but the permission is missing, e.g. after an update with a new ad-hoc
        // signature: ask instead of silently centering on the window.
        if centerOnPane, !PaneLocator.isTrusted {
            _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        }
    }

    /// Display arrangement or resolution changed: the CG-to-Cocoa conversion changed too.
    @objc private func screensChanged() {
        // The window may have been moved by the system too: hide and let tick() re-show the
        // badge once the window frame is stable again.
        guard pid != nil else { return }
        hide()
        lastBounds = nil
    }

    // MARK: App switching

    @objc private func appActivated(_ note: Notification) {
        guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              app != NSRunningApplication.current  // e.g. while our own alert is shown
        else { return }
        activate(app, pulse: true)
    }

    private func refreshFrontmost(pulse: Bool) {
        if let front = NSWorkspace.shared.frontmostApplication {
            activate(front, pulse: pulse)
        }
    }

    private func activate(_ app: NSRunningApplication, pulse: Bool) {
        // Forget the previous app's window, so tick() notices this app's window appearing.
        lastBounds = nil
        guard let id = app.bundleIdentifier, let variant = variants[id] else {
            pid = nil
            bundleID = nil
            hide()
            return
        }
        pid = app.processIdentifier
        bundleID = id
        lastActiveID = id
        updateMenuBar()
        panel.setContentSize(view.configure(variant))
        hiddenForMove = false
        guard let bounds = frontWindowBounds() else {
            hide()
            return
        }
        lastBounds = bounds
        show(at: bounds, pulse: pulse)
    }

    // MARK: Window tracking

    /// Frontmost normal window (layer 0) of the active app, in CoreGraphics coordinates.
    /// Sheets and dialogs (e.g. a save panel) are windows of the same app that lie inside one
    /// of its larger windows further back; they are skipped, so the badge stays on the window.
    private func frontWindowBounds() -> CGRect? {
        guard let pid else { return nil }
        let own = Controller.visibleWindows().filter { $0.pid == pid }.map(\.bounds)  // front to back
        for (i, bounds) in own.enumerated()
        where !own[(i + 1)...].contains(where: { $0 != bounds && $0.contains(bounds) }) {
            return bounds
        }
        return own.first
    }

    /// Visible normal windows (layer 0, at least 200 × 150) on the current Space, front to back.
    private static func visibleWindows() -> [(pid: pid_t, bounds: CGRect)] {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
            as? [[String: Any]]
        else { return [] }
        return list.compactMap { info in
            guard let pid = info[kCGWindowOwnerPID as String] as? pid_t,
                  (info[kCGWindowLayer as String] as? Int) == 0,
                  let dict = info[kCGWindowBounds as String] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation: dict as CFDictionary),
                  rect.width > 200, rect.height > 150
            else { return nil }
            return (pid, rect)
        }
    }

    private func tick() {
        guard pid != nil else { return }
        // Drag ended: re-place the badge so snapping and clamping apply to the drop.
        if userDragging, NSEvent.pressedMouseButtons & 1 == 0 {
            // Use the final frame: the last move notification can arrive after mouse-up.
            userDragging = false
            if let lastBounds, panel.isVisible {
                storePanelPlacement(in: lastBounds)
                show(at: lastBounds, pulse: false)
            }
        }
        guard let bounds = frontWindowBounds() else {
            lastBounds = nil
            hide()
            return
        }
        lookUpPane(in: bounds)
        if bounds != lastBounds {
            // Window is moving or resizing: hide instead of chasing it.
            lastBounds = bounds
            lastChange = ProcessInfo.processInfo.systemUptime
            if panel.isVisible {
                hiddenForMove = true
                hide()
            } else if !hiddenForMove {
                hiddenForMove = true
            }
        } else if hiddenForMove, ProcessInfo.processInfo.systemUptime - lastChange > 0.25 {
            hiddenForMove = false
            show(at: bounds, pulse: false)
        }
    }

    /// Asks for the active pane about three times a second and moves a visible badge along
    /// when it changes, e.g. when the artifact panel opens or a divider is dragged.
    private func lookUpPane(in bounds: CGRect) {
        guard centerOnPane, let pid, !userDragging, PaneLocator.isTrusted else { return }
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastPaneLookup >= 0.3 else { return }
        lastPaneLookup = now
        paneLocator.locate(pid: pid, bounds: bounds) { [weak self] pane in
            // A failed lookup (timeout, window in motion) keeps the last pane instead of
            // letting the badge jump to the window center and back.
            guard let self, let pane, self.pid == pid, self.centerOnPane, self.panes[pid] != pane else { return }
            self.panes[pid] = pane
            // Only a centered badge follows the pane; a hidden one picks it up when shown.
            if self.placement.anchor == .center, self.panel.isVisible, !self.userDragging,
               let current = self.lastBounds, current == bounds {
                self.show(at: current, pulse: false, animated: true)
            }
        }
    }

    // MARK: Showing

    private func show(at bounds: CGRect, pulse: Bool, animated: Bool = false) {
        let size = panel.frame.size
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        let p = placement
        var cgX: CGFloat
        switch p.anchor {
        case .left: cgX = bounds.minX + p.dx
        case .right: cgX = bounds.maxX - p.dx - size.width
        case .center: cgX = centerX(in: bounds) + p.dx - size.width / 2
        }
        var cgY = bounds.minY + p.dy

        // Keep it inside the window, even if the window is now smaller than when placed.
        let m = Controller.margin
        cgX = min(max(cgX, bounds.minX + m), max(bounds.minX + m, bounds.maxX - m - size.width))
        cgY = min(max(cgY, bounds.minY + m), max(bounds.minY + m, bounds.maxY - m - size.height))

        let origin = NSPoint(x: cgX, y: primaryHeight - (cgY + size.height))
        let wasVisible = panel.isVisible && panel.alphaValue > 0
        if animated, wasVisible {
            // Slide to the new pane. The mouse may be down meanwhile (the user drags a divider
            // in Claude), so the moves during the slide must not count as a drag of the badge.
            ignoreMovesUntil = ProcessInfo.processInfo.systemUptime + 0.4
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.2
                ctx.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                panel.animator().setFrame(NSRect(origin: origin, size: size), display: true)
            }
            return
        }
        isProgrammaticMove = true
        panel.setFrameOrigin(origin)
        isProgrammaticMove = false

        panel.orderFrontRegardless()
        if !wasVisible {
            panel.alphaValue = 0
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.15
                panel.animator().alphaValue = 1
            }
        }
        if pulse { view.pulse() }
    }

    private func hide() {
        panel.orderOut(nil)
    }

    // MARK: Dragging by the user

    func windowDidMove(_ notification: Notification) {
        // Only real drags count; moves by the system (e.g. a display disconnects) are ignored.
        guard !isProgrammaticMove, ProcessInfo.processInfo.systemUptime >= ignoreMovesUntil,
              NSEvent.pressedMouseButtons & 1 != 0, let bounds = lastBounds else { return }
        userDragging = true
        storePanelPlacement(in: bounds)
    }

    private func storePanelPlacement(in bounds: CGRect) {
        let f = panel.frame
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        let cgTop = primaryHeight - f.maxY
        store(makePlacement(left: f.minX, top: cgTop, width: f.width, in: bounds))
    }

    // MARK: Menu bar

    private func runningApp(_ bundleID: String) -> NSRunningApplication? {
        NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first { !$0.isTerminated }
    }

    /// Picks the app for the menu bar pill: the last active configured app if it has a visible
    /// window, otherwise the configured app whose window is frontmost, otherwise none.
    private func updateMenuBar() {
        var chosen: String?
        if showMenuBar {
            let windowPIDs = Controller.visibleWindows().map(\.pid)  // front to back, one fetch
            let configured = NSWorkspace.shared.runningApplications.filter {
                $0.bundleIdentifier.map { variants[$0] != nil } == true
            }
            func hasWindow(_ app: NSRunningApplication) -> Bool { windowPIDs.contains(app.processIdentifier) }
            if let id = lastActiveID, variants[id] != nil, let app = runningApp(id), hasWindow(app) {
                chosen = id
            } else {
                chosen = windowPIDs.lazy
                    .compactMap { pid in configured.first { $0.processIdentifier == pid }?.bundleIdentifier }
                    .first
            }
        }
        guard chosen != menuBarShownID else { return }
        menuBarShownID = chosen

        guard let chosen, let variant = variants[chosen] else {
            statusItem?.isVisible = false
            return
        }
        // Created once and only shown/hidden, so macOS keeps its place in the menu bar
        // (including a position the user chose with Cmd-drag).
        let item = statusItem ?? {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
            item.autosaveName = "ClaudeBadgeMenuBarPill"
            let menu = NSMenu()
            menu.delegate = self
            item.menu = menu
            statusItem = item
            return item
        }()
        item.button?.image = MenuBarPill.image(for: variant)
        item.button?.toolTip = variant.name
        item.isVisible = true
    }

    @objc private func bringToFront() {
        guard let id = menuBarShownID, let url = runningApp(id)?.bundleURL else { return }
        // Opening the running app activates it reliably, also from a background accessory app.
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: config) { _, error in
            if let error { NSLog("Claude Badge: cannot activate \(id): \(error)") }
        }
    }

    @objc private func toggleCenterOnPane() {
        if centerOnPane, !PaneLocator.isTrusted {
            // Switched on but not allowed yet: only the user can allow it in System Settings.
            openAccessibilitySettings()
            return
        }
        centerOnPane.toggle()
        // Turning it on means "keep it centered": drop a side-edge position of this app.
        if centerOnPane, let key = placementKey, placement.anchor != .center {
            UserDefaults.standard.removeObject(forKey: key)
        }
        panes.removeAll()
        paneLocator.forget()
        lastPaneLookup = 0
        if centerOnPane, !PaneLocator.isTrusted {
            // Adds Claude Badge to the Accessibility list and offers to open System Settings.
            _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        }
        if let bounds = lastBounds, panel.isVisible { show(at: bounds, pulse: false) }
    }

    private func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func toggleMenuBar() {
        showMenuBar.toggle()
        menuBarShownID = nil
        if !showMenuBar { statusItem?.isVisible = false }
        updateMenuBar()
    }

    // MARK: Context menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if menu === statusItem?.menu, let id = menuBarShownID, let variant = variants[id] {
            menu.addItem(withTitle: "Show \(variant.name)", action: #selector(bringToFront), keyEquivalent: "").target = self
            menu.addItem(.separator())
        }
        menu.addItem(withTitle: "Reset Position", action: #selector(resetPosition(_:)), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Reload Configuration", action: #selector(reloadConfig), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Open Configuration…", action: #selector(openConfig), keyEquivalent: "").target = self
        let login = menu.addItem(withTitle: "Launch at Login", action: #selector(toggleLogin), keyEquivalent: "")
        login.target = self
        if Controller.installedByHomebrew {
            // The app path changes with every brew upgrade, which would orphan a login item.
            login.title = "Launch at Login: brew services start claude-badge"
            login.action = nil
        } else {
            switch SMAppService.mainApp.status {
            case .enabled: login.state = .on
            case .requiresApproval:
                login.state = .mixed
                login.title = "Launch at Login (allow in System Settings…)"
            default: login.state = .off
            }
        }
        let menuBar = menu.addItem(withTitle: "Show in Menu Bar", action: #selector(toggleMenuBar), keyEquivalent: "")
        menuBar.target = self
        menuBar.state = showMenuBar ? .on : .off
        let pane = menu.addItem(withTitle: "Center on Active Pane", action: #selector(toggleCenterOnPane), keyEquivalent: "")
        pane.target = self
        if centerOnPane, !PaneLocator.isTrusted {
            pane.state = .mixed
            pane.title = "Center on Active Pane (allow in System Settings…)"
        } else {
            pane.state = centerOnPane ? .on : .off
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Claude Badge", action: #selector(quit), keyEquivalent: "").target = self
    }

    /// From the menu bar pill: the app the pill shows. From the badge: the frontmost app.
    @objc private func resetPosition(_ sender: NSMenuItem) {
        let fromMenuBar = sender.menu === statusItem?.menu
        guard let id = fromMenuBar ? menuBarShownID : bundleID else { return }
        UserDefaults.standard.removeObject(forKey: "placement.\(id)")
        if id == bundleID, let bounds = lastBounds { show(at: bounds, pulse: true) }
    }

    @objc private func reloadConfig() {
        variants = Config.load()
        menuBarShownID = nil
        refreshFrontmost(pulse: true)
        updateMenuBar()
    }

    @objc private func openConfig() {
        let url = Config.url
        if !FileManager.default.fileExists(atPath: url.path) {
            do {
                try FileManager.default.createDirectory(
                    at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try Config.defaultFileContents.write(to: url, atomically: true, encoding: .utf8)
            } catch {
                NSLog("Claude Badge: cannot create \(url.path): \(error)")
                return
            }
        }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    /// Installed by the Homebrew formula: the bundle lives in a versioned Cellar folder.
    private static var installedByHomebrew: Bool {
        Bundle.main.bundleURL.resolvingSymlinksInPath().path.contains("/Cellar/claude-badge/")
    }

    @objc private func toggleLogin() {
        let service = SMAppService.mainApp
        if service.status == .requiresApproval {
            // Registered but switched off in System Settings: only the user can allow it there.
            SMAppService.openSystemSettingsLoginItems()
            return
        }
        do {
            if service.status == .enabled {
                try service.unregister()
            } else {
                try service.register()
            }
        } catch {
            NSLog("Claude Badge: login item: \(error)")
            let alert = NSAlert()
            alert.messageText = "Launch at Login could not be changed"
            alert.informativeText = error.localizedDescription
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
        }
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}

// MARK: - Start

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let controller = Controller()
app.run()
