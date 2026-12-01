#if !hasFeature(Embedded)
import Foundation
#endif

// Portable profile values and schema migration. Persistence belongs to the host.
enum InputType: String, CaseIterable {
    case grid4x8, asciiPlus = "ascii+", telex, qwerty, pinyin = "Pinyin", microsoftShuangpin = "Microsoft Shuangpin"
    /// The language this layout belongs to (telex is a Vietnamese layout).
    var language: KeyboardLanguage {
        switch self {
        case .qwerty: return .english
        case .pinyin, .microsoftShuangpin: return .chinese
        default: return .vietnamese
        }
    }
}
#if !hasFeature(Embedded)
extension InputType: Codable {
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let value = try container.decode(String.self)
        if value == "english" { self = .qwerty }  // 0.15 Apple builds
        else if let type = Self(rawValue: value) { self = type }
        else { throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unknown input type") }
    }
}
#endif
enum OutputType: String, CaseIterable {
    case quocNgu = "quốc ngữ", sieuviet, literal, simplifiedChinese = "Simplified Chinese"
}
#if !hasFeature(Embedded)
// Interface copy and stored values belong to the native hosts.
extension OutputType {
    var displayName: String {
        switch self {
        case .sieuviet: return AppDesign.name
        case .literal: return AppCopy.text("literalOutput")
        case .simplifiedChinese: return AppCopy.text("simplifiedChinese")
        case .quocNgu: return rawValue
        }
    }
}
extension OutputType: Codable {
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let value = try container.decode(String.self)
        if value == "vietmoi" { self = .sieuviet }
        else if value == "vietstandard" { self = .quocNgu }
        else if value == "english" { self = .literal }  // 0.15 Apple builds
        else if let type = Self(rawValue: value) { self = type }
        else { throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unknown output type") }
    }
}
#endif

// Each keyboard types one language. A language allows its own input layouts and
// outputs; the first of each is the default. A left Shift tap moves to the next keyboard.
enum KeyboardLanguage: String, CaseIterable {
    case vietnamese = "vi", english = "en", chinese = "zh"
    var inputs: [InputType] {
        switch self {
        case .vietnamese: return [.asciiPlus, .grid4x8]
        case .english: return [.qwerty]
        case .chinese: return [.pinyin, .microsoftShuangpin]
        }
    }
    var outputs: [OutputType] {
        switch self {
        case .vietnamese: return [.sieuviet, .quocNgu]
        case .english: return [.literal]
        case .chinese: return [.simplifiedChinese]
        }
    }
    /// Copy keys and 0.15 Apple storage use the spelled-out name.
    var legacyName: String { self == .vietnamese ? "vietnamese" : self == .english ? "english" : "chinese" }
}
#if !hasFeature(Embedded)
extension KeyboardLanguage {
    var displayName: String { AppCopy.text("keyboardLanguage." + legacyName) }
}
extension KeyboardLanguage: Codable {
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let value = try container.decode(String.self)
        if let language = Self(rawValue: value) ?? Self.allCases.first(where: { $0.legacyName == value }) { self = language }
        else { throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unknown keyboard language") }
    }
}
#endif

// How keys spell Vietnamese: by sound (siêo việt) or by quốc ngữ letters, one
// choice per round; or freely typed written Vietnamese with Telex or VNI. Every
// mode writes into either output.
enum InputMode: String, CaseIterable {
    case sieuviet, quocNgu = "quốc ngữ", telex, vni = "VNI"
    var inventory: VietnamesePhoneticInventory {
        switch self {
        case .sieuviet: return .sieuviet
        case .quocNgu: return .quocNgu
        case .telex: return .typed(.telex)
        case .vni: return .typed(.vni)
        }
    }
    var keymap: ASCIIPlusKeymap { self == .sieuviet ? .sieuviet : .quocNgu }
    var typedMethod: TypedMethod? { self == .telex ? .telex : self == .vni ? .vni : nil }
}

#if !hasFeature(Embedded)
extension InputMode: Codable {}
extension InputMode {
    var displayName: String { self == .sieuviet ? AppDesign.name : self == .telex ? "Telex" : rawValue }
}
#endif

struct KeyboardProfile: Equatable, Identifiable {
    var id: UUID
    var name: String
    var language: KeyboardLanguage = .vietnamese
    var inputType: InputType
    var inputMode: InputMode = .sieuviet
    var outputType: OutputType
    var showVirtualKeyboard: Bool
    var suggestionsEnabled: Bool = true
    /// Vietnamese only: a phrase mark right after a block replaces its automatic space ("quá !" → "quá! ").
    var adaptivePunctuation: Bool = true
    var asciiPlusKeymap: ASCIIPlusKeymap? = nil
    #if !hasFeature(Embedded)
    var displayName: String {
        ["Default keyboard", "Vietnamese", "Bàn phím mặc định"].contains(name) ? language.displayName : name
    }
    /// The keyboard's language, numbered by list order when several keyboards share it ("tiếng anh 2").
    /// The space bar shows it after a switch; keyboard pickers use the same label.
    func languageLabel(among profiles: [KeyboardProfile]) -> String {
        let same = profiles.filter { $0.language == language }
        guard same.count > 1, let index = same.firstIndex(where: { $0.id == id }) else { return language.displayName }
        return "\(language.displayName) \(index + 1)"
    }
    #endif
    init(id: UUID, name: String, language: KeyboardLanguage? = nil, inputType: InputType, outputType: OutputType,
         showVirtualKeyboard: Bool = true, suggestionsEnabled: Bool = true) {
        self.id = id
        self.name = name
        self.language = language ?? inputType.language
        self.inputType = inputType
        self.outputType = outputType
        self.showVirtualKeyboard = showVirtualKeyboard
        self.suggestionsEnabled = suggestionsEnabled
        normalize()
    }
    /// How a Chinese keyboard is typed: standard pinyin on the English layout, or double pinyin.
    var chineseScheme: ChineseScheme { inputType == .pinyin ? .pinyin : .microsoftShuangpin }
    /// Literal keyboards type plain text; the engine's literal mode implements them.
    var isLiteral: Bool { language == .english }
    /// Keep the input and output within those the language allows.
    mutating func normalize() {
        if !language.inputs.contains(inputType) { inputType = language.inputs[0] }
        if !language.outputs.contains(outputType) { outputType = language.outputs[0] }
    }
    static func makeDefault() -> KeyboardProfile {
        KeyboardProfile(id: UUID(), name: "Default keyboard", inputType: .grid4x8, outputType: .sieuviet)
    }
    static func makeEnglish() -> KeyboardProfile {
        KeyboardProfile(id: UUID(), name: "English", language: .english, inputType: .qwerty, outputType: .literal)
    }
    static func makeChinese() -> KeyboardProfile {
        KeyboardProfile(id: UUID(), name: "Chinese · 微软双拼", language: .chinese, inputType: .microsoftShuangpin, outputType: .simplifiedChinese)
    }
    /// A new list types Vietnamese, and a Shift tap reaches English, as before keyboards were listed.
    static func makeDefaultList() -> [KeyboardProfile] { [makeDefault(), makeEnglish()] }
}
/// Which keyboards a Shift tap cycles over. With a range N, the N most recently used
/// keyboards (the current one always among them), visited in list order. Shift taps move
/// among them without changing which ones they are; choosing another keyboard elsewhere
/// (settings, a picker) brings it in and drops the least recent. While fewer than N have
/// been used, the keyboards after the current one fill in. A range of 0, or one covering
/// the whole list, cycles over every keyboard as before.
enum ShiftShuffle {
    static let defaultRange = 0
    static let maximumRange = 99
    static func isValid(_ range: Int) -> Bool { range >= 0 && range <= maximumRange }
    /// List indices a Shift tap cycles over, in list order. `recent` is most recent first.
    static func keyboards(current: Int, count: Int, recent: [Int], range: Int) -> [Int] {
        guard count > 0 else { return [] }
        guard range > 0 && range < count else { return Array(0..<count) }
        let start = min(max(current, 0), count - 1)
        var chosen: [Int] = []
        for index in [start] + recent + (1..<count).map({ (start + $0) % count })
        where index >= 0 && index < count && !chosen.contains(index) {
            chosen.append(index)
            if chosen.count == range { break }
        }
        return chosen.sorted()
    }
    /// The keyboard a Shift tap moves to.
    static func next(after current: Int, count: Int, recent: [Int], range: Int) -> Int {
        step(current, count: count, recent: recent, range: range, by: 1)
    }
    /// Undoes `next` (the iOS and web Caps Lock double tap moves back one).
    static func previous(before current: Int, count: Int, recent: [Int], range: Int) -> Int {
        step(current, count: count, recent: recent, range: range, by: -1)
    }
    private static func step(_ current: Int, count: Int, recent: [Int], range: Int, by offset: Int) -> Int {
        let list = keyboards(current: current, count: count, recent: recent, range: range)
        guard let position = list.firstIndex(of: min(max(current, 0), count - 1)) else { return list.first ?? 0 }
        return list[(position + offset + list.count) % list.count]
    }
    /// The use history after `id` was used: most recent first, no repeats, bounded.
    static func remember<ID: Equatable>(_ id: ID, in recent: [ID]) -> [ID] {
        [id] + recent.filter { $0 != id }.prefix(maximumRange)
    }
}
#if !hasFeature(Embedded)
extension KeyboardProfile: Codable {
    private enum CodingKeys: String, CodingKey {
        case id, name, language, inputType, inputMode, outputType, showVirtualKeyboard, suggestionsEnabled, adaptivePunctuation, asciiPlusKeymap
    }
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        name = try values.decode(String.self, forKey: .name)
        let input = try? values.decode(InputType.self, forKey: .inputType)
        language = (try? values.decodeIfPresent(KeyboardLanguage.self, forKey: .language)) ?? input?.language ?? .vietnamese
        inputType = input ?? language.inputs[0]
        inputMode = (try? values.decodeIfPresent(InputMode.self, forKey: .inputMode)) ?? .sieuviet
        outputType = (try? values.decode(OutputType.self, forKey: .outputType)) ?? language.outputs[0]
        showVirtualKeyboard = try values.decodeIfPresent(Bool.self, forKey: .showVirtualKeyboard) ?? true
        suggestionsEnabled = try values.decodeIfPresent(Bool.self, forKey: .suggestionsEnabled) ?? true
        adaptivePunctuation = (try? values.decodeIfPresent(Bool.self, forKey: .adaptivePunctuation)) ?? true
        asciiPlusKeymap = try values.decodeIfPresent(ASCIIPlusKeymap.self, forKey: .asciiPlusKeymap)
        normalize()
    }
}
#endif
