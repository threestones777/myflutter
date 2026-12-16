package com.example.myflutter

import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.net.NetworkCapabilities
import android.os.Build
import java.io.ByteArrayOutputStream
import java.text.Collator
import java.util.Locale

internal object NetworkRules {
    private const val KEY_LEGACY = "blocked_packages"
    private const val KEY_WIFI = "blocked_wifi"
    private const val KEY_MOBILE = "blocked_mobile"
    private const val ICON_SIZE = 128

    enum class Transport { WIFI, MOBILE, NONE }

    data class Rules(val wifi: Set<String>, val mobile: Set<String>) {
        val isEmpty: Boolean get() = wifi.isEmpty() && mobile.isEmpty()
    }

    val listeners = mutableSetOf<() -> Unit>()

    fun rules(context: Context): Rules {
        val prefs = preferences(context)
        if (prefs.contains(KEY_LEGACY)) {
            val legacy = prefs.getStringSet(KEY_LEGACY, emptySet()).orEmpty().toSet()
            prefs.edit()
                .putStringSet(KEY_WIFI, legacy)
                .putStringSet(KEY_MOBILE, legacy)
                .remove(KEY_LEGACY)
                .apply()
        }
        return Rules(
            wifi = prefs.getStringSet(KEY_WIFI, emptySet()).orEmpty().toSet(),
            mobile = prefs.getStringSet(KEY_MOBILE, emptySet()).orEmpty().toSet(),
        )
    }

    fun save(context: Context, rules: Rules) {
        preferences(context).edit()
            .putStringSet(KEY_WIFI, rules.wifi.toSet())
            .putStringSet(KEY_MOBILE, rules.mobile.toSet())
            .remove(KEY_LEGACY)
            .apply()
    }

    // Returns null when the transport should be left unchanged (e.g. the
    // callback only reports our own VPN network or an unknown transport).
    fun transportOf(capabilities: NetworkCapabilities?): Transport? {
        if (capabilities == null) return Transport.NONE
        if (capabilities.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) ||
            capabilities.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET)
        ) return Transport.WIFI
        if (capabilities.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR)) {
            return Transport.MOBILE
        }
        return null
    }

    fun effective(rules: Rules, transport: Transport, installed: Set<String>): Set<String> {
        val selected = when (transport) {
            Transport.WIFI -> rules.wifi
            Transport.MOBILE -> rules.mobile
            Transport.NONE -> rules.wifi + rules.mobile
        }
        return selected.intersect(installed)
    }

    private fun launcherApps(context: Context): List<Pair<String, ApplicationInfo>> {
        val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        val resolved = context.packageManager.queryIntentActivities(intent, 0)
        val apps = LinkedHashMap<String, ApplicationInfo>()
        for (info in resolved) {
            val app = info.activityInfo?.applicationInfo ?: continue
            if (app.packageName == context.packageName) continue
            apps.putIfAbsent(app.packageName, app)
        }
        return apps.map { it.key to it.value }
    }

    fun installedPackages(context: Context): Set<String> =
        launcherApps(context).mapTo(linkedSetOf()) { it.first }

    fun apps(context: Context): List<Map<String, Any?>> {
        val manager = context.packageManager
        val collator = Collator.getInstance(Locale.getDefault())
        return launcherApps(context).map { (packageName, app) ->
            val flags = app.flags
            val system = (flags and ApplicationInfo.FLAG_SYSTEM) != 0 &&
                (flags and ApplicationInfo.FLAG_UPDATED_SYSTEM_APP) == 0
            mapOf(
                "package" to packageName,
                "label" to app.loadLabel(manager).toString(),
                "system" to system,
                "icon" to icon(manager, app),
            )
        }.sortedWith(compareBy(collator) { it["label"] as String })
    }

    private fun icon(manager: PackageManager, app: ApplicationInfo): ByteArray? {
        return try {
            val drawable = app.loadIcon(manager)
            val bitmap = Bitmap.createBitmap(ICON_SIZE, ICON_SIZE, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bitmap)
            drawable.setBounds(0, 0, ICON_SIZE, ICON_SIZE)
            drawable.draw(canvas)
            val output = ByteArrayOutputStream()
            bitmap.compress(Bitmap.CompressFormat.PNG, 100, output)
            bitmap.recycle()
            output.toByteArray()
        } catch (_: Exception) {
            null
        }
    }

    fun shouldAskForNotifications(context: Context): Boolean {
        val prefs = preferences(context)
        if (prefs.getBoolean("notifications_requested", false)) return false
        prefs.edit().putBoolean("notifications_requested", true).apply()
        return true
    }

    fun status(context: Context): Map<String, Any> {
        val installed = installedPackages(context)
        val rules = rules(context)
        val service = NetworkControlVpnService.instance
        return mapOf(
            "installed" to installed.toList(),
            "wifi" to rules.wifi.intersect(installed).toList(),
            "mobile" to rules.mobile.intersect(installed).toList(),
            "appliedWifi" to service?.appliedWifi.orEmpty().intersect(installed).toList(),
            "appliedMobile" to service?.appliedMobile.orEmpty().intersect(installed).toList(),
            "lockdown" to (Build.VERSION.SDK_INT >= 29 && service?.isLockdownEnabled == true),
        )
    }

    fun notifyChanged() = listeners.toList().forEach { it() }

    private fun preferences(context: Context) =
        context.getSharedPreferences("network_control", Context.MODE_PRIVATE)
}
