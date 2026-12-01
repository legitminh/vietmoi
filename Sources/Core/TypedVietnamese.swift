// Telex and VNI: free typing of written Vietnamese, one syllable at a time.
// Keys build a written quốc ngữ syllable (aa → â, ow → ơ, s → sắc; or a6 → â,
// o7 → ơ, 1 → sắc). A finished syllable is read back into a phonetic basis, so
// it can be written in either output: as typed in quốc ngữ, or in siêo việt.

enum TypedMethod: Equatable { case telex, vni }

enum TypedKeys {
    /// The keys a typed mode routes to the engine. Hosts address them by index,
    /// like inventory atoms, so every host's existing key routing works unchanged.
    static func alphabet(_ method: TypedMethod) -> [String] {
        let letters = "abcdefghijklmnopqrstuvwxyz".map { String($0) }
        return method == .vni ? letters + "0123456789".map { String($0) } : letters
    }
}

struct TypedSyllable: Equatable {
    let method: TypedMethod
    private(set) var keys: [Character] = []
    init(method: TypedMethod) { self.method = method }

    var isEmpty: Bool { keys.isEmpty }
    mutating func type(_ key: Character) { keys.append(key) }
    mutating func removeLast() { if !keys.isEmpty { keys.removeLast() } }
    mutating func removeAll() { keys.removeAll() }

    /// The written syllable with its tone mark placed by the modern rule (hoá, thuý).
    var written: String {
        let state = compose()
        var letters = state.letters
        if state.tone != .ngang, let index = TypedSyllable.toneIndex(letters) {
            letters[index] = VietnameseToneMarks.apply(state.tone, to: letters[index])
        }
        return String(zip(letters, state.upper).map { $0.1 ? Character(String($0.0).uppercased()) : $0.0 })
            .precomposedStringWithCanonicalMapping
    }
    /// The finished syllable as a phonetic basis, or nil when it is not one Vietnamese syllable.
    var basis: VietnamesePhoneticBasis? {
        let state = compose()
        guard let atoms = TypedSyllable.parse(state.letters) else { return nil }
        let inventory = VietnamesePhoneticInventory.quocNgu
        guard inventory.initials.contains(atoms.initial), inventory.finals.contains(atoms.final) else { return nil }
        return inventory.basis(initial: atoms.initial, vowel: VietnameseVowelAtom(onglide: "", coreVowel: atoms.vowel),
                               final: atoms.final, tone: state.tone)
    }
    /// The syllable in an output: quốc ngữ keeps the writer's own spelling.
    func text(for output: OutputType) -> String {
        let typed = written
        guard output == .sieuviet, let basis = basis else { return typed }
        let rendered = basis.sieuviet()
        let upper = compose().upper
        if upper.count > 1 && upper.allSatisfy({ $0 }) { return rendered.uppercased() }
        guard upper.first == true, let first = rendered.first else { return rendered }
        return String(first).uppercased() + rendered.dropFirst()
    }

    // MARK: Composition

    private struct State { var letters: [Character] = []; var upper: [Bool] = []; var tone = VietnameseTone.ngang }
    private static let vowels: Set<Character> = ["a", "ă", "â", "e", "ê", "i", "y", "o", "ô", "ơ", "u", "ư"]
    private static let circumflex: [Character: Character] = ["a": "â", "e": "ê", "o": "ô"]
    private static let horn: [Character: Character] = ["o": "ơ", "u": "ư"]
    private static let telexTones: [Character: VietnameseTone] = ["s": .sac, "f": .huyen, "r": .hoi, "x": .nga, "j": .nang]
    private static let vniTones: [Character: VietnameseTone] = ["1": .sac, "2": .huyen, "3": .hoi, "4": .nga, "5": .nang]

    private func compose() -> State {
        var state = State()
        for key in keys {
            let lower = Character(String(key).lowercased())
            let upper = lower != key
            if !(method == .telex ? TypedSyllable.telex(lower, &state) : TypedSyllable.vni(lower, &state)) {
                state.letters.append(lower); state.upper.append(upper)
            }
        }
        return state
    }
    private static func hasVowel(_ state: State) -> Bool { state.letters.contains { vowels.contains($0) } }
    private static func lastVowel(_ state: State, in set: Set<Character>) -> Int? {
        state.letters.lastIndex { set.contains($0) }
    }
    /// Sets a tone; the same tone again removes it and types the key itself.
    private static func tone(_ tone: VietnameseTone, _ state: inout State) -> Bool {
        guard hasVowel(state) else { return false }
        if state.tone == tone { state.tone = .ngang; return false }
        state.tone = tone
        return true
    }
    /// uo + horn is ươ; otherwise the last o or u takes the horn.
    private static func applyHorn(_ state: inout State) -> Bool {
        let letters = state.letters
        if let index = letters.indices.dropLast().last(where: { ["u", "ư"].contains(letters[$0]) && ["o", "ơ"].contains(letters[$0 + 1]) }),
           letters[index] != "ư" || letters[index + 1] != "ơ" {
            state.letters[index] = "ư"; state.letters[index + 1] = "ơ"
            return true
        }
        guard let index = lastVowel(state, in: ["o", "u"]) else { return false }
        state.letters[index] = horn[state.letters[index]]!
        return true
    }
    private static func stroke(_ state: inout State) -> Bool {
        guard state.letters.first == "d" else { return false }
        state.letters[0] = "đ"
        return true
    }

    private static func telex(_ key: Character, _ state: inout State) -> Bool {
        if let value = telexTones[key] { return tone(value, &state) }
        switch key {
        case "z":
            guard hasVowel(state), state.tone != .ngang else { return false }
            state.tone = .ngang
            return true
        case "a", "e", "o":
            // aa → â; a third a undoes it and types a (so ooo writes oo).
            guard let index = state.letters.lastIndex(where: { vowels.contains($0) }) else { return false }
            if state.letters[index] == key { state.letters[index] = circumflex[key]!; return true }
            if state.letters[index] == circumflex[key] { state.letters[index] = key }
            return false
        case "w":
            if let index = lastVowel(state, in: ["ă", "ơ", "ư"]), index == state.letters.count - 1 || !vowels.contains(state.letters[index + 1]) {
                // A second w undoes the breve or horn and types w.
                let undo: [Character: Character] = ["ă": "a", "ơ": "o", "ư": "u"]
                if state.letters[index] == "ơ", index > 0, state.letters[index - 1] == "ư" { state.letters[index - 1] = "u" }
                state.letters[index] = undo[state.letters[index]]!
                return false
            }
            if applyHorn(&state) { return true }
            if let index = lastVowel(state, in: ["a"]) { state.letters[index] = "ă"; return true }
            state.letters.append("ư"); state.upper.append(false)
            return true
        case "d":
            // dd → đ, also later in the syllable (did → đi); ddd types dd.
            if state.letters == ["đ"] { state.letters[0] = "d"; return false }
            return stroke(&state)
        default:
            return false
        }
    }

    private static func vni(_ key: Character, _ state: inout State) -> Bool {
        if let value = vniTones[key] { return tone(value, &state) }
        switch key {
        case "0":
            guard hasVowel(state), state.tone != .ngang else { return false }
            state.tone = .ngang
            return true
        case "6":
            guard let index = lastVowel(state, in: ["a", "e", "o"]) else { return false }
            state.letters[index] = circumflex[state.letters[index]]!
            return true
        case "7": return applyHorn(&state)
        case "8":
            guard let index = lastVowel(state, in: ["a"]) else { return false }
            state.letters[index] = "ă"
            return true
        case "9": return stroke(&state)
        default: return false
        }
    }

    // MARK: Tone placement

    /// The main vowel of a written syllable: a marked vowel (ơ of ươ), else the
    /// only vowel, else the last before a final consonant, else oa/oe/uy's second
    /// vowel, the middle of three, or the first of two.
    static func toneIndex(_ letters: [Character]) -> Int? {
        var start = 0
        let text = String(letters)
        if text.hasPrefix("qu") { start = 2 }
        else if text.hasPrefix("gi"), letters.count > 2, vowels.contains(letters[2]) { start = 2 }
        let indices = letters.indices.filter { $0 >= start && vowels.contains(letters[$0]) }
        guard let first = indices.first else { return letters.indices.first { vowels.contains(letters[$0]) } }
        let cluster = Array(letters[first...indices.last!])
        let marked = indices.filter { ["ă", "â", "ê", "ô", "ơ", "ư"].contains(letters[$0]) }
        if let last = marked.last { return last }
        if indices.count == 1 { return first }
        if indices.last! < letters.count - 1 { return indices.last! }
        if indices.count == 2 { return ["oa", "oe", "uy"].contains(String(cluster)) ? indices[1] : first }
        return indices[1]
    }

    // MARK: Reading back

    private static let onsets = ["ngh", "ng", "nh", "ch", "gh", "gi", "kh", "ph", "th", "tr", "qu",
                                 "b", "c", "d", "đ", "g", "h", "k", "l", "m", "n", "p", "r", "s", "t", "v", "x"]
    private static let finals = ["", "c", "ch", "m", "n", "ng", "nh", "p", "t"]
    /// Written nuclei, as the quốc ngữ inventory's vowel labels.
    private static let nuclei: [String: String] = [
        "a": "a", "ă": "ă", "â": "â", "e": "e", "ê": "ê", "i": "i", "y": "i", "o": "o", "ô": "ô", "ơ": "ơ",
        "u": "u", "ư": "ư", "oo": "oo", "iê": "iê", "yê": "yê", "ia": "ia", "ua": "uô", "uô": "uô",
        "ưa": "ưa", "ươ": "ươ", "oa": "oa", "oă": "oă", "oe": "oe", "uâ": "uâ", "uê": "uê", "uơ": "uơ",
        "uy": "ui", "uyê": "uya", "uya": "uya"
    ]

    /// Splits a toneless written syllable into quốc ngữ initial, vowel label and final.
    static func parse(_ letters: [Character]) -> (initial: String, vowel: String, final: String)? {
        let text = String(letters)
        var onset = onsets.first { text.hasPrefix($0) } ?? ""
        var rest = String(text.dropFirst(onset.count))
        if onset == "gi" {
            // gì shares its i; giếng is gi + iê.
            if rest.first.map({ !vowels.contains($0) }) ?? true { rest = "i" + rest }
            else if rest.hasPrefix("ê") { rest = "i" + rest }
        } else if onset == "qu" {
            onset = "q"
            if rest.hasPrefix("ô") { rest = "u" + rest } // quốc is the q of kuốc
        }
        onset = ["gh": "g", "ngh": "ng"][onset] ?? onset
        let vowelPart = String(rest.prefix { vowels.contains($0) })
        var final = String(rest.dropFirst(vowelPart.count))
        guard !vowelPart.isEmpty, finals.contains(final) else { return nil }
        var nucleus = vowelPart
        if final.isEmpty, nucleus.count > 1, let last = nucleus.last, "iyou".contains(last),
           !["uy", "oo"].contains(nucleus), nuclei[String(nucleus.dropLast())] != nil {
            final = String(last)
            nucleus = String(nucleus.dropLast())
        }
        guard let vowel = nuclei[nucleus] else { return nil }
        return (onset, vowel, final)
    }
}
