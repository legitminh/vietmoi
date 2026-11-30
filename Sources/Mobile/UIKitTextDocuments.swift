import UIKit

@MainActor final class ProxyTextDocument: MobileTextDocument {
    unowned let controller: UIInputViewController
    init(_ controller: UIInputViewController) { self.controller = controller }
    private var proxy: UITextDocumentProxy { controller.textDocumentProxy }
    private var documentUUID: NSUUID? {
        guard let object = proxy as? NSObject else { return nil }
        return object.perform(NSSelectorFromString("documentIdentifier"))?.takeUnretainedValue() as? NSUUID
    }
    var hasActiveDocument: Bool { documentUUID != nil }
    var identifier: String {
        // UIKit can return nil during text-client teardown despite declaring this
        // getter nonnull. Read the public Objective-C getter before UUID bridging.
        let current = proxy as AnyObject
        if let value = documentUUID {
            return value.uuidString
        }
        return "unavailable-\(ObjectIdentifier(current))"
    }
    var beforeInput: String? { proxy.documentContextBeforeInput }
    var afterInput: String? { proxy.documentContextAfterInput }
    var selectedText: String? { proxy.selectedText }
    func setMarkedText(_ text: String) {
        proxy.setMarkedText(text, selectedRange: NSRange(location: text.utf16.count, length: 0))
    }
    func unmarkText() { proxy.unmarkText() }
    func insertText(_ text: String) { proxy.insertText(text) }
    func deleteBackward() { proxy.deleteBackward() }
    func moveCursor(by offset: Int) {
        // Sideways travel picks a new column; queued line steps still follow it.
        lineX = nil
        pendingSettle = nil
        adjust(by: offset)
    }

    // Space-bar travel to the line above or below. The proxy's context is a copy
    // the host refreshes after each move, and it often stops at a paragraph
    // break, so each line is one step: move, wait for the new context, continue.
    private var lineX: Double?
    private var queuedLines = 0
    private var pendingSettle: (up: Bool, x: Double)?
    private var awaitingHost = false
    private var waitGeneration = 0
    func beginCursorMovement() { cancelLineTravel(); lineX = nil }
    func moveCursorVertically(by lines: Int) {
        queuedLines += lines
        if !awaitingHost { continueLineTravel() }
    }
    /// The host sent new text or selection; a step that was waiting for it may go on.
    func hostDidUpdate() {
        guard awaitingHost else { return }
        awaitingHost = false
        continueLineTravel()
    }
    private func cancelLineTravel() { queuedLines = 0; pendingSettle = nil }
    private func continueLineTravel() {
        let before = proxy.documentContextBeforeInput ?? "", after = proxy.documentContextAfterInput ?? ""
        let width = lineWidth
        if let settle = pendingSettle {
            pendingSettle = nil
            let offset = KeyboardCursorMovement.settle(before: before, after: after, up: settle.up, x: settle.x, width: width, measure: measure)
            if offset != 0 { adjust(by: offset); return }
        }
        guard queuedLines != 0 else { return }
        let up = queuedLines < 0
        queuedLines += up ? 1 : -1
        guard let step = KeyboardCursorMovement.lineStep(before: before, after: after, up: up, x: lineX, width: width, measure: measure) else {
            queuedLines = 0
            return
        }
        lineX = step.x
        if step.settles { pendingSettle = (up, step.x) }
        if step.offset != 0 { adjust(by: step.offset) } else { continueLineTravel() }
    }
    /// Moves the caret, then holds further line steps until the host reports the new
    /// context, or briefly at most if it never does.
    private func adjust(by offset: Int) {
        proxy.adjustTextPosition(byCharacterOffset: offset)
        awaitingHost = true
        waitGeneration += 1
        let generation = waitGeneration
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 120_000_000)
            guard let self = self, self.waitGeneration == generation else { return }
            self.hostDidUpdate()
        }
    }
    /// The host's text field is unknown to a keyboard; a full-width field in the
    /// system body font is the usual case (Notes, Mail, most editors).
    private var lineWidth: Double {
        let width = controller.view.bounds.width - 40
        return width > 120 ? Double(width) : 0
    }
    private let font = UIFont.preferredFont(forTextStyle: .body)
    private func measure(_ text: String) -> Double {
        Double((text as NSString).size(withAttributes: [.font: font]).width)
    }
}

@MainActor final class EditorTextDocument: MobileTextDocument {
    unowned let editor: UITextView
    let identifier = UUID().uuidString
    init(_ editor: UITextView) { self.editor = editor }
    var beforeInput: String? {
        guard let selection = editor.selectedTextRange,
              let start = editor.position(from: selection.start, offset: -min(512, editor.offset(from: editor.beginningOfDocument, to: selection.start))),
              let range = editor.textRange(from: start, to: selection.start) else { return nil }
        return editor.text(in: range)
    }
    var afterInput: String? {
        guard let selection = editor.selectedTextRange,
              let end = editor.position(from: selection.end, offset: min(128, editor.offset(from: selection.end, to: editor.endOfDocument))),
              let range = editor.textRange(from: selection.end, to: end) else { return nil }
        return editor.text(in: range)
    }
    var selectedText: String? { editor.selectedTextRange.flatMap { editor.text(in: $0) } }
    func setMarkedText(_ text: String) {
        editor.setMarkedText(text, selectedRange: NSRange(location: text.utf16.count, length: 0))
    }
    func unmarkText() { editor.unmarkText() }
    func insertText(_ text: String) { editor.insertText(text) }
    func deleteBackward() { editor.deleteBackward() }
    func moveCursor(by offset: Int) {
        guard offset != 0, let selection = editor.selectedTextRange else { return }
        let origin = offset < 0 ? selection.start : selection.end
        let boundary = offset < 0 ? editor.beginningOfDocument : editor.endOfDocument
        let target = editor.position(from: origin, offset: offset) ?? boundary
        editor.selectedTextRange = editor.textRange(from: target, to: target)
    }
    func moveCursorVertically(by lines: Int) {
        guard lines != 0, let selection = editor.selectedTextRange else { return }
        var target = selection.start
        for _ in 0..<abs(lines) {
            guard let next = editor.position(from: target, in: lines < 0 ? .up : .down, offset: 1) else { break }
            target = next
        }
        editor.selectedTextRange = editor.textRange(from: target, to: target)
        editor.scrollRangeToVisible(editor.selectedRange)
    }
}
