package com.example.myflutter

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.VpnService
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private data class Change(val blocked: Set<String>, val result: MethodChannel.Result)

    private var networkChannel: MethodChannel? = null
    private var pendingChange: Change? = null
    private val onNetworkChanged: () -> Unit = {
        networkChannel?.invokeMethod("statusChanged", NetworkRules.status(this))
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
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        NetworkRules.listeners.remove(onNetworkChanged)
        networkChannel?.setMethodCallHandler(null)
        networkChannel = null
        pendingChange = null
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

    private companion object {
        const val VPN_CONSENT = 50
        const val NOTIFICATION_CONSENT = 51
    }
}
