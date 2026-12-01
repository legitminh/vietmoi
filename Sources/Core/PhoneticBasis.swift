#if !hasFeature(Embedded)
import Foundation
#endif

// The phonetic basis is independent of physical keys and display orthography.
// Empty optional atoms are "", never literal spaces. Completed cycles and explicit Space boundaries add a space.
struct VietnameseVowelAtom: Equatable, Hashable {
    var onglide: String
    var coreVowel: String
    var label: String { onglide + coreVowel }
}
#if !hasFeature(Embedded)
extension VietnameseVowelAtom: Codable {}
#endif

struct VietnamesePhoneticInventory: Equatable {
    var inputMode: InputMode = .sieuviet
    // Sieuviet has no initial c: k is /k/ and quốc ngữ chooses c or k by context.
    var initials = ["b", "ch", "d", "đ", "g", "z", "h", "k", "kh", "l", "m",
                    "n", "ng", "nh", "p", "f", "r", "s", "t", "th", "tr", "v", "x", "q", ""]
    var onglides = ["", "w"]
    var coreVowels = ["a", "ă", "â", "e", "ê", "i", "o", "ơ", "ô", "u", "ư", "iê", "ươ", "uô", "oo"]
    // Only the requested rounded combinations are selectable. Keep the combined
    // inventory in the user's order for grid input, independent of physical keys.
    var roundedCoreVowels = ["ă", "a", "â", "iê", "e", "ê", "ơ", "o", "i"]
    var vowelAtoms: [VietnameseVowelAtom] {
        if inputMode == .quocNgu {
            return ["oo", "yê", "ă", "a", "â", "ia", "e", "ê", "ơ", "o", "ô", "ư", "u", "i",
                    "oă", "oa", "uâ", "uya", "oe", "uê", "uơ", "ui", "ươ", "uô", "ưa"]
                .map { VietnameseVowelAtom(onglide: "", coreVowel: $0) }
        }
        return ["oo", "ă", "a", "â", "iê", "e", "ê", "ơ", "o", "ô", "ư", "u", "i",
         "wă", "wa", "wâ", "wiê", "we", "wê", "wơ", "wo", "wi", "ươ", "uô"].compactMap { label in
            let onglide = label.hasPrefix("w") ? "w" : ""
            let core = onglide.isEmpty ? label : String(label.dropFirst())
            guard onglides.contains(onglide), coreVowels.contains(core),
                  onglide.isEmpty || roundedCoreVowels.contains(core) else { return nil }
            return VietnameseVowelAtom(onglide: onglide, coreVowel: core)
        }
    }
    var finals = ["", "c", "ch", "m", "n", "ng", "nh", "p", "t", "o", "i"]
    // Character offsets within a core atom. Tone never attaches to on/offglides.
    var toneAnchors = ["iê": 1, "ươ": 1, "uô": 1, "oo": 1]
    static let sieuviet = VietnamesePhoneticInventory()
    /// Telex and VNI read written quốc ngữ; this inventory only names the mode.
    static func typed(_ method: TypedMethod) -> VietnamesePhoneticInventory {
        var value = quocNgu
        value.inputMode = method == .telex ? .telex : .vni
        return value
    }
    static let quocNgu: VietnamesePhoneticInventory = {
        var value = VietnamesePhoneticInventory()
        value.inputMode = .quocNgu
        value.initials = ["b", "c", "ch", "d", "đ", "g", "gi", "h", "k", "kh", "l", "m",
                          "n", "ng", "nh", "p", "ph", "r", "s", "t", "th", "tr", "v", "x", "q", ""]
        value.finals = ["", "c", "ch", "m", "n", "ng", "nh", "p", "t", "o", "u", "i", "y"]
        return value
    }()
    func basis(initial: String, vowel: VietnameseVowelAtom, final: String, tone: VietnameseTone) -> VietnamesePhoneticBasis {
        guard inputMode == .quocNgu else {
            return VietnamesePhoneticBasis(initial: initial, onglide: vowel.onglide,
                coreVowel: vowel.coreVowel, tone: tone, final: final)
        }
        let label = vowel.label
        let translated = ["yê":"iê", "ia":"iê", "oă":"wă", "oa":"wa", "uâ":"wâ", "uya":"wiê",
                          "oe":"we", "uê":"wê", "uơ":"wơ", "ui":"wi", "ưa":"ươ"][label] ?? label
        var glide = translated.hasPrefix("w") ? "w" : ""
        var core = glide.isEmpty ? translated : String(translated.dropFirst())
        if core == "a" && ["u", "y"].contains(final) { core = "ă" }
        // Written c, k and q are all /k/, stored as Sieuviet k. Written q carries /w/;
        // uô already supplies u, so do not add a second glide there (quốc is kuốc).
        let onset = ["ph":"f", "gi":"z", "c":"k", "q":"k"][initial] ?? initial
        if initial == "q" && core != "uô" { glide = "w" }
        return VietnamesePhoneticBasis(initial: onset, onglide: glide, coreVowel: core, tone: tone,
            final: final == "u" ? "o" : final == "y" ? "i" : final,
            vowelSpelling: label == "ui" ? "i" : nil)
    }
}

enum VietnameseTone: Int, CaseIterable {
    case ngang, sac, huyen, hoi, nga, nang
    var preview: String { ["", "´", "ˋ", "?", "˜", "."][rawValue] }
    var label: String { ["∅", "´", "`", "̉", "~", "."][rawValue] }
    var name: String { ["ngang", "sắc", "huyền", "hỏi", "ngã", "nặng"][rawValue] }
}
#if !hasFeature(Embedded)
extension VietnameseTone: Codable {}
#endif

struct VietnamesePhoneticBasis: Equatable {
    var initial: String
    var onglide: String
    var coreVowel: String
    var tone: VietnameseTone
    var final: String
    var vowelSpelling: String? = nil

    func sieuviet(inventory: VietnamesePhoneticInventory = .sieuviet) -> String {
        var letters = Array(coreVowel)
        let anchor = inventory.toneAnchors[coreVowel] ?? 0
        if letters.indices.contains(anchor) {
            letters[anchor] = VietnameseToneMarks.apply(tone, to: letters[anchor])
        }
        return (initial + onglide + String(letters) + final).precomposedStringWithCanonicalMapping
    }
    // Called only once a tone choice completes all four construction rounds.
    func standard() -> String { StandardVietnamese.render(self) }
}
#if !hasFeature(Embedded)
extension VietnamesePhoneticBasis: Codable {
    // A stable, serializable viet.phonetic.basis schema, without parsing displayed text.
    private enum CodingKeys: String, CodingKey {
        case initial = "vietnamese_initial", onglide = "vietnamese_onglide"
        case coreVowel = "vietnamese_core_vowel", tone = "vietnamese_tone", final = "vietnamese_final"
        case vowelSpelling = "vowel_spelling"
    }
}
#endif

enum VietnameseToneMarks {
    private static let forms: [Character: [Character]] = [
        "a": Array("aáàảãạ"), "ă": Array("ăắằẳẵặ"), "â": Array("âấầẩẫậ"),
        "e": Array("eéèẻẽẹ"), "ê": Array("êếềểễệ"), "i": Array("iíìỉĩị"),
        "o": Array("oóòỏõọ"), "ô": Array("ôốồổỗộ"), "ơ": Array("ơớờởỡợ"),
        "u": Array("uúùủũụ"), "ư": Array("ưứừửữự"), "y": Array("yýỳỷỹỵ")
    ]
    static func apply(_ tone: VietnameseTone, to character: Character) -> Character {
        forms[character]?[tone.rawValue] ?? character
    }
}

// A second boundary check protects IMK clients even if a future mapping contains bad data.
enum CompositionText {
    static func isSafe(_ text: String) -> Bool {
        text.unicodeScalars.allSatisfy {
            !CharacterSet.controlCharacters.contains($0) && !(0xE000...0xF8FF).contains($0.value)
        }
    }
}
