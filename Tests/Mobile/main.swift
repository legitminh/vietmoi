import Foundation

@MainActor final class TestMobileDocument: MobileTextDocument {
    var identifier = "first"
    var text = ""
    var selection = NSRange(location: 0, length: 0)
    var mark: NSRange?
    var delayedBefore: String?
    var beforeInput: String? { delayedBefore ?? (text as NSString).substring(to: selection.location) }
    var afterInput: String? { (text as NSString).substring(from: NSMaxRange(selection)) }
    var selectedText: String? { (text as NSString).substring(with: selection) }
    func setMarkedText(_ value: String) {
        let target = mark ?? selection
        text = (text as NSString).replacingCharacters(in: target, with: value)
        mark = NSRange(location: target.location, length: value.utf16.count)
        selection = NSRange(location: target.location + value.utf16.count, length: 0)
    }
    func unmarkText() { mark = nil }
    func insertText(_ value: String) {
        text = (text as NSString).replacingCharacters(in: selection, with: value)
        selection = NSRange(location: selection.location + value.utf16.count, length: 0)
    }
    func deleteBackward() {
        if selection.length > 0 { insertText(""); return }
        guard selection.location > 0 else { return }
        let before = (text as NSString).substring(to: selection.location)
        let length = String(before.last!).utf16.count
        selection = NSRange(location: selection.location - length, length: length)
        insertText("")
    }
    func moveCursor(by offset: Int) {
        let length = text.utf16.count
        let base = offset < 0 ? selection.location : NSMaxRange(selection)
        let target = min(length, max(0, base + offset))
        selection = NSRange(location: target, length: 0)
        mark = nil
    }
}

@main @MainActor struct MobileTests {
    static var checks = 0
    static func expect(_ condition: @autoclosure () -> Bool, _ message: String) {
        checks += 1
        if !condition() { fatalError(message) }
    }
    static func key(_ label: String) -> ASCIIKey {
        if label == "Shift" { return ASCIIKey(label: label, keyCode: 56) }
        return ASCIIKey(label: label, keyCode: ASCIIKeyboardLayout.keyCodesByLabel[label]!)
    }
    static func type(_ text: String, _ session: MobileInputSession) {
        for char in text { session.press(key(String(char))) }
    }
    static func main() {
        let suite = "com.minh.viet.mobile.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let legacy = Data(#"{"input":"grid4x8","output":"quốc ngữ"}"#.utf8)
        let migrated = try! JSONDecoder().decode(MobileKeyboardSettings.self, from: legacy)
        expect(migrated.language == "vi" && migrated.input == .grid4x8 && migrated.inputMode == .sieuviet && migrated.output == .quocNgu && migrated.suggestionsEnabled, "Old snapshots default to Vietnamese with suggestions without losing input/output")
        let english = MobileKeyboardSettings(output: .quocNgu, language: "en", inputMode: .quocNgu)
        expect(try! JSONDecoder().decode(MobileKeyboardSettings.self, from: JSONEncoder().encode(english)) == english, "English persists alongside input/output")
        expect(MobileKeyboardSettings(language: "unknown").supported.language == "vi", "Unsupported language falls back to Vietnamese")
        let labelVietnamese = KeyboardProfile(id: UUID(), name: "Default keyboard", inputType: .asciiPlus, outputType: .sieuviet)
        let labelEnglish = KeyboardProfile(id: UUID(), name: "English", language: .english, inputType: .qwerty, outputType: .literal)
        let labelGrid = KeyboardProfile(id: UUID(), name: "Keyboard 2", inputType: .grid4x8, outputType: .quocNgu)
        let labelList = [labelVietnamese, labelEnglish, labelGrid]
        let labelLanguage = AppCopy.language
        AppCopy.language = "en"
        expect(labelEnglish.languageLabel(among: labelList) == "english", "A keyboard alone in its language is named by the language")
        expect(labelVietnamese.languageLabel(among: labelList) == "vietnamese 1" && labelGrid.languageLabel(among: labelList) == "vietnamese 2",
               "Keyboards sharing a language are numbered in list order")
        AppCopy.language = labelLanguage
        let doc = TestMobileDocument()
        var settings = MobileKeyboardSettings(suggestionsEnabled: false)
        let session = MobileInputSession(document: doc, defaults: defaults, settingsProvider: { settings })
        func setOutput(_ output: OutputType) {
            session.finish()
            settings.output = output
            session.reloadSettings()
        }
        let predictionDoc = TestMobileDocument()
        var predictionSettings = MobileKeyboardSettings.standard
        let predictionSession = MobileInputSession(document: predictionDoc, defaults: defaults, settingsProvider: { predictionSettings }, submitCompletion: { work, receive in receive(work()); return nil })
        type("x", predictionSession)
        expect(predictionSession.suggestions.first == "in", "Suggestions expose suffixes for the current word")
        predictionSession.space()
        expect(predictionDoc.text == "x ", "Space only finishes the word and never accepts a suggestion")
        predictionDoc.text = ""; predictionDoc.selection = NSRange(location: 0, length: 0); predictionSession.documentDidChange()
        type("x", predictionSession); predictionSession.selectSuggestion(at: 0)
        expect(predictionDoc.text == "xin ", "Tapping accepts the current-word suggestion")
        predictionDoc.text = "chúc mừng "; predictionDoc.selection = NSRange(location: predictionDoc.text.utf16.count, length: 0)
        predictionSession.documentDidChange()
        expect(predictionSession.suggestions.first == "sinh nhật", "Previous words rank a contextual phrase")
        predictionSession.selectSuggestion(at: 0)
        expect(predictionDoc.text == "chúc mừng sinh nhật ", "Tapping a suggestion inserts its suffix and a separator")
        predictionDoc.text = "sinh "; predictionDoc.selection = NSRange(location: predictionDoc.text.utf16.count, length: 0)
        predictionSession.documentDidChange()
        expect(predictionSession.suggestions.first == "nhật", "Suggestions continue from context before any new key is typed")
        predictionSettings.suggestionsEnabled = false; predictionSession.reloadSettings()
        expect(predictionSession.suggestions.isEmpty, "Suggestions can be disabled")
        expect(!session.ascii, "A fresh installation starts in Vietnamese mode")
        type("m", session)
        expect(doc.text == "m" && session.pending, "Initial appears as marked text")
        session.backspace()
        expect(doc.text.isEmpty && !session.pending && doc.mark == nil, "Backspace removes the initial")
        type("m", session); session.space()
        expect(doc.text == "m " && !session.pending, "Space preserves an abbreviation")
        type("m", session); session.press(key("Shift")); type("y", session)
        expect(doc.text == "m my" && session.ascii, "ASCII switching preserves a partial initial")
        session.press(key("q"), letterCase: .shifted)
        expect(doc.text == "m myQ", "ASCII retains chosen case")
        session.press(key("Shift"))
        session.space()
        type("rwos", session)
        expect(doc.text == "m myQ răo " && session.completedBasis?.final == "o", "Sieuviet uses the shared final-o atom")
        setOutput(.quocNgu)
        type("ae", session)
        expect(doc.text.hasSuffix("ngiê") && session.preview == "ngiê", "Quốc ngữ draft stays phonetic")
        type("as", session)
        expect(doc.text.hasSuffix("nghiêng ") && session.completedBasis?.coreVowel == "iê", "Completion renders quốc ngữ and retains its basis")
        type("frej", session)
        expect(doc.text.hasSuffix("phở "), "Expanded ph initial replaces the mark once")
        type("imoj", session)
        expect(doc.text.hasSuffix("khuỷu "), "Both glides survive quốc ngữ translation")
        type("jl", session); session.space()
        expect(doc.text.hasSuffix("chuô "), "Early Space does not translate an unfinished word")
        type("m", session); session.literal(",")
        expect(doc.text.hasSuffix("m,"), "Punctuation preserves the pending prefix")
        session.newline()
        expect(doc.text.hasSuffix("m,\n"), "Return flushes then inserts a newline")
        let safe = doc.text
        session.literal("\u{8}")
        expect(doc.text == safe, "Control payloads cannot be inserted")
        type("j", session)
        expect(session.preview == "ch", "Multi-character initial remains one atom")
        session.backspace()
        expect(doc.text == safe, "Backspace removes a whole ch initial")
        doc.selection = NSRange(location: 0, length: 1)
        session.documentDidChange()
        type("m", session); session.backspace()
        expect(doc.text == safe, "Undo restores text replaced by a partial initial")
        doc.selection = NSRange(location: doc.text.utf16.count, length: 0)
        session.documentDidChange()
        type("m", session)
        doc.unmarkText(); doc.selection = NSRange(location: 0, length: 0)
        session.documentDidChange()
        type("bses", session)
        expect(doc.text.hasPrefix("ba ") && doc.text.hasSuffix("m"), "External caret movement preserves the old preview and starts a new word")
        type("m", session)
        doc.identifier = "other"; doc.text = "box"; doc.selection = NSRange(location: 3, length: 0); doc.mark = nil
        session.documentDidChange(); session.backspace()
        expect(doc.text == "bo" && !session.pending, "A new text field never receives the previous field's pending word")
        type("m", session); session.finish()
        expect(doc.text == "bom" && doc.mark == nil, "Dismissal preserves a partial word")
        session.backspace()
        expect(doc.text == "bo", "Idle Backspace uses native deletion")
        doc.text = "hello world"; doc.selection = NSRange(location: 5, length: 0); session.documentDidChange()
        session.beginCursorMovement(); session.moveCursor(by: -2); session.moveCursor(by: 4)
        expect(doc.text == "hello world" && doc.selection == NSRange(location: 7, length: 0),
               "Space trackpad moves the caret without changing text")
        doc.text = ""; doc.selection = NSRange(location: 0, length: 0); session.documentDidChange()
        type("m", session); session.beginCursorMovement(); session.moveCursor(by: -1)
        expect(doc.text == "m" && doc.mark == nil && doc.selection.location == 0 && !session.pending,
               "Starting cursor movement safely finishes a pending Vietnamese composition")
        doc.text = ""; doc.selection = NSRange(location: 0, length: 0); session.documentDidChange()
        doc.delayedBefore = ""
        type("m", session)
        doc.delayedBefore = nil
        session.documentDidChange(); session.backspace()
        expect(doc.text.isEmpty, "Delayed marked-caret acknowledgement does not lose the initial")
        type("o", session); session.space()
        expect(doc.text == " ", "Empty optional initial followed by Space inserts exactly one space")
        type("m", session); setOutput(.sieuviet)
        expect(doc.text == " m" && !session.pending, "Output change keeps unfinished text")
        setOutput(.quocNgu)
        let restored = MobileInputSession(document: doc, defaults: defaults, settingsProvider: { settings })
        expect(restored.output == .quocNgu, "Sessions read the same app-owned output setting")
        doc.text = ""; doc.selection = NSRange(location: 0, length: 0); session.documentDidChange()
        settings = MobileKeyboardSettings(input: .asciiPlus, output: .sieuviet, suggestionsEnabled: false)
        session.reloadSettings()
        type("rw", session)
        settings.output = .quocNgu
        session.reloadSettings()
        expect(session.output == .sieuviet && session.pending, "A settings update cannot change a word midway through construction")
        type("os", session)
        expect(doc.text == "răo " && session.output == .quocNgu, "New output settings apply after the current word completes")
        settings.input = .grid4x8
        session.reloadSettings()
        expect(session.rows.count == 4 && session.rows.allSatisfy { $0.count == 8 }, "Grid input uses four shared eight-key rows")
        type("e312", session)
        expect(doc.text == "răo má ", "Grid input commits through the same quốc ngữ renderer")
        type("m", session)
        expect(doc.text == "răo ", "Grid Clear removes the most recent verified commit")
        type("e3", session)
        session.backspace()
        expect(session.preview == "m", "Grid Backspace undoes one round")
        session.space()
        expect(doc.text == "răo m ", "Grid also preserves abbreviations")
        session.press(key("Shift"))
        expect(session.rows.count == 3 && session.rows[0].count == 10, "Literal ASCII exposes the whole letter keyboard even when grid input is selected")
        type("pol", session)
        expect(doc.text == "răo m pol", "ASCII retains letters outside the grid's physical block")
        settings.input = .telex
        let unsupported = MobileInputSession(document: doc, defaults: defaults, settingsProvider: { settings })
        expect(settings.supported.input == .asciiPlus && unsupported.ascii, "An unavailable Vietnamese input falls back without changing the active English keyboard")
        // Recreate the session and UserDefaults object, as iOS does for a new
        // host/controller. Only mode should survive, never composition or text.
        let modeDefaults = UserDefaults(suiteName: suite)!
        let otherField = TestMobileDocument()
        otherField.identifier = "mode-second-field"
        let remembered = MobileInputSession(document: otherField, defaults: modeDefaults)
        expect(remembered.ascii && !remembered.pending && remembered.completedBasis == nil,
               "A recreated keyboard restores ASCII without carrying any composition")
        type("hello", remembered)
        expect(otherField.text == "hello", "A different text field starts with literal ASCII")
        otherField.identifier = "mode-third-field"
        otherField.text = ""; otherField.selection = NSRange(location: 0, length: 0)
        remembered.documentDidChange(); remembered.finish(); remembered.reloadSettings()
        expect(remembered.ascii, "Field changes, dismissal and settings reload preserve ASCII")
        remembered.press(key("Shift"))
        let vietnamese = MobileInputSession(document: otherField, defaults: UserDefaults(suiteName: suite)!)
        expect(!vietnamese.ascii, "Switching back to Vietnamese also persists across recreation")
        type("m", vietnamese)
        vietnamese.press(key("Shift"))
        expect(otherField.text == "m" && vietnamese.ascii && !vietnamese.pending,
               "Persisting a mode change still commits partial Vietnamese text exactly once")
        let afterPartial = MobileInputSession(document: TestMobileDocument(), defaults: defaults)
        expect(afterPartial.ascii && !afterPartial.pending && afterPartial.preview.isEmpty,
               "Reopening after a partial word restores only the selected mode")
        var shift = MobileShiftState()
        shift.begin(at: 0); shift.end(at: 0.05)
        expect(shift.pendingTap != nil && !shift.uppercase, "A short tap switches mode without arming uppercase")
        expect(shift.takeModeTap() && !shift.takeModeTap(), "A single tap switches mode exactly once")
        shift.begin(at: 1); shift.end(at: 1.5)
        expect(shift.typed() == .lowercase && shift.typed() == .lowercase, "Releasing an unused hold leaves subsequent keys lowercase")
        shift.begin(at: 2)
        expect(shift.typed() == .shifted && shift.typed() == .shifted, "Every key typed during a hold uses initial capitalization")
        shift.end(at: 2.1)
        expect(!shift.takeModeTap() && shift.typed() == .lowercase, "Releasing a short chord immediately returns to lowercase without switching mode")
        shift.begin(at: 3); shift.keyBegan(); shift.end(at: 3.5)
        expect(shift.typed() == .lowercase && shift.typed() == .lowercase, "A letter released after Shift is unheld uses lowercase")
        shift.begin(at: 4); shift.end(at: 4.05)
        expect(shift.takeModeTap(), "The first tap applies mode switching immediately")
        shift.begin(at: 4.15); shift.end(at: 4.2)
        expect(shift.capsLock && shift.takeModeTap() && shift.typed() == .capsLock && shift.typed() == .capsLock, "The second tap restores the original mode and locks uppercase")
        shift.begin(at: 5); shift.end(at: 5.05)
        expect(!shift.capsLock && !shift.takeModeTap() && shift.typed() == .lowercase, "A tap exits Caps Lock without changing mode")
        shift.begin(at: 6); shift.cancelHold()
        expect(!shift.uppercase && !shift.takeModeTap(), "Cancelled touches cannot leave Shift stuck")
        shift.begin(at: 7); shift.end(at: 7.05)
        expect(shift.takeModeTap(), "Mode is saved before a subsequent hold")
        shift.begin(at: 7.15); shift.end(at: 7.7)
        expect(!shift.takeModeTap() && shift.typed() == .lowercase && shift.typed() == .lowercase, "A hold after a tap keeps the selected mode and returns to lowercase on release")
        shift.begin(at: 8); shift.end(at: 8.05); _ = shift.takeModeTap()
        shift.keyBegan()
        shift.begin(at: 8.15); shift.end(at: 8.2)
        expect(!shift.capsLock && shift.takeModeTap(), "An intervening editing key breaks the double-tap sequence")
        var panels = MobileSymbolState()
        panels.begin(.numbers, at: 0); panels.end(.numbers, at: 0.05)
        expect(panels.page == .numbers, "Tap 123 opens the number panel")
        panels.begin(.numbers, at: 1); panels.end(.numbers, at: 1.05)
        expect(panels.page == .letters, "Tap 123 again returns to letters")
        panels.begin(.symbols, at: 2)
        expect(panels.page == .symbols, "Holding #+= immediately exposes symbols")
        panels.typed(); panels.typed(); panels.end(.symbols, at: 2.1)
        expect(panels.page == .letters, "A chord restores letters even when shorter than the hold threshold")
        panels.begin(.numbers, at: 3); panels.end(.numbers, at: 3.5)
        expect(panels.page == .letters, "An unused long panel hold also returns to letters")
        panels.begin(.numbers, at: 4); panels.end(.numbers, at: 4.05)
        panels.begin(.symbols, at: 5); panels.typed(); panels.end(.symbols, at: 6)
        expect(panels.page == .numbers, "Temporary symbols restore a previously selected number panel")
        panels.begin(.symbols, at: 7); panels.end(.symbols, at: 7.05)
        expect(panels.page == .symbols, "A direct #+= tap selects symbols from numbers")
        panels.begin(.numbers, at: 8); panels.cancelHold()
        expect(panels.page == .symbols, "Dismissal restores the layout before a temporary hold")
        panels.begin(.numbers, at: 9); panels.end(.numbers, at: 9.05, cancelled: true)
        expect(panels.page == .symbols, "Cancelled panel gestures restore the previous page")
        // Case belongs to the selected phonetic atoms, not their physical keys.
        let caseSuite = suite + ".case"
        let caseDefaults = UserDefaults(suiteName: caseSuite)!
        defer { caseDefaults.removePersistentDomain(forName: caseSuite) }
        let caseDoc = TestMobileDocument()
        let caseSession = MobileInputSession(document: caseDoc, defaults: caseDefaults,
            settingsProvider: { MobileKeyboardSettings(output: .quocNgu, suggestionsEnabled: false) })
        caseSession.press(key("m"), letterCase: .shifted); type("sed", caseSession)
        expect(caseDoc.text == "Má ", "Held Shift capitalizes the Vietnamese initial through tone rendering")
        for letter in "frej" { caseSession.press(key(String(letter)), letterCase: .shifted) }
        expect(caseDoc.text == "Má PhỞ ", "Held Shift capitalizes only the first letter of expanded quốc ngữ atoms")
        caseSession.press(key("a"), letterCase: .shifted); type("eas", caseSession)
        expect(caseDoc.text == "Má PhỞ Nghiêng ", "Uppercase initial follows the ng-to-ngh spelling rule")
        caseSession.press(key("m")); caseSession.press(key("s"), letterCase: .shifted); type("ed", caseSession)
        expect(caseDoc.text.hasSuffix("mÁ "), "Holding Shift only for the vowel affects only that atom")
        caseSession.press(key("m"), letterCase: .shifted); caseSession.backspace(); type("msed", caseSession)
        expect(caseDoc.text.hasSuffix("má "), "Undoing an uppercase atom also undoes its case")
        caseSession.press(key("j"), letterCase: .shifted); caseSession.space()
        expect(caseDoc.text.hasSuffix("Ch "), "Partial shifted text keeps its case when finished early")
        caseSession.press(key("Shift")); caseSession.press(key("a"), letterCase: .shifted); caseSession.press(key("b"))
        expect(caseDoc.text.hasSuffix("Ch Ab"), "ASCII uppercase is applied without changing lowercase typing")
        expect(MobileLetterCase.shifted.apply("nh") == "Nh" && MobileLetterCase.capsLock.apply("nh") == "NH",
               "Shift capitalizes the first character, while Caps Lock capitalizes every character")
        caseSession.press(key("Shift"))
        caseSession.press(key("w"), letterCase: .shifted); type("sed", caseSession)
        expect(caseDoc.text.hasSuffix("Nhá "), "The nh key produces Nh under held Shift")
        for letter in "wles" { caseSession.press(key(String(letter)), letterCase: .capsLock) }
        expect(caseDoc.text.hasSuffix("NHUA "), "Caps Lock uppercases every character of multi-letter initials and vowels")
        caseSession.press(key("w"), letterCase: .capsLock); caseSession.backspace()
        caseSession.press(key("w"), letterCase: .shifted); caseSession.space()
        expect(caseDoc.text.hasSuffix("Nh "), "Undoing a Caps Lock atom does not leak its casing into a held-Shift atom")
        let modeDoc = TestMobileDocument()
        var modeSettings = MobileKeyboardSettings(output: .quocNgu, inputMode: .quocNgu)
        let modeSession = MobileInputSession(document: modeDoc, defaults: UserDefaults(suiteName: suite + ".mode")!, settingsProvider: { modeSettings })
        type("qlcd", modeSession)
        expect(modeDoc.text == "quốc ", "Quốc ngữ input reaches the native mobile document")
        type("rp", modeSession)
        expect(modeSession.preview == "rưa", "Quốc ngữ preview retains its selected spelling")
        modeSession.backspace()
        expect(modeSession.preview == "r", "Undo removes one orthographic atom")
        type("pej", modeSession)
        expect(modeDoc.text == "quốc rửa ", "Open ưa shares the common ươ basis")
        modeSettings.inputMode = .sieuviet; modeSession.reloadSettings()
        type("klcd", modeSession)
        expect(modeDoc.text == "quốc rửa quốc ", "Mode changes switch routing and keep the quốc fix")
        type("klcl", modeSession)
        expect(modeDoc.text == "quốc rửa quốc cuộc ", "Other k + uô syllables are written with c")
        modeSettings.inputMode = .quocNgu; modeSettings.output = .sieuviet; modeSession.reloadSettings()
        type("zses", modeSession)
        expect(modeDoc.text.hasSuffix("za "), "Quốc ngữ gi translates to shared phonetic z for siêo việt output")
        // Telex/VNI on the touch keyboard: each key keeps its own case; either output.
        let telexDoc = TestMobileDocument()
        var telexSettings = MobileKeyboardSettings(output: .quocNgu, inputMode: .telex, suggestionsEnabled: false)
        let telex = MobileInputSession(document: telexDoc, defaults: UserDefaults(suiteName: suite + ".telex")!, settingsProvider: { telexSettings })
        telex.press(key("v"), letterCase: .shifted); type("ieetj", telex)
        expect(telex.preview == "Việt", "Telex previews the written syllable with Shift kept")
        telex.space()
        telexSettings.output = .sieuviet; telex.reloadSettings()
        type("quoocs", telex); telex.space()
        expect(telexDoc.text == "Việt kuốc ", "Telex writes quốc ngữ or siêo việt: \(telexDoc.text)")
        telexSettings.inputMode = .vni; telexSettings.output = .quocNgu; telex.reloadSettings()
        type("ngu7o72i", telex); telex.space()
        expect(telexDoc.text == "Việt kuốc người ", "VNI types digits as marks: \(telexDoc.text)")
        // Adaptive punctuation: a phrase mark after a completed block replaces its automatic space.
        let punctuationDoc = TestMobileDocument()
        var punctuationSettings = MobileKeyboardSettings(output: .quocNgu, suggestionsEnabled: false)
        let punctuation = MobileInputSession(document: punctuationDoc, defaults: UserDefaults(suiteName: suite + ".punctuation")!,
                                             settingsProvider: { punctuationSettings })
        type("msed", punctuation); punctuation.literal("!")
        expect(punctuationDoc.text == "má! ", "A mark after a block replaces its automatic space")
        punctuation.literal("!")
        expect(punctuationDoc.text == "má!! ", "Repeated marks stay attached")
        punctuation.literal("a"); punctuation.literal(",")
        expect(punctuationDoc.text == "má!! a,", "Other text ends adaptive punctuation")
        punctuation.literal(" "); type("frej", punctuation); punctuation.literal("?")
        expect(punctuationDoc.text == "má!! a, phở? ", "Any completed phonetic block arms it")
        punctuation.moveCursor(by: -1); punctuation.moveCursor(by: 1); punctuation.literal(".")
        expect(punctuationDoc.text == "má!! a, phở? .", "Moving the caret ends adaptive punctuation")
        punctuationSettings.profiles[0].adaptivePunctuation = false; punctuation.reloadSettings()
        punctuation.literal(" "); type("msed", punctuation); punctuation.literal(".")
        expect(punctuationDoc.text.hasSuffix(" má ."), "The keyboard setting turns it off")
        expect(LetterLayerPunctuation.mark(",", language: .chinese) == "，" && LetterLayerPunctuation.mark(".", language: .chinese) == "。"
               && LetterLayerPunctuation.mark(",", language: .vietnamese) == ",", "Chinese letter-layer marks")
        let rows = ASCIIKeyboardLayout.guideRows
        expect(rows[0].first?.label == "q" && rows[1].first?.label == "a" && rows[2].first?.label == "Shift", "Mac and mobile share aligned columns")
        expect(rows[0].last?.label == "p" && rows[1].last?.label == ";", "Semicolon is below p")
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try! FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let snapshot = directory.appendingPathComponent("KeyboardSettings-v1.json")
        var writer: MobileSettingsStore? = MobileSettingsStore(snapshotURL: snapshot, defaults: defaults)
        try! writer!.save(MobileKeyboardSettings(output: .quocNgu))
        writer = nil
        let reader = MobileSettingsStore(snapshotURL: snapshot, defaults: defaults)
        expect(reader.load() == MobileKeyboardSettings(output: .quocNgu), "Keyboard reads saved choices after the app object exits")
        let snapshotKeys = Set(((try! JSONSerialization.jsonObject(with: Data(contentsOf: snapshot))) as! [String: Any]).keys)
        expect(snapshotKeys == ["profiles", "activeID", "language", "shiftShuffleRange", "keyboardDragSelection"], "Snapshot contains only the keyboard list, selection, language, Shift shuffle range and drag selection")
        let reopenedApp = MobileSettingsStore(snapshotURL: snapshot, defaults: defaults)
        try! reopenedApp.save(.standard)
        expect(reader.current == MobileKeyboardSettings(output: .quocNgu), "Typing uses its cached snapshot without polling app settings")
        expect(reader.load() == .standard, "A new activation refreshes the snapshot")
        try! FileManager.default.setAttributes([.posixPermissions: 0o400], ofItemAtPath: snapshot.path)
        expect(reader.load() == .standard, "The keyboard needs only read access to the snapshot")
        try! Data("invalid".utf8).write(to: directory.appendingPathComponent("broken.json"))
        let broken = MobileSettingsStore(snapshotURL: directory.appendingPathComponent("broken.json"), defaults: defaults)
        expect(broken.load() == .standard, "Unreadable settings use a safe local default")
        let languageSettings = MobileKeyboardSettings(suggestionsEnabled: false)
        expect(!languageSettings.suggestionsEnabled && languageSettings.completionEnabled(for: .english), "English completion has its own toggle")
        let oldSnapshot = Data(#"{"input":"ascii+","inputMode":"quốc ngữ","output":"sieuviet","language":"vi","keyboardLanguage":"chinese","suggestionsEnabled":false,"completionByLanguage":{"english":false}}"#.utf8)
        let upgraded = try! JSONDecoder().decode(MobileKeyboardSettings.self, from: oldSnapshot)
        expect(upgraded.profiles.map(\.language) == [.vietnamese, .english, .chinese] && upgraded.keyboardLanguage == .chinese,
               "0.15 snapshots become a Vietnamese, English and Chinese list on the selected language")
        expect(!upgraded.suggestionsEnabled && !upgraded.completionEnabled(for: .english) && upgraded.completionEnabled(for: .vietnamese)
               && upgraded.profiles[0].inputMode == .quocNgu, "All three completion toggles and the input mode migrate")
        let pendingDoc = TestMobileDocument()
        var responses: [([String]) -> Void] = []
        let onsetDoc = TestMobileDocument()
        let onset = MobileInputSession(document: onsetDoc, defaults: UserDefaults(suiteName: suite + ".onset")!)
        type("xs", onset); onset.space()
        let typed = onsetDoc.text
        type("o", onset)
        onset.backspace()
        expect(onsetDoc.text == String(typed.dropLast()), "Backspace on an invisible onset deletes the character before it")
        // Vietnamese ranks its small table inline; English waits on the word list in the background.
        let vietnameseDoc = TestMobileDocument()
        let inline = MobileInputSession(document: vietnameseDoc, defaults: UserDefaults(suiteName: suite + ".inline")!,
            submitCompletion: { _, receive in responses.append(receive); return nil })
        type("x", inline)
        expect(!inline.suggestions.isEmpty && responses.isEmpty, "Vietnamese suggestions show with the key, without a background request")
        let englishProfile = KeyboardProfile.makeEnglish()
        let englishOnly = MobileKeyboardSettings(profiles: [englishProfile], activeID: englishProfile.id, language: "vi")
        let fast = MobileInputSession(document: pendingDoc, defaults: UserDefaults(suiteName: suite + ".async")!,
            settingsProvider: { englishOnly }, submitCompletion: { _, receive in responses.append(receive); return nil })
        type("x", fast)
        expect(pendingDoc.text == "x" && fast.suggestions.isEmpty && responses.count == 1, "Typing completes before the prediction worker responds")
        type("s", fast)
        let latestReply = responses.last!
        let staleReply = responses.first!
        latestReply(["latest"]); staleReply(["stale"])
        expect(fast.suggestions == ["latest"], "An old background prediction cannot replace newer suggestions")
        let chineseDoc = TestMobileDocument()
        let chineseDefaults = UserDefaults(suiteName: suite + ".chinese")!
        defer { chineseDefaults.removePersistentDomain(forName: suite + ".chinese") }
        var chineseProfile = KeyboardProfile.makeChinese()
        chineseProfile.suggestionsEnabled = false
        let chineseSettings = MobileKeyboardSettings(profiles: [chineseProfile, .makeEnglish(), .makeDefault()],
                                                     activeID: chineseProfile.id, language: "vi")
        let dictionary = ShuangpinDictionary(contents: try! String(contentsOfFile: CommandLine.arguments[1], encoding: .utf8))
        let multilingual = MobileInputSession(document: chineseDoc, defaults: chineseDefaults,
            settingsProvider: { chineseSettings }, chineseDictionary: dictionary)
        type("nihk", multilingual); multilingual.space()
        expect(chineseDoc.text == "你好", "Chinese conversion remains available with completion off")
        multilingual.press(key("Shift"))
        expect(multilingual.keyboardLanguage == .english, "Mobile Shift cycles Chinese to English")
        type("hello", multilingual)
        expect(chineseDoc.text == "你好hello", "English input remains literal")
        multilingual.press(key("Shift"))
        expect(multilingual.keyboardLanguage == .vietnamese, "Mobile Shift cycles English to Vietnamese")
        multilingual.press(key("Shift"))
        expect(multilingual.keyboardLanguage == .chinese, "Mobile Shift returns to Chinese")
        chineseDoc.text = "abcdef\nxy\n12345"; chineseDoc.selection = NSRange(location: 3, length: 0)
        multilingual.documentDidChange(); multilingual.beginCursorMovement(); multilingual.moveCursorVertically(by: 1)
        expect(chineseDoc.selection.location == 9 && chineseDoc.text == "abcdef\nxy\n12345", "Dragging space down moves to the next line without changing text")
        multilingual.moveCursorVertically(by: -1); multilingual.endCursorMovement()
        expect(chineseDoc.selection.location == 2, "Dragging space up moves to the previous line")
        // Standard pinyin: the English layout's letters, converted by syllable.
        let pinyinDoc = TestMobileDocument()
        let pinyinDefaults = UserDefaults(suiteName: suite + ".pinyin")!
        defer { pinyinDefaults.removePersistentDomain(forName: suite + ".pinyin") }
        var pinyinProfile = KeyboardProfile.makeChinese()
        pinyinProfile.inputType = .pinyin
        pinyinProfile.suggestionsEnabled = false
        let pinyinSettings = MobileKeyboardSettings(profiles: [pinyinProfile, .makeEnglish()], activeID: pinyinProfile.id, language: "vi")
        let standard = MobileInputSession(document: pinyinDoc, defaults: pinyinDefaults,
            settingsProvider: { pinyinSettings }, chineseDictionary: dictionary)
        expect(standard.label(for: key("q")) == "q", "Standard pinyin keys show their letters")
        type("zhongguo", standard)
        expect(pinyinDoc.text == "zhong'guo" && standard.suggestions.first == "中国", "Standard pinyin marks syllables and offers phrases")
        standard.space()
        expect(pinyinDoc.text == "中国", "Space commits the first phrase")
        type("woaini", standard)
        standard.selectSuggestion(at: standard.suggestions.firstIndex(of: "我")!)
        expect(pinyinDoc.text == "中国我ai'ni" && standard.pending, "Choosing the first syllable keeps the rest marked")
        standard.space()
        expect(pinyinDoc.text == "中国我爱你" && !standard.pending, "The rest converts next")
        type("xi", standard); standard.literal("'"); type("an", standard)
        expect(pinyinDoc.text == "中国我爱你xi'an" && standard.suggestions.first == "西安", "An apostrophe separates syllables")
        standard.cancel()
        expect(pinyinDoc.text == "中国我爱你", "Escape drops the pinyin")
        type("hao", standard); standard.newline()
        expect(pinyinDoc.text == "中国我爱你hao" && !standard.pending, "Return types the pinyin letters")
        // Shift shuffle range: the N most recently used keyboards.
        let windowSuite = "com.minh.viet.mobile.window.\(UUID().uuidString)"
        let windowDefaults = UserDefaults(suiteName: windowSuite)!
        defer { windowDefaults.removePersistentDomain(forName: windowSuite) }
        let three = MobileKeyboardSettings.standard.profiles + [KeyboardProfile.makeChinese()]
        var windowSettings = MobileKeyboardSettings(profiles: three, activeID: three[1].id, language: "vi", shiftShuffleRange: 2)
        let windowed = MobileInputSession(document: TestMobileDocument(), defaults: windowDefaults, settingsProvider: { windowSettings },
                                          chineseDictionary: dictionary)
        windowSettings.activeID = three[0].id; windowed.reloadSettings()
        expect(windowed.profile.id == three[0].id, "Switching to Vietnamese in the app after English")
        var visited: [UUID] = []
        for _ in 0..<4 { windowed.press(key("Shift")); visited.append(windowed.profile.id) }
        expect(visited == [three[1].id, three[0].id, three[1].id, three[0].id], "Range 2 toggles English and Vietnamese, never Chinese")
        windowed.press(key("Shift")); windowed.selectPreviousKeyboard()
        expect(windowed.profile.id == three[0].id, "Caps Lock's step back stays among them")
        windowSettings.shiftShuffleRange = 0; windowed.reloadSettings()
        windowed.press(key("Shift")); windowed.press(key("Shift"))
        expect(windowed.profile.id == three[2].id, "Range 0 cycles every keyboard as before")
        windowSettings.shiftShuffleRange = 1; windowed.reloadSettings()
        windowed.press(key("Shift"))
        expect(windowed.profile.id == three[2].id, "Range 1 keeps the current keyboard")
        windowSettings.shiftShuffleRange = 3
        expect(try! JSONDecoder().decode(MobileKeyboardSettings.self, from: JSONEncoder().encode(windowSettings)).shiftShuffleRange == 3,
               "The range persists in the snapshot")
        expect(try! JSONDecoder().decode(MobileKeyboardSettings.self, from: Data(#"{"profiles":[],"output":"sieuviet"}"#.utf8)).shiftShuffleRange == 0,
               "Older snapshots cycle every keyboard")
        windowSettings.shiftShuffleRange = 500
        expect(windowSettings.supported.shiftShuffleRange == 0, "An out-of-range snapshot falls back to every keyboard")
        // Keyboard drag selection: on by default, kept in the snapshot, and it reaches every keyboard.
        expect(MobileKeyboardSettings.standard.keyboardDragSelection, "Keyboard drag selection is on by default")
        var dragOff = MobileKeyboardSettings.standard
        dragOff.keyboardDragSelection = false
        expect(try! JSONDecoder().decode(MobileKeyboardSettings.self, from: JSONEncoder().encode(dragOff)).keyboardDragSelection == false,
               "Turning keyboard drag selection off persists")
        let olderSnapshot = #"{"profiles":[{"id":"5F1E7C2A-0000-4000-8000-000000000002","name":"English","language":"english","inputType":"qwerty","outputType":"literal","showVirtualKeyboard":true}],"activeID":"5F1E7C2A-0000-4000-8000-000000000002","language":"en"}"#
        expect((try? JSONDecoder().decode(MobileKeyboardSettings.self, from: Data(olderSnapshot.utf8)))?.keyboardDragSelection == true,
               "Snapshots saved before the setting existed turn it on")
        multilingual.selectKeyboard(id: chineseSettings.profiles[2].id)
        expect(multilingual.keyboardLanguage == .vietnamese && multilingual.keyboards.count == 3, "The drag list picks any keyboard directly")
        multilingual.selectKeyboard(id: UUID())
        expect(multilingual.keyboardLanguage == .vietnamese, "An unknown keyboard id changes nothing")
        var reveal = ShiftDragReveal()
        expect(reveal.pull(ShiftDragReveal.deadZone) == 0 && !reveal.engaged, "Small movements outside Shift show nothing")
        let half = reveal.pull(ShiftDragReveal.deadZone + ShiftDragReveal.travel / 2)
        expect(half > 0 && half <= 0.5 && !reveal.revealed, "The list fades in with resistance")
        expect(reveal.pull(ShiftDragReveal.deadZone + ShiftDragReveal.travel) == 1 && reveal.revealed, "A full pull shows the list")
        expect(reveal.pull(0) == 1, "Once shown, the list stays while the finger picks")
        reveal.reset()
        expect(!reveal.engaged && !reveal.revealed, "Releasing resets the pull")
        expect(ShiftDragReveal.distance(x: 5, y: 5, minX: 0, minY: 0, maxX: 10, maxY: 10) == 0
               && ShiftDragReveal.distance(x: 13, y: 14, minX: 0, minY: 0, maxX: 10, maxY: 10) == 5, "Distance is measured from Shift's edge")
        expect(ShiftDragReveal.scrollStep(y: 199, height: 200) > 0 && ShiftDragReveal.scrollStep(y: 100, height: 200) == 0
               && ShiftDragReveal.scrollStep(y: 1, height: 200) < 0, "The list scrolls only near its edges")
        print("Passed \(checks) mobile composition and document lifecycle checks.")
    }
}
