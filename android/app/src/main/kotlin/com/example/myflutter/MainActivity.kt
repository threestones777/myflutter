package com.example.myflutter

import android.Manifest
import android.app.role.RoleManager
import android.content.Intent
import android.content.pm.PackageManager
import android.net.VpnService
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.annotation.RequiresApi
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private data class Change(val blocked: Set<String>, val result: MethodChannel.Result)

    private var networkChannel: MethodChannel? = null
    private var pendingChange: Change? = null
    private var callBlockerChannel: MethodChannel? = null
    private var pendingRole: MethodChannel.Result? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private val onNetworkChanged: () -> Unit = {
        networkChannel?.invokeMethod("statusChanged", NetworkRules.status(this))
    }
    private val onBlockLogChanged: () -> Unit = {
        mainHandler.post {
            callBlockerChannel?.invokeMethod("blockLogChanged", null)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        networkChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "intaroado/network_control",
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "getStatus" -> result.success(NetworkRules.status(this))
                    "setBlockedApps" -> requestRules(call.arguments as? List<*>, result)
                    "openVpnSettings" -> {
                        try {
                            startActivity(Intent(Settings.ACTION_VPN_SETTINGS))
                            result.success(null)
                        } catch (_: RuntimeException) {
                            result.error("settings_unavailable", null, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        }
        NetworkRules.listeners.add(onNetworkChanged)
        callBlockerChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "intaroado/call_blocker",
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "getState" -> result.success(callBlockerState())
                    "getCities" -> {
                        try {
                            result.success(callBlockerCatalog())
                        } catch (_: Exception) {
                            result.error("catalog_unavailable", null, null)
                        }
                    }
                    "requestRole" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                        requestScreeningRole(result)
                    } else {
                        result.error("unsupported", null, null)
                    }
                    "setEnabled" -> setScreeningEnabled(
                        call.arguments as? Boolean ?: false,
                        result,
                    )
                    "saveRules" -> {
                        try {
                            CallBlockerStore.saveRules(this, call.arguments as? Map<*, *>)
                            result.success(callBlockerState())
                        } catch (_: Exception) {
                            result.error("save_failed", null, null)
                        }
                    }
                    "clearBlockLog" -> {
                        CallBlockerStore.clearLog(this)
                        result.success(callBlockerState())
                    }
                    "openDefaultAppsSettings" -> openDefaultAppsSettings(result)
                    else -> result.notImplemented()
                }
            }
        }
        CallBlockerStore.listeners.add(onBlockLogChanged)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        NetworkRules.listeners.remove(onNetworkChanged)
        CallBlockerStore.listeners.remove(onBlockLogChanged)
        networkChannel?.setMethodCallHandler(null)
        networkChannel = null
        callBlockerChannel?.setMethodCallHandler(null)
        callBlockerChannel = null
        pendingChange = null
        pendingRole = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    @Suppress("DEPRECATION")
    private fun requestRules(arguments: List<*>?, result: MethodChannel.Result) {
        if (arguments == null ||
            arguments.any { it !is String || it !in NetworkRules.supportedPackages }
        ) {
            result.error("invalid_apps", null, null)
            return
        }
        if (pendingChange != null) {
            result.error("busy", null, null)
            return
        }
        val blocked = arguments.filterIsInstance<String>().toSet()
            .intersect(NetworkRules.installedPackages(this))
        pendingChange = Change(blocked, result)
        try {
            val consent = if (blocked.isNotEmpty()) VpnService.prepare(this) else null
            if (consent != null) {
                startActivityForResult(consent, VPN_CONSENT)
            } else {
                askForNotificationsAndApply()
            }
        } catch (_: RuntimeException) {
            finishChange("permission_denied")
        }
    }

    @Deprecated("Callback for the Android VPN consent activity")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == VPN_CONSENT) {
            if (resultCode == RESULT_OK) {
                askForNotificationsAndApply()
            } else {
                finishChange("permission_denied")
            }
        }
        if (requestCode == ROLE_CONSENT) {
            val pending = pendingRole
            pendingRole = null
            val granted = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
                screeningRoleHeld()
            pending?.success(granted)
        }
    }

    private fun askForNotificationsAndApply() {
        val change = pendingChange ?: return
        if (change.blocked.isNotEmpty() &&
            Build.VERSION.SDK_INT >= 33 &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED &&
            NetworkRules.shouldAskForNotifications(this)
        ) {
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), NOTIFICATION_CONSENT)
        } else {
            applyChange()
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == NOTIFICATION_CONSENT) applyChange()
    }

    private fun applyChange() {
        val change = pendingChange ?: return
        NetworkControlVpnService.update(this, change.blocked, ::finishChange)
    }

    private fun finishChange(error: String?) {
        val change = pendingChange ?: return
        pendingChange = null
        if (error == null) {
            change.result.success(NetworkRules.status(this))
        } else {
            change.result.error(error, null, null)
        }
    }

    private fun callBlockerState(): Map<String, Any> {
        val supported = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q
        val roleHeld = if (supported) screeningRoleHeld() else false
        return CallBlockerStore.state(this, supported, roleHeld)
    }

    private fun callBlockerCatalog(): Map<String, Any> {
        val catalog = PhoneNumberDb.catalog(this)
        return mapOf(
            "version" to catalog.version,
            "updated" to catalog.updated,
            "source" to catalog.source,
            "license" to catalog.license,
            "cities" to catalog.cities.map { city ->
                mapOf(
                    "id" to city.id,
                    "province" to city.province,
                    "city" to city.city,
                    "areaCodes" to city.areaCodes,
                )
            },
        )
    }

    private fun setScreeningEnabled(enabled: Boolean, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            result.error("unsupported", null, null)
            return
        }
        if (enabled && !screeningRoleHeld()) {
            result.error("role_required", null, null)
            return
        }
        CallBlockerStore.setEnabled(this, enabled)
        result.success(callBlockerState())
    }

    @RequiresApi(Build.VERSION_CODES.Q)
    private fun requestScreeningRole(result: MethodChannel.Result) {
        val roleManager = getSystemService(RoleManager::class.java)
        if (roleManager == null ||
            !roleManager.isRoleAvailable(RoleManager.ROLE_CALL_SCREENING)
        ) {
            result.error("role_unavailable", null, null)
            return
        }
        if (roleManager.isRoleHeld(RoleManager.ROLE_CALL_SCREENING)) {
            result.success(true)
            return
        }
        if (pendingRole != null) {
            result.error("busy", null, null)
            return
        }
        pendingRole = result
        try {
            startActivityForResult(
                roleManager.createRequestRoleIntent(RoleManager.ROLE_CALL_SCREENING),
                ROLE_CONSENT,
            )
        } catch (_: RuntimeException) {
            pendingRole = null
            result.error("role_unavailable", null, null)
        }
    }

    @RequiresApi(Build.VERSION_CODES.Q)
    private fun screeningRoleHeld(): Boolean {
        val roleManager = getSystemService(RoleManager::class.java) ?: return false
        return roleManager.isRoleHeld(RoleManager.ROLE_CALL_SCREENING)
    }

    private fun openDefaultAppsSettings(result: MethodChannel.Result) {
        try {
            startActivity(Intent(Settings.ACTION_MANAGE_DEFAULT_APPS_SETTINGS))
            result.success(null)
        } catch (_: RuntimeException) {
            try {
                startActivity(Intent(Settings.ACTION_SETTINGS))
                result.success(null)
            } catch (_: RuntimeException) {
                result.error("settings_unavailable", null, null)
            }
        }
    }

    private companion object {
        const val VPN_CONSENT = 50
        const val NOTIFICATION_CONSENT = 51
        const val ROLE_CONSENT = 52
    }
}
