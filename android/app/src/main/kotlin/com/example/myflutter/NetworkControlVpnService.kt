package com.example.myflutter

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.VpnService
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.system.Os
import android.system.OsConstants
import android.system.StructPollfd
import android.util.Log
import java.io.Closeable
import kotlin.concurrent.thread

class NetworkControlVpnService : VpnService() {
    companion object {
        private const val TAG = "NetworkControlVpn"
        private const val CHANNEL_ID = "network_control_v3"
        private val LEGACY_CHANNEL_IDS = arrayOf("network_control", "network_control_v2")
        private const val NOTIFICATION_ID = 37
        private const val EXTRA_RESTORE = "restore"
        private var pendingUpdate: Update? = null

        internal var instance: NetworkControlVpnService? = null
            private set

        internal fun update(
            context: Context,
            rules: NetworkRules.Rules,
            complete: (String?) -> Unit,
        ) {
            if (pendingUpdate != null) {
                complete("busy")
                return
            }

            if (rules.isEmpty && instance == null) {
                NetworkRules.save(context, rules)
                NetworkRules.notifyChanged()
                complete(null)
                return
            }

            pendingUpdate = Update(rules, complete)
            try {
                // This entry point is called from the visible app. Android can
                // also start the service independently for always-on VPN.
                context.startService(Intent(context, NetworkControlVpnService::class.java))
            } catch (error: RuntimeException) {
                Log.w(TAG, "Could not start the VPN service", error)
                pendingUpdate = null
                complete("start_failed")
            }
        }

        internal fun restore(context: Context) {
            if (NetworkRules.rules(context).isEmpty) return
            val consent = try {
                VpnService.prepare(context)
            } catch (error: RuntimeException) {
                Log.w(TAG, "Could not check VPN permission", error)
                return
            }
            if (consent != null) {
                Log.w(TAG, "VPN permission is unavailable for restore")
                return
            }
            try {
                val intent = Intent(context, NetworkControlVpnService::class.java)
                    .putExtra(EXTRA_RESTORE, true)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(intent)
                } else {
                    context.startService(intent)
                }
            } catch (error: RuntimeException) {
                Log.w(TAG, "Could not restore the VPN service", error)
            }
        }
    }

    private data class Update(
        val rules: NetworkRules.Rules,
        val complete: (String?) -> Unit,
    )

    private val mainHandler = Handler(Looper.getMainLooper())
    private var tunnel: PacketSink? = null
    private var transport = NetworkRules.Transport.NONE
    private var watchingNetwork = false

    // Apps currently routed into the VPN allowlist (the effective rules for
    // the active transport, limited to installed apps).
    internal var blockedPackages: Set<String> = emptySet()
        private set

    // The saved rules this service is enforcing; compared against the saved
    // rules to detect interruption.
    internal var appliedWifi: Set<String> = emptySet()
        private set
    internal var appliedMobile: Set<String> = emptySet()
        private set

    private val networkCallback = object : ConnectivityManager.NetworkCallback() {
        override fun onCapabilitiesChanged(network: Network, capabilities: NetworkCapabilities) {
            val next = NetworkRules.transportOf(capabilities) ?: return
            mainHandler.post {
                if (next == transport) return@post
                transport = next
                refreshRules()
            }
        }
    }

    private val packageChanges = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (intent.getBooleanExtra(Intent.EXTRA_REPLACING, false)) return
            refreshRules()
        }
    }

    override fun onCreate() {
        super.onCreate()
        instance = this
        val filter = IntentFilter().apply {
            addAction(Intent.ACTION_PACKAGE_ADDED)
            addAction(Intent.ACTION_PACKAGE_REMOVED)
            addDataScheme("package")
        }
        if (Build.VERSION.SDK_INT >= 33) {
            registerReceiver(packageChanges, filter, RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(packageChanges, filter)
        }
        val manager = getSystemService(ConnectivityManager::class.java)
        if (manager != null) {
            val active = manager.activeNetwork
            transport = NetworkRules.transportOf(
                if (active != null) manager.getNetworkCapabilities(active) else null,
            ) ?: NetworkRules.Transport.NONE
            try {
                manager.registerDefaultNetworkCallback(networkCallback)
                watchingNetwork = true
            } catch (error: RuntimeException) {
                Log.w(TAG, "Could not watch the default network", error)
            }
        }
    }

    private fun refreshRules() {
        val rules = NetworkRules.rules(this)
        try {
            applyRules(rules, save = false)
        } catch (error: Exception) {
            Log.w(TAG, "Could not refresh network rules", error)
        }
        NetworkRules.notifyChanged()
        if (tunnel == null && rules.isEmpty) stopSelf()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val update = pendingUpdate
        pendingUpdate = null
        val rules = update?.rules ?: NetworkRules.rules(this)
        val restore = intent?.getBooleanExtra(EXTRA_RESTORE, false) == true
        if (restore) {
            try {
                showForegroundNotification()
            } catch (error: RuntimeException) {
                Log.w(TAG, "Could not start foreground for restore", error)
                stopSelfResult(startId)
                return START_NOT_STICKY
            }
        }
        var failure: String? = null
        try {
            applyRules(rules, save = update != null)
        } catch (error: Exception) {
            Log.w(TAG, "Could not apply network rules", error)
            failure = "apply_failed"
        }
        NetworkRules.notifyChanged()
        update?.complete?.invoke(failure)
        if (tunnel == null && rules.isEmpty) {
            stopSelfResult(startId)
            return START_NOT_STICKY
        }
        return START_STICKY
    }

    private fun applyRules(rules: NetworkRules.Rules, save: Boolean) {
        if (Build.VERSION.SDK_INT >= 29 && isLockdownEnabled) {
            closeTunnel()
            appliedWifi = emptySet()
            appliedMobile = emptySet()
            error("System lockdown blocks traffic outside the VPN.")
        }

        val effective = NetworkRules.effective(
            rules,
            transport,
            NetworkRules.installedPackages(this),
        )
        if (effective.isEmpty()) {
            closeTunnel()
        } else if (effective != blockedPackages) {
            // An empty Android VPN allowlist would select every app.
            val builder = Builder()
                .setSession(getString(R.string.network_control_session))
                .setConfigureIntent(notificationIntent())
                .addAddress("192.0.2.1", 32)
                .addAddress("2001:db8::1", 128)
                .addRoute("0.0.0.0", 0)
                .addRoute("::", 0)
                .addDnsServer("192.0.2.2")
                .addDnsServer("2001:db8::2")
            for (packageName in effective) {
                builder.addAllowedApplication(packageName)
            }

            val descriptor = checkNotNull(builder.establish()) { "VPN permission is unavailable." }
            // A successful establish has already moved the VPN routes to the new descriptor.
            val replacement = PacketSink(descriptor) { source, error ->
                mainHandler.post {
                    if (tunnel === source) {
                        Log.w(TAG, "The VPN interface stopped reading", error)
                        closeTunnel()
                        NetworkRules.notifyChanged()
                        stopSelf()
                    }
                }
            }
            tunnel?.close()
            tunnel = replacement
            blockedPackages = effective
            replacement.start()
        }

        if (rules.isEmpty) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            try {
                showForegroundNotification()
            } catch (error: RuntimeException) {
                closeTunnel()
                appliedWifi = emptySet()
                appliedMobile = emptySet()
                throw error
            }
        }
        appliedWifi = rules.wifi
        appliedMobile = rules.mobile
        if (save) NetworkRules.save(this, rules)
    }

    private fun notificationIntent(): PendingIntent = PendingIntent.getActivity(
        this,
        0,
        Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    @Suppress("DEPRECATION")
    private fun showForegroundNotification() {
        val title = getString(R.string.network_control_session)
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            val manager = getSystemService(NotificationManager::class.java)
            for (legacyId in LEGACY_CHANNEL_IDS) {
                manager.deleteNotificationChannel(legacyId)
            }
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ID,
                    title,
                    NotificationManager.IMPORTANCE_MIN,
                ).apply { setShowBadge(false) },
            )
            Notification.Builder(this, CHANNEL_ID)
        } else {
            Notification.Builder(this).setPriority(Notification.PRIORITY_MIN)
        }
        val notification = builder
            .setSmallIcon(android.R.drawable.stat_sys_warning)
            .setContentTitle("")
            .setContentIntent(notificationIntent())
            .setCategory(Notification.CATEGORY_SERVICE)
            .setOngoing(true)
            .build()
        startForeground(NOTIFICATION_ID, notification)
    }

    private fun closeTunnel() {
        tunnel?.close()
        tunnel = null
        blockedPackages = emptySet()
        stopForeground(STOP_FOREGROUND_REMOVE)
    }

    override fun onRevoke() {
        mainHandler.post {
            closeTunnel()
            appliedWifi = emptySet()
            appliedMobile = emptySet()
            NetworkRules.notifyChanged()
            stopSelf()
        }
    }

    override fun onDestroy() {
        if (watchingNetwork) {
            runCatching {
                getSystemService(ConnectivityManager::class.java)
                    ?.unregisterNetworkCallback(networkCallback)
            }
            watchingNetwork = false
        }
        unregisterReceiver(packageChanges)
        closeTunnel()
        appliedWifi = emptySet()
        appliedMobile = emptySet()
        if (instance === this) instance = null
        NetworkRules.notifyChanged()
        super.onDestroy()
    }

    private class PacketSink(
        private val descriptor: ParcelFileDescriptor,
        private val onFailure: (PacketSink, Exception) -> Unit,
    ) : Closeable {
        @Volatile private var closed = false

        fun start() {
            thread(name = "NetworkControlPackets") {
                val file = descriptor.fileDescriptor
                val poll = StructPollfd().apply {
                    fd = file
                    events = OsConstants.POLLIN.toShort()
                }
                val pollEvents = arrayOf(poll)
                val packet = ByteArray(65535)
                try {
                    while (!closed) {
                        if (Os.poll(pollEvents, 500) == 0 || closed) continue
                        if (poll.revents.toInt() and OsConstants.POLLIN != 0) {
                            if (Os.read(file, packet, 0, packet.size) <= 0 && !closed) {
                                error("VPN input reached EOF")
                            }
                        } else {
                            error("VPN input is no longer available")
                        }
                    }
                } catch (error: Exception) {
                    if (!closed) onFailure(this, error)
                }
            }
        }

        override fun close() {
            closed = true
            runCatching { descriptor.close() }
        }
    }
}
