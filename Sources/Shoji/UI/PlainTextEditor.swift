import AppKit
import SwiftUI

/// Plain text with every substitution off, so commands pasted in and copied out stay exactly as typed; takes the keyboard as it appears.
struct PlainTextEditor: NSViewRepresentable {
    @Binding var text: String
    let font: NSFont
    /// No padding of its own, to line up with a label beside it.
    var isBare = false
    var isEditable = true

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        scrollView.drawsBackground = false
        let textView = scrollView.documentView as! NSTextView
        textView.delegate = context.coordinator
        textView.isRichText = false
        textView.importsGraphics = false
        textView.allowsUndo = true
        textView.drawsBackground = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isContinuousSpellCheckingEnabled = false
        textView.isAutomaticLinkDetectionEnabled = false
        if isBare {
            textView.textContainerInset = .zero
            textView.textContainer?.lineFragmentPadding = 0
            scrollView.verticalScrollElasticity = .none
            scrollView.hasVerticalScroller = false
        }
        textView.string = text
        textView.textColor = NSColor(Palette.text)
        textView.insertionPointColor = NSColor(Palette.text)
        DispatchQueue.main.async { textView.window?.makeFirstResponder(textView) }
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        let textView = scrollView.documentView as! NSTextView
        context.coordinator.text = $text
        if textView.string != text {
            textView.string = text
            // Undo steps recorded against the old text can point past the new one's end.
            textView.undoManager?.removeAllActions()
        }
        if textView.font != font { textView.font = font }
        if textView.isEditable != isEditable { textView.isEditable = isEditable }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text)
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        var text: Binding<String>

        init(text: Binding<String>) {
            self.text = text
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            text.wrappedValue = textView.string
        }
    }
}
