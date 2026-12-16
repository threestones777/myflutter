package com.example.myflutter

import android.content.Context
import android.os.Build
import android.telecom.Call
import android.telecom.CallScreeningService
import android.util.Log
import androidx.annotation.RequiresApi
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledExecutorService
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean

class CallBlockerScreeningService : CallScreeningService() {
    override fun onCreate() {
        super.onCreate()
        val config = CallBlockerStore.config(applicationContext)
        if (config.citiesMobile.isNotEmpty() || config.citiesLandline.isNotEmpty()) {
            worker.execute {
                try {
                    PhoneNumberDb.warmUp(applicationContext)
                } catch (_: Exception) {
                    // The call still rings if the database cannot be read.
                }
            }
        }
    }

    override fun onScreenCall(callDetails: Call.Details) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            respond(callDetails, block = false)
            return
        }
        screenIncomingCall(callDetails)
    }

    @RequiresApi(Build.VERSION_CODES.Q)
    private fun screenIncomingCall(callDetails: Call.Details) {
        if (callDetails.callDirection != Call.Details.DIRECTION_INCOMING) {
            respond(callDetails, block = false)
            return
        }
        val handle = callDetails.handle
        if (handle == null) {
            respond(callDetails, block = false)
            return
        }
        val number = PhoneNumberNormalizer.normalizeIncoming(handle.schemeSpecificPart)
        if (number == null) {
            respond(callDetails, block = false)
            return
        }

        val responded = AtomicBoolean(false)
        val timeout = scheduler.schedule(
            {
                if (responded.compareAndSet(false, true)) {
                    respond(callDetails, block = false)
                }
            },
            DECISION_TIMEOUT_SECONDS,
            TimeUnit.SECONDS,
        )
        worker.execute {
            val hit = try {
                evaluate(applicationContext, number)
            } catch (error: Throwable) {
                Log.w(TAG, "Call screening failed; allowing the call", error)
                null
            }
            if (responded.compareAndSet(false, true)) {
                timeout.cancel(false)
                if (hit != null) {
                    try {
                        CallBlockerStore.logBlock(applicationContext, number, hit)
                    } catch (_: Exception) {
                        // Logging must never turn a blocked call into a ring.
                    }
                }
                respond(callDetails, block = hit != null)
            }
        }
    }

    private fun evaluate(context: Context, number: String): BlockHit? {
        if (ContactNames.lookupName(context, number) != null) return null
        val config = CallBlockerStore.config(context)
        return CallBlockerMatcher.match(
            number = number,
            config = config,
            mobileCity = { prefix -> PhoneNumberDb.mobileCity(context, prefix) },
            landlineCities = { canonical -> PhoneNumberDb.landlineCities(context, canonical) },
        )
    }

    private fun respond(callDetails: Call.Details, block: Boolean) {
        val response = if (block) {
            CallResponse.Builder()
                .setDisallowCall(true)
                .setRejectCall(true)
                .setSilenceCall(false)
                .setSkipCallLog(false)
                .setSkipNotification(true)
                .build()
        } else {
            CallResponse.Builder().build()
        }
        try {
            respondToCall(callDetails, response)
        } catch (error: Exception) {
            Log.w(TAG, "Could not respond to the screened call", error)
        }
    }

    private companion object {
        const val TAG = "CallBlocker"
        const val DECISION_TIMEOUT_SECONDS = 4L

        val worker = Executors.newSingleThreadExecutor { runnable ->
            Thread(runnable, "call-blocker").apply { isDaemon = true }
        }
        val scheduler: ScheduledExecutorService =
            Executors.newSingleThreadScheduledExecutor { runnable ->
                Thread(runnable, "call-blocker-timeout").apply { isDaemon = true }
            }
    }
}
