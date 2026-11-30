import Foundation

var checks = 0
func expect(_ value: @autoclosure () -> Bool, _ message: String) {
    checks += 1
    if !value() { fatalError(message) }
}
let mapping = ["ni":"ni", "hao":"hk", "zhong":"vs", "guo":"go", "shi":"ui", "jie":"jx", "ruan":"rr", "pin":"pn", "yin":"yn", "shuang":"ud", "qing":"q;", "liu":"lq", "xue":"xt", "nve":"nt", "yuan":"yr", "er":"or", "ai":"ol", "a":"oa", "e":"oe", "ou":"ob", "ang":"oh", "eng":"og"]
for (pinyin, code) in mapping {
    expect(MicrosoftShuangpin.codes(for: pinyin).contains(code), "Microsoft mapping: \(pinyin) → \(code)")
}
expect(MicrosoftShuangpin.codes(for: "a").contains("aa"), "Zero-initial a alias")
expect(MicrosoftShuangpin.codes(for: "en").contains("ef"), "Zero-initial en alias")
expect(MicrosoftShuangpin.codes(for: "xue").contains("xv"), "üe alternate key")
let dictionary = ShuangpinDictionary(contents: try String(contentsOfFile: CommandLine.arguments[1], encoding: .utf8))
expect(dictionary.isAvailable, "Bundled offline dictionary loads")
var engine = ShuangpinEngine(dictionary: dictionary)
func type(_ keys: String) { for key in keys { _ = engine.append(String(key)) } }
for (keys, text) in [("nihk", "你好"), ("vsgo", "中国"), ("uijx", "世界"), ("wzrr", "微软")] {
    type(keys)
    expect(engine.candidates.contains { $0.text == text }, "Phrase lookup: \(keys) → \(text)")
    _ = engine.cancel()
}
type("udpnpn")
expect(engine.candidates.first?.pinyin == "shuang pin pin" && engine.candidates.first?.text.count == 3, "Unknown phrases join known segments")
_ = engine.cancel()
type("nihk")
expect(engine.preview == "nihao", "Marked preview spells pinyin, not keys")
for (code, spelled) in [("j;", "jing"), ("q;", "qing"), ("jm", "jian"), ("lt", "lue"), ("ly", "lü"), ("lo", "luo"), ("ol", "ai"),
                        ("xioj", "xi'an"), ("vsgo", "zhongguo"), ("udpn", "shuangpin"), ("v", "zh"), ("jyo", "ju'")] {
    expect(MicrosoftShuangpin.spell(code) == spelled, "Spelled pinyin: \(code) → \(MicrosoftShuangpin.spell(code)), expected \(spelled)")
}
for (key, code, label) in [("v", "", "zh"), ("i", "ni", "ch"), ("o", "", "'"), ("m", "j", "ian"), ("y", "l", "ü"), ("y", "j", "u"),
                            ("d", "g", "uang"), ("d", "x", "iang"), ("s", "j", "iong"), ("s", "l", "ong"), ("j", "o", "an"), ("a", "a", "a")] {
    expect(MicrosoftShuangpin.label(forKey: key, after: code) == label,
           "Key label: \(key) after \(code) → \(MicrosoftShuangpin.label(forKey: key, after: code) ?? "nil"), expected \(label)")
}
expect(MicrosoftShuangpin.label(forKey: "m", after: "g") == nil, "Keys that make no syllable after the initial show nothing")
expect(MicrosoftShuangpin.label(forKey: ";", after: "") == nil, "Semicolon shows nothing at a syllable start")
let index = engine.candidates.firstIndex { $0.text == "你好" }!
engine.moveSelection(index)
expect(engine.choose() == .commit("你好") && !engine.isPending, "Space commits chosen phrase without trailing spaces")
type("ni")
expect(engine.candidates.count > 9, "Ambiguous syllables have paginated candidates")
engine.moveSelection(9)
let tenth = engine.candidates[9].text
expect(engine.pageStart == 9 && engine.choose(1) == .commit(tenth), "Digits select within current page")
type("q;")
expect(!engine.candidates.isEmpty, "Semicolon is ing final")
_ = engine.backspace()
expect(engine.code == "q" && engine.candidates.isEmpty, "Backspace removes one physical key and invalidates candidates")
expect(engine.backspace() == .cancel && !engine.isPending, "Deleting last key cancels composition")
expect(engine.append(";") == .none, "Semicolon does not begin a syllable")
type("n")
expect(engine.choose() == .none && engine.isPending, "Incomplete syllable cannot commit a candidate")
expect(engine.choose(literal: true) == .commit("n"), "Return can commit raw incomplete input")
type("nihk")
expect(engine.cancel() == .cancel && engine.candidates.isEmpty, "Escape or keyboard switch clears candidates")
let missing = ShuangpinEngine(dictionary: ShuangpinDictionary(contents: ""))
expect(!missing.dictionary.isAvailable, "Missing dictionary is detectable")
expect(dictionary.candidates(for: "nih").isEmpty, "Conversion does not invent incomplete syllables")
let predicted = dictionary.candidates(for: "nih", completing: true)
expect(predicted.contains { $0.text == "你好" && $0.isCompletion }, "Chinese completion finishes a partially typed phrase")
var guarded = ShuangpinEngine(dictionary: dictionary)
guarded.completionsEnabled = true
_ = guarded.append("n")
guarded.applyCompletions(predicted, for: "nih")
expect(guarded.candidates.isEmpty, "Stale Chinese prediction cannot replace a newer code")
guarded.completionsEnabled = false
guarded.applyCompletions(predicted, for: "n")
expect(guarded.candidates.isEmpty, "Disabled completion ignores background results")

// Standard pinyin: the English layout's letters spell whole syllables.
func parsed(_ text: String) -> [String] { FullPinyin.parse(text).map { $0.syllables + ($0.partial.isEmpty ? [] : [$0.partial + "…"]) } ?? [] }
expect(parsed("zhongguo") == ["zhong", "guo"], "Pinyin splits syllables")
expect(parsed("xian") == ["xian"] && parsed("xi'an") == ["xi", "an"], "Longest syllable first; an apostrophe separates")
expect(parsed("fangan") == ["fang", "an"], "Splitting backs off to make every syllable real")
expect(parsed("nihaom") == ["ni", "hao", "m…"], "An unfinished last syllable is kept")
expect(parsed("lve") == ["lue"], "lve is typed for lüe")
expect(FullPinyin.parse("qz'x") == nil, "Impossible spellings do not parse")
expect(FullPinyin.spell("zhongguo") == "zhong'guo" && FullPinyin.spell("xi'an") == "xi'an", "Marked text separates syllables")
var pinyin = ShuangpinEngine(dictionary: dictionary, scheme: .pinyin)
func typePinyin(_ keys: String) { for key in keys { _ = pinyin.append(String(key)) } }
for (keys, text) in [("nihao", "你好"), ("zhongguo", "中国"), ("shijie", "世界"), ("weiruan", "微软"), ("xi'an", "西安")] {
    typePinyin(keys)
    expect(pinyin.candidates.first?.text == text || pinyin.candidates.prefix(3).contains { $0.text == text }, "Pinyin lookup: \(keys) → \(text), got \(pinyin.candidates.prefix(3).map(\.text))")
    _ = pinyin.cancel()
}
typePinyin("zhongg")
expect(pinyin.candidates.first?.text == "中国", "An unfinished syllable is completed by the likeliest phrase: \(pinyin.candidates.prefix(3).map(\.text))")
_ = pinyin.cancel()
typePinyin("n")
expect(!pinyin.candidates.isEmpty, "An initial alone offers characters")
_ = pinyin.cancel()
expect(pinyin.keyLabel("q") == "q" && pinyin.keyLabel(";") == nil, "Pinyin keys show their own letters")
expect(pinyin.append("'") == .none && pinyin.append(";") == .none, "Apostrophe and semicolon do not start pinyin")
typePinyin("woaizhongguoren")
expect(pinyin.candidates.first.map { $0.text.count == 5 } == true, "A sentence joins known phrases: \(pinyin.candidates.first?.text ?? "nil")")
let single = pinyin.candidates.firstIndex { $0.text == "我" }
expect(single != nil, "Candidates for the first syllables follow the whole sentence")
pinyin.moveSelection(single!)
expect(pinyin.choose() == .commit("我") && pinyin.code == "aizhongguoren", "Choosing the first syllables leaves the rest pending")
expect(pinyin.preview == "ai'zhong'guo'ren", "The rest is marked again")
expect(pinyin.commitReturn() == .commit("aizhongguoren") && !pinyin.isPending, "Return types the letters themselves")
typePinyin("xi'an")
let xi = pinyin.candidates.firstIndex { $0.text == "西" }!
pinyin.moveSelection(xi)
expect(pinyin.choose() == .commit("西") && pinyin.code == "an", "The apostrophe goes with the converted syllable")
_ = pinyin.cancel()
typePinyin("nihao")
expect(pinyin.finish() == .commit("你好"), "Punctuation commits a candidate for everything typed")
typePinyin("nih")
pinyin.completionsEnabled = true
let completions = pinyin.completionLookup()()
expect(completions.contains { $0.text == "你好" }, "Pinyin completion finishes a partially typed phrase")
pinyin.applyCompletions(completions, for: "nih")
expect(pinyin.candidates.contains { $0.text == "你好" }, "Completions are offered")
pinyin.scheme = .microsoftShuangpin
expect(!pinyin.isPending, "Switching scheme clears the composition")
print("Passed \(checks) Shuangpin and pinyin mapping, dictionary, composition, and candidate checks.")
