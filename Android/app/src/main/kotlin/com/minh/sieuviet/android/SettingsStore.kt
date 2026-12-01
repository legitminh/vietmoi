package com.minh.sieuviet.android

import android.content.Context
import android.util.AtomicFile
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

/** Input mode names by `mode` index, as the shared settings store them. */
private val modeNames = listOf("sieuviet", "quốc ngữ", "telex", "VNI")

/** One managed keyboard: its language decides the allowed input layouts, input modes and outputs.
 *  `mode` is what the keys spell: 0 siêo việt's own choices, 1 quốc ngữ's, 2 Telex, 3 VNI. */
data class KeyboardProfile(val id: String, val name: String, val language: String = "vi",
                           val input: Int = 0, val output: Int = 0, val showVirtualKeyboard: Boolean = true,
                           val mode: Int = 0, val adaptive: Boolean = true) {
    /** English keyboards type literal text through the engine's literal mode. */
    val literal: Boolean get() = language == "en"
    fun toJson(): JSONObject = JSONObject().put("id", id).put("name", name).put("language", if (literal) "en" else "vi")
        .put("inputType", if (literal) "qwerty" else if (input == 1) "grid4x8" else "ascii+")
        .put("inputMode", if (literal) "sieuviet" else modeNames.getOrElse(mode) { "sieuviet" })
        .put("outputType", if (literal) "literal" else if (output == 1) "quốc ngữ" else "sieuviet")
        .put("showVirtualKeyboard", showVirtualKeyboard)
        .put("adaptivePunctuation", adaptive)
    companion object {
        fun fromJson(data: JSONObject): KeyboardProfile {
            val english = data.optString("language") == "en"
            return KeyboardProfile(data.getString("id"), data.optString("name"), if (english) "en" else "vi",
                if (!english && data.optString("inputType") == "grid4x8") 1 else 0,
                if (!english && data.optString("outputType") == "quốc ngữ") 1 else 0,
                data.optBoolean("showVirtualKeyboard", true),
                if (english) 0 else modeNames.indexOf(data.optString("inputMode")).coerceAtLeast(0),
                data.optBoolean("adaptivePunctuation", true))
        }
    }
}

/** The managed keyboard list, the app's selected keyboard, the interface language and how many
 *  recently used keyboards a Shift tap cycles over (0 is all; see [ShiftShuffle]). */
data class KeyboardSettings(val profiles: List<KeyboardProfile>, val activeId: String, val language: String,
                            val shiftShuffleRange: Int = ShiftShuffle.DEFAULT_RANGE) {
    /** A single-keyboard setup lists that keyboard and English, which the old Shift tap reached. */
    constructor(input: Int = 0, output: Int = 0, language: String = "vi") : this(listOf(
        KeyboardProfile(VIETNAMESE_ID, "Default keyboard", "vi", input, output),
        KeyboardProfile(ENGLISH_ID, "English", "en")), VIETNAMESE_ID, language)
    val active: KeyboardProfile get() = profiles.firstOrNull { it.id == activeId } ?: profiles.first()
    val input: Int get() = active.input
    val output: Int get() = active.output
    /** `recent`: keyboard ids most recently used first. */
    fun next(after: String, recent: List<String> = emptyList()): KeyboardProfile =
        profiles[ShiftShuffle.next(profiles.indexOfFirst { it.id == after }.coerceAtLeast(0), profiles.size, indices(recent), shiftShuffleRange)]
    fun previous(before: String, recent: List<String> = emptyList()): KeyboardProfile =
        profiles[ShiftShuffle.previous(profiles.indexOfFirst { it.id == before }.coerceAtLeast(0), profiles.size, indices(recent), shiftShuffleRange)]
    private fun indices(recent: List<String>) = recent.map { id -> profiles.indexOfFirst { it.id == id } }.filter { it >= 0 }
    /** The shared settings UI's schema. */
    fun toJson(): JSONObject = JSONObject().put("version", 2).put("profiles", JSONArray(profiles.map { it.toJson() }))
        .put("activeID", activeId).put("interfaceLanguage", language).put("shiftTapSeconds", 0.2)
        .put("shiftShuffleRange", shiftShuffleRange)
    companion object {
        const val VIETNAMESE_ID = "5F1E7C2A-0000-4000-8000-000000000001"
        const val ENGLISH_ID = "5F1E7C2A-0000-4000-8000-000000000002"
        fun fromJson(data: JSONObject): KeyboardSettings {
            val language = AppCopy.supportedLanguage(data.optString("interfaceLanguage").ifEmpty { data.optString("language") })
            val list = data.optJSONArray("profiles")
            if (list == null || list.length() == 0) {
                return KeyboardSettings(if (data.optString("input") == "grid4x8") 1 else 0,
                    if (data.optString("output") == "quốc ngữ") 1 else 0, language)
            }
            val profiles = (0 until list.length()).map { KeyboardProfile.fromJson(list.getJSONObject(it)) }
            val active = data.optString("activeID").takeIf { id -> profiles.any { it.id == id } } ?: profiles.first().id
            val range = data.optInt("shiftShuffleRange", ShiftShuffle.DEFAULT_RANGE)
            return KeyboardSettings(profiles, active, language, if (ShiftShuffle.isValid(range)) range else ShiftShuffle.DEFAULT_RANGE)
        }
    }
}

/** Which keyboards a Shift tap cycles over. With a range N, the N most recently used keyboards
 *  (the current one always among them), visited in list order; Shift taps move among them without
 *  changing which ones they are. While fewer than N have been used, the keyboards after the current
 *  one fill in. 0, or a range covering the list, is every keyboard.
 *  Mirrors ShiftShuffle in Sources/Core/KeyboardProfile.swift. */
object ShiftShuffle {
    const val DEFAULT_RANGE = 0
    const val MAXIMUM_RANGE = 99
    fun isValid(range: Int): Boolean = range in 0..MAXIMUM_RANGE
    /** List indices a Shift tap cycles over, in list order. `recent` is most recent first. */
    fun keyboards(current: Int, count: Int, recent: List<Int>, range: Int): List<Int> {
        if (count <= 0) return emptyList()
        if (range <= 0 || range >= count) return (0 until count).toList()
        val start = current.coerceIn(0, count - 1)
        val chosen = mutableListOf<Int>()
        for (index in listOf(start) + recent + (1 until count).map { (start + it) % count }) {
            if (index in 0 until count && index !in chosen) chosen.add(index)
            if (chosen.size == range) break
        }
        return chosen.sorted()
    }
    fun next(current: Int, count: Int, recent: List<Int>, range: Int): Int = step(current, count, recent, range, 1)
    fun previous(current: Int, count: Int, recent: List<Int>, range: Int): Int = step(current, count, recent, range, -1)
    private fun step(current: Int, count: Int, recent: List<Int>, range: Int, offset: Int): Int {
        val list = keyboards(current, count, recent, range)
        if (list.isEmpty()) return 0
        val position = list.indexOf(current.coerceIn(0, count - 1))
        if (position < 0) return list.first()
        return list[(position + offset).mod(list.size)]
    }
    /** The use history after `id` was used: most recent first, no repeats, bounded. */
    fun remember(id: String, recent: List<String>): List<String> = listOf(id) + recent.filter { it != id }.take(MAXIMUM_RANGE)
}

/** App writes; the separate IME process reads only at editor activation. */
class SettingsStore(context: Context) {
    private val base = File(context.filesDir, "keyboard-settings-v1.json")
    private val file = AtomicFile(base)
    fun load(): KeyboardSettings = try {
        // AtomicFile.openRead can repair backups. The IME only reads the base
        // snapshot; recovery and writes belong to the containing app.
        KeyboardSettings.fromJson(JSONObject(base.readText(Charsets.UTF_8))).also { AppCopy.language = it.language }
    } catch (_: Exception) { KeyboardSettings().also { AppCopy.language = "vi" } }
    fun save(value: KeyboardSettings) {
        val data = value.toJson().toString().toByteArray(Charsets.UTF_8)
        val stream = file.startWrite()
        try { stream.write(data); file.finishWrite(stream); AppCopy.language = value.language }
        catch (error: Exception) { file.failWrite(stream); throw error }
    }
}
