import Foundation

var checks = 0
func expect(_ condition: @autoclosure () -> Bool, _ message: String) {
    checks += 1
    if !condition() { fatalError(message) }
}
let frames = [CGRect(x: 5, y: 5, width: 30, height: 40), CGRect(x: 40, y: 5, width: 30, height: 40), CGRect(x: 5, y: 51, width: 65, height: 40)]
for x in 0...75 {
    for y in 0...96 { expect(KeyboardHitTesting.nearest(to: CGPoint(x: x, y: y), frames: frames) != nil, "Keyboard margins and visual gutters always resolve to a key") }
}
expect(KeyboardHitTesting.nearest(to: CGPoint(x: 37, y: 15), frames: frames) == 0, "A left-side gutter touch selects the nearest key")
expect(KeyboardHitTesting.nearest(to: CGPoint(x: 39, y: 15), frames: frames) == 1, "Sliding across a gutter selects the neighboring key")
expect(KeyboardHitTesting.nearest(to: .zero, frames: []) == nil, "No target when no keys exist")
expect(EnglishCompletion.suffixes(context: "say hel", complete: { _ in ["hello", "help", "hello", "other"] }) == ["lo", "p"], "English completions return distinct matching suffixes")
expect(EnglishCompletion.suffixes(context: "hello ", complete: { _ in ["hello"] }).isEmpty, "Word boundaries clear English completion")
// A digit or a symbol inside the word at the cursor stops suggestions until a space ends it.
let words: (String) -> [String] = { _ in ["hello", "help"] }
expect(EnglishCompletion.suffixes(context: "say 3he", complete: words).isEmpty, "A digit before the letters stops English suggestions")
expect(EnglishCompletion.suffixes(context: "say x@he", complete: words).isEmpty, "A symbol inside the word stops English suggestions")
expect(EnglishCompletion.suffixes(context: "say (hel", complete: words) == ["lo", "p"], "An opening bracket before a word still completes it")
expect(EnglishCompletion.suffixes(context: "3 hel", complete: words) == ["lo", "p"], "A space after a number starts a new word")
expect(VietnamesePredictionEngine.suggestions(context: "3", prefix: "").isEmpty, "A number at the cursor gets no Vietnamese suggestions")
expect(VietnamesePredictionEngine.suggestions(context: "3", prefix: "x").isEmpty, "A syllable typed right after a number gets none")
expect(VietnamesePredictionEngine.suggestions(context: "ab3x", prefix: "x").isEmpty, "A digit inside a typed word gets none")
expect(!VietnamesePredictionEngine.suggestions(context: "3 ", prefix: "").isEmpty, "A space after the number brings suggestions back")
expect(!VietnamesePredictionEngine.suggestions(context: "3 ", prefix: "x").isEmpty, "A new word after the number is suggested")
expect(!VietnamesePredictionEngine.suggestions(context: "chúc mừng ", prefix: "").isEmpty, "Next-word suggestions still show after a word")
// Simple prediction: one-syllable completions always come before phrases, and they
// come from real syllables, so "ch" offers ào and ỉ instead of "o tôi" and "úc mừng".
let ch = VietnamesePredictionEngine.suggestions(context: "ch", prefix: "ch", limit: 9).map(\.suffix)
expect(ch.count == 9 && ch.allSatisfy { !$0.contains(" ") }, "Typing ch fills the bar with one-syllable completions")
expect(ch.contains("ào") && ch.contains("ỉ"), "Typing ch offers chào and chỉ")
for prefix in ["ch", "s", "ng", "x", "tr", "đ", "nh", "c"] {
    let ranked = VietnamesePredictionEngine.suggestions(context: prefix, prefix: prefix, limit: 16).map(\.suffix)
    let firstPhrase = ranked.firstIndex { $0.contains(" ") } ?? ranked.count
    expect(!ranked[firstPhrase...].contains { !$0.contains(" ") }, "No phrase ranks above a one-syllable completion after \(prefix)")
}
for syllable in VietnameseSyllables.byFrequency {
    expect(!syllable.isEmpty && !syllable.contains(" ") && syllable == syllable.lowercased(), "Each listed syllable is one lowercase word")
}
expect(VietnamesePredictionEngine.suggestions(context: "x", prefix: "x").first?.suffix == "in", "x still offers xin first")
let wish = VietnamesePredictionEngine.suggestions(context: "chúc mừng s", prefix: "s", limit: 60).map(\.suffix)
expect(wish.first == "inh" && wish.contains("inh nhật"), "Context lifts sinh first after chúc mừng, and the phrase follows the syllables")
expect(WordInProgress.canComplete("\u{201C}xin") && WordInProgress.canComplete("don't") && WordInProgress.canComplete(""), "Quotes, apostrophes and an empty word still allow suggestions")
expect(!WordInProgress.canComplete("a.b") && !WordInProgress.canComplete("x/") && !WordInProgress.canComplete("１"), "Punctuation inside a word and full-width digits stop suggestions")
expect(EnglishCompletion.steady(shown: ["y", "re"], fresh: ["re", "m", "y"]) == ["y", "re", "m"], "Shown English suggestions keep their slots when fresh ones arrive")
expect(EnglishCompletion.steady(shown: ["y", "gone"], fresh: ["re", "y"]) == ["y", "re"], "Suggestions that no longer fit drop out")
expect(EnglishCompletion.steady(shown: [], fresh: ["a", "b"]) == ["a", "b"], "With nothing shown, fresh suggestions keep their rank")
expect(KeyboardCursorMovement.verticalOffset(before: "abc\ndef", after: "ghi\njk", lines: -1) == -4, "Up preserves column")
expect(KeyboardCursorMovement.verticalOffset(before: "abc", after: "\nxy\nz", lines: 1) == 3, "Down clamps to shorter line")
expect(KeyboardCursorMovement.verticalOffset(before: "你好\n世", after: "界\n再见", lines: -1) == -3, "Cursor offsets count Unicode characters")
// Space-bar line travel through a keyboard's document proxy: wrapped lines, kept column.
let mono: (String) -> Double = { Double($0.count) }
func line(_ before: String, _ after: String, up: Bool, x: Double? = nil, width: Double = 10) -> KeyboardLineStep? {
    KeyboardCursorMovement.lineStep(before: before, after: after, up: up, x: x, width: width, measure: mono)
}
expect(KeyboardCursorMovement.wrap(Array("hello world again"), 0..<17, width: 10, measure: mono) == [0..<6, 6..<12, 12..<17], "Paragraphs wrap after spaces")
expect(KeyboardCursorMovement.wrap(Array("abcdefghijkl"), 0..<12, width: 5, measure: mono) == [0..<5, 5..<10, 10..<12], "A long word wraps between characters")
expect(line("hello world ag", "ain", up: true) == KeyboardLineStep(offset: -6, x: 2), "Up moves to the wrapped line above at the same column")
expect(line("hello wo", "rld again", up: true, x: 2) == KeyboardLineStep(offset: -6, x: 2), "Up keeps the column across steps")
expect(line("he", "llo world again", up: false) == KeyboardLineStep(offset: 6, x: 2), "Down moves to the wrapped line below")
expect(line("hello world", " again", up: false) == KeyboardLineStep(offset: 6, x: 5), "Down keeps the column on the line below")
expect(line("ab\nhello", " world again", up: true) == KeyboardLineStep(offset: -6, x: 5), "Up crosses a paragraph break into the shorter line above")
expect(line("hello", "\nabc\nxyz", up: false) == KeyboardLineStep(offset: 4, x: 5), "Down crosses a paragraph break")
expect(line("hello", " world", up: true) == KeyboardLineStep(offset: -6, x: 5, settles: true), "Up past the host's context steps onto the paragraph above")
expect(line("", "hello", up: true) == nil, "Nothing above the top of the document")
expect(line("hello", "", up: false) == nil, "Nothing below the end of the document")
expect(line("he", "llo", up: false) == KeyboardLineStep(offset: 4, x: 2, settles: true), "Down past the host's context steps onto the paragraph below")
expect(KeyboardCursorMovement.settle(before: "abc def", after: "\nhello", up: true, x: 2, width: 10, measure: mono) == -5, "Settling up places the caret on the paragraph's last line")
expect(KeyboardCursorMovement.settle(before: "hello world again", after: "\nx", up: true, x: 2, width: 10, measure: mono) == -3, "Settling up uses the last wrapped line")
expect(KeyboardCursorMovement.settle(before: "x\n", after: "abcdef", up: false, x: 3, width: 10, measure: mono) == 3, "Settling down places the caret on the paragraph's first line")
expect(KeyboardCursorMovement.settle(before: "", after: "hello", up: true, x: 3, width: 10, measure: mono) == 0, "At the top of the document the caret stays put")
var received = false
let operation = CompletionScheduler.submit({ Thread.isMainThread }, receive: { ranOnMain in
    expect(!ranOnMain && Thread.isMainThread, "Prediction runs in the background and publishes on the main queue")
    received = true
})
let deadline = Date(timeIntervalSinceNow: 3)
while !received && Date() < deadline { RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.01)) }
expect(received && operation != nil, "Background result is delivered")
var numbers = SuggestionNumberKeys()
expect(numbers.key("2", shown: { 3 }) == .pick(1), "2 picks the second shown suggestion")
expect(numbers.key("5", shown: { 3 }) == .pass, "A digit past the shown suggestions types itself")
expect(numbers.key("-", shown: { 0 }) == .pass, "Minus types itself when nothing is shown")
expect(numbers.key("-", shown: { 3 }) == .escape && numbers.escaping, "Minus escapes while suggestions show")
expect(numbers.key("2", shown: { 3 }) == .pass && !numbers.escaping, "An escaped digit types itself")
_ = numbers.key("-", shown: { 3 })
expect(numbers.key("-", shown: { 3 }) == .pass, "Minus twice types one minus")
_ = numbers.key("-", shown: { 3 })
expect(numbers.key("b", shown: { 3 }) == .minusThenPass, "Minus then a letter keeps the minus")
_ = numbers.key("-", shown: { 3 })
expect(numbers.cancel() && !numbers.cancel(), "Backspace drops a held minus once")
expect(numbers.key("0", shown: { 3 }) == .pass, "0 never picks")
print("Passed \(checks) touch coverage, English completion, word-in-progress, number picks, cursor, and background scheduling checks.")
