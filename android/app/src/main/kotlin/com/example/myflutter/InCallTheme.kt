package com.example.myflutter

import android.content.Context
import android.graphics.Color
import kotlin.math.roundToInt

/**
 * Colors for the native in-call screen, synced from the Flutter app theme via
 * the `intaroado/phone_sms` channel ("setThemeColors") and persisted so the
 * in-call screen can be themed even when the Flutter engine is not running
 * (e.g. an incoming call with the app killed). Values are "#AARRGGBB" strings;
 * missing or unparsable entries fall back to the default Spring palette.
 */
object InCallTheme {
    private const val PREFS_NAME = "in_call_theme"
    private const val KEY_MAIN = "main"
    private const val KEY_HERO_END = "heroEnd"
    private const val KEY_ON_MAIN = "onMain"
    private const val KEY_ACCENT = "accent"
    private const val KEY_ON_ACCENT = "onAccent"
    private const val KEY_DANGER = "danger"
    private const val KEY_SUCCESS = "success"
    private const val KEY_BG = "bg"
    private const val KEY_SURFACE = "surface"
    private const val KEY_TEXT = "text"
    private const val KEY_TEXT_SECONDARY = "textSecondary"

    data class Colors(
        val main: Int,
        val heroEnd: Int,
        val onMain: Int,
        val accent: Int,
        val onAccent: Int,
        val danger: Int,
        val success: Int,
        val bg: Int,
        val surface: Int,
        val text: Int,
        val textSecondary: Int,
    ) {
        val onDanger: Int get() = contrastOn(danger)
        val onSuccess: Int get() = contrastOn(success)
        val sheetTint: Int get() = blend(surface, main, 0.14f)
    }

    fun defaults(): Colors = Colors(
        main = Color.parseColor("#FF558118"),
        heroEnd = Color.parseColor("#FF476C14"),
        onMain = Color.parseColor("#FFFFFFFF"),
        accent = Color.parseColor("#FFCF2A64"),
        onAccent = Color.parseColor("#FFFFFFFF"),
        danger = Color.parseColor("#FFB34A42"),
        success = Color.parseColor("#FF2E7D4F"),
        bg = Color.parseColor("#FFFFFFF8"),
        surface = Color.parseColor("#FFF3F7DE"),
        text = Color.parseColor("#FF674C4C"),
        textSecondary = Color.parseColor("#FF7F6968"),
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
            .putString(KEY_SUCCESS, values[KEY_SUCCESS])
            .putString(KEY_BG, values[KEY_BG])
            .putString(KEY_SURFACE, values[KEY_SURFACE])
            .putString(KEY_TEXT, values[KEY_TEXT])
            .putString(KEY_TEXT_SECONDARY, values[KEY_TEXT_SECONDARY])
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
            success = parse(prefs.getString(KEY_SUCCESS, null)) ?: defaults.success,
            bg = parse(prefs.getString(KEY_BG, null)) ?: defaults.bg,
            surface = parse(prefs.getString(KEY_SURFACE, null)) ?: defaults.surface,
            text = parse(prefs.getString(KEY_TEXT, null)) ?: defaults.text,
            textSecondary = parse(prefs.getString(KEY_TEXT_SECONDARY, null))
                ?: defaults.textSecondary,
        )
    }

    fun contrastOn(color: Int): Int =
        if (Color.luminance(color) > 0.45f) Color.rgb(27, 27, 27) else Color.WHITE

    fun blend(from: Int, to: Int, fraction: Float): Int {
        val t = fraction.coerceIn(0f, 1f)
        fun channel(a: Int, b: Int): Int = (a + (b - a) * t).roundToInt().coerceIn(0, 255)
        return Color.argb(
            channel(Color.alpha(from), Color.alpha(to)),
            channel(Color.red(from), Color.red(to)),
            channel(Color.green(from), Color.green(to)),
            channel(Color.blue(from), Color.blue(to)),
        )
    }

    private fun parse(value: String?): Int? =
        value?.let { runCatching { Color.parseColor(it) }.getOrNull() }
}
