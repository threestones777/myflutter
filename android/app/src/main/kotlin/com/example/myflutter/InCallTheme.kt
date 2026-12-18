package com.example.myflutter

import android.content.Context
import android.graphics.Color

/**
 * Colors for the native in-call screen, synced from the Flutter app theme via
 * the `intaroado/phone_sms` channel ("setThemeColors") and persisted so the
 * in-call screen can be themed even when the Flutter engine is not running
 * (e.g. an incoming call with the app killed). Values are "#AARRGGBB" strings;
 * missing or unparsable entries fall back to the legacy palette.
 */
object InCallTheme {
    private const val PREFS_NAME = "in_call_theme"
    private const val KEY_MAIN = "main"
    private const val KEY_HERO_END = "heroEnd"
    private const val KEY_ON_MAIN = "onMain"
    private const val KEY_ACCENT = "accent"
    private const val KEY_ON_ACCENT = "onAccent"
    private const val KEY_DANGER = "danger"

    data class Colors(
        val main: Int,
        val heroEnd: Int,
        val onMain: Int,
        val accent: Int,
        val onAccent: Int,
        val danger: Int,
    )

    fun defaults(): Colors = Colors(
        main = Color.parseColor("#143229"),
        heroEnd = Color.parseColor("#0F2820"),
        onMain = Color.parseColor("#C4F8E7"),
        accent = Color.parseColor("#C4F8E7"),
        onAccent = Color.parseColor("#143229"),
        danger = Color.parseColor("#B34A42"),
    )

    fun save(context: Context, values: Map<String, String?>) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_MAIN, values[KEY_MAIN])
            .putString(KEY_HERO_END, values[KEY_HERO_END])
            .putString(KEY_ON_MAIN, values[KEY_ON_MAIN])
            .putString(KEY_ACCENT, values[KEY_ACCENT])
            .putString(KEY_ON_ACCENT, values[KEY_ON_ACCENT])
            .putString(KEY_DANGER, values[KEY_DANGER])
            .apply()
    }

    fun load(context: Context): Colors {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val defaults = defaults()
        return Colors(
            main = parse(prefs.getString(KEY_MAIN, null)) ?: defaults.main,
            heroEnd = parse(prefs.getString(KEY_HERO_END, null)) ?: defaults.heroEnd,
            onMain = parse(prefs.getString(KEY_ON_MAIN, null)) ?: defaults.onMain,
            accent = parse(prefs.getString(KEY_ACCENT, null)) ?: defaults.accent,
            onAccent = parse(prefs.getString(KEY_ON_ACCENT, null)) ?: defaults.onAccent,
            danger = parse(prefs.getString(KEY_DANGER, null)) ?: defaults.danger,
        )
    }

    private fun parse(value: String?): Int? =
        value?.let { runCatching { Color.parseColor(it) }.getOrNull() }
}
