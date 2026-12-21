import SwiftUI
import WebKit

struct WebTap: Equatable {
    let id = UUID()
    let point: CGPoint
}

struct WebTile: NSViewRepresentable {
    let widget: CustomWidget
    let tile: Tile
    var motion = false
    var interactive = false
    var hovered = false
    var pressed = false
    var tap: WebTap?
    @ObservedObject var feeds = WebFeeds.shared

    func makeNSView(context: Context) -> WidgetBrowser { WidgetBrowser() }

    func updateNSView(_ browser: WidgetBrowser, context: Context) {
        browser.present(
            widget, stacked: tile.stacked, motion: motion && !context.environment.accessibilityReduceMotion,
            interactive: interactive,
            hovered: hovered, pressed: pressed, tap: tap, readings: feeds.readings)
    }

    static func dismantleNSView(_ browser: WidgetBrowser, coordinator: ()) { browser.shutdown() }
}

// A widget gets a sandboxed document, no native message handlers, and only its own feed snapshots.
// Locky owns hit-testing, so the page never captures keyboard input or the system pointer.
final class WidgetBrowser: WKWebView, WKNavigationDelegate, WKUIDelegate {
    override var acceptsFirstResponder: Bool { false }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    private var current: CustomWidget?
    private var ready = false
    private var frameStarted = false
    private var lastTap: UUID?
    private var payload: [String: Any] = [:]
    private struct State: Equatable {
        let stacked, motion, interactive, hovered, pressed: Bool
        let readings: [WebReading?]
    }
    private var lastState: State?
    private var sent = false
    private var rules: WKContentRuleList?
    private var pageLoad: WKNavigation?
    private weak var failureLabel: NSTextField?
    private var failed = false
    private var retry: Task<Void, Never>?
    private var failures: [TimeInterval] = []
    private(set) var issue: String?
    var loaded: Bool { ready && !failed }

    private static let blockExternal = """
        [{"trigger":{"url-filter":"^https?://"},"action":{"type":"block"}},
         {"trigger":{"url-filter":"^file:"},"action":{"type":"block"}},
         {"trigger":{"url-filter":"^wss?://"},"action":{"type":"block"}}]
        """

    init() {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.preferences.javaScriptCanOpenWindowsAutomatically = false
        config.mediaTypesRequiringUserActionForPlayback = .all
        config.allowsAirPlayForMediaPlayback = false
        super.init(frame: .zero, configuration: config)
        navigationDelegate = self
        uiDelegate = self
        setValue(false, forKey: "drawsBackground")
        WKContentRuleListStore.default().compileContentRuleList(
            forIdentifier: "Locky-widget-v2",
            encodedContentRuleList: Self.blockExternal
        ) { [weak self] list, _ in
            guard let self else { return }
            guard let list else {
                self.fail("Content filter unavailable")
                return
            }
            self.rules = list
            self.configuration.userContentController.add(list)
            self.start()
        }
    }

    required init?(coder: NSCoder) { nil }

    func present(
        _ widget: CustomWidget, stacked: Bool, motion: Bool, interactive: Bool,
        hovered: Bool = false, pressed: Bool = false, tap: WebTap? = nil,
        readings: [WebSource: WebReading]
    ) {
        let changed = current != widget
        if changed {
            retry?.cancel()
            failures.removeAll()
            current = widget
            lastTap = tap?.id
            lastState = nil
            sent = false
            ready = false
            start()
        }
        let inputs = widget.sources ?? []
        let state = State(
            stacked: stacked, motion: motion, interactive: interactive,
            hovered: hovered, pressed: pressed, readings: inputs.map { readings[$0] })
        if lastState != state {
            // Hovering and pressing change the controls, not the JSON feed.
            if lastState?.readings != state.readings {
                var sources: [String: Any] = [:]
                for (source, reading) in zip(inputs, state.readings) {
                    sources[source.name] = (reading ?? WebReading()).payload
                }
                payload["sources"] = sources
            }
            payload["stacked"] = stacked
            payload["motion"] = motion
            payload["interactive"] = interactive
            payload["hovered"] = hovered
            payload["pressed"] = pressed
            lastState = state
            sent = false
        }
        if let tap, tap.id != lastTap {
            lastTap = tap.id
            if interactive && ready {
                send(tap: tap)
                return
            }
        }
        send()
    }

    private func send(tap: WebTap? = nil) {
        guard ready, !failed, let pageLoad else { return }
        guard tap != nil || !sent else { return }
        sent = true
        var arguments: [String: Any] = ["state": payload]
        if let point = tap?.point { arguments["tap"] = ["x": Double(point.x), "y": Double(point.y)] }
        callAsyncJavaScript(
            "window.deliver(state, typeof tap === 'undefined' ? null : tap)",
            arguments: arguments, in: nil, in: .page
        ) { [weak self, weak pageLoad] result in
            guard let self, let pageLoad, self.pageLoad === pageLoad, self.ready else { return }
            if case .failure = result { self.retryLoad("Widget update failed") }
        }
    }

    private func start() {
        guard let current, rules != nil else { return }
        ready = false
        sent = false
        failureLabel?.removeFromSuperview()
        issue = nil
        failed = false
        frameStarted = false
        pageLoad = loadHTMLString(Self.document(current), baseURL: nil)
        if pageLoad == nil { retryLoad("Widget failed to load") }
    }

    func shutdown() {
        retry?.cancel()
        current = nil
        lastState = nil
        payload.removeAll()
        pageLoad = nil
        ready = false
        stopLoading()
        navigationDelegate = nil
        uiDelegate = nil
    }

    private func retryLoad(_ message: String) {
        guard !failed, current != nil, rules != nil else { return }
        let now = ProcessInfo.processInfo.systemUptime
        failures.removeAll { now - $0 >= 60 }
        guard failures.count < 2 else {
            fail(message)
            return
        }
        failures.append(now)
        fail("Restarting widget…")
        let delay = failures.count == 1 ? 350 : 1000
        retry = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: .milliseconds(delay)) } catch { return }
            guard !Task.isCancelled else { return }
            self?.start()
        }
    }

    private func fail(_ text: String) {
        guard !failed else { return }
        issue = text
        failed = true
        pageLoad = nil
        ready = false
        stopLoading()
        let label = NSTextField(labelWithString: text)
        label.alignment = .center
        label.textColor = .white
        label.backgroundColor = .darkGray
        label.drawsBackground = true
        label.frame = bounds
        label.autoresizingMask = [.width, .height]
        failureLabel = label
        addSubview(label)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { retryLoad("Widget stopped") }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard let navigation, navigation === pageLoad else { return }
        ready = true
        send()
    }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        if let navigation, navigation === pageLoad { retryLoad("Widget failed to load") }
    }
    func webView(
        _ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error
    ) {
        if let navigation, navigation === pageLoad { retryLoad("Widget failed to load") }
    }
    func webView(
        _ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void
    ) {
        let url = navigationAction.request.url?.absoluteString ?? ""
        if url == "about:srcdoc", !frameStarted, navigationAction.targetFrame?.isMainFrame == false {
            frameStarted = true
            decisionHandler(.allow)
        } else {
            decisionHandler(!ready && url == "about:blank" ? .allow : .cancel)
        }
    }

    func webView(
        _ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin,
        initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType,
        decisionHandler: @escaping @MainActor (WKPermissionDecision) -> Void
    ) {
        decisionHandler(.deny)
    }

    static func document(_ widget: CustomWidget) -> String {
        let nonce = UUID().uuidString
        func encode(_ text: String?) -> String { Data((text ?? "").utf8).base64EncodedString() }
        let inner = """
            <!doctype html><meta charset="utf-8">
            <style>
            *{box-sizing:border-box}html,body,#root{margin:0;width:100%;height:100%;overflow:hidden}
            body{color:white;font:13px -apple-system,sans-serif;user-select:none}
            html[data-motion=off] *,html[data-motion=off] *::before,html[data-motion=off] *::after{
              animation-play-state:paused!important;transition:none!important}
            </style><style id="style"></style><div id="root"></div>
            <script nonce="\(nonce)">
            (() => {
              const decode = value => new TextDecoder().decode(Uint8Array.from(atob(value), c => c.charCodeAt(0)));
              const root = document.getElementById("root");
              const error = () => {
                root.textContent = "Widget error";
                root.style.cssText = "padding:12px;background:#302128;color:#ffc4c4;font:14px -apple-system";
                parent.postMessage("widget-error","*");
              };
              addEventListener("error",error);
              addEventListener("unhandledrejection",error);
              document.getElementById("style").textContent = decode("\(encode(widget.css))");
              root.innerHTML = decode("\(encode(widget.html))");
              let first = true;
              parent.postMessage("widget-started","*");
              addEventListener("message", e => {
                if (e.source !== parent || !e.data.state) return;
                const {state,tap} = e.data;
                window.Locky = state;
                const attrs = document.documentElement.dataset;
                const layout = state.stacked ? "stacked" : "wide";
                if (attrs.layout !== layout) attrs.layout = layout;
                for (const k of ["motion","interactive","hovered","pressed"]) {
                  const value = state[k] ? "on" : "off";
                  if (attrs[k] !== value) attrs[k] = value;
                }
                if (first) {
                  first = false;
                  const script = document.createElement("script");
                  script.nonce = "\(nonce)";
                  script.textContent = decode("\(encode(widget.js))");
                  document.body.append(script);
                }
                dispatchEvent(new CustomEvent("locky:update", {detail:state}));
                parent.postMessage("widget-ready","*");
                if (tap && state.interactive) {
                  const x=tap.x*innerWidth, y=tap.y*innerHeight;
                  const element=document.elementFromPoint(x,y) || root;
                  element.dispatchEvent(new MouseEvent("click",{bubbles:true,cancelable:true,clientX:x,clientY:y}));
                }
              });
            })();
            </script>
            """
        return """
            <!doctype html><meta charset="utf-8">
            <meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'nonce-\(nonce)'; style-src 'unsafe-inline'; img-src data:; frame-src about:; form-action 'none'; base-uri 'none'; connect-src 'none'; worker-src 'none'; media-src 'none'">
            <style>*{border:0;margin:0}body{overflow:hidden}iframe{display:block;position:absolute;transform-origin:0 0}</style>
            <body>
            <script nonce="\(nonce)">
            const widget=document.createElement("iframe");
            widget.setAttribute("sandbox","allow-scripts");
            widget.tabIndex=-1;
            let started=false, latest;
            addEventListener("message",e=>{
              if(e.source!==widget.contentWindow || e.data!=="widget-started" || started) return;
              started=true;
              if(latest) widget.contentWindow.postMessage(latest,"*");
            });
            widget.srcdoc=new TextDecoder().decode(Uint8Array.from(atob("\(encode(inner))"),c=>c.charCodeAt(0)));
            document.body.append(widget);
            let height=82;
            function fit(){
              const scale=Math.min(innerWidth/192, innerHeight/height);
              widget.width=192; widget.height=height;
              widget.style.transform="translate("+((innerWidth-192*scale)/2)+"px,"+((innerHeight-height*scale)/2)+"px) scale("+scale+")";
            }
            addEventListener("resize",fit);
            addEventListener("message",e=>{if(e.source===widget.contentWindow && e.data==="widget-error") window.widgetError=true});
            addEventListener("message",e=>{if(e.source===widget.contentWindow && e.data==="widget-ready") window.widgetReady=true});
            window.deliver=(state,tap)=>{
              const nextHeight=state.stacked?162:82;
              if(height!==nextHeight) { height=nextHeight; fit(); }
              if(tap) {
                const r=widget.getBoundingClientRect();
                const x=(tap.x*innerWidth-r.left)/r.width, y=(tap.y*innerHeight-r.top)/r.height;
                tap=x>=0 && x<1 && y>=0 && y<1 ? {x,y} : null;
              }
              latest={state,tap};
              if(started) widget.contentWindow.postMessage(latest,"*");
            };
            fit();
            </script>
            """
    }
}
