import AppKit
import SwiftUI
import WebKit

struct MarkdownPreview: NSViewRepresentable {
    let bodyHTML: String
    let baseURL: URL?
    let onOpenWikilink: (String) -> Void
    let onSelectEntity: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onOpenWikilink: onOpenWikilink, onSelectEntity: onSelectEntity)
    }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.userContentController.add(context.coordinator, name: "kartaLink")
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.setValue(false, forKey: "drawsBackground")
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        context.coordinator.onOpenWikilink = onOpenWikilink
        context.coordinator.onSelectEntity = onSelectEntity
        let fullHTML = Self.wrapHTML(bodyHTML)
        guard context.coordinator.lastHTML != fullHTML || context.coordinator.lastBaseURL != baseURL else {
            return
        }
        context.coordinator.lastHTML = fullHTML
        context.coordinator.lastBaseURL = baseURL
        webView.loadHTMLString(fullHTML, baseURL: baseURL)
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        var onOpenWikilink: (String) -> Void
        var onSelectEntity: (String) -> Void
        var lastHTML: String = ""
        var lastBaseURL: URL?

        init(onOpenWikilink: @escaping (String) -> Void, onSelectEntity: @escaping (String) -> Void) {
            self.onOpenWikilink = onOpenWikilink
            self.onSelectEntity = onSelectEntity
        }

        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            guard message.name == "kartaLink", let payload = message.body as? String else { return }
            if payload.hasPrefix("note:") {
                onOpenWikilink(String(payload.dropFirst(5)))
            } else if payload.hasPrefix("entity:") {
                onSelectEntity(String(payload.dropFirst(7)))
            }
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void
        ) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }

            if url.scheme == "karta" {
                decisionHandler(.cancel)
                return
            }

            if navigationAction.navigationType == .linkActivated,
               url.scheme == "http" || url.scheme == "https" {
                NSWorkspace.shared.open(url)
                decisionHandler(.cancel)
                return
            }

            decisionHandler(.allow)
        }
    }

    private static func wrapHTML(_ body: String) -> String {
        """
        <!doctype html>
        <html>
        <head>
        <meta charset="utf-8">
        <style>
          :root {
            color-scheme: light dark;
            --fg: #1d1d1f;
            --muted: #6e6e73;
            --border: rgba(128,128,128,0.22);
            --code-bg: rgba(128,128,128,0.10);
            --accent: #0a84ff;
          }
          @media (prefers-color-scheme: dark) {
            :root {
              --fg: #f5f5f7;
              --muted: #98989d;
              --border: rgba(255,255,255,0.14);
              --code-bg: rgba(255,255,255,0.08);
            }
          }
          body {
            font-family: -apple-system, BlinkMacSystemFont, "SF Pro Text", sans-serif;
            font-size: 15px;
            line-height: 1.65;
            color: var(--fg);
            background: transparent;
            margin: 0;
            padding: 20px 28px 40px;
            max-width: 780px;
          }
          h1, h2, h3, h4 { line-height: 1.3; margin-top: 1.4em; margin-bottom: 0.5em; }
          h1 { font-size: 1.8em; border-bottom: 1px solid var(--border); padding-bottom: 0.25em; }
          h2 { font-size: 1.35em; }
          a { color: var(--accent); text-decoration: none; }
          a:hover { text-decoration: underline; }
          a[href^="karta://note/"] {
            color: var(--accent);
            background: rgba(10, 132, 255, 0.13);
            padding: 1px 6px;
            border-radius: 5px;
            font-weight: 500;
            text-decoration: none;
          }
          a[href^="karta://note/"]:hover {
            background: rgba(10, 132, 255, 0.22);
            text-decoration: none;
          }
          a[href^="karta://entity/"] {
            color: #9b59ff;
            background: rgba(155, 89, 255, 0.13);
            padding: 1px 6px;
            border-radius: 5px;
            font-weight: 500;
            text-decoration: none;
          }
          a[href^="karta://entity/"]:hover {
            background: rgba(155, 89, 255, 0.22);
            text-decoration: none;
          }
          code {
            font-family: "SF Mono", ui-monospace, Menlo, monospace;
            font-size: 0.9em;
            background: var(--code-bg);
            padding: 2px 5px;
            border-radius: 4px;
          }
          pre {
            background: var(--code-bg);
            padding: 12px 14px;
            border-radius: 8px;
            overflow-x: auto;
          }
          pre code { background: none; padding: 0; }
          blockquote {
            margin: 1em 0;
            padding: 0.2em 1em;
            border-left: 3px solid var(--accent);
            color: var(--muted);
          }
          .callout {
            margin: 1em 0;
            padding: 10px 14px;
            border-radius: 8px;
            border-left: 4px solid var(--accent);
            background: rgba(10, 132, 255, 0.10);
          }
          .callout-title {
            font-weight: 600;
            font-size: 0.85em;
            letter-spacing: 0.03em;
            margin-bottom: 4px;
            color: var(--accent);
          }
          .callout-body > :first-child { margin-top: 0; }
          .callout-body > :last-child { margin-bottom: 0; }
          .callout-warning { border-left-color: #ff9f0a; background: rgba(255, 159, 10, 0.12); }
          .callout-warning .callout-title { color: #ff9f0a; }
          .callout-caution, .callout-danger { border-left-color: #ff453a; background: rgba(255, 69, 58, 0.12); }
          .callout-caution .callout-title, .callout-danger .callout-title { color: #ff453a; }
          .callout-tip, .callout-success { border-left-color: #30d158; background: rgba(48, 209, 88, 0.12); }
          .callout-tip .callout-title, .callout-success .callout-title { color: #30d158; }
          .callout-important { border-left-color: #bf5af2; background: rgba(191, 90, 242, 0.12); }
          .callout-important .callout-title { color: #bf5af2; }
          table {
            border-collapse: collapse;
            width: 100%;
            margin: 1em 0;
          }
          th, td {
            border: 1px solid var(--border);
            padding: 7px 10px;
            text-align: left;
          }
          th { background: var(--code-bg); font-weight: 600; }
          img { max-width: 100%; height: auto; border-radius: 6px; }
          hr { border: none; border-top: 1px solid var(--border); margin: 1.5em 0; }
          ul, ol { padding-left: 1.4em; }
          li input[type="checkbox"] { margin-right: 6px; }
        </style>
        </head>
        <body>\(body)
        <script>
          document.addEventListener('click', (e) => {
            const a = e.target.closest('a[href^="karta://"]');
            if (!a) return;
            e.preventDefault();
            const href = a.getAttribute('href');
            if (href.startsWith('karta://note/')) {
              const raw = href.slice('karta://note/'.length);
              window.webkit.messageHandlers.kartaLink.postMessage('note:' + decodeURIComponent(raw));
            } else if (href.startsWith('karta://entity/')) {
              const raw = href.slice('karta://entity/'.length);
              window.webkit.messageHandlers.kartaLink.postMessage('entity:' + decodeURIComponent(raw));
            }
          });
        </script>
        </body>
        </html>
        """
    }
}
