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
        notifyListeners()
    }

    override fun onMuteStateChanged(isMuted: Boolean) {
        super.onMuteStateChanged(isMuted)
        notifyListeners()
    }

    override fun onCanAddCallChanged(canAddCall: Boolean) {
        super.onCanAddCallChanged(canAddCall)
        notifyListeners()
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

        fun isMutedNow(): Boolean = instance?.callAudioState?.isMuted == true

        fun isSpeakerOn(): Boolean =
            instance?.callAudioState?.route == CallAudioState.ROUTE_SPEAKER

        fun hasNonSpeakerRoute(): Boolean {
            val state = instance?.callAudioState ?: return true
            return (state.supportedRouteMask and CallAudioState.ROUTE_SPEAKER.inv()) != 0
        }

        fun canAddCallNow(): Boolean =
            runCatching { instance?.canAddCall() == true }.getOrDefault(false)

        fun setMuted(muted: Boolean): Boolean =
            runCatching {
                val service = instance ?: return false
                service.setMuted(muted)
                true
            }.getOrDefault(false)

        fun setSpeaker(on: Boolean): Boolean =
            runCatching {
                val service = instance ?: return false
                val route = if (on) {
                    CallAudioState.ROUTE_SPEAKER
                } else {
                    CallAudioState.ROUTE_EARPIECE
                }
                service.setAudioRoute(route)
                true
            }.getOrDefault(false)
    }
}
