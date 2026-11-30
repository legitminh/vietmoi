import AppKit

final class GuidePanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

private final class GuideBackground: NSView {
    override var isOpaque: Bool { false }
    override func draw(_ dirtyRect: NSRect) {
        AppTheme.background.setFill()
        let shape = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: AppDesign.panelRadius, yRadius: AppDesign.panelRadius)
        shape.fill()
        AppTheme.border.setStroke()
        shape.stroke()
    }
}

final class KeyboardPanel: NSObject {
    static let shared = KeyboardPanel()
    private let panel: GuidePanel
    private let asciiKeyboard = ASCIIKeyboardView(frame: NSRect(x: 16, y: 14, width: 480, height: 144))
    private var cards: [(NSView, NSTextField)] = []
    private var suggestionLabels: [NSButton] = []
    private var onChoose: ((Int) -> Void)?
    /// The keyboard picker (a double Shift tap): a title, one row per keyboard and a hint.
    private var pickerRows: [NSButton] = []
    private let pickerTitle = NSTextField(labelWithString: "")
    private let pickerHint = NSTextField(labelWithString: "")

    private override init() {
        panel = GuidePanel(contentRect: NSRect(x: 0, y: 0, width: 584, height: 288),
                           styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .popUpMenu
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        super.init()
        let content = GuideBackground(frame: NSRect(x: 0, y: 0, width: 584, height: 288))
        content.autoresizingMask = [.width, .height]
        panel.contentView = content
        asciiKeyboard.isHidden = true
        content.addSubview(asciiKeyboard)
        for index in 0..<32 {
            let row = index / 8, col = index % 8
            let card = ThemedSurface(frame: NSRect(x: 16 + col * 69, y: 183 - row * 57, width: 63, height: 51))
            card.wantsLayer = true
            card.layer?.cornerRadius = AppDesign.keyRadius
            let physical = NSTextField(labelWithString: GridKey.all[index].label)
            physical.frame = NSRect(x: 7, y: 31, width: 50, height: 14)
            physical.font = .monospacedSystemFont(ofSize: 10, weight: .medium)
            physical.textColor = AppTheme.muted
            let action = NSTextField(labelWithString: "")
            action.frame = NSRect(x: 3, y: 7, width: 57, height: 23)
            action.font = AppTheme.font(18, weight: .medium)
            action.alignment = .center
            card.addSubview(physical)
            card.addSubview(action)
            content.addSubview(card)
            cards.append((card, action))
        }
        for index in 0..<9 {
            let label = NSButton(title: "", target: self, action: #selector(chooseSuggestion(_:)))
            label.tag = index
            label.isBordered = false
            label.setButtonType(.momentaryPushIn)
            label.font = AppTheme.font(14, weight: .medium)
            label.alignment = .center
            label.wantsLayer = true
            label.layer?.cornerRadius = AppDesign.keyRadius
            label.layer?.borderWidth = AppDesign.borderWidth
            label.layer?.borderColor = AppTheme.border.cgColor
            label.isHidden = true
            content.addSubview(label)
            suggestionLabels.append(label)
        }
        for field in [pickerTitle, pickerHint] {
            field.isHidden = true
            field.textColor = AppTheme.muted
            field.font = AppTheme.font(12, weight: .medium)
            field.lineBreakMode = .byTruncatingTail
            content.addSubview(field)
        }

    }

    func show(engine: KeyboardEngine, caret: NSRect?, message: String? = nil,
              inputType: InputType = .grid4x8, asciiActions: [UInt16: String] = [:],
              showKeyboard: Bool = true, suggestions: [String] = [], reserveSuggestions: Bool = false,
              numbered: Bool = true, onChoose: ((Int) -> Void)? = nil) {
        guard (showKeyboard || !suggestions.isEmpty), !SettingsWindow.shared.isFrontmost else { hide(); return }
        self.onChoose = onChoose
        hidePicker()
        let useASCII = inputType == .asciiPlus || engine.ascii
        let baseHeight: CGFloat = showKeyboard ? (useASCII ? 168 : 250) : 0
        // With suggestions on, their row keeps its place even while empty, so the keyboard
        // never jumps up and down between keystrokes.
        let suggestionHeight: CGFloat = suggestions.isEmpty && !(reserveSuggestions && showKeyboard) ? 0 : 42
        let size = NSSize(width: useASCII ? 512 : 584, height: baseHeight + suggestionHeight)
        panel.setContentSize(size)
        asciiKeyboard.isHidden = !showKeyboard || !useASCII
        asciiKeyboard.setFrameOrigin(NSPoint(x: 16, y: 14))
        asciiKeyboard.update(actions: asciiActions, literal: engine.ascii)
        for (card, _) in cards { card.isHidden = !showKeyboard || useASCII }
        for (index, (card, label)) in cards.enumerated() {
            let action = engine.action(at: index)
            label.stringValue = action == "Clear" ? AppCopy.text("clear") : action ?? "—"
            label.isHidden = false
            if index == 24 { label.stringValue = "⇧"; label.setAccessibilityLabel(AppCopy.text("nextKeyboard")) }
            label.font = AppTheme.font(index == 24 || index == 31 || engine.phase == .tone ? 12 : 18, weight: .medium)
            let color = AppTheme.keyColor(GridKey.all[index].label)
            label.textColor = color
            (card as? ThemedSurface)?.outline = color
            card.alphaValue = action == nil ? 0.35 : 1
        }
        var x: CGFloat = 12
        for (index, label) in suggestionLabels.enumerated() {
            guard suggestions.indices.contains(index) else { label.isHidden = true; continue }
            let value = suggestions[index]
            let title = numbered && index < 9 ? "\(index + 1)  \(value)" : value
            let width = min(size.width * 0.5, max(58, (title as NSString).size(withAttributes: [.font: label.font!]).width + 18))
            guard x + width <= size.width - 12 else { label.isHidden = true; continue }
            label.isHidden = false
            label.title = title
            label.setAccessibilityLabel(value)
            label.layer?.borderColor = AppTheme.border.cgColor
            label.frame = NSRect(x: x, y: baseHeight + 5, width: width, height: 32)
            x += width + 6
        }
        position(caret: caret)
    }

    private func position(caret: NSRect?) {
        let screen = NSScreen.screens.first { screen in caret.map { screen.frame.intersects($0) } ?? false } ?? NSScreen.main
        if let screen = screen {
            let bounds = screen.visibleFrame.insetBy(dx: 12, dy: 12)
            let size = panel.frame.size
            var origin = NSPoint(x: bounds.midX - size.width / 2, y: bounds.minY + 35)
            if let caret = caret, caret.height > 0, caret.origin.x.isFinite, caret.origin.y.isFinite {
                origin.x = caret.minX
                origin.y = caret.minY - size.height - 10
                if origin.y < bounds.minY { origin.y = caret.maxY + 10 }
            }
            origin.x = max(bounds.minX, min(origin.x, bounds.maxX - size.width))
            origin.y = max(bounds.minY, min(origin.y, bounds.maxY - size.height))
            panel.setFrameOrigin(origin)
        }
        NSApp.unhideWithoutActivation()
        panel.orderFrontRegardless()
    }
    func show(chinese: ShuangpinEngine, caret: NSRect?, showKeyboard: Bool, onChoose: ((Int) -> Void)? = nil) {
        guard (showKeyboard || chinese.isPending), !SettingsWindow.shared.isFrontmost else { hide(); return }
        self.onChoose = onChoose
        hidePicker()
        let base: CGFloat = showKeyboard ? 168 : 0
        // One compact row like the Vietnamese and English suggestions: each box fits its text.
        // The panel widens past the keyboard only when a page of candidates needs the room.
        let candidates = chinese.visibleCandidates
        let font = suggestionLabels[0].font!
        let titles = candidates.enumerated().map { "\($0.offset + 1)  \($0.element.text)" }
        let widths = titles.map { max(40, ($0 as NSString).size(withAttributes: [.font: font]).width + 18) }
        let rowWidth = 24 + widths.reduce(0, +) + CGFloat(max(0, widths.count - 1)) * 6
        let width = min(max(showKeyboard ? 512 : 0, rowWidth), 960)
        panel.setContentSize(NSSize(width: width, height: base + (candidates.isEmpty ? 0 : 42)))
        cards.forEach { $0.0.isHidden = true }
        asciiKeyboard.isHidden = !showKeyboard
        asciiKeyboard.setFrameOrigin(NSPoint(x: (width - asciiKeyboard.frame.width) / 2, y: asciiKeyboard.frame.origin.y))
        let actions = Dictionary(uniqueKeysWithValues: ASCIIKeyboardLayout.keys.compactMap { key -> (UInt16, String)? in
            chinese.keyLabel(key.label).map { (key.keyCode, $0) }
        })
        asciiKeyboard.update(actions: actions, literal: false)
        var x: CGFloat = 12
        for (index, button) in suggestionLabels.enumerated() {
            guard candidates.indices.contains(index), x + widths[index] <= width - 12 else { button.isHidden = true; continue }
            let candidate = candidates[index]
            button.isHidden = false
            button.title = titles[index]
            button.setAccessibilityLabel(candidate.text + ", " + candidate.pinyin + (candidate.isCompletion ? ", " + AppCopy.text("suggestions") : ""))
            button.frame = NSRect(x: x, y: base + 5, width: widths[index], height: 32)
            button.layer?.borderColor = (chinese.pageStart + index == chinese.selectedIndex ? AppTheme.ink : AppTheme.border).cgColor
            x += widths[index] + 6
        }
        if !showKeyboard && chinese.visibleCandidates.isEmpty { hide(); return }
        position(caret: caret)
    }

    /// The keyboard picker in place of the keyboard: every keyboard with the key that picks it.
    /// Keyboards inside the Shift shuffle range are bold and underlined; the others are plain.
    func show(picker: KeyboardPicker, caret: NSRect?, onChoose: @escaping (Int) -> Void) {
        guard !SettingsWindow.shared.isFrontmost else { hide(); return }
        self.onChoose = onChoose
        asciiKeyboard.isHidden = true
        cards.forEach { $0.0.isHidden = true }
        suggestionLabels.forEach { $0.isHidden = true }
        let rowHeight: CGFloat = 30, width: CGFloat = 320, header: CGFloat = 30, footer: CGFloat = 26
        let entries = picker.entries
        let height = header + CGFloat(entries.count) * rowHeight + footer + 8
        panel.setContentSize(NSSize(width: width, height: height))
        while pickerRows.count < entries.count {
            let row = NSButton(title: "", target: self, action: #selector(chooseSuggestion(_:)))
            row.tag = pickerRows.count
            row.isBordered = false
            row.setButtonType(.momentaryPushIn)
            row.alignment = .left
            row.wantsLayer = true
            row.layer?.cornerRadius = AppDesign.keyRadius
            row.layer?.borderWidth = AppDesign.borderWidth
            panel.contentView?.addSubview(row)
            pickerRows.append(row)
        }
        pickerTitle.stringValue = AppCopy.text("keyboardPicker")
        pickerTitle.frame = NSRect(x: 14, y: height - header + 6, width: width - 28, height: 18)
        pickerTitle.isHidden = false
        for (index, row) in pickerRows.enumerated() {
            guard entries.indices.contains(index) else { row.isHidden = true; continue }
            let entry = entries[index]
            let line = NSMutableAttributedString(string: (entry.key ?? " ") + "   ", attributes: [
                .font: NSFont.monospacedSystemFont(ofSize: 13, weight: .medium), .foregroundColor: AppTheme.muted])
            var name: [NSAttributedString.Key: Any] = [.font: AppTheme.font(15, weight: entry.inBound ? .bold : .regular),
                                                       .foregroundColor: AppTheme.ink]
            if entry.inBound { name[.underlineStyle] = NSUnderlineStyle.single.rawValue }
            line.append(NSAttributedString(string: entry.name, attributes: name))
            row.attributedTitle = line
            row.setAccessibilityLabel(entry.name + (entry.key.map { ", " + $0 } ?? ""))
            row.frame = NSRect(x: 10, y: height - header - CGFloat(index + 1) * rowHeight, width: width - 20, height: rowHeight - 3)
            row.layer?.borderColor = (index == picker.highlighted ? AppTheme.ink : NSColor.clear).cgColor
            row.isHidden = false
        }
        pickerHint.stringValue = AppCopy.text("keyboardPickerHint")
        pickerHint.frame = NSRect(x: 14, y: 8, width: width - 28, height: 16)
        pickerHint.isHidden = false
        position(caret: caret)
    }
    private func hidePicker() {
        pickerRows.forEach { $0.isHidden = true }
        pickerTitle.isHidden = true
        pickerHint.isHidden = true
    }

    @objc private func chooseSuggestion(_ sender: NSButton) { onChoose?(sender.tag) }
    func hide() { panel.orderOut(nil); onChoose = nil }
}
