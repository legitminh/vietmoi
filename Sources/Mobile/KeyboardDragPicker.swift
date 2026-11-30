import UIKit

// Keyboard drag selection: a held Shift glows outward, and pulling the finger out
// of it fades this list of every keyboard in over the keys. The list never takes
// touches itself; the surface feeds it the Shift finger's position.
final class KeyboardDragPicker: UIView {
    /// `inShiftRange`: a Shift tap reaches it too; shown bold and underlined.
    struct Entry { let id: UUID; let name: String; let current: Bool; let inShiftRange: Bool }
    private let header = UILabel()
    private let viewport = UIView()
    private let content = UIView()
    private var rows: [PickerRow] = []
    private var entries: [Entry] = []
    private var offset: CGFloat = 0
    private(set) var highlighted: Int?
    private let rowHeight: CGFloat = 44
    private let gap: CGFloat = 4
    private let margin: CGFloat = 5
    private let headerHeight: CGFloat = 26

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        accessibilityElementsHidden = true
        backgroundColor = AppTheme.background
        header.font = AppTheme.font(12, weight: .regular)
        header.textColor = AppTheme.muted
        header.textAlignment = .center
        addSubview(header)
        viewport.clipsToBounds = true
        viewport.addSubview(content)
        addSubview(viewport)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func show(_ list: [Entry]) {
        entries = list
        header.text = AppCopy.text("dragToKeyboard")
        rows.forEach { $0.removeFromSuperview() }
        rows = list.map { entry in
            let row = PickerRow()
            row.set((entry.current ? "✓ " : "") + entry.name, emphasized: entry.inShiftRange)
            content.addSubview(row)
            return row
        }
        offset = 0
        highlighted = nil
        setNeedsLayout()
        layoutIfNeeded()
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        header.frame = CGRect(x: margin, y: 2, width: bounds.width - 2 * margin, height: headerHeight - 4)
        viewport.frame = CGRect(x: margin, y: headerHeight, width: bounds.width - 2 * margin,
                                height: max(0, bounds.height - headerHeight - margin))
        for (index, row) in rows.enumerated() {
            row.frame = CGRect(x: 0, y: CGFloat(index) * (rowHeight + gap), width: viewport.bounds.width, height: rowHeight)
        }
        content.frame = CGRect(x: 0, y: -offset, width: viewport.bounds.width, height: contentHeight)
    }
    private var contentHeight: CGFloat { rows.isEmpty ? 0 : CGFloat(rows.count) * (rowHeight + gap) - gap }
    private var maxOffset: CGFloat { max(0, contentHeight - viewport.bounds.height) }

    /// The keyboard under the finger, given in this view's coordinates.
    func track(_ point: CGPoint) {
        let local = convert(point, to: viewport)
        var index: Int?
        if viewport.bounds.contains(local) {
            let y = local.y + offset
            let slot = Int(floor(y / (rowHeight + gap)))
            if rows.indices.contains(slot), y - CGFloat(slot) * (rowHeight + gap) <= rowHeight { index = slot }
        }
        guard index != highlighted else { return }
        if let old = highlighted, rows.indices.contains(old) { rows[old].isHighlighted = false }
        if let new = index { rows[new].isHighlighted = true }
        highlighted = index
    }
    /// One frame of edge scrolling while the finger rests near the list's bottom (or top).
    /// Returns true when the list moved.
    @discardableResult func autoScroll(at point: CGPoint) -> Bool {
        let local = convert(point, to: viewport)
        guard maxOffset > 0, local.x >= -margin, local.x <= viewport.bounds.width + margin else { return false }
        let step = CGFloat(ShiftDragReveal.scrollStep(y: Double(local.y), height: Double(viewport.bounds.height)))
        let next = min(maxOffset, max(0, offset + step))
        guard next != offset else { return false }
        offset = next
        content.frame.origin.y = -offset
        track(point)
        return true
    }
    var selection: UUID? { highlighted.flatMap { entries.indices.contains($0) ? entries[$0].id : nil } }
}

private final class PickerRow: UIView {
    private let label = UILabel()
    private var text = ""
    private var emphasized = false
    func set(_ text: String, emphasized: Bool) { self.text = text; self.emphasized = emphasized; refresh() }
    var isHighlighted = false { didSet { if oldValue != isHighlighted { refresh() } } }
    override init(frame: CGRect) {
        super.init(frame: frame)
        layer.cornerRadius = AppDesign.keyRadius
        layer.borderWidth = AppDesign.borderWidth
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.6
        addSubview(label)
        refresh()
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override func layoutSubviews() { super.layoutSubviews(); label.frame = bounds.insetBy(dx: 10, dy: 0) }
    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) { refresh() }
    }
    private func refresh() {
        let color = AppTheme.keyColor("Shift")
        backgroundColor = isHighlighted ? color : AppTheme.surface
        let ink = isHighlighted ? AppTheme.background : AppTheme.ink
        // Keyboards a Shift tap also reaches are bold and underlined; the rest only the drag reaches.
        var attributes: [NSAttributedString.Key: Any] = [.font: AppTheme.font(17, weight: emphasized ? .bold : .regular),
                                                         .foregroundColor: ink]
        if emphasized { attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue }
        label.attributedText = NSAttributedString(string: text, attributes: attributes)
        layer.borderColor = color.resolvedColor(with: traitCollection).cgColor
    }
}

/// The held Shift's outward glow: a ring that keeps expanding from the key's border
/// and fading, and stretches further as the finger pulls out.
final class ShiftGlowView: UIView {
    private let ring = CAShapeLayer()
    private let halo = CAShapeLayer()
    private(set) var running = false
    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        accessibilityElementsHidden = true
        for shape in [halo, ring] {
            shape.fillColor = UIColor.clear.cgColor
            layer.addSublayer(shape)
        }
        ring.lineWidth = 2
        halo.lineWidth = 2
        halo.shadowOffset = .zero
        halo.shadowOpacity = 0.9
        halo.shadowRadius = 6
        isHidden = true
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override func layoutSubviews() {
        super.layoutSubviews()
        let path = UIBezierPath(roundedRect: bounds, cornerRadius: AppDesign.keyRadius).cgPath
        for shape in [ring, halo] {
            shape.frame = bounds
            shape.path = path
        }
    }
    func start(color: UIColor) {
        let resolved = color.resolvedColor(with: traitCollection).cgColor
        ring.strokeColor = resolved
        halo.strokeColor = resolved
        halo.shadowColor = resolved
        isHidden = false
        guard !running else { return }
        running = true
        let grow = CABasicAnimation(keyPath: "transform.scale")
        grow.fromValue = 1
        grow.toValue = 1.35
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 0.9
        fade.toValue = 0
        let pulse = CAAnimationGroup()
        pulse.animations = [grow, fade]
        pulse.duration = 0.9
        pulse.repeatCount = .infinity
        pulse.timingFunction = CAMediaTimingFunction(name: .easeOut)
        ring.add(pulse, forKey: "pulse")
        let breathe = CABasicAnimation(keyPath: "shadowRadius")
        breathe.fromValue = 3
        breathe.toValue = 10
        breathe.duration = 0.45
        breathe.autoreverses = true
        breathe.repeatCount = .infinity
        halo.add(breathe, forKey: "breathe")
        halo.opacity = 1
    }
    /// The pull's progress, 0 to 1: the steady halo widens toward the finger.
    func stretch(_ progress: CGFloat) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        halo.transform = CATransform3DMakeScale(1 + 0.25 * progress, 1 + 0.25 * progress, 1)
        halo.lineWidth = 2 + 3 * progress
        CATransaction.commit()
    }
    func stop() {
        running = false
        ring.removeAllAnimations()
        halo.removeAllAnimations()
        halo.transform = CATransform3DIdentity
        halo.lineWidth = 2
        isHidden = true
    }
}
