#if !hasFeature(Embedded)
import Foundation
#endif

// Microsoft (微软) double Pinyin. Each syllable uses an initial key and a
// final key; zero initials use o (aa/ee are accepted too). No tones are typed.
enum MicrosoftShuangpin {
    static let finals: [String: String] = [
        "a":"a", "o":"o", "e":"e", "i":"i", "u":"u", "v":"y",
        "ai":"l", "ei":"z", "ao":"k", "ou":"b", "an":"j", "en":"f",
        "ang":"h", "eng":"g", "er":"r", "ia":"w", "ua":"w", "ie":"x",
        "iao":"c", "iu":"q", "ian":"m", "in":"n", "iang":"d", "uang":"d",
        "ing":";", "iong":"s", "ong":"s", "uo":"o", "uai":"y", "ui":"v",
        "uan":"r", "un":"p", "ue":"t", "ve":"t", "van":"r", "vn":"p"
    ]
    /// Every Mandarin syllable the dictionary uses (ü written v), for decoding key pairs.
    static let syllables: [String] = [
        "a", "ai", "an", "ang", "ao", "ba", "bai", "ban", "bang", "bao", "bei", "ben", "beng", "bi", "bian", "biao",
        "bie", "bin", "bing", "bo", "bu", "ca", "cai", "can", "cang", "cao", "ce", "cen", "ceng", "cha", "chai",
        "chan", "chang", "chao", "che", "chen", "cheng", "chi", "chong", "chou", "chu", "chua", "chuai", "chuan",
        "chuang", "chui", "chun", "chuo", "ci", "cong", "cou", "cu", "cuan", "cui", "cun", "cuo", "da", "dai", "dan",
        "dang", "dao", "de", "dei", "den", "deng", "di", "dia", "dian", "diao", "die", "ding", "diu", "dong", "dou",
        "du", "duan", "dui", "dun", "duo", "e", "ei", "en", "eng", "er", "fa", "fan", "fang", "fei", "fen", "feng",
        "fiao", "fo", "fou", "fu", "ga", "gai", "gan", "gang", "gao", "ge", "gei", "gen", "geng", "gong", "gou", "gu",
        "gua", "guai", "guan", "guang", "gui", "gun", "guo", "ha", "hai", "han", "hang", "hao", "he", "hei", "hen",
        "heng", "hong", "hou", "hu", "hua", "huai", "huan", "huang", "hui", "hun", "huo", "ji", "jia", "jian", "jiang",
        "jiao", "jie", "jin", "jing", "jiong", "jiu", "ju", "juan", "jue", "jun", "ka", "kai", "kan", "kang", "kao",
        "ke", "kei", "ken", "keng", "kong", "kou", "ku", "kua", "kuai", "kuan", "kuang", "kui", "kun", "kuo", "la",
        "lai", "lan", "lang", "lao", "le", "lei", "leng", "li", "lia", "lian", "liang", "liao", "lie", "lin", "ling",
        "liu", "lo", "long", "lou", "lu", "luan", "lue", "lun", "luo", "lv", "ma", "mai", "man", "mang", "mao", "me",
        "mei", "men", "meng", "mi", "mian", "miao", "mie", "min", "ming", "miu", "mo", "mou", "mu", "na", "nai", "nan",
        "nang", "nao", "ne", "nei", "nen", "neng", "ni", "nian", "niang", "niao", "nie", "nin", "ning", "niu", "nong",
        "nou", "nu", "nuan", "nue", "nuo", "nv", "o", "ou", "pa", "pai", "pan", "pang", "pao", "pei", "pen", "peng",
        "pi", "pian", "piao", "pie", "pin", "ping", "po", "pou", "pu", "qi", "qia", "qian", "qiang", "qiao", "qie",
        "qin", "qing", "qiong", "qiu", "qu", "quan", "que", "qun", "ran", "rang", "rao", "re", "ren", "reng", "ri",
        "rong", "rou", "ru", "ruan", "rui", "run", "ruo", "sa", "sai", "san", "sang", "sao", "se", "sen", "seng",
        "sha", "shai", "shan", "shang", "shao", "she", "shei", "shen", "sheng", "shi", "shou", "shu", "shua", "shuai",
        "shuan", "shuang", "shui", "shun", "shuo", "si", "song", "sou", "su", "suan", "sui", "sun", "suo", "ta", "tai",
        "tan", "tang", "tao", "te", "tei", "teng", "ti", "tian", "tiao", "tie", "ting", "tong", "tou", "tu", "tuan",
        "tui", "tun", "tuo", "wa", "wai", "wan", "wang", "wei", "wen", "weng", "wo", "wu", "xi", "xia", "xian",
        "xiang", "xiao", "xie", "xin", "xing", "xiong", "xiu", "xu", "xuan", "xue", "xun", "ya", "yan", "yang", "yao",
        "ye", "yi", "yin", "ying", "yo", "yong", "you", "yu", "yuan", "yue", "yun", "za", "zai", "zan", "zang", "zao",
        "ze", "zei", "zen", "zeng", "zha", "zhai", "zhan", "zhang", "zhao", "zhe", "zhei", "zhen", "zheng", "zhi",
        "zhong", "zhou", "zhu", "zhua", "zhuai", "zhuan", "zhuang", "zhui", "zhun", "zhuo", "zi", "zong", "zou", "zu",
        "zuan", "zui", "zun", "zuo"
    ]
    /// Key pair → syllable. A pair's primary code wins over an alias; among equal
    /// claims the longer syllable wins (lo → luo).
    static let syllableForCode: [String: String] = {
        var primary: [String: String] = [:], aliases: [String: String] = [:]
        for syllable in syllables.sorted(by: { $0.count == $1.count ? $0 < $1 : $0.count > $1.count }) {
            for (index, code) in codes(for: syllable).enumerated() {
                if index == 0 { if primary[code] == nil { primary[code] = syllable } }
                else if aliases[code] == nil { aliases[code] = syllable }
            }
        }
        return primary.merging(aliases) { first, _ in first }
    }()
    /// The spelled initial an initial key produces; zero-initial keys spell nothing yet.
    static func initial(forKey key: String) -> String? {
        switch key {
        case "v": return "zh"
        case "i": return "ch"
        case "u": return "sh"
        case "o": return ""
        case ";": return nil
        default: return key.count == 1 && key.first!.isLetter ? key : nil
        }
    }
    /// Written pinyin: ü after l and n, v elsewhere is never written.
    static func written(_ syllable: String) -> String {
        syllable == "lv" || syllable == "nv" ? String(syllable.prefix(1)) + "ü" : syllable
    }
    /// What a key types next: its initial at a syllable start, otherwise the final
    /// that completes a real syllable after the typed initial (nil when none does).
    static func label(forKey key: String, after code: String) -> String? {
        if code.count % 2 == 0 {
            guard let initial = initial(forKey: key) else { return nil }
            return initial.isEmpty ? "'" : initial
        }
        guard let first = code.last.map(String.init), let syllable = syllableForCode[first + key] else { return nil }
        let spelled = written(syllable)
        let initial = Self.initial(forKey: first) ?? ""
        return "aoe".contains(first) || !spelled.hasPrefix(initial) ? spelled : String(spelled.dropFirst(initial.count))
    }
    /// The code spelled as pinyin: jing, not j;. An apostrophe separates a syllable
    /// starting with a, o or e, as in xi'an. A lone initial key shows its initial.
    static func spell(_ code: String) -> String {
        let keys = code.map(String.init)
        var result = ""
        for start in stride(from: 0, to: keys.count, by: 2) {
            let part: String
            if start + 1 < keys.count {
                let pair = keys[start] + keys[start + 1]
                part = syllableForCode[pair].map(written) ?? pair
            } else {
                part = initial(forKey: keys[start]).map { $0.isEmpty ? "'" : $0 } ?? keys[start]
            }
            if !result.isEmpty, let letter = part.first, "aoe".contains(letter) { result += "'" }
            result += part
        }
        return result
    }
    static func codes(for syllable: String) -> [String] {
        let syllable = syllable.replacingOccurrences(of: "ü", with: "v")
        guard let first = syllable.first else { return [] }
        var initial: String
        var final: String
        if "aoe".contains(first) {
            initial = "o"
            final = syllable
        } else if let digraph = ["zh", "ch", "sh"].first(where: { syllable.hasPrefix($0) }) {
            initial = ["zh":"v", "ch":"i", "sh":"u"][digraph]!
            final = String(syllable.dropFirst(2))
        } else {
            initial = String(first)
            final = String(syllable.dropFirst())
        }
        guard let key = finals[final] else { return [] }
        var result = [initial + key]
        if first == "a" || first == "e" { result.append(String(first) + key) }
        // Microsoft's üe also accepts v. ju/qu/xu/yu use the ü key as an alias.
        if final == "ue" || final == "ve" { result.append(initial + "v") }
        if final == "u" && "jqxy".contains(first) { result.append(initial + "y") }
        return result
    }
}

/// How a Chinese keyboard is typed: standard (full) pinyin on the English layout, or
/// Microsoft double pinyin, two keys a syllable.
enum ChineseScheme: Equatable {
    case pinyin, microsoftShuangpin
}

/// Standard pinyin: letters spell each syllable as written (ü typed v), and an apostrophe
/// may separate syllables (xi'an). The letters are split into syllables, longest first,
/// and looked up through the double-pinyin codes the dictionary is indexed by.
enum FullPinyin {
    /// Typed spellings beyond the dictionary's own (lve for lüe).
    private static let aliases: [String: String] = ["lve": "lue", "nve": "nue"]
    static let syllables: Set<String> = Set(MicrosoftShuangpin.syllables)
    /// Every beginning of a syllable, for the unfinished one at the end.
    static let prefixes: Set<String> = {
        var result = Set<String>()
        for syllable in MicrosoftShuangpin.syllables + Array(aliases.keys) {
            for length in 1...syllable.count { result.insert(String(syllable.prefix(length))) }
        }
        return result
    }()
    /// Initials alone, with the key that starts their double-pinyin code.
    private static let initialKeys: [String: String] = [
        "b":"b", "p":"p", "m":"m", "f":"f", "d":"d", "t":"t", "n":"n", "l":"l", "g":"g", "k":"k", "h":"h",
        "j":"j", "q":"q", "x":"x", "zh":"v", "ch":"i", "sh":"u", "r":"r", "z":"z", "c":"c", "s":"s", "y":"y", "w":"w"
    ]

    /// Typed letters as syllables: complete ones, then the unfinished last one (empty when none).
    /// `ends` gives where each syllable, and the unfinished one, ends in the typed text.
    struct Parse: Equatable {
        var syllables: [String] = []
        var partial = ""
        var ends: [Int] = []
        var count: Int { syllables.count + (partial.isEmpty ? 0 : 1) }
    }

    static func parse(_ input: String) -> Parse? {
        let letters = Array(input)
        var result = Parse()
        var start = 0
        while start < letters.count {
            if letters[start] == "'" { start += 1; continue }
            var end = start
            while end < letters.count && letters[end] != "'" { end += 1 }
            var memo: [Int: Parse?] = [:]
            guard let chunk = split(letters, from: start, to: end, partial: end == letters.count, memo: &memo) else { return nil }
            if !result.partial.isEmpty { return nil }
            result.syllables += chunk.syllables
            result.partial = chunk.partial
            result.ends += chunk.ends
            start = end
        }
        return result
    }

    private static func split(_ letters: [Character], from start: Int, to end: Int, partial: Bool,
                              memo: inout [Int: Parse?]) -> Parse? {
        if start == end { return Parse() }
        if let known = memo[start] { return known }
        var found: Parse? = nil
        for length in stride(from: min(6, end - start), through: 1, by: -1) {
            let piece = String(letters[start..<start + length])
            guard let syllable = syllables.contains(piece) ? piece : aliases[piece],
                  var rest = split(letters, from: start + length, to: end, partial: partial, memo: &memo) else { continue }
            rest.syllables.insert(syllable, at: 0)
            rest.ends.insert(start + length, at: 0)
            found = rest
            break
        }
        if found == nil, partial {
            let piece = String(letters[start..<end])
            if prefixes.contains(piece) { found = Parse(syllables: [], partial: piece, ends: [end]) }
        }
        memo[start] = found
        return found
    }

    /// The double-pinyin code of a syllable, as the dictionary indexes it.
    static func code(_ syllable: String) -> String? { MicrosoftShuangpin.codes(for: syllable).first }
    /// The complete syllables' code.
    static func baseCode(_ parse: Parse) -> String? {
        var result = ""
        for syllable in parse.syllables {
            guard let code = code(syllable) else { return nil }
            result += code
        }
        return result
    }
    /// Codes for the whole input: the unfinished syllable becomes each syllable it begins.
    static func codes(_ parse: Parse) -> [String] {
        guard let base = baseCode(parse) else { return [] }
        guard !parse.partial.isEmpty else { return base.isEmpty ? [] : [base] }
        var result: [String] = []
        for syllable in MicrosoftShuangpin.syllables where syllable.hasPrefix(parse.partial) {
            if let code = code(syllable), !result.contains(base + code) { result.append(base + code) }
        }
        return result
    }
    /// Code prefixes for longer phrases: an initial alone searches by its key.
    static func completionCodes(_ parse: Parse) -> [String] {
        guard let base = baseCode(parse) else { return [] }
        if let key = initialKeys[parse.partial] { return [base + key] }
        return codes(parse)
    }
    /// The marked text: syllables separated by apostrophes (zhong'guo).
    static func spell(_ input: String) -> String {
        guard let parse = parse(input) else { return input }
        let letters = Array(input)
        var parts: [String] = []
        var start = 0
        for end in parse.ends {
            parts.append(String(letters[start..<end].filter { $0 != "'" }))
            start = end
        }
        return parts.joined(separator: "'")
    }
}

struct ShuangpinCandidate: Equatable {
    let text: String
    let pinyin: String
    var isCompletion = false
}

final class ShuangpinDictionary {
    #if !hasFeature(Embedded)
    static let shared: ShuangpinDictionary = {
        let url = Bundle.main.url(forResource: "pinyin_simp.dict", withExtension: "yaml", subdirectory: "Chinese")
        return ShuangpinDictionary(contents: url.flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "")
    }()
    #else
    /// Embedded hosts (the web demo) load the dictionary themselves and pass it to ShuangpinEngine.
    static let shared = ShuangpinDictionary(contents: "")
    #endif
    fileprivate struct Entry {
        let candidate: ShuangpinCandidate
        let weight: Int
    }
    private var entries: [String: [Entry]] = [:]
    private var completions: [String: [ShuangpinCandidate]] = [:]
    private var completionOrder: [String] = []
    private var sortedCodes: [String] = []
    private let completionLock = NSLock()
    var isAvailable: Bool { !entries.isEmpty }

    convenience init(contents: String) {
        let builder = ShuangpinDictionaryBuilder(contents: contents)
        while !builder.step(Int.max) {}
        self.init(builder)
    }
    fileprivate init(_ builder: ShuangpinDictionaryBuilder) {
        entries = builder.entries
        sortedCodes = builder.sortedCodes
    }

    private func completionCandidates(for code: String) -> [ShuangpinCandidate] {
        completionLock.lock()
        defer { completionLock.unlock() }
        if let cached = completions[code] { return cached }
        // Binary-search the phrase-code range on the worker. Cache only recently
        // requested prefixes instead of building a large index in an extension.
        var low = 0, high = sortedCodes.count
        while low < high {
            let middle = (low + high) / 2
            if sortedCodes[middle] < code { low = middle + 1 } else { high = middle }
        }
        var best: [String: Entry] = [:]
        while low < sortedCodes.count, sortedCodes[low].hasPrefix(code) {
            let fullCode = sortedCodes[low]
            if fullCode.count > code.count {
                for entry in entries[fullCode, default: []] where entry.candidate.text.count > 1 {
                    if best[entry.candidate.text].map({ $0.weight < entry.weight }) ?? true { best[entry.candidate.text] = entry }
                }
            }
            low += 1
        }
        let ranked = best.values.sorted {
            $0.weight == $1.weight ? $0.candidate.text < $1.candidate.text : $0.weight > $1.weight
        }.prefix(9).map { entry -> ShuangpinCandidate in
            var candidate = entry.candidate
            candidate.isCompletion = true
            return candidate
        }
        if completionOrder.count >= 64 { completions.removeValue(forKey: completionOrder.removeFirst()) }
        completionOrder.append(code)
        completions[code] = ranked
        return ranked
    }

    func candidates(for code: String, completing: Bool = false) -> [ShuangpinCandidate] {
        guard !code.isEmpty else { return [] }
        var result = code.count % 2 == 0 ? entries[code, default: []].map({ $0.candidate }) : []
        if completing {
            let predictions = completionCandidates(for: code)
            result = Array(result.prefix(5)) + predictions.prefix(4) + result.dropFirst(5) + predictions.dropFirst(4)
        }
        // Permit sentences absent from the phrase dictionary by joining the
        // longest known phrases. Exact dictionary phrases retain priority.
        if result.isEmpty, code.count > 2, code.count % 2 == 0, let parts = segments(code) {
            result = [ShuangpinCandidate(text: parts.map({ $0.text }).joined(), pinyin: parts.map({ $0.pinyin }).joined(separator: " "))]
        }
        var seen = Set<String>()
        return result.filter { seen.insert($0.text).inserted }
    }

    /// Standard pinyin conversions: phrases spelling the whole input first (the unfinished
    /// syllable completed every way it can be), then phrases for its first syllables, longest
    /// first. Choosing one of those converts only its syllables. `whole` counts the first group.
    func pinyinCandidates(for parse: FullPinyin.Parse) -> (candidates: [ShuangpinCandidate], whole: Int) {
        var whole: [Entry] = []
        for code in FullPinyin.codes(parse) { whole += entries[code, default: []] }
        whole.sort { $0.weight > $1.weight }
        var result = whole.map { $0.candidate }
        if result.isEmpty, parse.partial.isEmpty, parse.syllables.count > 1, let base = FullPinyin.baseCode(parse),
           let parts = segments(base) {
            result = [ShuangpinCandidate(text: parts.map({ $0.text }).joined(), pinyin: parts.map({ $0.pinyin }).joined(separator: " "))]
        }
        var seen = Set<String>()
        result = result.filter { seen.insert($0.text).inserted }
        let wholeCount = result.count
        var prefix = parse
        prefix.partial = ""
        if parse.partial.isEmpty { prefix.syllables.removeLast(min(1, prefix.syllables.count)) }
        while !prefix.syllables.isEmpty {
            if let code = FullPinyin.baseCode(prefix) {
                result += entries[code, default: []].map { $0.candidate }.filter { seen.insert($0.text).inserted }
            }
            prefix.syllables.removeLast()
        }
        return (result, wholeCount)
    }

    /// Longer phrases that begin with the typed pinyin.
    func pinyinCompletions(for parse: FullPinyin.Parse) -> [ShuangpinCandidate] {
        let codes = FullPinyin.completionCodes(parse)
        let lists = codes.prefix(8).map { completionCandidates(for: $0) }
        var result: [ShuangpinCandidate] = []
        var seen = Set<String>()
        for index in 0..<ShuangpinEngine.pageSize {
            for list in lists where list.indices.contains(index) && seen.insert(list[index].text).inserted {
                result.append(list[index])
            }
        }
        return Array(result.prefix(ShuangpinEngine.pageSize))
    }

    private func segments(_ code: String) -> [ShuangpinCandidate]? {
        var memo: [String: [ShuangpinCandidate]] = [:]
        var misses = Set<String>()
        return segments(code, memo: &memo, misses: &misses)
    }

    private func segments(_ code: String, memo: inout [String: [ShuangpinCandidate]],
                          misses: inout Set<String>) -> [ShuangpinCandidate]? {
        if code.isEmpty { return [] }
        if let cached = memo[code] { return cached }
        if misses.contains(code) { return nil }
        for length in stride(from: code.count, through: 2, by: -2) {
            if let first = entries[String(code.prefix(length))]?.first?.candidate,
               let rest = segments(String(code.dropFirst(length)), memo: &memo, misses: &misses) {
                let result = [first] + rest
                memo[code] = result
                return result
            }
        }
        misses.insert(code)
        return nil
    }
}

/// Builds a ShuangpinDictionary in bounded steps, so a host without threads (the web
/// demo) can spread the work over idle time. init(contents:) runs the same steps at once.
final class ShuangpinDictionaryBuilder {
    private let contents: String
    private var position: String.Index
    fileprivate var entries: [String: [ShuangpinDictionary.Entry]] = [:]
    fileprivate var sortedCodes: [String] = []
    private var keys: [String] = []
    private var sortedLists = 0
    /// Codes sorted in runs, then merged pairwise, so no step sorts them all at once.
    private var runs: [[String]] = []
    private var sortedRuns = 0
    private enum Phase { case reading, sortingLists, sortingRuns, merging }
    private var phase = Phase.reading
    private(set) var dictionary: ShuangpinDictionary? = nil

    init(contents: String) {
        self.contents = contents
        position = contents.startIndex
    }

    /// Does up to `budget` units of work (a line, a candidate list or a run of codes).
    /// Returns true once `dictionary` is ready.
    func step(_ budget: Int) -> Bool {
        var work = 0
        while dictionary == nil && work < budget {
            switch phase {
            case .reading:
                guard position < contents.endIndex else {
                    keys = Array(entries.keys)
                    phase = .sortingLists
                    continue
                }
                let end = contents.utf8[position...].firstIndex(of: UInt8(ascii: "\n")) ?? contents.endIndex
                add(contents[position..<end])
                position = end < contents.endIndex ? contents.index(after: end) : end
            case .sortingLists:
                guard sortedLists < keys.count else {
                    runs = stride(from: 0, to: keys.count, by: 2048).map { Array(keys[$0..<min($0 + 2048, keys.count)]) }
                    phase = .sortingRuns
                    continue
                }
                entries[keys[sortedLists]]?.sort {
                    $0.weight == $1.weight ? $0.candidate.text < $1.candidate.text : $0.weight > $1.weight
                }
                sortedLists += 1
            case .sortingRuns:
                guard sortedRuns < runs.count else { phase = .merging; continue }
                runs[sortedRuns].sort()
                sortedRuns += 1
                work += 99   // a run is about a hundred lines' work
            case .merging:
                guard runs.count > 1 else {
                    sortedCodes = runs.first ?? []
                    runs = []; keys = []
                    dictionary = ShuangpinDictionary(self)
                    continue
                }
                // Merge the two shortest runs, keeping each step's work small.
                runs.sort { $0.count > $1.count }
                let right = runs.removeLast(), left = runs.removeLast()
                work += (left.count + right.count) / 40
                runs.append(Self.merge(left, right))
            }
            work += 1
        }
        return dictionary != nil
    }

    private static func merge(_ left: [String], _ right: [String]) -> [String] {
        var result: [String] = []
        result.reserveCapacity(left.count + right.count)
        var i = 0, j = 0
        while i < left.count && j < right.count {
            if right[j] < left[i] { result.append(right[j]); j += 1 } else { result.append(left[i]); i += 1 }
        }
        result.append(contentsOf: left[i...])
        result.append(contentsOf: right[j...])
        return result
    }

    private func add(_ line: Substring) {
        let fields = line.split(separator: "\t")
        guard fields.count >= 2 else { return }
        let syllables = fields[1].split(separator: " ").map(String.init)
        var codes = [""]
        for syllable in syllables {
            let alternatives = MicrosoftShuangpin.codes(for: syllable)
            codes = codes.flatMap { prefix in alternatives.map { prefix + $0 } }
        }
        let entry = ShuangpinDictionary.Entry(candidate: ShuangpinCandidate(text: String(fields[0]), pinyin: String(fields[1])),
                                              weight: fields.count > 2 ? Int(fields[2]) ?? 0 : 0)
        for code in Set(codes) where !code.isEmpty { entries[code, default: []].append(entry) }
    }
}

struct ShuangpinEngine {
    let dictionary: ShuangpinDictionary
    var completionsEnabled = false {
        didSet { if oldValue != completionsEnabled { update() } }
    }
    /// Standard pinyin or double pinyin. Changing it drops anything being typed.
    var scheme: ChineseScheme = .microsoftShuangpin {
        didSet { if oldValue != scheme { code = ""; update() } }
    }
    init(dictionary: ShuangpinDictionary = .shared, scheme: ChineseScheme = .microsoftShuangpin) {
        self.dictionary = dictionary
        self.scheme = scheme
    }
    /// The keys typed so far: letters (and apostrophes) for pinyin, key pairs for double pinyin.
    private(set) var code = ""
    private(set) var candidates: [ShuangpinCandidate] = []
    private(set) var selectedIndex = 0
    static let pageSize = 9
    var isPending: Bool { !code.isEmpty }
    var selected: ShuangpinCandidate? { candidates.indices.contains(selectedIndex) ? candidates[selectedIndex] : nil }
    var pageStart: Int { selectedIndex / Self.pageSize * Self.pageSize }
    var visibleCandidates: [ShuangpinCandidate] { Array(candidates.dropFirst(pageStart).prefix(Self.pageSize)) }
    /// The composing text as spelled pinyin.
    var preview: String { scheme == .pinyin ? FullPinyin.spell(code) : MicrosoftShuangpin.spell(code) }
    /// What Return and a literal commit type: the letters as typed for pinyin, spelled pinyin for double pinyin.
    var literal: String { scheme == .pinyin ? code : preview }
    /// The label for a key given what has been typed so far. Pinyin keys type their own letters.
    func keyLabel(_ key: String) -> String? {
        guard scheme == .pinyin else { return MicrosoftShuangpin.label(forKey: key, after: code) }
        guard key.count == 1, let c = key.first else { return nil }
        return c.isLetter && c.isASCII ? key.lowercased() : nil
    }
    /// Whether a key types into the composition.
    func accepts(_ key: String) -> Bool {
        guard key.count == 1, let c = key.first else { return false }
        if scheme == .pinyin {
            if c == "'" { return isPending && code.last != "'" && code.count < 64 }
            return "abcdefghijklmnopqrstuvwxyz".contains(c) && code.count < 64
        }
        return "abcdefghijklmnopqrstuvwxyz;".contains(c) && (c != ";" || code.count % 2 == 1) && code.count < 32
    }
    mutating func append(_ key: String) -> EngineEffect {
        guard accepts(key) else { return .none }
        code += key
        update()
        return .marked(preview)
    }
    mutating func backspace() -> EngineEffect {
        guard isPending else { return .none }
        code.removeLast()
        update()
        return isPending ? .marked(preview) : .cancel
    }
    mutating func cancel() -> EngineEffect {
        guard isPending else { return .none }
        code = ""
        update()
        return .cancel
    }
    mutating func moveSelection(_ delta: Int) {
        guard !candidates.isEmpty else { return }
        selectedIndex = max(0, min(candidates.count - 1, selectedIndex + delta))
    }
    /// Commits the selected (or numbered) candidate, or the literal text. A pinyin candidate
    /// for only the first syllables converts those; the rest stays pending (`isPending`), and
    /// the host marks `preview` again.
    mutating func choose(_ number: Int? = nil, literal: Bool = false) -> EngineEffect {
        guard isPending else { return .none }
        if let number = number {
            let index = pageStart + number - 1
            guard number >= 1, number <= Self.pageSize, candidates.indices.contains(index) else { return .none }
            selectedIndex = index
        }
        if literal {
            let text = self.literal
            _ = cancel()
            return .commit(text)
        }
        guard let candidate = selected else { return .none }
        let rest = remainder(after: candidate)
        _ = cancel()
        if !rest.isEmpty {
            code = rest
            update()
        }
        return .commit(candidate.text)
    }
    /// Return: double pinyin commits the selection (spelled pinyin when there is none);
    /// standard pinyin types the letters themselves, as other pinyin keyboards do.
    mutating func commitReturn() -> EngineEffect {
        choose(literal: scheme == .pinyin || selected == nil)
    }
    /// Ends the composition (punctuation, a switch, losing focus): the selection when it
    /// converts everything typed, otherwise the literal text.
    mutating func finish() -> EngineEffect {
        guard let candidate = selected, remainder(after: candidate).isEmpty else { return choose(literal: true) }
        return choose()
    }
    /// The pinyin left after a candidate that converts only the first syllables.
    private func remainder(after candidate: ShuangpinCandidate) -> String {
        guard scheme == .pinyin, !candidate.isCompletion, let parse = FullPinyin.parse(code) else { return "" }
        let used = candidate.pinyin.split(separator: " ").count
        guard used > 0, used < parse.count else { return "" }
        var rest = Substring(String(Array(code)[parse.ends[used - 1]...]))
        while rest.first == "'" { rest = rest.dropFirst() }
        return String(rest)
    }
    /// Background work for longer phrases than those typed; hosts run it off the main thread
    /// and pass the result to applyCompletions.
    func completionLookup() -> () -> [ShuangpinCandidate] {
        let dictionary = self.dictionary, code = self.code
        guard scheme == .pinyin else { return { dictionary.candidates(for: code, completing: true) } }
        guard let parse = FullPinyin.parse(code) else { return { [] } }
        return { dictionary.pinyinCompletions(for: parse) }
    }
    /// Completions follow the exact conversions, so Space (the first candidate) never picks a
    /// prediction. Pinyin candidates for only the first syllables come after them.
    mutating func applyCompletions(_ values: [ShuangpinCandidate], for expectedCode: String) {
        guard completionsEnabled, code == expectedCode else { return }
        let exact = Array(base.prefix(exactCount)), rest = Array(base.dropFirst(exactCount))
        let added = values.filter { value in !exact.contains { $0.text == value.text } }
        candidates = exact + added + rest.filter { value in !added.contains { $0.text == value.text } }
        selectedIndex = min(selectedIndex, max(0, candidates.count - 1))
    }
    private var base: [ShuangpinCandidate] = []
    private var exactCount = 0
    private mutating func update() {
        if scheme == .pinyin {
            if let parse = FullPinyin.parse(code), parse.count > 0 {
                let found = dictionary.pinyinCandidates(for: parse)
                base = found.candidates
                exactCount = found.whole
            } else {
                base = []; exactCount = 0
            }
        } else {
            base = dictionary.candidates(for: code)
            exactCount = base.count
        }
        candidates = base
        selectedIndex = 0
    }
}
