package com.minh.sieuviet.android

import android.content.Context
import android.util.AtomicFile
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

/** One managed keyboard: its language decides the allowed input layouts, input modes and outputs.
 *  `mode` is what the keys spell: 0 siêu việt's own choices, 1 quốc ngữ's. */
data class KeyboardProfile(val id: String, val name: String, val language: String = "vi",
                           val input: Int = 0, val output: Int = 0, val showVirtualKeyboard: Boolean = true,
                           val mode: Int = 0, val adaptive: Boolean = true) {
    /** English keyboards type literal text through the engine's literal mode. */
    val literal: Boolean get() = language == "en"
    fun toJson(): JSONObject = JSONObject().put("id", id).put("name", name).put("language", if (literal) "en" else "vi")
        .put("inputType", if (literal) "qwerty" else if (input == 1) "grid4x8" else "ascii+")
        .put("inputMode", if (!literal && mode == 1) "quốc ngữ" else "sieuviet")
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
                if (!english && data.optString("inputMode") == "quốc ngữ") 1 else 0,
                data.optBoolean("adaptivePunctuation", true))
        }
    }
}

/** The managed keyboard list, the app's selected keyboard, the interface language and how many
 *  keyboards a Shift tap cycles over from the selected one (0 is all; see [ShiftShuffle]).
 *  `shiftAnchorId` is the keyboard selected in settings when the shared UI's testing ground has
 *  since moved `activeId` with a Shift tap; null is `activeId`. */
data class KeyboardSettings(val profiles: List<KeyboardProfile>, val activeId: String, val language: String,
                            val shiftShuffleRange: Int = ShiftShuffle.DEFAULT_RANGE, val shiftAnchorId: String? = null) {
    /** A single-keyboard setup lists that keyboard and English, which the old Shift tap reached. */
    constructor(input: Int = 0, output: Int = 0, language: String = "vi") : this(listOf(
        KeyboardProfile(VIETNAMESE_ID, "Default keyboard", "vi", input, output),
        KeyboardProfile(ENGLISH_ID, "English", "en")), VIETNAMESE_ID, language)
    val active: KeyboardProfile get() = profiles.firstOrNull { it.id == activeId } ?: profiles.first()
    val input: Int get() = active.input
    val output: Int get() = active.output
    private val anchor: Int get() = profiles.indexOfFirst { it.id == (shiftAnchorId ?: activeId) }
        .takeIf { it >= 0 } ?: profiles.indexOfFirst { it.id == activeId }.coerceAtLeast(0)
    fun next(after: String): KeyboardProfile =
        profiles[ShiftShuffle.next(profiles.indexOfFirst { it.id == after }, profiles.size, anchor, shiftShuffleRange)]
    fun previous(before: String): KeyboardProfile =
        profiles[ShiftShuffle.previous(profiles.indexOfFirst { it.id == before }.coerceAtLeast(0), profiles.size, anchor, shiftShuffleRange)]
    /** The shared settings UI's schema. */
    fun toJson(): JSONObject = JSONObject().put("version", 2).put("profiles", JSONArray(profiles.map { it.toJson() }))
        .put("activeID", activeId).put("interfaceLanguage", language).put("shiftTapSeconds", 0.2)
        .put("shiftShuffleRange", shiftShuffleRange).put("shiftAnchorID", shiftAnchorId ?: activeId)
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
            val anchor = data.optString("shiftAnchorID").takeIf { id -> profiles.any { it.id == id } }
            return KeyboardSettings(profiles, active, language, if (ShiftShuffle.isValid(range)) range else ShiftShuffle.DEFAULT_RANGE,
                anchor?.takeIf { it != active })
        }
    }
}

/** Which keyboards a Shift tap cycles over: `range` keyboards of the list, starting at the one
 *  selected in the app (the anchor) and wrapping past the end. Shift taps move within it without
 *  moving the anchor. 0, or a range covering the whole list, cycles over every keyboard.
 *  Mirrors ShiftShuffle in Sources/Core/KeyboardProfile.swift. */
object ShiftShuffle {
    const val DEFAULT_RANGE = 0
    const val MAXIMUM_RANGE = 99
    fun isValid(range: Int): Boolean = range in 0..MAXIMUM_RANGE
    fun window(count: Int, anchor: Int, range: Int): List<Int> {
        if (count <= 0) return emptyList()
        val start = anchor.coerceIn(0, count - 1)
        val size = if (range <= 0) count else minOf(range, count)
        return (0 until size).map { (start + it) % count }
    }
    fun next(current: Int, count: Int, anchor: Int, range: Int): Int = step(current, count, anchor, range, 1)
    fun previous(current: Int, count: Int, anchor: Int, range: Int): Int = step(current, count, anchor, range, -1)
    private fun step(current: Int, count: Int, anchor: Int, range: Int, offset: Int): Int {
        val list = window(count, anchor, range)
        val position = list.indexOf(current)
        if (position < 0) return list.firstOrNull() ?: 0
        return list[(position + offset).mod(list.size)]
    }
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
