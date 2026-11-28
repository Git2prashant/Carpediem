import AppKit
import SwiftUI
import WebKit
import UserNotifications

@MainActor
private final class HeaderLayoutState: ObservableObject {
    @Published var headerHeight: CGFloat = 110
    @Published var interactiveRects: [CGRect] = []
}

@main
struct FocusMeasureApp: App {
    var body: some Scene {
        WindowGroup {
            FocusWindow()
                .frame(minWidth: 760, minHeight: 680)
                .ignoresSafeArea()
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1120, height: 850)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(replacing: .appInfo) {
                Button("About Stilltime Focus") {
                    NSApp.orderFrontStandardAboutPanel(options: [
                        .applicationName: "Stilltime Focus",
                        .applicationVersion: "1.0.0",
                        .version: "Focus timer and session dashboard"
                    ])
                }
            }
        }
    }
}

private struct FocusWindow: View {
    @StateObject private var layoutState = HeaderLayoutState()

    var body: some View {
        ZStack(alignment: .top) {
            FocusWebView(layoutState: layoutState)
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

    func makeNSView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()

        let contentController = WKUserContentController()
        contentController.add(context.coordinator, name: "dragLayout")
        contentController.add(context.coordinator, name: "notify")
        configuration.userContentController = contentController

        let webView = FocusWKWebView(frame: .zero, configuration: configuration)
        webView.setValue(false, forKey: "drawsBackground")
        context.coordinator.webView = webView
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
        Coordinator(layoutState: layoutState)
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler, UNUserNotificationCenterDelegate {
        weak var webView: WKWebView?
        let layoutState: HeaderLayoutState
        private var pageLoaded = false

        init(layoutState: HeaderLayoutState) {
            self.layoutState = layoutState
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
            webView.evaluateJavaScript("window.reportHeaderLayout && window.reportHeaderLayout();")
        }
    }
}
