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
    private var pendingSmsRole: MethodChannel.Result? = null
    private var phoneSmsChannel: MethodChannel? = null
    private var pendingPhonePermissions: MethodChannel.Result? = null
    private var pendingDialerRole: MethodChannel.Result? = null
    private var pendingDialNumber: String? = null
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
                    "requestSmsRole" -> requestSmsRole(result)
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
                        CallBlockerStore.clearLog(this, call.arguments as? String)
                        result.success(callBlockerState())
                    }
                    "openDefaultAppsSettings" -> openDefaultAppsSettings(result)
                    else -> result.notImplemented()
                }
            }
        }
        CallBlockerStore.listeners.add(onBlockLogChanged)
        phoneSmsChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "intaroado/phone_sms",
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "getState" -> result.success(PhoneSmsBridge.state(this))
                    "requestPermissions" -> requestPhonePermissions(
                        call.arguments as? String,
                        result,
                    )
                    "requestPhoneRole" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                        requestDialerRole(result)
                    } else {
                        result.error("unsupported", null, null)
                    }
                    "requestSmsRole" -> requestSmsRole(result)
                    "getCallLog" -> {
                        try {
                            val limit = (call.arguments as? Number)?.toInt() ?: 200
                            result.success(PhoneSmsBridge.callLog(this, limit))
                        } catch (_: Exception) {
                            result.error("read_failed", null, null)
                        }
                    }
                    "getPhoneAttributions" -> {
                        val numbers = (call.arguments as? List<*>)
                            ?.filterIsInstance<String>()
                            .orEmpty()
                        try {
                            result.success(PhoneSmsBridge.attributions(this, numbers))
                        } catch (_: Exception) {
                            result.success(emptyMap<String, Any>())
                        }
                    }
                    "getConversations" -> {
                        try {
                            val limit = (call.arguments as? Number)?.toInt() ?: 300
                            result.success(PhoneSmsBridge.conversations(this, limit))
                        } catch (_: Exception) {
                            result.error("read_failed", null, null)
                        }
                    }
                    "getThread" -> {
                        try {
                            val args = call.arguments as? Map<*, *>
                            val threadId = (args?.get("threadId") as? Number)?.toLong() ?: -1L
                            val limit = (args?.get("limit") as? Number)?.toInt() ?: 500
                            result.success(PhoneSmsBridge.thread(this, threadId, limit))
                        } catch (_: Exception) {
                            result.error("read_failed", null, null)
                        }
                    }
                    "markThreadRead" -> {
                        try {
                            val threadId = (call.arguments as? Number)?.toLong() ?: -1L
                            if (threadId >= 0) PhoneSmsBridge.markThreadRead(this, threadId)
                            result.success(null)
                        } catch (_: Exception) {
                            result.error("write_failed", null, null)
                        }
                    }
                    "sendSms" -> {
                        val args = call.arguments as? Map<*, *>
                        val address = (args?.get("address") as? String)?.trim().orEmpty()
                        val body = args?.get("body") as? String ?: ""
                        if (address.isEmpty() || body.isEmpty()) {
                            result.error("invalid_message", null, null)
                        } else {
                            try {
                                PhoneSmsBridge.sendSms(this, address, body)
                                result.success(null)
                            } catch (_: Exception) {
                                result.error("send_failed", null, null)
                            }
                        }
                    }
                    "dial" -> {
                        val number = (call.arguments as? String)?.trim().orEmpty()
                        if (number.isEmpty()) {
                            result.error("invalid_number", null, null)
                        } else {
                            try {
                                result.success(PhoneSmsBridge.dial(this, number))
                            } catch (_: Exception) {
                                result.error("dial_failed", null, null)
                            }
                        }
                    }
                    "deleteCallLogEntry" -> {
                        val id = (call.arguments as? Number)?.toLong() ?: -1L
                        if (id < 0) {
                            result.error("invalid_id", null, null)
                        } else {
                            try {
                                PhoneSmsBridge.deleteCallLogEntry(this, id)
                                result.success(null)
                            } catch (_: Exception) {
                                result.error("delete_failed", null, null)
                            }
                        }
                    }
                    "deleteConversation" -> {
                        val threadId = (call.arguments as? Number)?.toLong() ?: -1L
                        if (threadId < 0) {
                            result.error("invalid_id", null, null)
                        } else {
                            try {
                                PhoneSmsBridge.deleteConversation(this, threadId)
                                result.success(null)
                            } catch (_: Exception) {
                                result.error("delete_failed", null, null)
                            }
                        }
                    }
                    "takePendingDialNumber" -> {
                        result.success(pendingDialNumber)
                        pendingDialNumber = null
                    }
                    else -> result.notImplemented()
                }
            }
        }
        pendingDialNumber = extractDialNumber(intent)
        if (pendingDialNumber != null) {
            // Clear the dial data so a configuration change cannot replay it.
            setIntent(Intent(this, MainActivity::class.java))
        }
    }

    private fun extractDialNumber(intent: Intent?): String? {
        if (intent?.action != Intent.ACTION_DIAL) return null
        val raw = intent.data?.schemeSpecificPart?.substringBefore('?')?.trim().orEmpty()
        return raw.ifEmpty { null }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val number = extractDialNumber(intent) ?: return
        val channel = phoneSmsChannel
        if (channel != null) {
            channel.invokeMethod("dialIntent", number)
        } else {
            pendingDialNumber = number
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        NetworkRules.listeners.remove(onNetworkChanged)
        CallBlockerStore.listeners.remove(onBlockLogChanged)
        networkChannel?.setMethodCallHandler(null)
        networkChannel = null
        callBlockerChannel?.setMethodCallHandler(null)
        callBlockerChannel = null
        phoneSmsChannel?.setMethodCallHandler(null)
        phoneSmsChannel = null
        pendingChange = null
        pendingRole = null
        pendingSmsRole = null
        pendingPhonePermissions = null
        pendingDialerRole = null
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
        if (requestCode == SMS_ROLE_CONSENT) {
            val pending = pendingSmsRole
            pendingSmsRole = null
            val granted = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
                smsRoleHeld()
            if (granted) askForSmsNotificationPermission()
            pending?.success(granted)
        }
        if (requestCode == DIALER_ROLE_CONSENT) {
            val pending = pendingDialerRole
            pendingDialerRole = null
            val granted = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
                dialerRoleHeld()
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
        if (requestCode == PHONE_PERMISSIONS_CONSENT) {
            val pending = pendingPhonePermissions
            pendingPhonePermissions = null
            pending?.success(PhoneSmsBridge.state(this))
        }
        if (requestCode == SMS_PERMISSIONS_CONSENT) {
            val granted = permissions.indices.all {
                grantResults[it] == PackageManager.PERMISSION_GRANTED
            }
            if (granted) {
                launchSmsRoleIntent()
            } else {
                val pending = pendingSmsRole
                pendingSmsRole = null
                pending?.error("permission_denied", null, null)
            }
        }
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
        val smsDefault = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q && smsRoleHeld()
        return CallBlockerStore.state(this, supported, roleHeld, smsDefault)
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

    private fun requestSmsRole(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            result.error("unsupported", null, null)
            return
        }
        val roleManager = getSystemService(RoleManager::class.java)
        if (roleManager == null || !roleManager.isRoleAvailable(RoleManager.ROLE_SMS)) {
            result.error("role_unavailable", null, null)
            return
        }
        if (roleManager.isRoleHeld(RoleManager.ROLE_SMS)) {
            result.success(true)
            return
        }
        if (pendingSmsRole != null) {
            result.error("busy", null, null)
            return
        }
        pendingSmsRole = result
        val missing = SMS_PERMISSIONS.filter {
            checkSelfPermission(it) != PackageManager.PERMISSION_GRANTED
        }
        if (missing.isNotEmpty()) {
            requestPermissions(missing.toTypedArray(), SMS_PERMISSIONS_CONSENT)
        } else {
            launchSmsRoleIntent()
        }
    }

    @RequiresApi(Build.VERSION_CODES.Q)
    private fun launchSmsRoleIntent() {
        val pending = pendingSmsRole
        if (pending == null) return
        val roleManager = getSystemService(RoleManager::class.java)
        if (roleManager == null) {
            pendingSmsRole = null
            pending.error("role_unavailable", null, null)
            return
        }
        try {
            startActivityForResult(
                roleManager.createRequestRoleIntent(RoleManager.ROLE_SMS),
                SMS_ROLE_CONSENT,
            )
        } catch (_: RuntimeException) {
            pendingSmsRole = null
            pending.error("role_unavailable", null, null)
        }
    }

    @RequiresApi(Build.VERSION_CODES.Q)
    private fun smsRoleHeld(): Boolean {
        val roleManager = getSystemService(RoleManager::class.java) ?: return false
        return roleManager.isRoleHeld(RoleManager.ROLE_SMS)
    }

    @RequiresApi(Build.VERSION_CODES.Q)
    private fun requestDialerRole(result: MethodChannel.Result) {
        val roleManager = getSystemService(RoleManager::class.java)
        if (roleManager == null ||
            !roleManager.isRoleAvailable(RoleManager.ROLE_DIALER)
        ) {
            result.error("role_unavailable", null, null)
            return
        }
        if (roleManager.isRoleHeld(RoleManager.ROLE_DIALER)) {
            result.success(true)
            return
        }
        if (pendingDialerRole != null) {
            result.error("busy", null, null)
            return
        }
        pendingDialerRole = result
        try {
            startActivityForResult(
                roleManager.createRequestRoleIntent(RoleManager.ROLE_DIALER),
                DIALER_ROLE_CONSENT,
            )
        } catch (_: RuntimeException) {
            pendingDialerRole = null
            result.error("role_unavailable", null, null)
        }
    }

    @RequiresApi(Build.VERSION_CODES.Q)
    private fun dialerRoleHeld(): Boolean {
        val roleManager = getSystemService(RoleManager::class.java) ?: return false
        return roleManager.isRoleHeld(RoleManager.ROLE_DIALER)
    }

    private fun requestPhonePermissions(kind: String?, result: MethodChannel.Result) {
        val permissions = when (kind) {
            "call" -> arrayOf(Manifest.permission.CALL_PHONE)
            "callLog" -> arrayOf(Manifest.permission.READ_CALL_LOG)
            "callLogWrite" -> arrayOf(Manifest.permission.WRITE_CALL_LOG)
            "sms" -> arrayOf(
                Manifest.permission.READ_SMS,
                Manifest.permission.SEND_SMS,
            )
            else -> {
                result.error("invalid_kind", null, null)
                return
            }
        }
        val missing = permissions.filter {
            checkSelfPermission(it) != PackageManager.PERMISSION_GRANTED
        }
        if (missing.isEmpty()) {
            result.success(PhoneSmsBridge.state(this))
            return
        }
        if (pendingPhonePermissions != null) {
            result.error("busy", null, null)
            return
        }
        pendingPhonePermissions = result
        requestPermissions(missing.toTypedArray(), PHONE_PERMISSIONS_CONSENT)
    }

    private fun askForSmsNotificationPermission() {
        if (Build.VERSION.SDK_INT >= 33 &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            requestPermissions(
                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                SMS_NOTIFICATION_CONSENT,
            )
        }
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
        const val SMS_PERMISSIONS_CONSENT = 53
        const val SMS_ROLE_CONSENT = 54
        const val SMS_NOTIFICATION_CONSENT = 55
        const val DIALER_ROLE_CONSENT = 56
        const val PHONE_PERMISSIONS_CONSENT = 57

        val SMS_PERMISSIONS = arrayOf(
            Manifest.permission.RECEIVE_SMS,
            Manifest.permission.READ_SMS,
            Manifest.permission.SEND_SMS,
        )
    }
}
