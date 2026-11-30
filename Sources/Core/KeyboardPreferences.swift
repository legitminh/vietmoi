import Foundation

final class KeyboardPreferences {
    static let shared = KeyboardPreferences()
    // QMK's default TAPPING_TERM; a common starting point, not an OS-wide standard.
    static let defaultShiftTapSeconds = ShiftTapDetector.defaultTapSeconds
    static let shiftTapRange = 0.01...5.0
    private let defaults: UserDefaults
    private let shiftTapKey = "shiftTapSeconds.v1"
    private let shiftShuffleKey = "shiftShuffleRange.v1"

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }
    var language: String {
        get { AppCopy.supportedLanguage(defaults.string(forKey: "interfaceLanguage")) }
        set { defaults.set(AppCopy.supportedLanguage(newValue), forKey: "interfaceLanguage") }
    }
    /// A double left-Shift tap opens the keyboard picker (see KeyboardPicker). On unless turned off.
    var shiftPicker: Bool {
        get { defaults.object(forKey: "shiftPicker.v1") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "shiftPicker.v1") }
    }
    var shiftTapSeconds: Double {
        guard let number = defaults.object(forKey: shiftTapKey) as? NSNumber else {
            return Self.defaultShiftTapSeconds
        }
        let value = number.doubleValue
        return value.isFinite && Self.shiftTapRange.contains(value) ? value : Self.defaultShiftTapSeconds
    }
    @discardableResult func setShiftTapSeconds(_ value: Double) -> Bool {
        guard value.isFinite && Self.shiftTapRange.contains(value) else { return false }
        defaults.set(value, forKey: shiftTapKey)
        return true
    }
    func resetShiftTapSeconds() { defaults.removeObject(forKey: shiftTapKey) }
    /// How many keyboards a Shift tap cycles over, from the selected one; 0 is all. See ShiftShuffle.
    var shiftShuffleRange: Int {
        guard let number = defaults.object(forKey: shiftShuffleKey) as? NSNumber else { return ShiftShuffle.defaultRange }
        let value = number.intValue
        return ShiftShuffle.isValid(value) && Double(value) == number.doubleValue ? value : ShiftShuffle.defaultRange
    }
    @discardableResult func setShiftShuffleRange(_ value: Int) -> Bool {
        guard ShiftShuffle.isValid(value) else { return false }
        defaults.set(value, forKey: shiftShuffleKey)
        return true
    }
}
