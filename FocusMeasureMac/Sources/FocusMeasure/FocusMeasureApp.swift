import AppKit
import SwiftUI
import WebKit
import UserNotifications

@MainActor
private final class HeaderLayoutState: ObservableObject {
    @Published var headerHeight: CGFloat = 110
    @Published var interactiveRects: [CGRect] = []
}

@MainActor
private final class StatusBarController: NSObject, ObservableObject {
    private var statusItem: NSStatusItem?
    private var statusHeaderItem: NSMenuItem?
    private var tickTimer: Timer?
    weak var webView: WKWebView?

    private var isRunning = false
    private var endsAtMs: Double = 0
    private var remainingSec: Double = 0
    private var sessionName = "Focus session"
    private var lastTitle = ""
    private var lastRunning: Bool?

    private func ensureStatusItem() -> NSStatusItem {
        if let existing = statusItem {
            return existing
        }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.autosaveName = "StilltimeStatusBarTimer"
        item.isVisible = false

        let menu = NSMenu()
        let header = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        menu.addItem(NSMenuItem.separator())

        let openItem = NSMenuItem(title: "Show Carpediem Window", action: #selector(showMainWindow), keyEquivalent: "")
        openItem.target = self
        menu.addItem(openItem)

        let hideItem = NSMenuItem(title: "Hide from Status Bar", action: #selector(hideFromStatusBar), keyEquivalent: "")
        hideItem.target = self
        menu.addItem(hideItem)

        item.menu = menu
        statusItem = item
        statusHeaderItem = header
        return item
    }

    func update(visible: Bool, running: Bool, endsAtMs: Double, remainingSec: Double, name: String) {
        guard visible else {
            hide()
            return
        }

        self.isRunning = running
        self.endsAtMs = endsAtMs
        self.remainingSec = remainingSec
        self.sessionName = name

        let item = ensureStatusItem()

        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let labelName = trimmedName.isEmpty ? "Focus session" : trimmedName
        statusHeaderItem?.title = "\(running ? "Focusing" : "Paused"): \(labelName)"

        refreshButton()
        item.isVisible = true

        tickTimer?.invalidate()
        tickTimer = nil
        if running {
            let t = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.refreshButton()
                }
            }
            RunLoop.main.add(t, forMode: .common)
            tickTimer = t
        }
    }

    func hide() {
        tickTimer?.invalidate()
        tickTimer = nil
        statusItem?.isVisible = false
        lastTitle = ""
        lastRunning = nil
    }

    private func refreshButton() {
        guard let button = statusItem?.button else { return }
        let left: Int
        if isRunning {
            let nowMs = Date().timeIntervalSince1970 * 1000.0
            left = max(0, Int(ceil((endsAtMs - nowMs) / 1000.0)))
        } else {
            left = max(0, Int(remainingSec))
        }

        let h = left / 3600
        let m = (left % 3600) / 60
        let s = left % 60
        let formatted = h > 0
            ? String(format: "%02d:%02d:%02d", h, m, s)
            : String(format: "%02d:%02d", m, s)

        if lastRunning != isRunning {
            let symbolName = isRunning ? "timer" : "pause.circle"
            let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .medium)
            if let img = NSImage(systemSymbolName: symbolName, accessibilityDescription: "Carpediem")?.withSymbolConfiguration(config) {
                img.isTemplate = true
                button.image = img
                button.imagePosition = .imageLeading
            }
            lastRunning = isRunning
        }

        if lastTitle != formatted {
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium)
            ]
            button.attributedTitle = NSAttributedString(string: " \(formatted)", attributes: attrs)
            lastTitle = formatted
        }
    }

    @objc private func showMainWindow() {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.windows.first?.makeKeyAndOrderFront(nil)
    }

    @objc private func hideFromStatusBar() {
        hide()
        Task { @MainActor in
            _ = try? await self.webView?.evaluateJavaScript("window.setStatusBarEnabled && window.setStatusBarEnabled(false);")
        }
    }
}

@main
struct FocusMeasureApp: App {
    @StateObject private var statusBar = StatusBarController()

    var body: some Scene {
        WindowGroup {
            FocusWindow(statusBar: statusBar)
                .frame(minWidth: 760, minHeight: 680)
                .ignoresSafeArea()
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1120, height: 850)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(replacing: .appInfo) {
                Button("About Carpediem") {
                    NSApp.orderFrontStandardAboutPanel(options: [
                        .applicationName: "Carpediem",
                        .applicationVersion: "1.0.0",
                        .version: "Focus timer and session dashboard"
                    ])
                }
            }
        }
    }
}

private struct FocusWindow: View {
    @ObservedObject var statusBar: StatusBarController
    @StateObject private var layoutState = HeaderLayoutState()

    var body: some View {
        ZStack(alignment: .top) {
            FocusWebView(layoutState: layoutState, statusBar: statusBar)
                .ignoresSafeArea()

            WindowDragArea(layoutState: layoutState)
                .frame(height: max(0, layoutState.headerHeight))
                .ignoresSafeArea()
        }
    }
}

private struct WindowDragArea: NSViewRepresentable {
    @ObservedObject var layoutState: HeaderLayoutState

    func makeNSView(context: Context) -> DragNSView {
        let view = DragNSView()
        view.layoutState = layoutState
        return view
    }

    func updateNSView(_ nsView: DragNSView, context: Context) {
        nsView.layoutState = layoutState
    }
}

private final class DragNSView: NSView {
    var layoutState: HeaderLayoutState?

    override var isFlipped: Bool { true }
    override var mouseDownCanMoveWindow: Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? {
        // In AppKit, hitTest receives point in superview coordinates.
        // Convert to self's local flipped coordinates where (0,0) is top-left.
        let localPoint = superview != nil ? convert(point, from: superview) : point

        // If click is outside this view, ignore
        guard bounds.contains(localPoint) else { return nil }

        // Leave top-left macOS traffic light buttons (close, minimize, zoom) directly clickable
        if localPoint.x < 78 && localPoint.y < 36 {
            return nil
        }

        // Pass through mouse clicks and hover directly to WKWebView if over interactive buttons/nav
        if let rects = layoutState?.interactiveRects {
            for rect in rects {
                if rect.insetBy(dx: -4, dy: -4).contains(localPoint) {
                    return nil
                }
            }
        }

        // Header background area: capture mouse event to move window
        return self
    }

    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 {
            window?.zoom(nil)
        } else {
            window?.performDrag(with: event)
        }
    }
}

private final class FocusWKWebView: WKWebView {
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let window = self.window else { return }
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.styleMask.insert(.fullSizeContentView)
        // Disallow moving by window background so clicks in the body never drag the window
        window.isMovableByWindowBackground = false
        window.backgroundColor = .clear
    }
}

private struct FocusWebView: NSViewRepresentable {
    let layoutState: HeaderLayoutState
    let statusBar: StatusBarController

    func makeNSView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()

        let contentController = WKUserContentController()
        contentController.add(context.coordinator, name: "dragLayout")
        contentController.add(context.coordinator, name: "notify")
        contentController.add(context.coordinator, name: "statusBar")
        configuration.userContentController = contentController

        let webView = FocusWKWebView(frame: .zero, configuration: configuration)
        webView.setValue(false, forKey: "drawsBackground")
        context.coordinator.webView = webView
        statusBar.webView = webView
        webView.navigationDelegate = context.coordinator

        if let page = Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "Web") {
            webView.loadFileURL(page, allowingReadAccessTo: page.deletingLastPathComponent())
        } else {
            webView.loadHTMLString("<h2>Focus app files are missing.</h2>", baseURL: nil)
        }
        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(layoutState: layoutState, statusBar: statusBar)
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler, UNUserNotificationCenterDelegate {
        weak var webView: WKWebView?
        let layoutState: HeaderLayoutState
        let statusBar: StatusBarController
        private var pageLoaded = false

        init(layoutState: HeaderLayoutState, statusBar: StatusBarController) {
            self.layoutState = layoutState
            self.statusBar = statusBar
            super.init()
            let center = UNUserNotificationCenter.current()
            center.delegate = self
            center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
        }

        func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
            completionHandler([.banner, .sound, .list])
        }

        private func postNotification(title: String, subtitle: String, body: String) {
            // 1. Direct macOS notification via AppleScript (always delivers immediately, never blocked by bundle permissions)
            DispatchQueue.global(qos: .userInitiated).async {
                let cleanTitle = title.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
                let cleanSubtitle = subtitle.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
                let cleanBody = body.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")

                var scriptText = "display notification \"\(cleanBody)\" with title \"\(cleanTitle)\""
                if !cleanSubtitle.isEmpty {
                    scriptText += " subtitle \"\(cleanSubtitle)\""
                }
                scriptText += " sound name \"Glass\""

                var err: NSDictionary?
                NSAppleScript(source: scriptText)?.executeAndReturnError(&err)
            }

            // 2. Also dispatch via modern UNUserNotificationCenter
            let center = UNUserNotificationCenter.current()
            let content = UNMutableNotificationContent()
            content.title = title
            if !subtitle.isEmpty {
                content.subtitle = subtitle
            }
            content.body = body
            content.sound = .default
            let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
            center.add(request) { _ in }
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            if message.name == "statusBar" {
                let dict = message.body as? [String: Any] ?? [:]
                let visible = dict["visible"] as? Bool ?? false
                let running = dict["running"] as? Bool ?? false
                let endsAtMs = (dict["endsAt"] as? NSNumber)?.doubleValue ?? 0
                let remainingSec = (dict["remaining"] as? NSNumber)?.doubleValue ?? 0
                let name = dict["name"] as? String ?? "Focus session"
                if Thread.isMainThread {
                    MainActor.assumeIsolated {
                        self.statusBar.update(
                            visible: visible,
                            running: running,
                            endsAtMs: endsAtMs,
                            remainingSec: remainingSec,
                            name: name
                        )
                    }
                } else {
                    DispatchQueue.main.async {
                        self.statusBar.update(
                            visible: visible,
                            running: running,
                            endsAtMs: endsAtMs,
                            remainingSec: remainingSec,
                            name: name
                        )
                    }
                }
                return
            }

            if message.name == "notify" {
                let dict = message.body as? [String: Any] ?? [:]

                if let action = dict["action"] as? String, action == "requestPermission" {
                    UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
                    return
                }

                let title = dict["title"] as? String ?? "Done focusing"
                let subtitle = dict["subtitle"] as? String ?? ""
                let body = dict["body"] as? String ?? ""

                NSSound(named: "Glass")?.play()

                if !NSApp.isActive {
                    NSApp.requestUserAttention(.informationalRequest)
                }

                self.postNotification(title: title, subtitle: subtitle, body: body)
                return
            }

            guard message.name == "dragLayout",
                  let dict = message.body as? [String: Any] else { return }

            let height = (dict["height"] as? NSNumber)?.doubleValue ?? 110.0
            let buttonDicts = dict["buttons"] as? [[String: Any]] ?? []

            let rects: [CGRect] = buttonDicts.compactMap { b in
                guard let x = (b["x"] as? NSNumber)?.doubleValue,
                      let y = (b["y"] as? NSNumber)?.doubleValue,
                      let w = (b["width"] as? NSNumber)?.doubleValue,
                      let h = (b["height"] as? NSNumber)?.doubleValue else { return nil }
                return CGRect(x: x, y: y, width: w, height: h)
            }

            Task { @MainActor in
                self.layoutState.headerHeight = CGFloat(height)
                self.layoutState.interactiveRects = rects
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            pageLoaded = true
            webView.evaluateJavaScript("window.reportHeaderLayout && window.reportHeaderLayout(); window.syncStatusBar && window.syncStatusBar(true);")
        }
    }
}
