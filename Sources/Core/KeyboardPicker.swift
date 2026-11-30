#if !hasFeature(Embedded)
import Foundation

/// A double tap of the left Shift key: two taps (see ShiftTapDetector) whose releases are
/// close together, with no other key between them. Computers open the keyboard picker on it,
/// so a keyboard outside the Shift shuffle range is one key away.
struct ShiftDoubleTap {
    static let windowSeconds = 0.5
    private var lastTap: TimeInterval?

    /// A Shift tap ended at `time`. True when it is the second tap of a double tap.
    mutating func tap(at time: TimeInterval) -> Bool {
        if let last = lastTap, time - last >= 0, time - last < Self.windowSeconds {
            lastTap = nil
            return true
        }
        lastTap = time
        return false
    }
    /// Any other key or click: the next tap starts over.
    mutating func interrupt() { lastTap = nil }
}

/// The keyboard picker's list: every keyboard, each with the key that picks it. Up and down
/// move the highlight, Return picks it, Esc closes the list without a change.
struct KeyboardPicker {
    /// Keys shown beside the entries, in list order. Lists longer than this are picked with the arrows.
    static let keys = Array("1234567890abcdefghijklmnopqrstuvwxyz").map(String.init)
    struct Entry: Equatable {
        let id: UUID
        let key: String?
        let name: String
        /// Inside the Shift shuffle range (drawn bold and underlined).
        let inBound: Bool
    }
    /// `passThrough`: the key is not the picker's; the list closes and the key types as usual.
    enum Action: Equatable { case none, choose(UUID), close, passThrough }

    /// The keyboard Shift left before the double tap; Esc returns to it.
    let returnID: UUID
    private(set) var entries: [Entry]
    private(set) var highlighted: Int

    init(profiles: [KeyboardProfile], current: UUID, inBound: Set<UUID>) {
        returnID = current
        entries = profiles.enumerated().map { index, profile in
            Entry(id: profile.id, key: Self.keys.indices.contains(index) ? Self.keys[index] : nil,
                  name: profile.languageLabel(among: profiles), inBound: inBound.contains(profile.id))
        }
        highlighted = entries.firstIndex { $0.id == current } ?? 0
    }

    /// A key pressed while the list is open. `characters` is what the key types, without modifiers.
    mutating func press(keyCode: UInt16, characters: String?) -> Action {
        switch keyCode {
        case 53: return .close
        case 126: highlighted = (highlighted - 1 + entries.count) % max(entries.count, 1); return .none
        case 125: highlighted = (highlighted + 1) % max(entries.count, 1); return .none
        case 36, 76: return entries.indices.contains(highlighted) ? .choose(entries[highlighted].id) : .close
        default:
            guard let typed = characters?.lowercased(), let entry = entries.first(where: { $0.key == typed }) else { return .passThrough }
            return .choose(entry.id)
        }
    }
}
#endif
