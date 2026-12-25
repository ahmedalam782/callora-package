package com.alam.callora.call

import android.app.Activity
import android.app.KeyguardManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ActivityInfo
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.Drawable
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.text.TextUtils
import android.view.Gravity
import android.view.View
import android.view.ViewGroup.MarginLayoutParams
import android.view.Window
import android.view.WindowManager
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import com.alam.callora.R
import com.squareup.picasso.OkHttp3Downloader
import com.squareup.picasso.Picasso
import com.squareup.picasso.Target
import de.hdodenhof.circleimageview.CircleImageView
import kotlin.math.abs
import okhttp3.OkHttpClient


/**
 * The incoming call page in the app's call design: a flat page, light or dark
 * with the phone, an RTL-aware brand header (app name + app logo mark), the
 * contact picture (or initials) inside an accent ring, and decline / answer
 * buttons with their names under them.
 */
class CallkitIncomingActivity : Activity() {

    companion object {

        private const val ACTION_ENDED_CALL_INCOMING =
                "com.alam.callora.ACTION_ENDED_CALL_INCOMING"

        private const val FLUTTER_PREFS = "FlutterSharedPreferences"
        private const val KEY_LANGUAGE = "flutter.callora.language"
        private const val KEY_APP_NAME = "flutter.callora.app_name"
        private const val KEY_ACCENT = "flutter.callora.accent_color"
        private const val KEY_LOGO_ASSET = "flutter.callora.logo_asset"
        private const val KEY_SUBTITLE = "flutter.callora.subtitle"
        private const val KEY_ROLE = "flutter.callora.contact_role"
        private const val KEY_PROMPT = "flutter.callora.incoming_prompt"

        fun getIntent(context: Context, data: Bundle) = Intent(context, CallkitIncomingActivity::class.java).apply {
            action = "${context.packageName}.${CallkitConstants.ACTION_CALL_INCOMING}"
            putExtra(CallkitConstants.EXTRA_CALLKIT_INCOMING_DATA, data)
            flags = Intent.FLAG_ACTIVITY_NEW_TASK
        }

        fun getIntentEnded(context: Context, isAccepted: Boolean): Intent {
            val intent = Intent("${context.packageName}.${ACTION_ENDED_CALL_INCOMING}")
            intent.putExtra("ACCEPTED", isAccepted)
            return intent
        }
    }

    inner class EndedCallkitIncomingBroadcastReceiver : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (!isFinishing) {
                val isAccepted = intent.getBooleanExtra("ACCEPTED", false)
                if (isAccepted) {
                    finishDelayed()
                } else {
                    finishTask()
                }
            }
        }
    }

    private var endedCallkitIncomingBroadcastReceiver = EndedCallkitIncomingBroadcastReceiver()

    private lateinit var ivBackground: View

    private lateinit var tvNameCaller: TextView
    private lateinit var tvNumber: TextView
    private lateinit var tvInitials: TextView
    private lateinit var ivAvatar: CircleImageView
    private lateinit var llHeader: LinearLayout
    private lateinit var llBrandText: LinearLayout
    private lateinit var ivAppLogo: ImageView
    private lateinit var tvAppName: TextView
    private lateinit var tvPrivate: TextView
    private lateinit var tvRole: TextView
    private lateinit var tvPrompt: TextView
    private val dotsHandler = Handler(Looper.getMainLooper())
    private var dotsStep = 0
    private var statusBase = ""

    private lateinit var llAction: LinearLayout
    private lateinit var ivAcceptCall: ImageView
    private lateinit var tvAccept: TextView

    private lateinit var ivDeclineCall: ImageView
    private lateinit var tvDecline: TextView

    // Picasso keeps only a weak reference to a Target; hold it until it loads.
    private var avatarTarget: Target? = null

    @Suppress("DEPRECATION")
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        requestedOrientation = if (!Utils.isTablet(this@CallkitIncomingActivity)) {
            ActivityInfo.SCREEN_ORIENTATION_PORTRAIT
        } else {
            ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            setTurnScreenOn(true)
        } else {
            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            window.addFlags(WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON)
            window.addFlags(WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD)
        }
        transparentStatusAndNavigation()
        setContentView(R.layout.activity_callkit_incoming)
        initView()
        applyHostFontsIfPresent()
        incomingData(intent)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(
                endedCallkitIncomingBroadcastReceiver,
                IntentFilter("${packageName}.${ACTION_ENDED_CALL_INCOMING}"),
                Context.RECEIVER_EXPORTED,
            )
        } else {
            registerReceiver(
                endedCallkitIncomingBroadcastReceiver,
                IntentFilter("${packageName}.${ACTION_ENDED_CALL_INCOMING}")
            )
        }
    }

    private fun wakeLockRequest(duration: Long) {
        val pm = applicationContext.getSystemService(POWER_SERVICE) as PowerManager
        val wakeLock = pm.newWakeLock(
                PowerManager.SCREEN_BRIGHT_WAKE_LOCK or PowerManager.FULL_WAKE_LOCK or PowerManager.ACQUIRE_CAUSES_WAKEUP,
                "Callkit:PowerManager"
        )
        wakeLock.acquire(duration)
    }

    private fun transparentStatusAndNavigation() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.KITKAT && Build.VERSION.SDK_INT < Build.VERSION_CODES.LOLLIPOP) {
            setWindowFlag(
                    WindowManager.LayoutParams.FLAG_TRANSLUCENT_STATUS
                            or WindowManager.LayoutParams.FLAG_TRANSLUCENT_NAVIGATION, true
            )
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.KITKAT) {
            val flags = (View.SYSTEM_UI_FLAG_LAYOUT_STABLE
                    or View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
                    or View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION)
            window.decorView.systemUiVisibility = flags
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            setWindowFlag(
                    (WindowManager.LayoutParams.FLAG_TRANSLUCENT_STATUS
                            or WindowManager.LayoutParams.FLAG_TRANSLUCENT_NAVIGATION), false
            )
            window.statusBarColor = Color.TRANSPARENT
            window.navigationBarColor = Color.TRANSPARENT
        }
    }

    private fun setWindowFlag(bits: Int, on: Boolean) {
        val win: Window = window
        val winParams: WindowManager.LayoutParams = win.attributes
        if (on) {
            winParams.flags = winParams.flags or bits
        } else {
            winParams.flags = winParams.flags and bits.inv()
        }
        win.attributes = winParams
    }

    /**
     * Uses the host Flutter app's Arabic font when bundled under flutter_assets,
     * so the native incoming call screen matches the in-app Flutter typography.
     */
    private fun applyHostFontsIfPresent() {
        val boldCandidates = listOf(
            "flutter_assets/assets/fonts/Hanimation_Arabic_Bold.ttf",
            "flutter_assets/lib/core/common/assets/fonts/ArbFONTS-Hanimation_Arabic_Bold.otf",
        )
        for (fontPath in boldCandidates) {
            try {
                val bold = Typeface.createFromAsset(assets, fontPath)
                tvAppName.typeface = bold
                tvPrivate.typeface = bold
                tvNameCaller.typeface = bold
                tvInitials.typeface = bold
                tvDecline.typeface = bold
                tvAccept.typeface = bold
                break
            } catch (_: Exception) {
            }
        }
        val mediumCandidates = listOf(
            "flutter_assets/assets/fonts/Hanimation_Arabic_Medium.ttf",
            "flutter_assets/lib/core/common/assets/fonts/ArbFONTS-Hanimation_Arabic_Medium.otf",
        )
        for (fontPath in mediumCandidates) {
            try {
                val medium = Typeface.createFromAsset(assets, fontPath)
                tvNumber.typeface = medium
                tvRole.typeface = medium
                tvPrompt.typeface = medium
                break
            } catch (_: Exception) {
            }
        }
    }

    private fun incomingData(intent: Intent) {
        val data = intent.extras?.getBundle(CallkitConstants.EXTRA_CALLKIT_INCOMING_DATA)
        if (data == null) {
            finish()
            return
        }

        val isShowFullLockedScreen = data.getBoolean(CallkitConstants.EXTRA_CALLKIT_IS_SHOW_FULL_LOCKED_SCREEN, true)
        if (isShowFullLockedScreen) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
                setShowWhenLocked(true)
            } else {
                window.addFlags(WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED)
            }
        }

        val caller = data.getString(CallkitConstants.EXTRA_CALLKIT_NAME_CALLER, "") ?: ""
        val handle = data.getString(CallkitConstants.EXTRA_CALLKIT_HANDLE, "") ?: ""
        val textAccept = data.getString(CallkitConstants.EXTRA_CALLKIT_TEXT_ACCEPT, "") ?: ""
        val textDecline = data.getString(CallkitConstants.EXTRA_CALLKIT_TEXT_DECLINE, "") ?: ""

        tvNameCaller.text = caller
        statusBase = handle.trimEnd('.', '…', ' ')
        tvNumber.text = statusBase
        startStatusDots()
        val ringPrefs = getSharedPreferences(FLUTTER_PREFS, Context.MODE_PRIVATE)
        // The Flutter incoming screen has no role line: keep both the same.
        tvRole.visibility = View.GONE
        ringPrefs.getString(KEY_PROMPT, "").orEmpty().let {
            tvPrompt.text = it
            tvPrompt.visibility = View.GONE
        }
        tvInitials.text = initialsOf(caller)
        applyAccentToAvatar(ringPrefs)

        bindBrand(data, handle = handle, textAccept = textAccept)

        loadAvatar(data)

        val callType = data.getInt(CallkitConstants.EXTRA_CALLKIT_TYPE, 0)
        if (callType > 0) {
            val pad = (22 * resources.displayMetrics.density).toInt()
            ivAcceptCall.setPadding(pad, pad, pad, pad)
            ivAcceptCall.setImageResource(R.drawable.ic_video)
        }
        val duration = data.getLong(CallkitConstants.EXTRA_CALLKIT_DURATION, 0L)
        wakeLockRequest(duration)

        finishTimeout(data, duration)

        tvAccept.text = if (TextUtils.isEmpty(textAccept)) getString(R.string.text_accept) else textAccept
        tvDecline.text = if (TextUtils.isEmpty(textDecline)) getString(R.string.text_decline) else textDecline
    }

    /**
     * Paints the initials portrait with the app's accent colour (light to deep,
     * diagonal) and white initials, like the Flutter call screen. Without a saved
     * accent the layout's default red gradient stays.
     */
    /** Paints the ring and the soft waves round the portrait with the app's accent. */
    private fun applyAccentToAvatar(prefs: android.content.SharedPreferences) {
        val saved = try {
            prefs.getLong(KEY_ACCENT, 0L).toInt()
        } catch (_: Exception) {
            0
        }
        val accent = if (saved != 0) saved else androidx.core.content.ContextCompat.getColor(this, R.color.callora_accent)
        val density = resources.displayMetrics.density
        val rings = listOf(
            R.id.ringAvatar to 2f,
            R.id.viewPulse1 to 3f,
            R.id.viewPulse2 to 3f,
        )
        for ((id, width) in rings) {
            val d = findViewById<View>(id)?.background?.mutate() as? android.graphics.drawable.GradientDrawable
            d?.setStroke((width * density).toInt(), accent)
        }
    }

    /** "Incoming call" with dots that fill in one at a time, like the Flutter screen. */
    private fun startStatusDots() {
        if (statusBase.isBlank()) return
        val tick = object : Runnable {
            override fun run() {
                if (isFinishing) return
                dotsStep = (dotsStep + 1) % 4
                // The unfilled dots stay (invisible) so the text does not shift.
                val shown = ".".repeat(dotsStep)
                val hidden = ".".repeat(3 - dotsStep)
                val span = android.text.SpannableString(statusBase + shown + hidden)
                span.setSpan(
                    android.text.style.ForegroundColorSpan(Color.TRANSPARENT),
                    statusBase.length + shown.length,
                    span.length,
                    android.text.Spanned.SPAN_EXCLUSIVE_EXCLUSIVE,
                )
                tvNumber.text = span
                dotsHandler.postDelayed(this, 450)
            }
        }
        dotsHandler.post(tick)
    }

    /** One or two capital letters from the name, like the in-app call screen. */
    private fun initialsOf(name: String): String {
        val letters = name.trim().split(Regex("\\s+"))
                .filter { it.isNotEmpty() }
                .take(2)
                .joinToString("") { it.substring(0, it.offsetByCodePoints(0, 1)).uppercase() }
        return if (letters.isEmpty()) "?" else letters
    }

    /**
     * Configures the brand header to match Flutter's `CallHeader`:
     * - Follows the app's saved language (`ar` -> RTL: logo on the right, text
     *   right-aligned to its left; `en` -> LTR: logo on the left, text left-aligned).
     * - Loads the exact `logoAsset` saved by `CallBranding` from `flutter_assets`
     *   when available, falling back to the launcher icon.
     */
    private fun bindBrand(data: Bundle, handle: String, textAccept: String) {
        val prefs = getSharedPreferences(FLUTTER_PREFS, Context.MODE_PRIVATE)
        val savedLang = prefs.getString(KEY_LANGUAGE, null)
        val arabicRegex = Regex("[\\u0600-\\u06FF]")
        val isArabic = when {
            savedLang != null && savedLang.isNotEmpty() -> savedLang.startsWith("ar")
            arabicRegex.containsMatchIn(handle) || arabicRegex.containsMatchIn(textAccept) -> true
            else -> resources.configuration.layoutDirection == View.LAYOUT_DIRECTION_RTL
        }

        // Logo after the name, on the right, as in the Flutter header.
        // Arabic: logo on the right. English: logo on the left (like CallHeader).
        llHeader.layoutDirection =
                if (isArabic) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR
        llBrandText.gravity = Gravity.START

        @Suppress("UNCHECKED_CAST")
        val extraMap = data.getSerializable(CallkitConstants.EXTRA_CALLKIT_EXTRA) as? Map<String, Any?>

        val appNameExtra = (data.getString(CallkitConstants.EXTRA_CALLKIT_APP_NAME, "") ?: "")
                .ifBlank { (extraMap?.get("appName") as? String).orEmpty() }
                .ifBlank { prefs.getString(KEY_APP_NAME, "").orEmpty() }
        val name = appNameExtra.ifBlank {
            try {
                applicationInfo.loadLabel(packageManager).toString()
            } catch (_: Exception) {
                ""
            }
        }
        // One centred line, "App name · Voice call", like the Flutter header.
        val isVideo = data.getInt(CallkitConstants.EXTRA_CALLKIT_TYPE, 0) > 0
        val savedSubtitle = prefs.getString(KEY_SUBTITLE, null)
        val subtitleText = savedSubtitle ?: when {
            isVideo -> if (isArabic) "مكالمة فيديو" else "Video call"
            else -> if (isArabic) "مكالمة صوتية" else "Voice call"
        }
        val headerText = listOf(name, subtitleText).filter { it.isNotBlank() }.joinToString(" · ")
        tvAppName.text = headerText
        tvAppName.textSize = 14f
        tvAppName.setTextColor(androidx.core.content.ContextCompat.getColor(this, R.color.call_text))
        tvAppName.visibility = if (headerText.isBlank()) View.GONE else View.VISIBLE
        tvPrivate.visibility = View.GONE

        val logoAsset = ((extraMap?.get("logoAsset") as? String).orEmpty())
                .ifBlank { prefs.getString(KEY_LOGO_ASSET, "").orEmpty() }

        var logoLoaded = false
        if (logoAsset.isNotBlank()) {
            val candidates = listOf(
                "flutter_assets/$logoAsset",
                logoAsset,
            )
            for (assetKey in candidates) {
                try {
                    assets.open(assetKey).use { stream ->
                        val bmp = BitmapFactory.decodeStream(stream)
                        if (bmp != null) {
                            ivAppLogo.setImageBitmap(bmp)
                            logoLoaded = true
                        }
                    }
                    if (logoLoaded) break
                } catch (_: Exception) {
                }
            }
        }

        // No logo given: the built-in call mark (a vector inside the package).
        if (!logoLoaded) {
            ivAppLogo.setImageResource(R.drawable.ic_call_logo)
            ivAppLogo.clipToOutline = false
            ivAppLogo.visibility = View.VISIBLE
        }

        if (logoLoaded) {
            ivAppLogo.visibility = View.VISIBLE
            val shouldClip = !logoAsset.endsWith("call_header_logo.png")
            ivAppLogo.clipToOutline = shouldClip
            if (shouldClip) {
                ivAppLogo.outlineProvider = object : android.view.ViewOutlineProvider() {
                    override fun getOutline(view: View, outline: android.graphics.Outline) {
                        outline.setRoundRect(0, 0, view.width, view.height, view.width * 0.24f)
                    }
                }
            }
        }
    }

    /** Shows the contact's photo over the initials, if it loads and is a real photo. */
    private fun loadAvatar(data: Bundle) {
        val avatarUrl = data.getString(CallkitConstants.EXTRA_CALLKIT_AVATAR, "")
        if (avatarUrl.isNullOrEmpty()) return
        @Suppress("UNCHECKED_CAST")
        val headers = (data.getSerializable(CallkitConstants.EXTRA_CALLKIT_HEADERS)
                as? HashMap<String, Any?>) ?: HashMap()
        val target = object : Target {
            override fun onBitmapLoaded(bitmap: Bitmap?, from: Picasso.LoadedFrom?) {
                if (bitmap == null || looksLikeCode(bitmap)) return
                ivAvatar.setImageBitmap(bitmap)
                ivAvatar.visibility = View.VISIBLE
            }

            override fun onBitmapFailed(e: Exception?, errorDrawable: Drawable?) {}

            override fun onPrepareLoad(placeHolderDrawable: Drawable?) {}
        }
        avatarTarget = target
        getPicassoInstance(this@CallkitIncomingActivity, headers).load(avatarUrl).into(target)
    }

    /**
     * A QR code or barcode used as a "photo" is almost pure black and white,
     * which a real photo never is. Same rule as the in-app call screen.
     */
    private fun looksLikeCode(bitmap: Bitmap): Boolean {
        val width = bitmap.width
        val height = bitmap.height
        val pixels = width * height
        if (pixels == 0) return false
        val step = maxOf(1, pixels / 4000)
        var total = 0
        var extreme = 0
        var dark = 0
        var p = 0
        while (p < pixels) {
            val pixel = bitmap.getPixel(p % width, p / width)
            val luma = 0.299 * Color.red(pixel) + 0.587 * Color.green(pixel) + 0.114 * Color.blue(pixel)
            total++
            if (luma < 45) {
                extreme++
                dark++
            } else if (luma > 210) {
                extreme++
            }
            p += step
        }
        if (total == 0) return false
        val extremeShare = extreme.toDouble() / total
        val darkShare = dark.toDouble() / total
        return extremeShare > 0.88 && darkShare > 0.2 && darkShare < 0.8
    }

    private fun finishTimeout(data: Bundle?, duration: Long) {
        val currentSystemTime = System.currentTimeMillis()
        val timeStartCall =
                data?.getLong(CallkitNotificationManager.EXTRA_TIME_START_CALL, currentSystemTime)
                        ?: currentSystemTime

        val timeOut = duration - abs(currentSystemTime - timeStartCall)
        Handler(Looper.getMainLooper()).postDelayed({
            if (!isFinishing) {
                finishTask()
            }
        }, timeOut)
    }

    private fun initView() {
        ivBackground = findViewById(R.id.ivBackground)

        tvNameCaller = findViewById(R.id.tvNameCaller)
        tvNumber = findViewById(R.id.tvNumber)
        tvInitials = findViewById(R.id.tvInitials)
        ivAvatar = findViewById(R.id.ivAvatar)
        llHeader = findViewById(R.id.llHeader)
        llBrandText = findViewById(R.id.llBrandText)
        ivAppLogo = findViewById(R.id.ivAppLogo)
        tvAppName = findViewById(R.id.tvAppName)
        tvPrivate = findViewById(R.id.tvPrivate)
        tvRole = findViewById(R.id.tvRole)
        tvPrompt = findViewById(R.id.tvPrompt)

        llAction = findViewById(R.id.llAction)

        // Two rings pulsing out from the portrait, half a cycle apart.
        findViewById<View>(R.id.viewPulse1).startAnimation(
            android.view.animation.AnimationUtils.loadAnimation(this, R.anim.pulse_ring)
        )
        findViewById<View>(R.id.viewPulse2).startAnimation(
            android.view.animation.AnimationUtils.loadAnimation(this, R.anim.pulse_ring).apply {
                startOffset = 1200
            }
        )

        val params = llAction.layoutParams as MarginLayoutParams
        params.setMargins(
            0, 0, 0,
            Utils.getNavigationBarHeight(this@CallkitIncomingActivity) +
                (36 * resources.displayMetrics.density).toInt()
        )
        llAction.layoutParams = params

        ivAcceptCall = findViewById(R.id.ivAcceptCall)
        tvAccept = findViewById(R.id.tvAccept)
        ivDeclineCall = findViewById(R.id.ivDeclineCall)
        tvDecline = findViewById(R.id.tvDecline)

        ivAcceptCall.setOnClickListener {
            onAcceptClick()
        }
        ivDeclineCall.setOnClickListener {
            onDeclineClick()
        }
    }

    private fun onAcceptClick() {
        val data = intent.extras?.getBundle(CallkitConstants.EXTRA_CALLKIT_INCOMING_DATA)
        val acceptIntent = TransparentActivity.getIntent(this, CallkitConstants.ACTION_CALL_ACCEPT, data)
        startActivity(acceptIntent)

        dismissKeyguard()
        finish()
    }

    private fun dismissKeyguard() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val keyguardManager = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
            keyguardManager.requestDismissKeyguard(this, null)
        }
    }

    private fun onDeclineClick() {
        val data = intent.extras?.getBundle(CallkitConstants.EXTRA_CALLKIT_INCOMING_DATA)
        val intent = CallkitIncomingBroadcastReceiver.getIntentDecline(this@CallkitIncomingActivity, data)
        sendBroadcast(intent)
        finishTask()
    }

    private fun finishDelayed() {
        Handler(Looper.getMainLooper()).postDelayed({
            finishTask()
        }, 1000)
    }

    private fun finishTask() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            finishAndRemoveTask()
        } else {
            finish()
        }
    }

    private fun getPicassoInstance(context: Context, headers: HashMap<String, Any?>): Picasso {
        val client = OkHttpClient.Builder()
                .addNetworkInterceptor { chain ->
                    val newRequestBuilder: okhttp3.Request.Builder = chain.request().newBuilder()
                    for ((key, value) in headers) {
                        newRequestBuilder.addHeader(key, value.toString())
                    }
                    chain.proceed(newRequestBuilder.build())
                }
                .build()
        return Picasso.Builder(context)
                .downloader(OkHttp3Downloader(client))
                .build()
    }

    override fun onDestroy() {
        dotsHandler.removeCallbacksAndMessages(null)
        unregisterReceiver(endedCallkitIncomingBroadcastReceiver)
        super.onDestroy()
    }
}
