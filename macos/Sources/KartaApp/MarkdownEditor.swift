import AppKit
import SwiftUI

struct WikilinkContext: Equatable {
    let query: String
    let range: NSRange
}

enum WikilinkSuggestion: Identifiable, Equatable {
    case existing(Note)
    case createNew(String)

    var id: String {
        switch self {
        case .existing(let note): "note:\(note.path)"
        case .createNew(let title): "create:\(title)"
        }
    }
}

@MainActor
final class EditorBridge {
    weak var textView: NSTextView?

    func insertWikilink(range: NSRange, slug: String) {
        guard let tv = textView else { return }
        let replacement = "[[\(slug)]]"
        guard range.location + range.length <= (tv.string as NSString).length else { return }
        if tv.shouldChangeText(in: range, replacementString: replacement) {
            tv.replaceCharacters(in: range, with: replacement)
            tv.didChangeText()
            let cursor = range.location + (replacement as NSString).length
            tv.setSelectedRange(NSRange(location: cursor, length: 0))
        }
    }

    func scrollToLine(_ lineNumber: Int) {
        guard let tv = textView, lineNumber >= 1 else { return }
        let ns = tv.string as NSString
        var currentLine = 1
        var index = 0
        while index < ns.length && currentLine < lineNumber {
            let lineRange = ns.lineRange(for: NSRange(location: index, length: 0))
            index = NSMaxRange(lineRange)
            currentLine += 1
        }
        guard index <= ns.length else { return }
        let targetRange = ns.lineRange(for: NSRange(location: min(index, ns.length), length: 0))
        tv.scrollRangeToVisible(targetRange)
        tv.setSelectedRange(NSRange(location: targetRange.location, length: 0))
        tv.window?.makeFirstResponder(tv)

        // Subtle accent-colored pulse on the line, fading out cleanly.
        if let storage = tv.textStorage, NSMaxRange(targetRange) <= storage.length {
            let tint = KartaBrand.accentNSColor.withAlphaComponent(0.22)
            storage.addAttribute(.backgroundColor, value: tint, range: targetRange)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.65) { [weak tv] in
                guard let storage = tv?.textStorage, NSMaxRange(targetRange) <= storage.length else { return }
                storage.removeAttribute(.backgroundColor, range: targetRange)
            }
        }
    }
}

struct MarkdownEditor: NSViewRepresentable {
    @Binding var text: String
    @Binding var wikilink: WikilinkContext?
    @Binding var highlightedIndex: Int
    let bridge: EditorBridge
    let suggestionsCount: Int
    let onConfirmSuggestion: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = false

        let textView = NSTextView()
        textView.delegate = context.coordinator
        textView.isRichText = false
        textView.allowsUndo = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.font = .monospacedSystemFont(ofSize: 13.5, weight: .regular)
        textView.textColor = .labelColor
        textView.insertionPointColor = KartaBrand.accentNSColor
        textView.selectedTextAttributes = [.backgroundColor: KartaBrand.accentNSColor.withAlphaComponent(0.26)]
        textView.drawsBackground = false
        textView.textContainerInset = NSSize(width: 12, height: 12)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.widthTracksTextView = true
        textView.string = text

        scrollView.documentView = textView
        bridge.textView = textView
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let textView = scrollView.documentView as? NSTextView else { return }
        bridge.textView = textView
        if textView.string != text {
            textView.string = text
        }
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: MarkdownEditor

        init(parent: MarkdownEditor) {
            self.parent = parent
        }

        func textDidChange(_ notification: Notification) {
            guard let tv = notification.object as? NSTextView else { return }
            parent.text = tv.string
            updateWikilink(in: tv)
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            guard let tv = notification.object as? NSTextView else { return }
            updateWikilink(in: tv)
        }

        func textView(_ textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            guard parent.wikilink != nil else { return false }

            switch commandSelector {
            case #selector(NSResponder.cancelOperation(_:)):
                parent.wikilink = nil
                return true
            case #selector(NSResponder.moveDown(_:)):
                guard parent.suggestionsCount > 0 else { return false }
                parent.highlightedIndex = (parent.highlightedIndex + 1) % parent.suggestionsCount
                return true
            case #selector(NSResponder.moveUp(_:)):
                guard parent.suggestionsCount > 0 else { return false }
                parent.highlightedIndex = (parent.highlightedIndex - 1 + parent.suggestionsCount) % parent.suggestionsCount
                return true
            case #selector(NSResponder.insertNewline(_:)),
                 #selector(NSResponder.insertTab(_:)):
                guard parent.suggestionsCount > 0 else { return false }
                parent.onConfirmSuggestion()
                return true
            default:
                return false
            }
        }

        private func updateWikilink(in textView: NSTextView) {
            let sel = textView.selectedRange()
            guard sel.length == 0 else {
                parent.wikilink = nil
                return
            }
            let next = Self.detectWikilink(in: textView.string, cursor: sel.location)
            if next != parent.wikilink {
                parent.wikilink = next
                parent.highlightedIndex = 0
            }
        }

        static func detectWikilink(in text: String, cursor: Int) -> WikilinkContext? {
            let ns = text as NSString
            guard cursor >= 2, cursor <= ns.length else { return nil }

            let lineRange = ns.lineRange(for: NSRange(location: cursor, length: 0))
            let beforeCursorLen = cursor - lineRange.location
            guard beforeCursorLen >= 2 else { return nil }

            let prefix = ns.substring(with: NSRange(location: lineRange.location, length: beforeCursorLen))
            guard let openRange = prefix.range(of: "[[", options: .backwards) else { return nil }

            let afterOpen = String(prefix[openRange.upperBound...])
            if afterOpen.contains("]]") || afterOpen.contains("[") {
                return nil
            }

            let openUTF16 = prefix[..<openRange.lowerBound].utf16.count
            let startLoc = lineRange.location + openUTF16
            var replaceLen = cursor - startLoc

            if cursor + 2 <= ns.length, ns.substring(with: NSRange(location: cursor, length: 2)) == "]]" {
                replaceLen += 2
            }

            return WikilinkContext(
                query: afterOpen,
                range: NSRange(location: startLoc, length: replaceLen)
            )
        }
    }
}
