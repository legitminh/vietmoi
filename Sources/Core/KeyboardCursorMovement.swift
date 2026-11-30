#if !hasFeature(Embedded)
import Foundation
#endif

enum KeyboardCursorMovement {
    static func verticalOffset(before: String, after: String, lines: Int) -> Int {
        guard lines != 0 else { return 0 }
        let characters = Array(before + after)
        let caret = before.count
        var starts = [0]
        for index in characters.indices where characters[index] == "\n" { starts.append(index + 1) }
        let current = starts.lastIndex(where: { $0 <= caret }) ?? 0
        let target = max(0, min(starts.count - 1, current + lines))
        guard target != current else { return 0 }
        let end = target + 1 < starts.count ? starts[target + 1] - 1 : characters.count
        return starts[target] + min(caret - starts[current], end - starts[target]) - caret
    }
}

/// One step of space-bar cursor travel to the line above or below, for hosts that
/// expose only the text around the caret (a keyboard extension's document proxy).
///
/// Lines are what the reader sees: a paragraph is wrapped at `width` with
/// `measure`, the same greedy word wrap a text view uses. The caret keeps its
/// horizontal position (`x`) from line to line, so travel through short lines
/// returns to the same column on long ones.
struct KeyboardLineStep: Equatable {
    /// Characters to move the caret by.
    var offset: Int
    /// The horizontal position to keep for the next step.
    var x: Double
    /// The move only reached the edge of the neighbouring paragraph, which lies
    /// outside the host's context. Once the host reports the new context, call
    /// `KeyboardCursorMovement.settle` to place the caret on that paragraph's line.
    var settles = false
}

extension KeyboardCursorMovement {
    static func lineStep(before: String, after: String, up: Bool, x keptX: Double?,
                         width: Double, measure: (String) -> Double) -> KeyboardLineStep? {
        let text = Array(before + after)
        let caret = min(before.count, text.count)
        let start = (text[..<caret].lastIndex(of: "\n")).map { $0 + 1 } ?? 0
        let end = text[caret...].firstIndex(of: "\n") ?? text.count
        let lines = wrap(text, start..<end, width: width, measure: measure)
        let line = lines.lastIndex(where: { $0.lowerBound <= caret }) ?? 0
        let x = keptX ?? measure(String(text[lines[line].lowerBound..<caret]))
        func move(to index: Int, settles: Bool = false) -> KeyboardLineStep {
            KeyboardLineStep(offset: index - caret, x: x, settles: settles)
        }
        if up {
            if line > 0 { return move(to: column(x, in: lines[line - 1], text, measure)) }
            if start > 0 {
                let previousEnd = start - 1
                let previousStart = (text[..<previousEnd].lastIndex(of: "\n")).map { $0 + 1 } ?? 0
                let previous = wrap(text, previousStart..<previousEnd, width: width, measure: measure)
                return move(to: column(x, in: previous[previous.count - 1], text, measure))
            }
            // The paragraph begins where the context does: step onto the end of
            // the paragraph above (if any) and settle there once the host catches up.
            return caret == 0 ? nil : move(to: -1, settles: true)
        }
        if line + 1 < lines.count { return move(to: column(x, in: lines[line + 1], text, measure)) }
        if end < text.count {
            let nextStart = end + 1
            let nextEnd = text[nextStart...].firstIndex(of: "\n") ?? text.count
            let next = wrap(text, nextStart..<nextEnd, width: width, measure: measure)
            return move(to: column(x, in: next[0], text, measure))
        }
        return end == caret && after.isEmpty ? nil : move(to: end + 1, settles: true)
    }

    /// Finishes a step that crossed into a paragraph outside the old context: the
    /// caret now sits at the end (moving up) or start (moving down) of it.
    static func settle(before: String, after: String, up: Bool, x: Double,
                       width: Double, measure: (String) -> Double) -> Int {
        let text = Array(before + after)
        let caret = min(before.count, text.count)
        // Only settle on a paragraph edge; at the start or end of the document stay put.
        if up ? after.first != "\n" : before.last != "\n" { return 0 }
        let start = (text[..<caret].lastIndex(of: "\n")).map { $0 + 1 } ?? 0
        let end = text[caret...].firstIndex(of: "\n") ?? text.count
        let lines = wrap(text, start..<end, width: width, measure: measure)
        return column(x, in: up ? lines[lines.count - 1] : lines[0], text, measure) - caret
    }

    /// Visual lines of one paragraph, as ranges of `text`. Breaks after spaces;
    /// a word wider than the line breaks between characters.
    static func wrap(_ text: [Character], _ paragraph: Range<Int>, width: Double,
                     measure: (String) -> Double) -> [Range<Int>] {
        guard width > 0, !paragraph.isEmpty else { return [paragraph] }
        var lines: [Range<Int>] = []
        var lineStart = paragraph.lowerBound
        var lastBreak: Int?
        var index = paragraph.lowerBound
        while index < paragraph.upperBound {
            let character = text[index]
            if character == " " || character == "\t" { lastBreak = index + 1; index += 1; continue }
            if measure(String(text[lineStart...index])) > width, index > lineStart {
                let breakAt = lastBreak.flatMap { $0 > lineStart ? $0 : nil } ?? index
                lines.append(lineStart..<breakAt)
                lineStart = breakAt
                lastBreak = nil
                index = max(index, breakAt)
                continue
            }
            index += 1
        }
        lines.append(lineStart..<paragraph.upperBound)
        return lines
    }

    /// The caret index on `line` nearest to horizontal position `x`. A wrapped
    /// line ends before its trailing space, so the caret stays on that line.
    static func column(_ x: Double, in line: Range<Int>, _ text: [Character], _ measure: (String) -> Double) -> Int {
        var last = line.upperBound
        if last > line.lowerBound, last < text.count, text[last] != "\n", text[last - 1] == " " { last -= 1 }
        var best = line.lowerBound
        var bestDistance = abs(x)
        var index = line.lowerBound
        while index < last {
            index += 1
            let distance = abs(measure(String(text[line.lowerBound..<index])) - x)
            if distance < bestDistance { best = index; bestDistance = distance }
        }
        return best
    }
}
