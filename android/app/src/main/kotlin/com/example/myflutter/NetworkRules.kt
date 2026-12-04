package com.example.myflutter

import android.content.Context
import android.content.pm.PackageManager
import android.os.Build

internal object NetworkRules {
    val supportedPackages = setOf(
        "com.jingdong.app.mall",
        "com.sankuai.meituan",
        "com.taobao.taobao",
        "me.ele",
        "com.taobao.litetao",
        "com.baidu.netdisk",
        "com.quark.browser",
        "com.netease.cloudmusic",
        "com.xunlei.downloadprovider",
    )

    val listeners = mutableSetOf<() -> Unit>()

    fun installedPackages(context: Context): Set<String> =
        supportedPackages.filterTo(linkedSetOf()) { name ->
            try {
                @Suppress("DEPRECATION")
                context.packageManager.getPackageInfo(name, 0)
                true
            } catch (_: PackageManager.NameNotFoundException) {
                false
            }
        }

    fun savedPackages(context: Context): Set<String> =
        preferences(context).getStringSet("blocked_packages", emptySet())
            .orEmpty().intersect(supportedPackages)

    fun save(context: Context, packages: Set<String>) {
        preferences(context).edit().putStringSet("blocked_packages", packages).apply()
    }

    fun shouldAskForNotifications(context: Context): Boolean {
        val prefs = preferences(context)
        if (prefs.getBoolean("notifications_requested", false)) return false
        prefs.edit().putBoolean("notifications_requested", true).apply()
        return true
    }

    fun status(context: Context): Map<String, Any> {
        val installed = installedPackages(context)
        val service = NetworkControlVpnService.instance
        return mapOf(
            "installed" to installed.toList(),
            "requested" to savedPackages(context).intersect(installed).toList(),
            "blocked" to service?.blockedPackages.orEmpty().intersect(installed).toList(),
            "lockdown" to (Build.VERSION.SDK_INT >= 29 && service?.isLockdownEnabled == true),
        )
    }

    fun notifyChanged() = listeners.toList().forEach { it() }

    private fun preferences(context: Context) =
        context.getSharedPreferences("network_control", Context.MODE_PRIVATE)
}
