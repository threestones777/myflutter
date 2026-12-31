package com.example.myflutter

import android.Manifest
import android.animation.ValueAnimator
import android.app.Activity
import android.app.PictureInPictureParams
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.res.ColorStateList
import android.content.res.Configuration
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.ColorFilter
import android.graphics.Paint
import android.graphics.PixelFormat
import android.graphics.RadialGradient
import android.graphics.Rect
import android.graphics.Shader
import android.graphics.Typeface
import android.graphics.drawable.Drawable
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.RippleDrawable
import android.media.AudioManager
import android.media.MediaRecorder
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.telecom.Call
import android.telecom.TelecomManager
import android.telecom.VideoProfile
import android.text.InputType
import android.text.TextUtils
import android.util.Rational
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowInsets
import android.view.WindowInsetsController
import android.view.WindowManager
import android.view.animation.AccelerateInterpolator
import android.view.animation.LinearInterpolator
import android.view.animation.OvershootInterpolator
import android.view.animation.PathInterpolator
import android.widget.Button
import android.widget.EditText
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.math.abs
import kotlin.math.roundToInt
import kotlin.math.sin

class InCallActivity : Activity() {
    private lateinit var theme: InCallTheme.Colors
    private lateinit var rootLayout: FrameLayout
    private lateinit var incomingView: LinearLayout
    private lateinit var inCallView: LinearLayout
    private lateinit var pipView: LinearLayout

    private lateinit var incomingIcon: ImageView
    private lateinit var incomingLabel: TextView
    private lateinit var incomingName: TextView
    private lateinit var incomingDetail: TextView
    private lateinit var replyButton: DiscButtonSpec
    private lateinit var silentButton: DiscButtonSpec
    private lateinit var acceptButton: Button
    private lateinit var declineButton: Button
    private lateinit var incomingPad: SlidePadView

    private lateinit var inCallIcon: ImageView
    private lateinit var inCallStatus: TextView
    private lateinit var inCallName: TextView
    private lateinit var inCallDetail: TextView
    private lateinit var timerView: TextView
    private lateinit var muteButton: DiscButtonSpec
    private lateinit var keypadButton: DiscButtonSpec
    private lateinit var speakerButton: DiscButtonSpec
    private lateinit var addCallButton: DiscButtonSpec
    private lateinit var holdButton: DiscButtonSpec
    private lateinit var recordButton: DiscButtonSpec
    private lateinit var hangupButton: Button

    private lateinit var pipName: TextView
    private lateinit var pipStatus: TextView
    private lateinit var pipHangup: Button

    private lateinit var scrimView: View
    private lateinit var replySheet: LinearLayout
    private lateinit var replySubtitle: TextView
    private lateinit var keypadSheet: LinearLayout
    private lateinit var keypadDisplay: TextView
    private lateinit var addCallSheet: LinearLayout
    private lateinit var addCallInput: EditText
    private lateinit var toastView: TextView

    private var activeSheet: View? = null
    private var activeSheetKind: String? = null

    private val mediumTypeface: Typeface by lazy {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            Typeface.create(Typeface.DEFAULT, 500, false)
        } else {
            Typeface.DEFAULT
        }
    }
    private val boldTypeface: Typeface = Typeface.DEFAULT_BOLD

    private var inPip = false
    private var pipAutoEnter: Boolean? = null
    private var shownScreen: String? = null
    private var insetTop = 0
    private var insetBottom = 0

    private var observedCall: Call? = null
    private var lookedUpNumber: String? = null
    private var lastNumber = ""
    private var lastDisplayName = ""
    private var lastDetail = ""
    private var connectedElapsed: Long? = null
    private var everActive = false
    private var ringSilenced = false
    private var muteOverride: Boolean? = null
    private var speakerOverride: Boolean? = null

    private var dtmfCall: Call? = null
    private var recorder: MediaRecorder? = null
    private var recordingFile: File? = null
    private var recordingActive = false
    private var pendingRecordAfterPermission = false

    private val handler = Handler(Looper.getMainLooper())
    private val onCallChanged: () -> Unit = { handler.post(::render) }
    private val refresh = object : Runnable {
        override fun run() {
            render()
            handler.postDelayed(this, 500)
        }
    }
    private val stopToneRunnable = Runnable { stopDtmfTone() }
    private val hideToastRunnable = Runnable {
        if (!::toastView.isInitialized || toastView.visibility != View.VISIBLE) {
            return@Runnable
        }
        toastView.animate()
            .alpha(0f)
            .translationY(dp(8).toFloat())
            .setDuration(180)
            .withEndAction {
                if (toastView.alpha <= 0.01f) toastView.visibility = View.GONE
            }
            .start()
    }
    private val callCallback = object : Call.Callback() {
        override fun onStateChanged(call: Call, state: Int) {
            handler.post(::render)
        }

        override fun onDetailsChanged(call: Call, details: Call.Details) {
            handler.post(::render)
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
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.setDecorFitsSystemWindows(false)
        }
        theme = InCallTheme.load(this)
        setVolumeControlStream(AudioManager.STREAM_VOICE_CALL)
        rootLayout = buildRoot()
        setContentView(rootLayout)
        applySystemBarTheme()
        setupInsets(rootLayout)
        InCallServiceImpl.addListener(onCallChanged)
        render()
        handler.postDelayed(refresh, 500)
    }

    private fun applySystemBarTheme() {
        window.statusBarColor = Color.TRANSPARENT
        window.navigationBarColor = Color.TRANSPARENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            window.isNavigationBarContrastEnforced = false
        }
        val darkIcons = Color.luminance(theme.main) > 0.45f
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val appearance = if (darkIcons) {
                WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS or
                    WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS
            } else {
                0
            }
            val mask = WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS or
                WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS
            window.insetsController?.setSystemBarsAppearance(appearance, mask)
        } else {
            @Suppress("DEPRECATION")
            var flags = View.SYSTEM_UI_FLAG_LAYOUT_STABLE or
                View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN or
                View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION
            if (darkIcons && Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                @Suppress("DEPRECATION")
                flags = flags or View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR
            }
            if (darkIcons && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                @Suppress("DEPRECATION")
                flags = flags or View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR
            }
            @Suppress("DEPRECATION")
            window.decorView.systemUiVisibility = flags
        }
    }

    private fun setupInsets(root: View) {
        root.setOnApplyWindowInsetsListener { _, insets ->
            val top: Int
            val bottom: Int
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val bars = insets.getInsets(WindowInsets.Type.systemBars())
                top = bars.top
                bottom = bars.bottom
            } else {
                @Suppress("DEPRECATION")
                top = insets.systemWindowInsetTop
                @Suppress("DEPRECATION")
                bottom = insets.systemWindowInsetBottom
            }
            if (top != insetTop || bottom != insetBottom) {
                insetTop = top
                insetBottom = bottom
                applyInsets()
            }
            insets
        }
        root.requestApplyInsets()
    }

    private fun applyInsets() {
        if (!::incomingView.isInitialized) return
        incomingView.setPadding(
            dp(20),
            insetTop + dp(22),
            dp(20),
            insetBottom + dp(28),
        )
        inCallView.setPadding(
            dp(20),
            insetTop + dp(18),
            dp(20),
            insetBottom + dp(28),
        )
        if (::replySheet.isInitialized) {
            val bottom = insetBottom + dp(18)
            replySheet.setPadding(dp(18), dp(8), dp(18), bottom)
            keypadSheet.setPadding(dp(18), dp(8), dp(18), bottom)
            addCallSheet.setPadding(dp(18), dp(8), dp(18), bottom)
            val params = toastView.layoutParams as? FrameLayout.LayoutParams
            if (params != null) {
                params.bottomMargin = insetBottom + dp(14)
                toastView.layoutParams = params
            }
        }
    }

    // ---------- Layout ----------

    private fun buildRoot(): FrameLayout {
        val root = FrameLayout(this).apply {
            setBackgroundColor(theme.heroEnd)
        }
        incomingView = buildIncomingView()
        inCallView = buildInCallView()
        pipView = buildPipView()
        root.addView(
            incomingView,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT,
            ),
        )
        root.addView(
            inCallView,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT,
            ),
        )
        root.addView(
            pipView,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT,
            ),
        )

        scrimView = View(this).apply {
            setBackgroundColor(Color.BLACK)
            alpha = 0f
            visibility = View.GONE
            isClickable = true
            setOnClickListener {
                if (activeSheet != null) {
                    closeSheetAndRender()
                }
            }
        }
        root.addView(
            scrimView,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT,
            ),
        )

        replySheet = buildReplySheet()
        keypadSheet = buildKeypadSheet()
        addCallSheet = buildAddCallSheet()
        root.addView(replySheet)
        root.addView(keypadSheet)
        root.addView(addCallSheet)

        toastView = TextView(this).apply {
            textSize = 12.5f
            gravity = Gravity.CENTER
            includeFontPadding = false
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
            maxWidth = dp(340)
            val bg = InCallTheme.blend(theme.bg, Color.BLACK, 0.86f)
            setTextColor(InCallTheme.contrastOn(bg))
            background = roundedRect(withAlpha(bg, 0.94f), 20)
            setPadding(dp(16), dp(9), dp(16), dp(9))
            elevation = dp(20).toFloat()
            visibility = View.GONE
            isClickable = false
        }
        root.addView(
            toastView,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.WRAP_CONTENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL,
            ),
        )

        applyInsets()
        return root
    }

    private fun buildIncomingView(): LinearLayout {
        val view = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            background = RadialBackdrop(
                InCallTheme.blend(theme.main, Color.WHITE, 0.09f),
                theme.main,
                theme.heroEnd,
            )
            clipChildren = false
        }
        incomingIcon = ImageView(this).apply {
            setImageResource(R.drawable.ic_call)
            setColorFilter(theme.onMain)
            alpha = 0.92f
        }
        view.addView(incomingIcon, LinearLayout.LayoutParams(dp(46), dp(46)))

        incomingLabel = TextView(this).apply {
            text = "来电"
            setTextSize(android.util.TypedValue.COMPLEX_UNIT_SP, 15f)
            typeface = mediumTypeface
            letterSpacing = 0.04f
            setTextColor(withAlpha(theme.onMain, 0.74f))
            gravity = Gravity.CENTER
            includeFontPadding = false
        }
        view.addView(
            incomingLabel,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dp(18) },
        )

        incomingName = TextView(this).apply {
            setTextSize(android.util.TypedValue.COMPLEX_UNIT_SP, 32f)
            typeface = mediumTypeface
            setTextColor(theme.onMain)
            gravity = Gravity.CENTER
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
            includeFontPadding = false
        }
        view.addView(
            incomingName,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dp(8) },
        )

        incomingDetail = TextView(this).apply {
            setTextSize(android.util.TypedValue.COMPLEX_UNIT_SP, 14f)
            letterSpacing = 0.02f
            setTextColor(withAlpha(theme.onMain, 0.72f))
            gravity = Gravity.CENTER
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
            includeFontPadding = false
            fontFeatureSettings = "tnum"
        }
        view.addView(
            incomingDetail,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dp(10) },
        )

        view.addView(
            View(this),
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                0,
                1f,
            ),
        )

        val quickRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
        }
        replyButton = buildDiscButton(
            R.drawable.ic_message_reply,
            "短信回复",
            discSizeDp = 52,
            iconSizeDp = 22,
            fillAlpha = 0.26f,
            strokeAlpha = 0.34f,
            labelSizeSp = 11.5f,
            minWidthDp = 78,
        )
        silentButton = buildDiscButton(
            R.drawable.ic_notifications_off,
            "静音铃声",
            discSizeDp = 52,
            iconSizeDp = 22,
            fillAlpha = 0.26f,
            strokeAlpha = 0.34f,
            labelSizeSp = 11.5f,
            minWidthDp = 78,
        )
        replyButton.host.setOnClickListener { showReplySheet() }
        silentButton.host.setOnClickListener { silenceRinger() }
        quickRow.addView(
            replyButton.host,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { rightMargin = dp(44) },
        )
        quickRow.addView(
            silentButton.host,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ),
        )
        view.addView(
            quickRow,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { bottomMargin = dp(28) },
        )

        val pad = SlidePadView()
        acceptButton = buildCircleButton(
            "接受",
            84,
            theme.success,
            theme.onSuccess,
            16f,
        ).apply { setOnClickListener { acceptCall() } }
        declineButton = buildCircleButton(
            "拒绝",
            84,
            theme.danger,
            theme.onDanger,
            16f,
        ).apply { setOnClickListener { declineCall() } }
        pad.addView(
            acceptButton,
            FrameLayout.LayoutParams(dp(84), dp(84)).apply {
                gravity = Gravity.START or Gravity.CENTER_VERTICAL
            },
        )
        pad.addView(
            declineButton,
            FrameLayout.LayoutParams(dp(84), dp(84)).apply {
                gravity = Gravity.END or Gravity.CENTER_VERTICAL
            },
        )
        incomingPad = pad
        view.addView(
            pad,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                dp(104),
            ).apply {
                leftMargin = dp(6)
                rightMargin = dp(6)
            },
        )
        return view
    }

    private fun buildInCallView(): LinearLayout {
        val view = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            background = RadialBackdrop(
                InCallTheme.blend(theme.main, Color.WHITE, 0.06f),
                theme.main,
                theme.heroEnd,
            )
            clipChildren = false
        }
        inCallIcon = ImageView(this).apply {
            setImageResource(R.drawable.ic_call)
            setColorFilter(theme.onMain)
        }
        view.addView(inCallIcon, LinearLayout.LayoutParams(dp(58), dp(58)))

        inCallStatus = TextView(this).apply {
            setTextSize(android.util.TypedValue.COMPLEX_UNIT_SP, 13f)
            typeface = mediumTypeface
            letterSpacing = 0.09f
            setTextColor(withAlpha(theme.onMain, 0.86f))
            gravity = Gravity.CENTER
            includeFontPadding = false
            fontFeatureSettings = "tnum"
        }
        view.addView(
            inCallStatus,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dp(20) },
        )

        inCallName = TextView(this).apply {
            setTextSize(android.util.TypedValue.COMPLEX_UNIT_SP, 30f)
            typeface = mediumTypeface
            setTextColor(theme.onMain)
            gravity = Gravity.CENTER
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
            includeFontPadding = false
        }
        view.addView(
            inCallName,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dp(12) },
        )

        inCallDetail = TextView(this).apply {
            setTextSize(android.util.TypedValue.COMPLEX_UNIT_SP, 13f)
            letterSpacing = 0.03f
            setTextColor(withAlpha(theme.onMain, 0.74f))
            gravity = Gravity.CENTER
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
            includeFontPadding = false
            fontFeatureSettings = "tnum"
        }
        view.addView(
            inCallDetail,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dp(10) },
        )

        timerView = TextView(this).apply {
            setTextSize(android.util.TypedValue.COMPLEX_UNIT_SP, 13f)
            typeface = mediumTypeface
            letterSpacing = 0.06f
            setTextColor(withAlpha(theme.onMain, 0.82f))
            gravity = Gravity.CENTER
            includeFontPadding = false
            fontFeatureSettings = "tnum"
            text = "00:00"
        }
        view.addView(
            timerView,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dp(12) },
        )

        view.addView(
            View(this),
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                0,
                1f,
            ),
        )

        val grid = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(dp(14), dp(10), dp(14), dp(6))
        }
        muteButton = buildDiscButton(
            R.drawable.ic_mic,
            "静音",
            discSizeDp = 60,
            iconSizeDp = 24,
            fillAlpha = 0.17f,
            strokeAlpha = 0f,
            labelSizeSp = 11.5f,
        )
        keypadButton = buildDiscButton(
            R.drawable.ic_dialpad,
            "键盘",
            discSizeDp = 60,
            iconSizeDp = 24,
            fillAlpha = 0.17f,
            strokeAlpha = 0f,
            labelSizeSp = 11.5f,
        )
        speakerButton = buildDiscButton(
            R.drawable.ic_speaker,
            "免提",
            discSizeDp = 60,
            iconSizeDp = 24,
            fillAlpha = 0.17f,
            strokeAlpha = 0f,
            labelSizeSp = 11.5f,
        )
        addCallButton = buildDiscButton(
            R.drawable.ic_person_add,
            "添加通话",
            discSizeDp = 60,
            iconSizeDp = 24,
            fillAlpha = 0.17f,
            strokeAlpha = 0f,
            labelSizeSp = 11.5f,
        )
        holdButton = buildDiscButton(
            R.drawable.ic_pause,
            "保持",
            discSizeDp = 60,
            iconSizeDp = 24,
            fillAlpha = 0.17f,
            strokeAlpha = 0f,
            labelSizeSp = 11.5f,
        )
        recordButton = buildDiscButton(
            R.drawable.ic_record,
            "录音",
            discSizeDp = 60,
            iconSizeDp = 24,
            fillAlpha = 0.17f,
            strokeAlpha = 0f,
            labelSizeSp = 11.5f,
        )
        muteButton.host.setOnClickListener { toggleMute() }
        keypadButton.host.setOnClickListener { showKeypadSheet() }
        speakerButton.host.setOnClickListener { toggleSpeaker() }
        addCallButton.host.setOnClickListener { showAddCallSheet() }
        holdButton.host.setOnClickListener { toggleHold() }
        recordButton.host.setOnClickListener { toggleRecording() }

        val row1 = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_HORIZONTAL
        }
        addGridItem(row1, muteButton)
        addGridItem(row1, keypadButton)
        addGridItem(row1, speakerButton)
        val row2 = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_HORIZONTAL
        }
        addGridItem(row2, addCallButton)
        addGridItem(row2, holdButton)
        addGridItem(row2, recordButton)
        grid.addView(
            row1,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ),
        )
        grid.addView(
            row2,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dp(20) },
        )
        view.addView(
            grid,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ),
        )

        view.addView(
            View(this),
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                0,
                1f,
            ),
        )

        hangupButton = buildCircleButton(
            "挂断",
            96,
            theme.danger,
            theme.onDanger,
            15f,
        ).apply { setOnClickListener { handleHangup() } }
        view.addView(
            hangupButton,
            LinearLayout.LayoutParams(dp(96), dp(96)).apply {
                gravity = Gravity.CENTER_HORIZONTAL
            },
        )
        return view
    }

    private fun addGridItem(row: LinearLayout, spec: DiscButtonSpec) {
        val lp = LinearLayout.LayoutParams(
            0,
            LinearLayout.LayoutParams.WRAP_CONTENT,
            1f,
        ).apply {
            gravity = Gravity.CENTER_HORIZONTAL
            topMargin = dp(2)
            bottomMargin = dp(2)
        }
        row.addView(spec.host, lp)
    }

    private fun buildPipView(): LinearLayout {
        val view = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            background = RadialBackdrop(
                InCallTheme.blend(theme.main, Color.WHITE, 0.06f),
                theme.main,
                theme.heroEnd,
            )
            setPadding(dp(8), dp(8), dp(8), dp(8))
            visibility = View.GONE
        }
        pipName = TextView(this).apply {
            setTextSize(android.util.TypedValue.COMPLEX_UNIT_SP, 14f)
            typeface = mediumTypeface
            setTextColor(theme.onMain)
            gravity = Gravity.CENTER
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
            includeFontPadding = false
        }
        view.addView(
            pipName,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ),
        )
        pipStatus = TextView(this).apply {
            setTextSize(android.util.TypedValue.COMPLEX_UNIT_SP, 11f)
            setTextColor(withAlpha(theme.onMain, 0.80f))
            gravity = Gravity.CENTER
            maxLines = 1
            includeFontPadding = false
            fontFeatureSettings = "tnum"
        }
        view.addView(
            pipStatus,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dp(2) },
        )
        pipHangup = buildCircleButton(
            "挂断",
            56,
            theme.danger,
            theme.onDanger,
            12f,
        ).apply { setOnClickListener { handleHangup() } }
        view.addView(
            pipHangup,
            LinearLayout.LayoutParams(dp(56), dp(56)).apply {
                gravity = Gravity.CENTER_HORIZONTAL
                topMargin = dp(8)
            },
        )
        return view
    }

    private fun buildReplySheet(): LinearLayout {
        val sheet = baseSheet()
        addSheetTitle(sheet, "快捷回复")
        replySubtitle = addSheetSubtitle(sheet, "将以短信发送给 ")
        val list = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        val replies = listOf(
            "开会中，稍后回你电话。",
            "正在路上，大概二十分钟到。",
            "不方便接听，晚点我联系你。",
        )
        replies.forEachIndexed { index, message ->
            val option = sheetOption(message)
            option.setOnClickListener { sendQuickReply(message) }
            val lp = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                dp(46),
            )
            if (index < replies.lastIndex) lp.bottomMargin = dp(8)
            list.addView(option, lp)
        }
        sheet.addView(
            list,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { bottomMargin = dp(12) },
        )
        val cancel = sheetButton("取消", primary = false)
        cancel.setOnClickListener { closeSheetAndRender() }
        addSheetActions(sheet, cancel, null)
        return sheet
    }

    private fun buildKeypadSheet(): LinearLayout {
        val sheet = baseSheet()
        addSheetTitle(sheet, "键盘")
        addSheetSubtitle(sheet, "按键音将发送给对方")
        keypadDisplay = TextView(this).apply {
            setTextSize(android.util.TypedValue.COMPLEX_UNIT_SP, 24f)
            typeface = mediumTypeface
            letterSpacing = 0.08f
            setTextColor(theme.text)
            gravity = Gravity.CENTER
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
            includeFontPadding = false
            background = roundedRect(theme.bg, 12, withAlpha(theme.text, 0.14f), 1)
            setPadding(dp(12), 0, dp(12), 0)
        }
        sheet.addView(
            keypadDisplay,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                dp(42),
            ).apply { bottomMargin = dp(10) },
        )
        val pad = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        val keys = listOf(
            "1", "2", "3",
            "4", "5", "6",
            "7", "8", "9",
            "*", "0", "#",
        )
        for (rowIndex in 0 until 4) {
            val row = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                gravity = Gravity.CENTER
            }
            for (col in 0 until 3) {
                val ch = keys[rowIndex * 3 + col]
                val cell = FrameLayout(this)
                val key = TextView(this).apply {
                    text = ch
                    setTextSize(android.util.TypedValue.COMPLEX_UNIT_SP, 21f)
                    typeface = mediumTypeface
                    setTextColor(theme.text)
                    gravity = Gravity.CENTER
                    includeFontPadding = false
                    background = withRipple(
                        circle(theme.bg, withAlpha(theme.text, 0.14f), dp(1)),
                        withAlpha(theme.text, 0.12f),
                        circle(Color.WHITE),
                    )
                    setOnClickListener { onKeypadKey(ch) }
                    pressable(this, 0.92f)
                }
                cell.addView(
                    key,
                    FrameLayout.LayoutParams(dp(48), dp(48), Gravity.CENTER),
                )
                row.addView(
                    cell,
                    LinearLayout.LayoutParams(0, dp(52), 1f),
                )
            }
            pad.addView(
                row,
                LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.MATCH_PARENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                ).apply { if (rowIndex > 0) topMargin = dp(4) },
            )
        }
        sheet.addView(
            pad,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ),
        )
        val close = sheetButton("收起键盘", primary = false)
        close.setOnClickListener { closeSheetAndRender() }
        sheet.addView(
            close,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                dp(46),
            ).apply { topMargin = dp(12) },
        )
        return sheet
    }

    private fun buildAddCallSheet(): LinearLayout {
        val sheet = baseSheet()
        addSheetTitle(sheet, "添加通话")
        addSheetSubtitle(sheet, "当前通话将保持")
        addCallInput = EditText(this).apply {
            hint = "输入号码"
            setHintTextColor(withAlpha(theme.textSecondary, 0.9f))
            setTextColor(theme.text)
            setTextSize(android.util.TypedValue.COMPLEX_UNIT_SP, 15f)
            inputType = InputType.TYPE_CLASS_PHONE
            maxLines = 1
            isSingleLine = true
            includeFontPadding = false
            background = roundedRect(theme.bg, 12, withAlpha(theme.text, 0.14f), 1)
            setPadding(dp(14), 0, dp(14), 0)
        }
        sheet.addView(
            addCallInput,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                dp(46),
            ).apply { bottomMargin = dp(14) },
        )
        val cancel = sheetButton("取消", primary = false)
        cancel.setOnClickListener { closeSheetAndRender() }
        val call = sheetButton("呼叫", primary = true)
        call.setOnClickListener { submitAddCall() }
        addSheetActions(sheet, cancel, call)
        return sheet
    }

    private fun baseSheet(): LinearLayout {
        val sheet = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = roundedTop(theme.surface, 22)
            elevation = dp(18).toFloat()
            isClickable = true
            visibility = View.GONE
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.BOTTOM,
            )
            setPadding(dp(18), dp(8), dp(18), dp(18))
        }
        val grip = View(this).apply {
            background = roundedRect(withAlpha(theme.text, 0.18f), 2)
        }
        sheet.addView(
            grip,
            LinearLayout.LayoutParams(dp(40), dp(4)).apply {
                gravity = Gravity.CENTER_HORIZONTAL
                topMargin = dp(2)
                bottomMargin = dp(14)
            },
        )
        return sheet
    }

    private fun addSheetTitle(sheet: LinearLayout, text: String): TextView {
        val title = TextView(this).apply {
            this.text = text
            setTextSize(android.util.TypedValue.COMPLEX_UNIT_SP, 18f)
            typeface = boldTypeface
            letterSpacing = -0.01f
            setTextColor(theme.text)
            includeFontPadding = false
        }
        sheet.addView(
            title,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { bottomMargin = dp(4) },
        )
        return title
    }

    private fun addSheetSubtitle(sheet: LinearLayout, text: String): TextView {
        val subtitle = TextView(this).apply {
            this.text = text
            setTextSize(android.util.TypedValue.COMPLEX_UNIT_SP, 12.5f)
            setTextColor(withAlpha(theme.text, 0.60f))
            includeFontPadding = false
        }
        sheet.addView(
            subtitle,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { bottomMargin = dp(14) },
        )
        return subtitle
    }

    private fun sheetOption(text: String): TextView {
        return TextView(this).apply {
            this.text = text
            setTextSize(android.util.TypedValue.COMPLEX_UNIT_SP, 14f)
            setTextColor(theme.text)
            gravity = Gravity.CENTER_VERTICAL
            includeFontPadding = false
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
            setPadding(dp(14), 0, dp(14), 0)
            background = withRipple(
                roundedRect(theme.bg, 12, withAlpha(theme.text, 0.14f), 1),
                withAlpha(theme.text, 0.10f),
                roundedRect(Color.WHITE, 12),
            )
        }
    }

    private fun sheetButton(text: String, primary: Boolean): Button {
        val bg = if (primary) {
            GradientDrawable(
                GradientDrawable.Orientation.TL_BR,
                intArrayOf(
                    InCallTheme.blend(theme.main, Color.WHITE, 0.10f),
                    theme.main,
                    theme.heroEnd,
                ),
            ).apply {
                shape = GradientDrawable.RECTANGLE
                cornerRadius = dp(14).toFloat()
            }
        } else {
            roundedRect(
                theme.sheetTint,
                14,
                withAlpha(theme.text, 0.12f),
                1,
            )
        }
        val foreground = if (primary) {
            theme.onMain
        } else {
            InCallTheme.blend(theme.text, theme.main, 0.35f)
        }
        return Button(this).apply {
            this.text = text
            isAllCaps = false
            setTextSize(android.util.TypedValue.COMPLEX_UNIT_SP, 15f)
            typeface = mediumTypeface
            setTextColor(foreground)
            setPadding(0, 0, 0, 0)
            minWidth = 0
            minimumWidth = 0
            minHeight = 0
            minimumHeight = 0
            stateListAnimator = null
            background = bg
            pressable(this, 0.97f)
        }
    }

    private fun addSheetActions(sheet: LinearLayout, left: Button?, right: Button?) {
        val row = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        if (left != null) {
            row.addView(
                left,
                LinearLayout.LayoutParams(0, dp(46), 1f).apply {
                    if (right != null) rightMargin = dp(10)
                },
            )
        }
        if (right != null) {
            row.addView(
                right,
                LinearLayout.LayoutParams(0, dp(46), 1f),
            )
        }
        sheet.addView(
            row,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ),
        )
    }

    private class DiscButtonSpec(
        val host: LinearLayout,
        val disc: FrameLayout,
        val icon: ImageView,
        val label: TextView,
        val discSizeDp: Int,
        val fillAlpha: Float,
        val strokeAlpha: Float,
        val idleLabel: String,
    )

    private fun buildDiscButton(
        iconRes: Int,
        label: String,
        discSizeDp: Int,
        iconSizeDp: Int,
        fillAlpha: Float,
        strokeAlpha: Float,
        labelSizeSp: Float,
        minWidthDp: Int = 0,
    ): DiscButtonSpec {
        val host = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            isClickable = true
            isFocusable = true
            if (minWidthDp > 0) minimumWidth = dp(minWidthDp)
            pressable(this, 0.94f)
        }
        val disc = FrameLayout(this)
        val discSize = dp(discSizeDp)
        host.addView(
            disc,
            LinearLayout.LayoutParams(discSize, discSize),
        )
        val icon = ImageView(this).apply {
            setImageResource(iconRes)
            scaleType = ImageView.ScaleType.CENTER_INSIDE
        }
        val iconSize = dp(iconSizeDp)
        disc.addView(
            icon,
            FrameLayout.LayoutParams(iconSize, iconSize, Gravity.CENTER),
        )
        val labelView = TextView(this).apply {
            text = label
            setTextSize(android.util.TypedValue.COMPLEX_UNIT_SP, labelSizeSp)
            typeface = mediumTypeface
            gravity = Gravity.CENTER
            includeFontPadding = false
            maxLines = 1
        }
        host.addView(
            labelView,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dp(if (discSizeDp >= 60) 9 else 7) },
        )
        return DiscButtonSpec(
            host,
            disc,
            icon,
            labelView,
            discSizeDp,
            fillAlpha,
            strokeAlpha,
            label,
        )
    }

    private fun styleDisc(
        spec: DiscButtonSpec,
        active: Boolean,
        label: String = spec.idleLabel,
    ) {
        if (active) {
            spec.disc.background = circle(theme.onMain)
            spec.icon.setColorFilter(theme.main)
        } else {
            val fill = Color.argb(
                (255f * spec.fillAlpha).roundToInt(),
                255,
                255,
                255,
            )
            val stroke = if (spec.strokeAlpha > 0f) {
                Color.argb((255f * spec.strokeAlpha).roundToInt(), 255, 255, 255)
            } else {
                null
            }
            spec.disc.background = circle(
                fill,
                stroke,
                if (stroke != null) dp(1) else 0,
            )
            spec.icon.setColorFilter(theme.onMain)
        }
        spec.label.text = label
        spec.label.setTextColor(
            if (active) theme.onMain else withAlpha(theme.onMain, 0.78f),
        )
    }

    private fun buildCircleButton(
        text: String,
        diameterDp: Int,
        baseColor: Int,
        textColor: Int,
        textSizeSp: Float,
    ): Button {
        val top = InCallTheme.blend(baseColor, Color.WHITE, 0.12f)
        val bottom = InCallTheme.blend(baseColor, Color.BLACK, 0.14f)
        val bg = GradientDrawable(
            GradientDrawable.Orientation.TOP_BOTTOM,
            intArrayOf(top, baseColor, bottom),
        ).apply { shape = GradientDrawable.OVAL }
        return Button(this).apply {
            this.text = text
            setTextColor(textColor)
            setTextSize(android.util.TypedValue.COMPLEX_UNIT_SP, textSizeSp)
            typeface = mediumTypeface
            isAllCaps = false
            letterSpacing = 0.03f
            setPadding(0, 0, 0, 0)
            minWidth = 0
            minimumWidth = 0
            minHeight = 0
            minimumHeight = 0
            stateListAnimator = null
            background = bg
            pressable(this, 0.94f)
        }
    }

    private fun pressable(view: View, pressedScale: Float) {
        view.setOnTouchListener { v, event ->
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> v.animate()
                    .scaleX(pressedScale)
                    .scaleY(pressedScale)
                    .setDuration(110)
                    .start()
                MotionEvent.ACTION_UP,
                MotionEvent.ACTION_CANCEL,
                -> v.animate()
                    .scaleX(1f)
                    .scaleY(1f)
                    .setDuration(140)
                    .start()
            }
            false
        }
    }

    private fun withAlpha(color: Int, alpha: Float): Int {
        val a = (Color.alpha(color) * alpha).roundToInt().coerceIn(0, 255)
        return Color.argb(a, Color.red(color), Color.green(color), Color.blue(color))
    }

    private fun roundedRect(
        color: Int,
        radiusDp: Int,
        strokeColor: Int? = null,
        strokeWidthDp: Int = 0,
    ): GradientDrawable {
        return GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            cornerRadius = dp(radiusDp).toFloat()
            setColor(color)
            if (strokeColor != null) {
                setStroke(dp(strokeWidthDp).coerceAtLeast(1), strokeColor)
            }
        }
    }

    private fun roundedTop(color: Int, radiusDp: Int): GradientDrawable {
        return GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            setColor(color)
            val r = dp(radiusDp).toFloat()
            cornerRadii = floatArrayOf(r, r, r, r, 0f, 0f, 0f, 0f)
        }
    }

    private fun circle(
        color: Int,
        strokeColor: Int? = null,
        strokeWidth: Int = 0,
    ): GradientDrawable {
        return GradientDrawable().apply {
            shape = GradientDrawable.OVAL
            setColor(color)
            if (strokeColor != null && strokeWidth > 0) {
                setStroke(strokeWidth, strokeColor)
            }
        }
    }

    private fun withRipple(
        content: Drawable,
        rippleColor: Int,
        mask: Drawable? = null,
    ): Drawable {
        return RippleDrawable(ColorStateList.valueOf(rippleColor), content, mask)
    }

    private inner class SlidePadView : FrameLayout(this@InCallActivity) {
        private val knobRadius = dpf(24f)
        private val rippleMaxRadius = dpf(46f)
        private val dotRadius = dpf(1.7f)
        private val dotStep = dpf(12.5f)
        private val centerDotRadius = dpf(2.6f)
        private val touchSlop = dpf(6f)
        private val triggerFraction = 0.72f

        private val ringPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = dpf(1.3f)
        }
        private val dotPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.FILL
        }
        private val flashPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
        }

        private var phase = 0f
        private var offset = 0f
        private var maxTravel = dpf(60f)
        private var threshold = dpf(43f)
        private var dragging = false
        private var triggered = false
        private var downX = 0f
        private var startOffset = 0f
        private var knobAnimator: ValueAnimator? = null
        private var flashAnimator: ValueAnimator? = null
        private var flashAlpha = 0f
        private var flashProgress = 0f
        private var flashAccept = true
        private val rippleAnimator = ValueAnimator.ofFloat(0f, 1f).apply {
            duration = 3000
            repeatCount = ValueAnimator.INFINITE
            interpolator = LinearInterpolator()
            addUpdateListener {
                phase = it.animatedValue as Float
                invalidate()
            }
        }
        private val resetRunnable = Runnable {
            if (currentCall()?.details?.state == Call.STATE_RINGING) reset()
        }

        init {
            setWillNotDraw(false)
            clipChildren = false
        }

        fun reset() {
            this@InCallActivity.handler.removeCallbacks(resetRunnable)
            cancelKnobAnimation()
            flashAnimator?.cancel()
            flashAnimator = null
            flashAlpha = 0f
            flashProgress = 0f
            dragging = false
            triggered = false
            offset = 0f
            updateButtons()
            invalidate()
        }

        override fun onSizeChanged(w: Int, h: Int, oldw: Int, oldh: Int) {
            super.onSizeChanged(w, h, oldw, oldh)
            maxTravel = (w / 2f - dpf(118f)).coerceAtLeast(dpf(16f))
            threshold = maxTravel * triggerFraction
            if (!dragging) offset = offset.coerceIn(-maxTravel, maxTravel)
        }

        override fun onAttachedToWindow() {
            super.onAttachedToWindow()
            if (isShown) startRipple()
        }

        override fun onVisibilityAggregated(isVisible: Boolean) {
            super.onVisibilityAggregated(isVisible)
            if (isVisible) startRipple() else stopRipple()
        }

        override fun onDetachedFromWindow() {
            stopRipple()
            cancelKnobAnimation()
            flashAnimator?.cancel()
            this@InCallActivity.handler.removeCallbacks(resetRunnable)
            super.onDetachedFromWindow()
        }

        private fun startRipple() {
            if (!rippleAnimator.isStarted) rippleAnimator.start()
        }

        private fun stopRipple() {
            if (rippleAnimator.isStarted) rippleAnimator.cancel()
        }

        private fun cancelKnobAnimation() {
            knobAnimator?.cancel()
            knobAnimator = null
        }

        override fun onTouchEvent(event: MotionEvent): Boolean {
            if (triggered) return true
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    cancelKnobAnimation()
                    dragging = false
                    downX = event.x
                    startOffset = offset
                    parent?.requestDisallowInterceptTouchEvent(true)
                    return true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = event.x - downX
                    if (!dragging && abs(dx) > touchSlop) dragging = true
                    if (dragging) {
                        setOffset((startOffset + dx).coerceIn(-maxTravel, maxTravel))
                    }
                    return true
                }
                MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                    parent?.requestDisallowInterceptTouchEvent(false)
                    val wasDragging = dragging
                    dragging = false
                    if (event.actionMasked == MotionEvent.ACTION_UP && !wasDragging) {
                        performClick()
                    }
                    if (wasDragging && abs(offset) >= threshold) {
                        triggered = true
                        trigger(offset < 0f)
                    } else {
                        springBack()
                    }
                    return true
                }
            }
            return super.onTouchEvent(event)
        }

        override fun performClick(): Boolean = super.performClick()

        private fun setOffset(value: Float) {
            offset = value
            updateButtons()
            invalidate()
        }

        private fun updateButtons() {
            val p = (abs(offset) / maxTravel).coerceIn(0f, 1f)
            val eased = p * p
            if (offset < -0.5f) {
                acceptButton.scaleX = 1f + 0.10f * eased
                acceptButton.scaleY = 1f + 0.10f * eased
                acceptButton.alpha = 1f
                declineButton.scaleX = 1f
                declineButton.scaleY = 1f
                declineButton.alpha = 1f - 0.32f * p
            } else if (offset > 0.5f) {
                declineButton.scaleX = 1f + 0.10f * eased
                declineButton.scaleY = 1f + 0.10f * eased
                declineButton.alpha = 1f
                acceptButton.scaleX = 1f
                acceptButton.scaleY = 1f
                acceptButton.alpha = 1f - 0.32f * p
            } else {
                acceptButton.scaleX = 1f
                acceptButton.scaleY = 1f
                acceptButton.alpha = 1f
                declineButton.scaleX = 1f
                declineButton.scaleY = 1f
                declineButton.alpha = 1f
            }
        }

        private fun springBack() {
            cancelKnobAnimation()
            if (abs(offset) < 0.5f) {
                setOffset(0f)
                return
            }
            knobAnimator = ValueAnimator.ofFloat(offset, 0f).apply {
                duration = 360
                interpolator = OvershootInterpolator(1.15f)
                addUpdateListener { setOffset(it.animatedValue as Float) }
                start()
            }
        }

        private fun trigger(accept: Boolean) {
            val target = if (accept) -maxTravel else maxTravel
            cancelKnobAnimation()
            knobAnimator = ValueAnimator.ofFloat(offset, target).apply {
                duration = 150
                interpolator = PathInterpolator(0.2f, 0.8f, 0.2f, 1f)
                addUpdateListener { setOffset(it.animatedValue as Float) }
                start()
            }
            startFlash(accept)
            if (accept) acceptCall() else declineCall()
            this@InCallActivity.handler.postDelayed(resetRunnable, 800)
        }

        private fun startFlash(accept: Boolean) {
            flashAnimator?.cancel()
            flashAccept = accept
            flashAnimator = ValueAnimator.ofFloat(0f, 1f).apply {
                duration = 300
                interpolator = PathInterpolator(0.2f, 0.6f, 0.3f, 1f)
                addUpdateListener {
                    flashProgress = it.animatedValue as Float
                    flashAlpha = 1f - flashProgress
                    invalidate()
                }
                start()
            }
        }

        override fun onDraw(canvas: Canvas) {
            super.onDraw(canvas)
            val cy = height / 2f
            val cx = width / 2f
            val knobX = cx + offset
            val progress = (abs(offset) / maxTravel).coerceIn(0f, 1f)
            val dir = when {
                offset < -0.5f -> -1
                offset > 0.5f -> 1
                else -> 0
            }
            val targetColor = if (dir < 0) theme.success else theme.danger
            val ringColor = if (dir == 0) {
                theme.onMain
            } else {
                InCallTheme.blend(theme.onMain, targetColor, 0.85f * progress)
            }

            val edge = dpf(84f) + dpf(14f)
            val maxK = ((cx - edge) / dotStep).toInt().coerceAtLeast(0)
            for (k in -maxK..maxK) {
                val x = cx + k * dotStep
                val proximity = (1f - abs(x - knobX) / dpf(68f)).coerceIn(0f, 1f)
                val alpha = (0.30f + 0.34f * proximity + 0.14f * progress).coerceIn(0f, 1f)
                dotPaint.color = withAlpha(theme.onMain, alpha)
                canvas.drawCircle(x, cy, dotRadius, dotPaint)
            }

            val rippleAlpha = 0.42f + 0.26f * progress
            ringPaint.strokeWidth = dpf(1.2f) + dpf(0.6f) * progress
            for (i in 0 until 4) {
                val p = (phase + i * 0.25f) % 1f
                val scale = 0.05f + p * 1.1f
                val opacity = if (p < 0.1f) p / 0.1f else (1f - p) / 0.9f
                ringPaint.color = withAlpha(ringColor, (opacity * rippleAlpha).coerceIn(0f, 1f))
                canvas.drawCircle(knobX, cy, rippleMaxRadius * scale, ringPaint)
            }

            val pulse = 1f + 0.07f * progress + 0.018f * sin(phase * 6.2831855f)
            ringPaint.strokeWidth = dpf(1.3f) + dpf(0.5f) * progress
            ringPaint.color = withAlpha(ringColor, 0.58f + 0.34f * progress)
            canvas.drawCircle(knobX, cy, knobRadius * pulse, ringPaint)

            dotPaint.color = withAlpha(ringColor, 0.78f)
            canvas.drawCircle(knobX, cy, centerDotRadius, dotPaint)

            if (flashAlpha > 0f) {
                val color = if (flashAccept) theme.success else theme.danger
                val outer = rippleMaxRadius * 1.2f
                flashPaint.strokeWidth = dpf(2.2f)
                flashPaint.color = withAlpha(color, (flashAlpha * 0.85f).coerceIn(0f, 1f))
                canvas.drawCircle(knobX, cy, knobRadius + (outer - knobRadius) * flashProgress, flashPaint)
                val p2 = (flashProgress - 0.16f).coerceAtLeast(0f)
                if (p2 > 0f) {
                    flashPaint.strokeWidth = dpf(1.6f)
                    flashPaint.color = withAlpha(color, ((1f - p2) * 0.55f).coerceIn(0f, 1f))
                    canvas.drawCircle(knobX, cy, knobRadius + (outer - knobRadius) * p2, flashPaint)
                }
            }
        }
    }

    private fun dpf(value: Float): Float = value * resources.displayMetrics.density

    private class RadialBackdrop(
        private val topColor: Int,
        private val midColor: Int,
        private val endColor: Int,
    ) : Drawable() {
        private val paint = Paint(Paint.ANTI_ALIAS_FLAG)

        override fun onBoundsChange(bounds: Rect) {
            val w = bounds.width().toFloat().coerceAtLeast(1f)
            val h = bounds.height().toFloat().coerceAtLeast(1f)
            paint.shader = RadialGradient(
                w * 0.5f,
                0f,
                maxOf(w * 1.02f, h * 0.92f),
                intArrayOf(topColor, midColor, endColor),
                floatArrayOf(0f, 0.46f, 1f),
                Shader.TileMode.CLAMP,
            )
        }

        override fun draw(canvas: Canvas) {
            if (paint.shader == null) onBoundsChange(bounds)
            canvas.drawRect(bounds, paint)
        }

        override fun setAlpha(alpha: Int) {
            paint.alpha = alpha
        }

        override fun setColorFilter(colorFilter: ColorFilter?) {
            paint.colorFilter = colorFilter
        }

        @Deprecated("Deprecated in Java")
        override fun getOpacity(): Int = PixelFormat.OPAQUE
    }

    // ---------- State ----------

    private fun currentCall(): Call? {
        val calls = InCallServiceImpl.peekCalls()
        if (calls.isEmpty()) return null
        val live = calls.filter { it.details?.state != Call.STATE_DISCONNECTED }
        val pool = if (live.isNotEmpty()) live else calls
        return pool.firstOrNull { it.details?.state == Call.STATE_RINGING }
            ?: pool.firstOrNull { it.details?.state == Call.STATE_ACTIVE }
            ?: pool.firstOrNull { it.details?.state == Call.STATE_DIALING }
            ?: pool.firstOrNull { it.details?.state == Call.STATE_HOLDING }
            ?: pool.first()
    }

    private fun bindCallIfNeeded(call: Call) {
        if (observedCall === call) return
        observedCall?.unregisterCallback(callCallback)
        observedCall = call
        call.registerCallback(callCallback, handler)
        lookedUpNumber = null
        connectedElapsed = null
        everActive = false
        ringSilenced = false
        muteOverride = null
        speakerOverride = null
        lastNumber = ""
        lastDisplayName = ""
        lastDetail = ""
        if (::incomingPad.isInitialized) incomingPad.reset()
        stopRecordingInternal(showToast = false)
        stopDtmfTone()
        if (activeSheet != null) {
            hideSheetImmediate()
        }
    }

    private fun render() {
        val call = currentCall()
        val state = call?.details?.state ?: Call.STATE_DISCONNECTED
        if (call == null || state == Call.STATE_DISCONNECTED) {
            teardownAndFinish()
            return
        }
        bindCallIfNeeded(call)

        val details = call.details
        val rawNumber = details?.handle?.schemeSpecificPart.orEmpty().trim()
        if (rawNumber != lookedUpNumber) {
            lookedUpNumber = rawNumber
            val savedName = ContactNames.lookupName(this, rawNumber)
            lastNumber = rawNumber
            lastDisplayName = savedName ?: rawNumber.ifEmpty { "未知号码" }
            lastDetail = buildDetail(rawNumber, savedName)
        }

        val ringing = state == Call.STATE_RINGING
        if (state == Call.STATE_ACTIVE || state == Call.STATE_HOLDING) {
            everActive = true
            if (connectedElapsed == null) {
                val connectTime = details?.connectTimeMillis ?: 0L
                connectedElapsed = if (connectTime > 0L) {
                    val age = (System.currentTimeMillis() - connectTime)
                        .coerceAtLeast(0L)
                    SystemClock.elapsedRealtime() - age
                } else {
                    SystemClock.elapsedRealtime()
                }
            }
        }
        val timerText = formatDuration(elapsedSecondsNow())

        incomingName.text = lastDisplayName
        incomingDetail.text = lastDetail
        incomingDetail.visibility =
            if (lastDetail.isEmpty()) View.GONE else View.VISIBLE
        styleDisc(replyButton, false)
        styleDisc(
            silentButton,
            active = ringSilenced,
            label = if (ringSilenced) "铃声已静音" else "静音铃声",
        )

        showScreen(if (ringing) "incoming" else "incall")

        val actualMuted = InCallServiceImpl.isMutedNow()
        if (muteOverride != null && muteOverride == actualMuted) {
            muteOverride = null
        }
        val muted = muteOverride ?: actualMuted
        val actualSpeaker = InCallServiceImpl.isSpeakerOn()
        val speakerSwitchable = InCallServiceImpl.hasNonSpeakerRoute()
        if (speakerSwitchable && speakerOverride != null && speakerOverride == actualSpeaker) {
            speakerOverride = null
        }
        val speaker = if (speakerSwitchable) {
            speakerOverride ?: actualSpeaker
        } else {
            speakerOverride ?: false
        }
        val held = state == Call.STATE_HOLDING
        val status = when {
            held -> "通话保持中"
            state == Call.STATE_DIALING -> "正在呼叫"
            state == Call.STATE_DISCONNECTING -> "正在挂断"
            muted && state == Call.STATE_ACTIVE -> "通话中 · 本端已静音"
            else -> "通话中"
        }

        inCallName.text = lastDisplayName
        inCallDetail.text = lastDetail
        inCallDetail.visibility =
            if (lastDetail.isEmpty()) View.GONE else View.VISIBLE
        inCallStatus.text = status
        timerView.text = timerText

        styleDisc(muteButton, muted, if (muted) "已静音" else "静音")
        styleDisc(keypadButton, activeSheetKind == "keypad")
        styleDisc(speakerButton, speaker)
        styleDisc(addCallButton, false)
        styleDisc(holdButton, held)
        styleDisc(recordButton, recordingActive)

        val canUseCallTools =
            state == Call.STATE_ACTIVE || state == Call.STATE_HOLDING
        val canAdd = canUseCallTools && InCallServiceImpl.canAddCallNow()
        addCallButton.host.alpha = if (canAdd) 1f else 0.42f
        keypadButton.host.alpha = if (canUseCallTools) 1f else 0.5f
        holdButton.host.alpha =
            if (canUseCallTools || state == Call.STATE_DIALING) 1f else 0.5f
        recordButton.host.alpha = if (canUseCallTools) 1f else 0.5f
        muteButton.host.alpha = if (canUseCallTools) 1f else 0.5f

        pipName.text = lastDisplayName
        pipStatus.text = if (state == Call.STATE_ACTIVE || held) {
            timerText
        } else {
            status
        }

        val canFloat =
            state == Call.STATE_ACTIVE ||
                state == Call.STATE_DIALING ||
                state == Call.STATE_HOLDING
        updatePipParams(canFloat)
    }

    private fun elapsedSecondsNow(): Long {
        if (!everActive) return 0L
        val start = connectedElapsed ?: return 0L
        return ((SystemClock.elapsedRealtime() - start).coerceAtLeast(0L)) / 1000L
    }

    private fun formatDuration(totalSeconds: Long): String {
        val seconds = totalSeconds.coerceAtLeast(0L)
        val hours = seconds / 3600L
        val minutes = (seconds % 3600L) / 60L
        val secs = seconds % 60L
        return if (hours > 0L) {
            String.format(Locale.US, "%d:%02d:%02d", hours, minutes, secs)
        } else {
            String.format(Locale.US, "%02d:%02d", minutes, secs)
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

    // ---------- Incoming actions ----------

    private fun acceptCall() {
        val call = currentCall() ?: return
        try {
            call.answer(VideoProfile.STATE_AUDIO_ONLY)
        } catch (_: Exception) {
            // Ignore state races.
        }
        handler.postDelayed(::render, 250)
    }

    private fun declineCall() {
        val call = currentCall() ?: return
        stopRecordingInternal(showToast = false)
        try {
            @Suppress("DEPRECATION")
            call.reject(false, null)
        } catch (_: Exception) {
            // Ignore state races.
        }
        showSystemToast("已拒接来电")
        handler.postDelayed(::render, 250)
    }

    private fun silenceRinger() {
        val call = currentCall() ?: return
        if (call.details?.state != Call.STATE_RINGING) return
        if (ringSilenced) {
            showToast("铃声已静音")
            return
        }
        try {
            val telecom = getSystemService(TelecomManager::class.java)
            telecom.silenceRinger()
            ringSilenced = true
            showToast("铃声已静音")
            render()
        } catch (_: Exception) {
            showToast("无法静音铃声")
        }
    }

    private fun showReplySheet() {
        val call = currentCall() ?: return
        if (call.details?.state != Call.STATE_RINGING) return
        replySubtitle.text = "将以短信发送给 $lastDisplayName"
        showSheet(replySheet, "reply")
    }

    private fun sendQuickReply(message: String) {
        val call = currentCall() ?: run {
            closeSheetAndRender()
            return
        }
        val address = lastNumber
        closeSheet()
        if (address.isEmpty()) {
            showToast("无法发送：未知号码")
            render()
            return
        }
        try {
            PhoneSmsBridge.sendSms(applicationContext, address, message)
            showSystemToast("已发送：$message")
            try {
                @Suppress("DEPRECATION")
                call.reject(false, null)
            } catch (_: Exception) {
                // Ignore state races.
            }
            handler.postDelayed(::render, 250)
        } catch (_: Exception) {
            showToast("发送失败，请检查短信权限")
            render()
        }
    }

    // ---------- In-call actions ----------

    private fun toggleMute() {
        val call = currentCall() ?: return
        val state = call.details?.state
        if (state != Call.STATE_ACTIVE && state != Call.STATE_HOLDING) {
            showToast("接通后可静音")
            return
        }
        val current = muteOverride ?: InCallServiceImpl.isMutedNow()
        val next = !current
        if (!InCallServiceImpl.setMuted(next)) {
            showToast("操作失败")
            return
        }
        muteOverride = next
        showToast(if (next) "麦克风已静音" else "麦克风已恢复")
        render()
        handler.postDelayed({
            if (muteOverride == next) {
                muteOverride = null
                render()
            }
        }, 700)
    }

    private fun toggleSpeaker() {
        val call = currentCall() ?: return
        val state = call.details?.state
        if (state == Call.STATE_DISCONNECTING) return
        val speakerSwitchable = InCallServiceImpl.hasNonSpeakerRoute()
        val current = if (speakerSwitchable) {
            speakerOverride ?: InCallServiceImpl.isSpeakerOn()
        } else {
            speakerOverride ?: false
        }
        val next = !current
        if (!InCallServiceImpl.setSpeaker(next)) {
            showToast("无法切换免提")
            return
        }
        speakerOverride = next
        showToast(if (next) "已开启免提" else "已关闭免提")
        render()
        if (speakerSwitchable) {
            handler.postDelayed({
                if (speakerOverride == next) {
                    speakerOverride = null
                    render()
                }
            }, 700)
        }
    }

    private fun toggleHold() {
        val call = currentCall() ?: return
        val state = call.details?.state
        try {
            when (state) {
                Call.STATE_ACTIVE -> call.hold()
                Call.STATE_HOLDING -> call.unhold()
                else -> {
                    showToast("接通后可保持通话")
                    return
                }
            }
        } catch (_: Exception) {
            showToast("操作失败")
            return
        }
        handler.postDelayed(::render, 250)
    }

    private fun showKeypadSheet() {
        val call = currentCall() ?: return
        val state = call.details?.state
        if (state != Call.STATE_ACTIVE && state != Call.STATE_HOLDING) {
            showToast("接通后可使用键盘")
            return
        }
        keypadDisplay.text = ""
        showSheet(keypadSheet, "keypad")
    }

    private fun onKeypadKey(ch: String) {
        keypadDisplay.text = keypadDisplay.text.toString() + ch
        val call = currentCall() ?: return
        val state = call.details?.state
        if (state != Call.STATE_ACTIVE && state != Call.STATE_HOLDING) return
        try {
            call.playDtmfTone(ch.first())
            dtmfCall = call
            handler.removeCallbacks(stopToneRunnable)
            handler.postDelayed(stopToneRunnable, 180)
        } catch (_: Exception) {
            // Ignore state races.
        }
    }

    private fun stopDtmfTone() {
        handler.removeCallbacks(stopToneRunnable)
        val call = dtmfCall ?: return
        dtmfCall = null
        try {
            call.stopDtmfTone()
        } catch (_: Exception) {
            // Ignore state races.
        }
    }

    private fun showAddCallSheet() {
        val call = currentCall() ?: return
        val state = call.details?.state
        val canAdd = (state == Call.STATE_ACTIVE || state == Call.STATE_HOLDING) &&
            InCallServiceImpl.canAddCallNow()
        if (!canAdd) {
            showToast("当前无法添加通话")
            return
        }
        addCallInput.setText("")
        showSheet(addCallSheet, "add_call")
    }

    private fun submitAddCall() {
        val number = addCallInput.text?.toString()?.trim().orEmpty()
        if (number.isEmpty()) {
            showToast("请输入号码")
            return
        }
        if (!InCallServiceImpl.canAddCallNow()) {
            showToast("当前无法添加通话")
            return
        }
        closeSheet()
        render()
        placeCall(number, "无法添加通话，请检查电话权限")
    }

    private fun placeCall(number: String, failureMessage: String) {
        try {
            val telecom = getSystemService(TelecomManager::class.java)
            telecom.placeCall(Uri.fromParts("tel", number, null), Bundle())
        } catch (_: Exception) {
            showToast(failureMessage)
        }
    }

    private fun toggleRecording() {
        if (recordingActive) {
            stopRecordingInternal(showToast = true)
            render()
            return
        }
        val call = currentCall() ?: return
        val state = call.details?.state
        if (state != Call.STATE_ACTIVE && state != Call.STATE_HOLDING) {
            showToast("接通后可录音")
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M &&
            checkSelfPermission(Manifest.permission.RECORD_AUDIO) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            pendingRecordAfterPermission = true
            requestPermissions(
                arrayOf(Manifest.permission.RECORD_AUDIO),
                REQUEST_RECORD_AUDIO,
            )
            return
        }
        startRecording()
    }

    private fun startRecording() {
        val call = currentCall() ?: return
        val state = call.details?.state
        if (state != Call.STATE_ACTIVE && state != Call.STATE_HOLDING) {
            showToast("通话已结束")
            return
        }
        val baseDir = getExternalFilesDir(Environment.DIRECTORY_MUSIC) ?: filesDir
        val dir = File(baseDir, "CallRecordings")
        if (!dir.exists()) dir.mkdirs()
        val stamp = SimpleDateFormat("yyyyMMdd_HHmmss", Locale.US).format(Date())
        val safeNumber = lastNumber.filter { it.isDigit() || it == '+' }
            .ifEmpty { "unknown" }
        val file = File(dir, "call_${safeNumber}_$stamp.m4a")
        val sources = intArrayOf(
            MediaRecorder.AudioSource.VOICE_CALL,
            MediaRecorder.AudioSource.VOICE_COMMUNICATION,
            MediaRecorder.AudioSource.MIC,
            MediaRecorder.AudioSource.DEFAULT,
        )
        for (source in sources) {
            val candidate = newRecorder()
            try {
                candidate.setAudioSource(source)
                candidate.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
                candidate.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
                candidate.setAudioEncodingBitRate(64000)
                candidate.setAudioSamplingRate(44100)
                candidate.setOutputFile(file.absolutePath)
                candidate.prepare()
                candidate.start()
                recorder = candidate
                recordingFile = file
                recordingActive = true
                showToast("通话录音已开始")
                render()
                return
            } catch (_: Exception) {
                runCatching { candidate.reset() }
                runCatching { candidate.release() }
                runCatching { if (file.exists()) file.delete() }
            }
        }
        showToast("无法开始录音")
        render()
    }

    private fun newRecorder(): MediaRecorder {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            MediaRecorder(this)
        } else {
            @Suppress("DEPRECATION")
            MediaRecorder()
        }
    }

    private fun stopRecordingInternal(showToast: Boolean) {
        val active = recorder
        val file = recordingFile
        val wasActive = recordingActive
        recorder = null
        recordingFile = null
        recordingActive = false
        if (active != null) {
            var ok = true
            try {
                active.stop()
            } catch (_: Exception) {
                ok = false
            }
            runCatching { active.reset() }
            runCatching { active.release() }
            if (!ok && file != null && file.exists()) {
                runCatching { file.delete() }
            }
            if (showToast && wasActive) {
                if (ok && file != null && file.length() > 0) {
                    showToast("通话录音已保存")
                } else {
                    showToast("通话录音已停止")
                }
            }
        } else if (showToast && wasActive) {
            showToast("通话录音已停止")
        }
    }

    private fun handleHangup() {
        val call = currentCall() ?: return
        val state = call.details?.state
        if (state == Call.STATE_RINGING) {
            declineCall()
            return
        }
        handler.removeCallbacks(stopToneRunnable)
        stopDtmfTone()
        if (recordingActive) stopRecordingInternal(showToast = false)
        if (activeSheet != null) hideSheetImmediate()
        try {
            call.disconnect()
        } catch (_: Exception) {
            // Ignore state races.
        }
        handler.postDelayed(::render, 250)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != REQUEST_RECORD_AUDIO) return
        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        val pending = pendingRecordAfterPermission
        pendingRecordAfterPermission = false
        if (!pending) return
        if (granted) {
            startRecording()
        } else {
            showToast("未授予录音权限")
        }
    }

    // ---------- Ending ----------

    private fun teardownAndFinish() {
        stopRecordingInternal(showToast = false)
        stopDtmfTone()
        handler.removeCallbacks(refresh)
        finishAndRemoveTask()
    }

    // ---------- Sheets & toast ----------

    private fun showSheet(sheet: View, kind: String) {
        val previous = activeSheet
        if (previous != null && previous !== sheet) {
            previous.animate().cancel()
            previous.visibility = View.GONE
            previous.translationY = 0f
        }
        activeSheet = sheet
        activeSheetKind = kind
        if (scrimView.visibility != View.VISIBLE) {
            scrimView.alpha = 0f
            scrimView.visibility = View.VISIBLE
        }
        scrimView.animate().cancel()
        scrimView.animate()
            .alpha(0.46f)
            .setDuration(240)
            .start()
        sheet.animate().cancel()
        sheet.visibility = View.VISIBLE
        sheet.translationY = resources.displayMetrics.heightPixels.toFloat()
        sheet.animate()
            .translationY(0f)
            .setDuration(340)
            .setInterpolator(PathInterpolator(0.32f, 0.72f, 0f, 1f))
            .start()
        render()
    }

    private fun closeSheet() {
        val sheet = activeSheet ?: return
        val kind = activeSheetKind
        activeSheet = null
        activeSheetKind = null
        if (kind == "keypad") stopDtmfTone()
        val fallback = dp(440).toFloat()
        val distance = if (sheet.height > 0) sheet.height.toFloat() else fallback
        sheet.animate().cancel()
        sheet.animate()
            .translationY(distance)
            .setDuration(240)
            .setInterpolator(AccelerateInterpolator())
            .withEndAction {
                if (activeSheet !== sheet) {
                    sheet.visibility = View.GONE
                    sheet.translationY = 0f
                }
            }
            .start()
        scrimView.animate().cancel()
        scrimView.animate()
            .alpha(0f)
            .setDuration(220)
            .withEndAction {
                if (activeSheet == null) scrimView.visibility = View.GONE
            }
            .start()
    }

    private fun closeSheetAndRender() {
        closeSheet()
        render()
    }

    private fun hideSheetImmediate() {
        activeSheet?.let {
            it.animate().cancel()
            it.visibility = View.GONE
            it.translationY = 0f
            it.alpha = 1f
        }
        activeSheet = null
        activeSheetKind = null
        if (::scrimView.isInitialized) {
            scrimView.animate().cancel()
            scrimView.visibility = View.GONE
            scrimView.alpha = 0f
        }
        stopDtmfTone()
    }

    private fun showSystemToast(message: String) {
        Toast.makeText(applicationContext, message, Toast.LENGTH_LONG).show()
    }

    private fun showToast(message: String) {
        if (!::toastView.isInitialized) {
            Toast.makeText(this, message, Toast.LENGTH_SHORT).show()
            return
        }
        handler.removeCallbacks(hideToastRunnable)
        toastView.animate().cancel()
        toastView.text = message
        toastView.visibility = View.VISIBLE
        toastView.alpha = 0f
        toastView.translationY = dp(8).toFloat()
        toastView.animate()
            .alpha(1f)
            .translationY(0f)
            .setDuration(180)
            .start()
        handler.postDelayed(hideToastRunnable, 2200)
    }

    // ---------- Screen transitions & PiP ----------

    private fun showScreen(target: String) {
        val previous = shownScreen
        shownScreen = target
        if (inPip) {
            syncVisibility()
            return
        }
        if (previous == null) {
            syncVisibility()
            return
        }
        if (previous == target) return
        if (target == "incall") {
            incomingView.animate().cancel()
            inCallView.animate().cancel()
            incomingView.visibility = View.VISIBLE
            incomingView.alpha = 1f
            incomingView.scaleX = 1f
            incomingView.scaleY = 1f
            incomingView.translationY = 0f
            inCallView.visibility = View.VISIBLE
            inCallView.translationY = resources.displayMetrics.heightPixels.toFloat()
            incomingView.animate()
                .alpha(0f)
                .scaleX(0.96f)
                .scaleY(0.96f)
                .setDuration(260)
                .start()
            inCallView.animate()
                .translationY(0f)
                .setDuration(340)
                .setInterpolator(PathInterpolator(0.32f, 0.72f, 0f, 1f))
                .withEndAction {
                    if (shownScreen == "incall" && !inPip) {
                        incomingView.visibility = View.GONE
                        incomingView.alpha = 1f
                        incomingView.scaleX = 1f
                        incomingView.scaleY = 1f
                    }
                }
                .start()
        } else {
            incomingView.animate().cancel()
            inCallView.animate().cancel()
            incomingView.visibility = View.VISIBLE
            incomingView.alpha = 1f
            incomingView.scaleX = 1f
            incomingView.scaleY = 1f
            incomingView.translationY = 0f
            inCallView.visibility = View.VISIBLE
            inCallView.animate()
                .translationY(resources.displayMetrics.heightPixels.toFloat())
                .setDuration(300)
                .setInterpolator(PathInterpolator(0.32f, 0.72f, 0f, 1f))
                .withEndAction {
                    if (shownScreen == "incoming" && !inPip) {
                        inCallView.visibility = View.GONE
                        inCallView.translationY = 0f
                    }
                }
                .start()
        }
    }

    private fun syncVisibility() {
        if (inPip) {
            incomingView.animate().cancel()
            inCallView.animate().cancel()
            incomingView.visibility = View.GONE
            inCallView.visibility = View.GONE
            pipView.visibility = View.VISIBLE
            return
        }
        pipView.visibility = View.GONE
        incomingView.animate().cancel()
        inCallView.animate().cancel()
        incomingView.alpha = 1f
        incomingView.scaleX = 1f
        incomingView.scaleY = 1f
        incomingView.translationY = 0f
        inCallView.translationY = 0f
        if (shownScreen == "incoming") {
            incomingView.visibility = View.VISIBLE
            inCallView.visibility = View.GONE
        } else {
            incomingView.visibility = View.GONE
            inCallView.visibility = View.VISIBLE
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        render()
    }

    override fun onDestroy() {
        InCallServiceImpl.removeListener(onCallChanged)
        observedCall?.unregisterCallback(callCallback)
        observedCall = null
        stopRecordingInternal(showToast = false)
        stopDtmfTone()
        handler.removeCallbacksAndMessages(null)
        super.onDestroy()
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        when {
            activeSheet != null -> closeSheetAndRender()
            else -> {
                @Suppress("DEPRECATION")
                super.onBackPressed()
            }
        }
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
        if (inPip && activeSheet != null) {
            hideSheetImmediate()
        }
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

    private fun applyPipLayout() {
        if (!::incomingView.isInitialized) return
        syncVisibility()
    }

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density).toInt()

    companion object {
        private const val REQUEST_RECORD_AUDIO = 9182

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
