package com.example.myflutter

import android.Manifest
import android.app.role.RoleManager
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.net.VpnService
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.CallLog
import android.provider.ContactsContract
import android.provider.Settings
import android.view.WindowManager
import androidx.annotation.RequiresApi
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec

class MainActivity : FlutterActivity() {
    private data class Change(
        val rules: NetworkRules.Rules,
        val result: MethodChannel.Result,
    )

    private var networkChannel: MethodChannel? = null
    private var pendingChange: Change? = null
    private var callBlockerChannel: MethodChannel? = null
    private var pendingRole: MethodChannel.Result? = null
    private var pendingSmsRole: MethodChannel.Result? = null
    private var phoneSmsChannel: MethodChannel? = null
    private var pendingPhonePermissions: MethodChannel.Result? = null
    private var pendingDialerRole: MethodChannel.Result? = null
    private var pendingDialNumber: String? = null
    private var pendingOpenRoute: Map<String, Any>? = null
    private var contactsChannel: MethodChannel? = null
    private var systemFontsChannel: MethodChannel? = null
    private var notePrivacyChannel: MethodChannel? = null
    private var rideChannel: MethodChannel? = null
    private var securedForNote = false
    private var backupChannel: MethodChannel? = null
    private var pendingBackupWrite: Triple<String, ByteArray, MethodChannel.Result>? = null
    private var pendingContactsPermissions: MethodChannel.Result? = null
    private var pendingContactRoute: Map<String, Any>? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private val onNetworkChanged: () -> Unit = {
        networkChannel?.invokeMethod("statusChanged", NetworkRules.status(this))
    }
    private val onBlockLogChanged: () -> Unit = {
        mainHandler.post {
            callBlockerChannel?.invokeMethod("blockLogChanged", null)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        NetworkControlVpnService.restore(this)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        rideChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "intaroado/ride_shortcuts",
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                if (call.method == "open") {
                    result.success(openRidePage(call.arguments as? String))
                } else {
                    result.notImplemented()
                }
            }
        }
        notePrivacyChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "intaroado/note_privacy",
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                if (call.method == "setPrivate") {
                    setNotePrivacy(call.arguments == true)
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
        }
        networkChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "intaroado/network_control",
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "getStatus" -> result.success(NetworkRules.status(this))
                    "getApps" -> Thread {
                        val apps = NetworkRules.apps(this)
                        mainHandler.post { result.success(apps) }
                    }.start()
                    "setRules" -> requestRules(call.arguments as? Map<*, *>, result)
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
                        val args = call.arguments as? Map<*, *>
                        val missedOnly = args?.get("missedOnly") == true
                        val offset = ((args?.get("offset") as? Number)?.toInt() ?: 0)
                            .coerceAtLeast(0)
                        val limit = ((args?.get("limit") as? Number)?.toInt() ?: 50)
                            .coerceAtLeast(1)
                        Thread {
                            val page = try {
                                PhoneSmsBridge.callLogPage(this, offset, limit, missedOnly)
                            } catch (_: Exception) {
                                null
                            }
                            mainHandler.post {
                                if (page != null) {
                                    result.success(page)
                                } else {
                                    result.error("read_failed", null, null)
                                }
                            }
                        }.start()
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
                    "getContactNames" -> {
                        val numbers = (call.arguments as? List<*>)
                            ?.filterIsInstance<String>()
                            .orEmpty()
                        Thread {
                            val names = try {
                                PhoneSmsBridge.contactNames(this, numbers)
                            } catch (_: Exception) {
                                emptyMap<String, String>()
                            }
                            mainHandler.post { result.success(names) }
                        }.start()
                    }
                    "getConversations" -> {
                        try {
                            val limit = (call.arguments as? Number)?.toInt() ?: 300
                            result.success(PhoneSmsBridge.conversations(this, limit))
                        } catch (_: Exception) {
                            result.error("read_failed", null, null)
                        }
                    }
                    "getDailyMobileUsage" -> Thread {
                        try {
                            val calibratedAt = (call.arguments as? Number)?.toLong()
                            val days = DailyMobileUsage.read(applicationContext, calibratedAt)
                            mainHandler.post { result.success(days) }
                        } catch (_: SecurityException) {
                            mainHandler.post { result.error("permission_denied", null, null) }
                        } catch (_: UnsupportedOperationException) {
                            mainHandler.post { result.error("unsupported", null, null) }
                        } catch (_: Exception) {
                            mainHandler.post { result.error("read_failed", null, null) }
                        }
                    }.start()
                    "openUsageAccessSettings" -> {
                        if (DailyMobileUsage.openSettings(this)) {
                            result.success(null)
                        } else {
                            result.error("settings_unavailable", null, null)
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
                                result.success(PhoneSmsBridge.sendSms(this, address, body))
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
                    "getMessageThreadId" -> {
                        val id = (call.arguments as? Number)?.toLong() ?: -1L
                        result.success(if (id >= 0) PhoneSmsBridge.messageThreadId(this, id) else null)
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
                    "deleteMessage" -> {
                        val id = (call.arguments as? Number)?.toLong() ?: -1L
                        if (id < 0) {
                            result.error("invalid_id", null, null)
                        } else {
                            try {
                                PhoneSmsBridge.deleteMessage(this, id)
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
                    "setThemeColors" -> {
                        val args = call.arguments as? Map<*, *>
                        InCallTheme.save(
                            this,
                            mapOf(
                                "main" to args?.get("main") as? String,
                                "heroEnd" to args?.get("heroEnd") as? String,
                                "onMain" to args?.get("onMain") as? String,
                                "accent" to args?.get("accent") as? String,
                                "onAccent" to args?.get("onAccent") as? String,
                                "danger" to args?.get("danger") as? String,
                                "success" to args?.get("success") as? String,
                                "bg" to args?.get("bg") as? String,
                                "surface" to args?.get("surface") as? String,
                                "text" to args?.get("text") as? String,
                                "textSecondary" to args?.get("textSecondary") as? String,
                            ),
                        )
                        result.success(null)
                    }
                    "takePendingOpen" -> {
                        result.success(pendingOpenRoute)
                        pendingOpenRoute = null
                    }
                    else -> result.notImplemented()
                }
            }
        }
        contactsChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "intaroado/contacts",
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "getState" -> result.success(ContactsBridge.state(this))
                    "requestPermissions" -> requestContactsPermissions(
                        call.arguments as? String,
                        result,
                    )
                    "listContacts" -> Thread {
                        try {
                            val contacts = ContactsBridge.list(this)
                            mainHandler.post { result.success(contacts) }
                        } catch (_: Exception) {
                            mainHandler.post { result.error("read_failed", null, null) }
                        }
                    }.start()
                    "getContact" -> {
                        val id = (call.arguments as? Number)?.toLong() ?: -1L
                        Thread {
                            val contact = try {
                                ContactsBridge.get(this, id)
                            } catch (_: Exception) {
                                null
                            }
                            mainHandler.post { result.success(contact) }
                        }.start()
                    }
                    "saveContact" -> {
                        val args = call.arguments as? Map<*, *>
                        val id = (args?.get("id") as? Number)?.toLong()
                        val name = (args?.get("name") as? String).orEmpty()
                        val phones = (args?.get("phones") as? List<*>)
                            ?.filterIsInstance<String>()
                            .orEmpty()
                        Thread {
                            try {
                                val contact = ContactsBridge.save(this, id, name, phones)
                                mainHandler.post { result.success(contact) }
                            } catch (_: Exception) {
                                mainHandler.post {
                                    result.error("save_failed", null, null)
                                }
                            }
                        }.start()
                    }
                    "deleteContact" -> {
                        val id = (call.arguments as? Number)?.toLong() ?: -1L
                        if (id <= 0) {
                            result.error("invalid_id", null, null)
                        } else {
                            Thread {
                                try {
                                    ContactsBridge.delete(this, id)
                                    mainHandler.post { result.success(null) }
                                } catch (_: Exception) {
                                    mainHandler.post {
                                        result.error("delete_failed", null, null)
                                    }
                                }
                            }.start()
                        }
                    }
                    "takePendingOpen" -> {
                        result.success(pendingContactRoute)
                        pendingContactRoute = null
                    }
                    else -> result.notImplemented()
                }
            }
        }
        val readerFonts = ReaderFontStore(applicationContext)
        systemFontsChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "intaroado/system_fonts",
            StandardMethodCodec.INSTANCE,
            flutterEngine.dartExecutor.binaryMessenger.makeBackgroundTaskQueue(),
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "currentFont" -> result.success(SystemFontsBridge.currentFont(cacheDir))
                        "listFonts" -> result.success(readerFonts.list())
                        "importFont" -> {
                            val uri = Uri.parse(requireNotNull(call.argument<String>("uri")))
                            val name = requireNotNull(call.argument<String>("name"))
                            result.success(readerFonts.importFont(uri, name))
                        }
                        else -> result.notImplemented()
                    }
                } catch (_: Exception) {
                    result.error("font_unavailable", null, null)
                }
            }
        }
        backupChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "intaroado/backup",
            StandardMethodCodec.INSTANCE,
            flutterEngine.dartExecutor.binaryMessenger.makeBackgroundTaskQueue(),
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "listBackups" -> {
                        try {
                            result.success(BackupBridge.list(this))
                        } catch (error: Exception) {
                            result.error("backup_list_failed", error.message, null)
                        }
                    }
                    "writeBackup" -> {
                        val args = call.arguments as? Map<*, *>
                        val name = args?.get("name") as? String
                        val bytes = args?.get("bytes") as? ByteArray
                        if (name == null || bytes == null ||
                            !BackupBridge.backupNamePattern.matches(name)
                        ) {
                            result.error("invalid_backup", null, null)
                        } else if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q &&
                            !BackupBridge.hasPermission(this, write = true)
                        ) {
                            mainHandler.post {
                                if (pendingBackupWrite != null || isFinishing || isDestroyed) {
                                    result.error("backup_unavailable", null, null)
                                    return@post
                                }
                                pendingBackupWrite = Triple(name, bytes, result)
                                requestPermissions(
                                    arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE),
                                    BACKUP_STORAGE_CONSENT,
                                )
                            }
                        } else {
                            completeBackupWrite(name, bytes, result)
                        }
                    }
                    "getCloudPassword", "getBackupPassword",
                    "setCloudPassword", "setBackupPassword",
                    "clearCloudPassword", "clearBackupPassword" -> {
                        val slot = if (call.method.endsWith("BackupPassword")) {
                            BackupBridge.PasswordSlot.BACKUP
                        } else {
                            BackupBridge.PasswordSlot.CLOUD
                        }
                        val password = (call.arguments as? Map<*, *>)?.get("password") as? String
                        try {
                            when {
                                call.method.startsWith("get") -> result.success(slot.read(this))
                                call.method.startsWith("clear") -> {
                                    slot.clear(this)
                                    result.success(null)
                                }
                                password.isNullOrEmpty() -> result.error("invalid_password", null, null)
                                else -> {
                                    slot.save(this, password)
                                    result.success(null)
                                }
                            }
                        } catch (_: Exception) {
                            // 换机、重装或本机密钥失效时，回退为手动输入密码。
                            if (call.method.startsWith("get")) {
                                result.success(null)
                            } else {
                                result.error("keystore_error", null, null)
                            }
                        }
                    }
                    "readBackup" -> {
                        val name = (call.arguments as? Map<*, *>)?.get("name") as? String
                        if (name == null || !BackupBridge.backupNamePattern.matches(name)) {
                            result.error("invalid_backup", null, null)
                        } else {
                            try {
                                result.success(BackupBridge.read(this, name))
                            } catch (error: Exception) {
                                result.error("backup_read_failed", error.message, null)
                            }
                        }
                    }
                    "deleteBackup" -> {
                        val name = (call.arguments as? Map<*, *>)?.get("name") as? String
                        if (name == null || !BackupBridge.backupNamePattern.matches(name)) {
                            result.error("invalid_backup", null, null)
                        } else {
                            try {
                                result.success(BackupBridge.delete(this, name))
                            } catch (error: Exception) {
                                result.error("backup_delete_failed", error.message, null)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        }
        pendingDialNumber = extractDialNumber(intent)
        pendingOpenRoute = extractOpenRoute(intent)
        pendingContactRoute = extractContactRoute(intent)
        if (pendingDialNumber != null ||
            pendingOpenRoute != null ||
            pendingContactRoute != null
        ) {
            // Clear the launch data so a configuration change cannot replay it.
            setIntent(Intent(this, MainActivity::class.java))
        }
    }

    private fun extractDialNumber(intent: Intent?): String? {
        if (intent?.action != Intent.ACTION_DIAL) return null
        val raw = intent.data?.schemeSpecificPart?.substringBefore('?')?.trim().orEmpty()
        return raw.ifEmpty { null }
    }

    private fun extractOpenRoute(intent: Intent?): Map<String, Any>? {
        if (intent == null) return null
        if (intent.action == Intent.ACTION_VIEW &&
            (intent.type == CALLS_MIME_TYPE || intent.data == CallLog.Calls.CONTENT_URI)
        ) {
            return mapOf("kind" to "calls")
        }
        return when (intent.getStringExtra(SmsNotifications.EXTRA_OPEN)) {
            SmsNotifications.OPEN_CALLS -> mapOf("kind" to "calls")
            SmsNotifications.OPEN_SMS -> {
                val route = mutableMapOf<String, Any>("kind" to "sms")
                val address = intent.getStringExtra(SmsNotifications.EXTRA_ADDRESS)
                if (!address.isNullOrEmpty()) {
                    route["address"] = address
                    val threadId = intent.getLongExtra(SmsNotifications.EXTRA_THREAD_ID, -1L)
                    if (threadId >= 0) route["threadId"] = threadId
                }
                route
            }
            else -> null
        }
    }

    private fun insertContactRoute(intent: Intent): Map<String, Any> {
        val route = mutableMapOf<String, Any>("kind" to "insert")
        val name = intent.getStringExtra(ContactsContract.Intents.Insert.NAME)?.trim()
        if (!name.isNullOrEmpty()) route["name"] = name
        val phone = intent.getStringExtra(ContactsContract.Intents.Insert.PHONE)?.trim()
        if (!phone.isNullOrEmpty()) route["phone"] = phone
        return route
    }

    private fun extractContactRoute(intent: Intent?): Map<String, Any>? {
        if (intent == null) return null
        val action = intent.action ?: return null
        val type = intent.type
        val data = intent.data
        val isItem = type == CONTACT_MIME_ITEM || type == PERSON_MIME_ITEM
        val isDir = type == CONTACTS_MIME_DIR
        val path = if (data?.scheme == "content") data?.path.orEmpty() else ""
        when (action) {
            Intent.ACTION_VIEW -> {
                if (isDir) return mapOf("kind" to "contacts")
                val looksLikeContact = path.contains("/contacts/") || path.contains("/people/")
                if (isItem || looksLikeContact) {
                    val id = ContactsBridge.contactIdForUri(this, data)
                    return if (id != null) {
                        mapOf("kind" to "contact", "id" to id)
                    } else {
                        mapOf("kind" to "contacts")
                    }
                }
                if (path.endsWith("/contacts") || path.endsWith("/people")) {
                    return mapOf("kind" to "contacts")
                }
                return null
            }
            Intent.ACTION_EDIT -> {
                if (isItem || (type == null && path.contains("/contacts/"))) {
                    val id = ContactsBridge.contactIdForUri(this, data)
                    if (id != null) return mapOf("kind" to "edit", "id" to id)
                }
                return null
            }
            Intent.ACTION_INSERT -> {
                if (isDir) return insertContactRoute(intent)
                return null
            }
            Intent.ACTION_INSERT_OR_EDIT -> {
                if (isItem) return insertContactRoute(intent)
                return null
            }
            else -> return null
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val number = extractDialNumber(intent)
        if (number != null) {
            val channel = phoneSmsChannel
            if (channel != null) {
                channel.invokeMethod("dialIntent", number)
            } else {
                pendingDialNumber = number
            }
            return
        }
        val route = extractOpenRoute(intent)
        if (route != null) {
            val channel = phoneSmsChannel
            if (channel != null) {
                channel.invokeMethod("openIntent", route)
            } else {
                pendingOpenRoute = route
            }
            return
        }
        val contactRoute = extractContactRoute(intent) ?: return
        val channel = contactsChannel
        if (channel != null) {
            channel.invokeMethod("contactIntent", contactRoute)
        } else {
            pendingContactRoute = contactRoute
        }
    }

    private fun setNotePrivacy(enabled: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            setRecentsScreenshotEnabled(!enabled)
        } else {
            // Older versions don't offer a separate switch for the task preview.
            val flag = WindowManager.LayoutParams.FLAG_SECURE
            if (enabled && window.attributes.flags and flag == 0) {
                window.addFlags(flag)
                securedForNote = true
            } else if (!enabled && securedForNote) {
                window.clearFlags(flag)
                securedForNote = false
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        rideChannel?.setMethodCallHandler(null)
        rideChannel = null
        notePrivacyChannel?.setMethodCallHandler(null)
        notePrivacyChannel = null
        setNotePrivacy(false)
        NetworkRules.listeners.remove(onNetworkChanged)
        CallBlockerStore.listeners.remove(onBlockLogChanged)
        networkChannel?.setMethodCallHandler(null)
        networkChannel = null
        callBlockerChannel?.setMethodCallHandler(null)
        callBlockerChannel = null
        phoneSmsChannel?.setMethodCallHandler(null)
        phoneSmsChannel = null
        contactsChannel?.setMethodCallHandler(null)
        contactsChannel = null
        systemFontsChannel?.setMethodCallHandler(null)
        systemFontsChannel = null
        backupChannel?.setMethodCallHandler(null)
        backupChannel = null
        pendingBackupWrite = null
        pendingChange = null
        pendingRole = null
        pendingSmsRole = null
        pendingPhonePermissions = null
        pendingDialerRole = null
        pendingContactsPermissions = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun openRidePage(link: String?): Boolean {
        val uri = Uri.parse(link ?: return false)
        // 绑定目标应用，避免同协议的其他应用接管，也不回退到应用首页。
        val target = when (uri.scheme to uri.host) {
            "imeituan" to "www.meituan.com" -> "com.sankuai.meituan"
            "hellobike" to "hellobike.com" -> "com.jingyao.easybike"
            else -> return false
        }
        return try {
            startActivity(Intent(Intent.ACTION_VIEW, uri).setPackage(target))
            true
        } catch (_: ActivityNotFoundException) {
            false
        } catch (_: SecurityException) {
            false
        }
    }

    @Suppress("DEPRECATION")
    private fun requestRules(arguments: Map<*, *>?, result: MethodChannel.Result) {
        val installed = NetworkRules.installedPackages(this)
        val wifi = arguments?.get("blockedWifi") as? List<*>
        val mobile = arguments?.get("blockedMobile") as? List<*>
        if (wifi == null || mobile == null ||
            wifi.any { it !is String || it !in installed } ||
            mobile.any { it !is String || it !in installed }
        ) {
            result.error("invalid_apps", null, null)
            return
        }
        if (pendingChange != null) {
            result.error("busy", null, null)
            return
        }
        val rules = NetworkRules.Rules(
            wifi = wifi.filterIsInstance<String>().toSet(),
            mobile = mobile.filterIsInstance<String>().toSet(),
        )
        pendingChange = Change(rules, result)
        try {
            val consent = if (!rules.isEmpty) VpnService.prepare(this) else null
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
        if (!change.rules.isEmpty &&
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
        if (requestCode == CONTACTS_PERMISSIONS_CONSENT) {
            val pending = pendingContactsPermissions
            pendingContactsPermissions = null
            pending?.success(ContactsBridge.state(this))
        }
        if (requestCode == BACKUP_STORAGE_CONSENT) {
            val pending = pendingBackupWrite
            pendingBackupWrite = null
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            if (pending == null) return
            if (granted) {
                Thread {
                    completeBackupWrite(pending.first, pending.second, pending.third)
                }.start()
            } else {
                pending.third.error("permission_denied", null, null)
            }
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

    private fun completeBackupWrite(
        name: String,
        bytes: ByteArray,
        result: MethodChannel.Result,
    ) {
        try {
            result.success(BackupBridge.write(this, name, bytes))
        } catch (_: BackupBridge.BackupAlreadyExists) {
            result.error("backup_exists", null, null)
        } catch (error: Exception) {
            result.error("backup_write_failed", error.message, null)
        }
    }

    private fun applyChange() {
        val change = pendingChange ?: return
        NetworkControlVpnService.update(this, change.rules, ::finishChange)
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

    private fun requestContactsPermissions(kind: String?, result: MethodChannel.Result) {
        val permissions = when (kind) {
            "read" -> arrayOf(Manifest.permission.READ_CONTACTS)
            "write" -> arrayOf(Manifest.permission.WRITE_CONTACTS)
            else -> {
                result.error("invalid_kind", null, null)
                return
            }
        }
        val missing = permissions.filter {
            checkSelfPermission(it) != PackageManager.PERMISSION_GRANTED
        }
        if (missing.isEmpty()) {
            result.success(ContactsBridge.state(this))
            return
        }
        if (pendingContactsPermissions != null) {
            result.error("busy", null, null)
            return
        }
        pendingContactsPermissions = result
        requestPermissions(missing.toTypedArray(), CONTACTS_PERMISSIONS_CONSENT)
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
            "contacts" -> arrayOf(Manifest.permission.READ_CONTACTS)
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
        const val CONTACTS_PERMISSIONS_CONSENT = 58
        const val BACKUP_STORAGE_CONSENT = 59
        const val CALLS_MIME_TYPE = "vnd.android.cursor.dir/calls"
        const val CONTACTS_MIME_DIR = "vnd.android.cursor.dir/contact"
        const val CONTACT_MIME_ITEM = "vnd.android.cursor.item/contact"
        const val PERSON_MIME_ITEM = "vnd.android.cursor.item/person"

        val SMS_PERMISSIONS = arrayOf(
            Manifest.permission.RECEIVE_SMS,
            Manifest.permission.READ_SMS,
            Manifest.permission.SEND_SMS,
        )
    }
}
