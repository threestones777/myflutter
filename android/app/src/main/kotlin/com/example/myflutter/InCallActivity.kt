package com.example.myflutter

import android.app.Activity
import android.app.PictureInPictureParams
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Color
import android.graphics.drawable.GradientDrawable
import android.media.AudioManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.telecom.Call
import android.telecom.VideoProfile
import android.util.Rational
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView

class InCallActivity : Activity() {
    private lateinit var rootLayout: LinearLayout
    private lateinit var avatarView: ImageView
    private lateinit var statusView: TextView
    private lateinit var numberView: TextView
    private lateinit var detailView: TextView
    private lateinit var answerButton: Button
    private lateinit var hangupButton: Button
    private var inPip = false
    private var pipAutoEnter: Boolean? = null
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
        applyStatusBarTheme()
        setVolumeControlStream(AudioManager.STREAM_VOICE_CALL)
        setContentView(buildContent())
        render()
    }

    private fun applyStatusBarTheme() {
        val theme = InCallTheme.load(this)
        window.statusBarColor = Color.TRANSPARENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val darkIcons = Color.luminance(theme.main) > 0.45
            window.decorView.systemUiVisibility = if (darkIcons) {
                View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR
            } else {
                0
            }
        }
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

        val theme = InCallTheme.load(this)

        rootLayout = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            background = GradientDrawable(
                GradientDrawable.Orientation.TL_BR,
                intArrayOf(theme.main, theme.heroEnd),
            )
            setPadding(dp(28), dp(96), dp(28), dp(64))
        }
        val root = rootLayout

        avatarView = ImageView(this).apply {
            setImageResource(android.R.drawable.sym_call_incoming)
            setColorFilter(theme.onMain)
        }
        root.addView(avatarView, LinearLayout.LayoutParams(dp(56), dp(56)))

        statusView = TextView(this).apply {
            setTextColor(theme.onMain)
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
            setTextColor(theme.onMain)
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

        detailView = TextView(this).apply {
            setTextColor(theme.onMain)
            alpha = 0.82f
            textSize = 15f
            gravity = Gravity.CENTER
            setPadding(0, dp(8), 0, 0)
        }
        root.addView(
            detailView,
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
            setTextColor(Color.WHITE)
            background = circle(0xFF2E7D4F.toInt())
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
            background = circle(theme.danger)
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
        val savedName = ContactNames.lookupName(this, rawNumber)
        numberView.text = savedName ?: rawNumber.ifEmpty { "未知号码" }
        val detail = buildDetail(rawNumber, savedName)
        detailView.text = detail
        detailView.visibility = if (detail.isEmpty()) View.GONE else View.VISIBLE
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
        val canFloat =
            state == Call.STATE_ACTIVE ||
                state == Call.STATE_DIALING ||
                state == Call.STATE_HOLDING
        updatePipParams(canFloat)
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        val state = currentCall()?.details?.state
        if (state == Call.STATE_ACTIVE ||
            state == Call.STATE_DIALING ||
            state == Call.STATE_HOLDING
        ) {
            enterPip()
        }
    }

    override fun onPictureInPictureModeChanged(
        isInPictureInPictureMode: Boolean,
        newConfig: Configuration,
    ) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        inPip = isInPictureInPictureMode
        applyPipLayout()
    }

    private fun pipParams(canFloat: Boolean): PictureInPictureParams {
        val builder = PictureInPictureParams.Builder().setAspectRatio(Rational(1, 1))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            builder.setAutoEnterEnabled(canFloat)
        }
        return builder.build()
    }

    private fun updatePipParams(canFloat: Boolean) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        if (pipAutoEnter == canFloat) return
        pipAutoEnter = canFloat
        try {
            setPictureInPictureParams(pipParams(canFloat))
        } catch (_: Exception) {
            // PiP is unavailable on some devices/configurations.
        }
    }

    private fun enterPip() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        try {
            enterPictureInPictureMode(pipParams(true))
        } catch (_: Exception) {
            // Stay in full screen when the system rejects PiP.
        }
    }

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density).toInt()

    private fun applyPipLayout() {
        if (!::rootLayout.isInitialized) return
        if (inPip) {
            rootLayout.setPadding(dp(8), dp(10), dp(8), dp(10))
            avatarView.layoutParams = LinearLayout.LayoutParams(dp(30), dp(30))
            numberView.textSize = 14f
            numberView.setPadding(0, dp(2), 0, 0)
            statusView.visibility = View.GONE
            detailView.visibility = View.GONE
            hangupButton.layoutParams = LinearLayout.LayoutParams(dp(56), dp(56)).apply {
                leftMargin = dp(4)
                rightMargin = dp(4)
            }
            hangupButton.textSize = 12f
        } else {
            rootLayout.setPadding(dp(28), dp(96), dp(28), dp(64))
            avatarView.layoutParams = LinearLayout.LayoutParams(dp(56), dp(56))
            numberView.textSize = 30f
            numberView.setPadding(0, dp(10), 0, 0)
            statusView.visibility = View.VISIBLE
            detailView.visibility =
                if (detailView.text.isNullOrEmpty()) View.GONE else View.VISIBLE
            hangupButton.layoutParams = LinearLayout.LayoutParams(dp(120), dp(120)).apply {
                leftMargin = dp(18)
                rightMargin = dp(18)
            }
            hangupButton.textSize = 17f
        }
    }

    private fun buildDetail(rawNumber: String, savedName: String?): String {
        val number = rawNumber.trim()
        if (number.isEmpty()) return ""
        val parts = ArrayList<String>()
        if (savedName != null) parts.add(number)
        val attribution = attributionLabel(number)
        if (attribution.isNotEmpty()) parts.add(attribution)
        return parts.joinToString(" · ")
    }

    private fun attributionLabel(rawNumber: String): String {
        val info = PhoneSmsBridge.attributions(this, listOf(rawNumber))[rawNumber]
            ?: return ""
        val province = info["province"].orEmpty()
        val city = info["city"].orEmpty()
        val carrier = info["carrier"].orEmpty()
        return when {
            province.isEmpty() -> carrier
            carrier.isEmpty() -> if (city.isEmpty() || city == province) {
                province
            } else {
                "$province $city"
            }
            city.isEmpty() || city == province -> "$province $carrier"
            else -> "$province $city $carrier"
        }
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
