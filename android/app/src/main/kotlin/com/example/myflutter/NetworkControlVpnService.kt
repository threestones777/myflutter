package com.example.myflutter

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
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
        private const val CHANNEL_ID = "network_control"
        private const val NOTIFICATION_ID = 37
        private var pendingUpdate: Update? = null

        internal var instance: NetworkControlVpnService? = null
            private set

        internal fun update(
            context: Context,
            packages: Set<String>,
            complete: (String?) -> Unit,
        ) {
            if (pendingUpdate != null) {
                complete("busy")
                return
            }

            if (packages.isEmpty() && instance == null) {
                NetworkRules.save(context, emptySet())
                NetworkRules.notifyChanged()
                complete(null)
                return
            }

            pendingUpdate = Update(packages, complete)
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
    }

    private data class Update(val packages: Set<String>, val complete: (String?) -> Unit)

    private val mainHandler = Handler(Looper.getMainLooper())
    private var tunnel: PacketSink? = null
    internal var blockedPackages: Set<String> = emptySet()
        private set

    private val packageChanges = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            val packageName = intent.data?.schemeSpecificPart
            if (packageName !in NetworkRules.supportedPackages ||
                intent.getBooleanExtra(Intent.EXTRA_REPLACING, false)
            ) return
            try {
                applyRules(NetworkRules.savedPackages(context), save = false)
                if (tunnel == null) stopSelf()
            } catch (error: Exception) {
                Log.w(TAG, "Could not refresh rules after the package changed", error)
            }
            NetworkRules.notifyChanged()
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
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val update = pendingUpdate
        pendingUpdate = null
        var failure: String? = null
        try {
            applyRules(
                update?.packages ?: NetworkRules.savedPackages(this),
                save = update != null,
            )
        } catch (error: Exception) {
            Log.w(TAG, "Could not apply network rules", error)
            failure = "apply_failed"
        }
        NetworkRules.notifyChanged()
        update?.complete?.invoke(failure)
        if (tunnel == null) {
            stopSelfResult(startId)
            return START_NOT_STICKY
        }
        return START_STICKY
    }

    private fun applyRules(requested: Set<String>, save: Boolean) {
        if (Build.VERSION.SDK_INT >= 29 && isLockdownEnabled) {
            closeTunnel()
            error("System lockdown blocks traffic outside the VPN.")
        }

        val packages = requested.intersect(NetworkRules.installedPackages(this))
        if (packages.isNotEmpty() && packages != blockedPackages) {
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
            for (packageName in packages) {
                builder.addAllowedApplication(packageName)
            }

            val descriptor = checkNotNull(builder.establish()) { "VPN permission is unavailable." }
            // A successful establish has already moved the VPN routes to the new descriptor.
            try {
                showForegroundNotification()
            } catch (error: RuntimeException) {
                descriptor.close()
                closeTunnel()
                throw error
            }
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
            blockedPackages = packages
            replacement.start()
        } else if (packages.isEmpty()) {
            closeTunnel()
        }

        if (save) NetworkRules.save(this, packages)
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
            getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(CHANNEL_ID, title, NotificationManager.IMPORTANCE_LOW),
            )
            Notification.Builder(this, CHANNEL_ID)
        } else {
            Notification.Builder(this)
        }
        val notification = builder
            .setSmallIcon(android.R.drawable.stat_sys_warning)
            .setContentTitle(title)
            .setContentText(getString(R.string.network_control_notification))
            .setContentIntent(notificationIntent())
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
            NetworkRules.notifyChanged()
            stopSelf()
        }
    }

    override fun onDestroy() {
        unregisterReceiver(packageChanges)
        closeTunnel()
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
