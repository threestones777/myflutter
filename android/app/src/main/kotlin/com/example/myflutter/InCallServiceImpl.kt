package com.example.myflutter

import android.telecom.Call
import android.telecom.CallAudioState
import android.telecom.InCallService

class InCallServiceImpl : InCallService() {
    override fun onCreate() {
        super.onCreate()
        instance = this
    }

    override fun onDestroy() {
        if (instance === this) instance = null
        super.onDestroy()
    }

    override fun onCallAdded(call: Call) {
        super.onCallAdded(call)
        InCallActivity.present(this)
        notifyListeners()
    }

    override fun onCallRemoved(call: Call) {
        super.onCallRemoved(call)
        notifyListeners()
    }

    override fun onCallAudioStateChanged(audioState: CallAudioState?) {
        super.onCallAudioStateChanged(audioState)
        if (audioState != null && audioState.route != CallAudioState.ROUTE_EARPIECE) {
            @Suppress("DEPRECATION")
            try {
                setAudioRoute(CallAudioState.ROUTE_EARPIECE)
            } catch (_: Exception) {
                // Keep the current route when the change is rejected.
            }
        }
    }

    private fun notifyListeners() {
        listeners.toList().forEach { it() }
    }

    companion object {
        var instance: InCallServiceImpl? = null
            private set

        private val listeners = mutableListOf<() -> Unit>()

        fun addListener(listener: () -> Unit) {
            listeners.add(listener)
        }

        fun removeListener(listener: () -> Unit) {
            listeners.remove(listener)
        }

        fun peekCalls(): List<Call> = instance?.calls ?: emptyList()
    }
}
