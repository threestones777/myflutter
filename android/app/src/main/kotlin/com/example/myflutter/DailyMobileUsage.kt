package com.example.myflutter

import android.Manifest
import android.app.Activity
import android.app.AppOpsManager
import android.app.usage.NetworkStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.Uri
import android.os.Process
import android.provider.Settings
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale
import java.util.TimeZone

internal object DailyMobileUsage {
    @Suppress("DEPRECATION")
    private fun hasAccess(context: Context): Boolean {
        val ops = context.getSystemService(AppOpsManager::class.java)
            ?: throw UnsupportedOperationException()
        val mode = ops.checkOpNoThrow(
            AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), context.packageName,
        )
        return when (mode) {
            AppOpsManager.MODE_ALLOWED -> true
            AppOpsManager.MODE_DEFAULT ->
                context.checkSelfPermission(Manifest.permission.PACKAGE_USAGE_STATS) == PackageManager.PERMISSION_GRANTED
            else -> false
        }
    }

    @Suppress("DEPRECATION")
    fun read(context: Context, calibratedAt: Long? = null): List<Map<String, Any>> {
        val stats = context.getSystemService(NetworkStatsManager::class.java)
            ?: throw UnsupportedOperationException()
        if (!hasAccess(context)) throw SecurityException()
        return collect(System.currentTimeMillis(), TimeZone.getDefault(), calibratedAt) { start, end ->
            // null 汇总所有 SIM 的移动数据，不读取卡号或 Wi-Fi 统计。
            val bucket = stats.querySummaryForDevice(ConnectivityManager.TYPE_MOBILE, null, start, end)
            if (bucket == null) {
                if (!hasAccess(context)) throw SecurityException()
                error("Missing mobile data summary")
            }
            bucket.rxBytes to bucket.txBytes
        }
    }

    // 按本地日历跨日，夏令时切换时不能假设每天恰好 24 小时。
    internal fun collect(
        now: Long,
        zone: TimeZone,
        calibratedAt: Long? = null,
        query: (start: Long, end: Long) -> Pair<Long, Long>,
    ): List<Map<String, Any>> {
        val date = SimpleDateFormat("yyyy-MM-dd", Locale.US).apply { timeZone = zone }
        val day = Calendar.getInstance(zone, Locale.US).apply {
            timeInMillis = now
        }
        val dayCount = day.get(Calendar.DAY_OF_MONTH)
        day.set(Calendar.DAY_OF_MONTH, 1)
        fun midnight(): Long {
            day.set(Calendar.HOUR_OF_DAY, 0)
            day.set(Calendar.MINUTE, 0)
            day.set(Calendar.SECOND, 0)
            day.set(Calendar.MILLISECOND, 0)
            return day.timeInMillis
        }
        var start = midnight()
        return List(dayCount) { index ->
            val label = date.format(day.time)
            day.add(Calendar.DAY_OF_MONTH, 1)
            val today = index == dayCount - 1
            val end = if (today) now else midnight()
            val (rx, tx) = if (end == start) 0L to 0L else query(start, end)
            check(rx >= 0 && tx >= 0)
            val row = mutableMapOf<String, Any>("date" to label, "rxBytes" to rx, "txBytes" to tx)
            // 零点归入新的一天。图表保留整日数据，仅校准当天补查已扣除部分之后的用量。
            if (calibratedAt != null && calibratedAt >= start &&
                (calibratedAt < end || (today && calibratedAt == now))
            ) {
                val total = Math.addExact(rx, tx)
                row["afterBytes"] = when {
                    calibratedAt == end || total == 0L -> 0L
                    calibratedAt == start -> total
                    else -> {
                        val (down, up) = query(calibratedAt, end)
                        check(down >= 0 && up >= 0)
                        Math.addExact(down, up).coerceAtMost(total)
                    }
                }
            }
            start = end
            row
        }
    }

    fun openSettings(activity: Activity): Boolean {
        val packageUri = Uri.fromParts("package", activity.packageName, null)
        for (target in listOf(packageUri, null)) {
            try {
                activity.startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS).apply { data = target })
                return true
            } catch (_: RuntimeException) {
                // 部分厂商只提供通用的使用情况访问权限列表。
            }
        }
        return false
    }
}
