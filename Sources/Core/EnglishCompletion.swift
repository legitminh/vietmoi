#if !hasFeature(Embedded)
import Foundation
#endif

enum EnglishCompletion {
    /// The word being typed at the end of `context` (letters and apostrophes).
    static func prefix(of context: String) -> String {
        String(context.reversed().prefix { character in
            character == "'" || character.unicodeScalars.allSatisfy { CharacterSet.letters.contains($0) }
        }.reversed())
    }

    static func suffixes(context: String, complete: (String) -> [String], limit: Int = 9) -> [String] {
        guard WordInProgress.canComplete(context) else { return [] }
        let prefix = Self.prefix(of: context)
        guard prefix.count >= 2, prefix.count <= 64 else { return [] }
        var seen = Set<String>()
        return complete(prefix).compactMap { word in
            guard word.count > prefix.count, word.lowercased().hasPrefix(prefix.lowercased()) else { return nil }
            let suffix = String(word.dropFirst(prefix.count))
            return seen.insert(suffix).inserted ? suffix : nil
        }.prefix(limit).map { $0 }
    }

    /// Fresh spell-checker suggestions arrive a moment after the shown ones were
    /// carried over from the shorter word. Suggestions still on screen keep their
    /// slots, so the row never reorders under the writer's finger; new ones follow.
    static func steady(shown: [String], fresh: [String], limit: Int = 9) -> [String] {
        let available = Set(fresh)
        var seen = Set<String>()
        let kept = shown.filter { available.contains($0) && seen.insert($0).inserted }
        let added = fresh.filter { seen.insert($0).inserted }
        return Array((kept + added).prefix(limit))
    }
}

/// Suggestions only finish real words. Once the word at the cursor holds a digit or a
/// symbol no word has ("3", "a3b", "x@y"), nothing is suggested until a space ends it.
/// Opening quotes and brackets before a word ("(xin", "\"hel") and apostrophes or
/// hyphens inside one ("don't", "well-kn") still count as a word.
enum WordInProgress {
    static func canComplete(_ text: String) -> Bool {
        var word = Substring(String(text.reversed().prefix { !$0.isWhitespace }.reversed()))
        while let first = word.first, opening.contains(first) { word = word.dropFirst() }
        return word.allSatisfy { character in
            joiners.contains(character) || character.unicodeScalars.allSatisfy { CharacterSet.letters.contains($0) }
        }
    }

    private static let opening: Set<Character> = ["(", "[", "{", "\"", "'", "\u{201C}", "\u{2018}", "\u{00AB}", "\u{00BF}", "\u{00A1}"]
    private static let joiners: Set<Character> = ["'", "\u{2019}", "-"]
}
