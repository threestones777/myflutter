package com.example.myflutter

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.drawable.GradientDrawable
import android.media.AudioManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.telecom.Call
import android.telecom.VideoProfile
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView

class InCallActivity : Activity() {
    private lateinit var statusView: TextView
    private lateinit var numberView: TextView
    private lateinit var answerButton: Button
    private lateinit var hangupButton: Button
    private val handler = Handler(Looper.getMainLooper())
    private val onCallChanged: () -> Unit = { handler.post(::render) }
    private val refresh = object : Runnable {
        override fun run() {
            render()
            handler.postDelayed(this, 500)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON,
            )
        }
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        setVolumeControlStream(AudioManager.STREAM_VOICE_CALL)
        setContentView(buildContent())
        render()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        render()
    }

    override fun onResume() {
        super.onResume()
        InCallServiceImpl.addListener(onCallChanged)
        handler.post(refresh)
    }

    override fun onPause() {
        InCallServiceImpl.removeListener(onCallChanged)
        handler.removeCallbacks(refresh)
        super.onPause()
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        super.onDestroy()
    }

    private fun buildContent(): View {
        val density = resources.displayMetrics.density
        fun dp(value: Int): Int = (value * density).toInt()

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setBackgroundColor(Color.parseColor("#143229"))
            setPadding(dp(28), dp(96), dp(28), dp(64))
        }

        val avatar = ImageView(this).apply {
            setImageResource(android.R.drawable.sym_call_incoming)
            setColorFilter(Color.parseColor("#C4F8E7"))
        }
        root.addView(avatar, LinearLayout.LayoutParams(dp(56), dp(56)))

        statusView = TextView(this).apply {
            setTextColor(Color.parseColor("#C4F8E7"))
            textSize = 15f
            gravity = Gravity.CENTER
        }
        root.addView(
            statusView,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dp(28) },
        )

        numberView = TextView(this).apply {
            setTextColor(Color.WHITE)
            textSize = 30f
            gravity = Gravity.CENTER
            setPadding(0, dp(10), 0, 0)
        }
        root.addView(
            numberView,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ),
        )

        val spacer = View(this)
        root.addView(
            spacer,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                0,
                1f,
            ),
        )

        val buttons = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
        }
        answerButton = Button(this).apply {
            text = "接听"
            textSize = 17f
            setTextColor(Color.parseColor("#143229"))
            background = circle(Color.parseColor("#C4F8E7"))
            setOnClickListener {
                currentCall()?.let {
                    try {
                        it.answer(VideoProfile.STATE_AUDIO_ONLY)
                    } catch (_: Exception) {
                        // Ignore state races.
                    }
                }
                render()
            }
        }
        hangupButton = Button(this).apply {
            text = "挂断"
            textSize = 17f
            setTextColor(Color.WHITE)
            background = circle(Color.parseColor("#B34A42"))
            setOnClickListener {
                currentCall()?.let {
                    try {
                        val state = it.details?.state
                        if (state == Call.STATE_RINGING) {
                            @Suppress("DEPRECATION")
                            it.reject(false, null)
                        } else {
                            it.disconnect()
                        }
                    } catch (_: Exception) {
                        // Ignore state races.
                    }
                }
                render()
            }
        }
        val buttonParams = LinearLayout.LayoutParams(dp(120), dp(120)).apply {
            leftMargin = dp(18)
            rightMargin = dp(18)
        }
        buttons.addView(answerButton, buttonParams)
        buttons.addView(hangupButton, buttonParams)
        root.addView(
            buttons,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ),
        )
        return root
    }

    private fun circle(color: Int): GradientDrawable =
        GradientDrawable().apply {
            shape = GradientDrawable.OVAL
            setColor(color)
        }

    private fun currentCall(): Call? {
        val calls = InCallServiceImpl.peekCalls()
        return calls.firstOrNull { it.details?.state != Call.STATE_DISCONNECTED }
            ?: calls.firstOrNull()
    }

    private fun render() {
        val call = currentCall()
        if (call == null) {
            finishAndRemoveTask()
            return
        }
        val state = call.details?.state ?: Call.STATE_NEW
        if (state == Call.STATE_DISCONNECTED) {
            finishAndRemoveTask()
            return
        }
        val rawNumber = call.details?.handle?.schemeSpecificPart.orEmpty()
        numberView.text = ContactNames.lookupName(this, rawNumber)
            ?: rawNumber.ifEmpty { "未知号码" }
        statusView.text = when (state) {
            Call.STATE_RINGING -> "来电"
            Call.STATE_DIALING -> "正在呼叫"
            Call.STATE_ACTIVE -> "通话中"
            Call.STATE_HOLDING -> "通话保持中"
            Call.STATE_DISCONNECTING -> "正在挂断"
            else -> "通话"
        }
        val ringing = state == Call.STATE_RINGING
        answerButton.visibility = if (ringing) View.VISIBLE else View.GONE
        hangupButton.text = if (ringing) "拒接" else "挂断"
    }

    companion object {
        fun present(context: Context) {
            val intent = Intent(context, InCallActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            try {
                context.startActivity(intent)
            } catch (_: Exception) {
                // The system may block activity starts; the call stays reachable.
            }
        }
    }
}
