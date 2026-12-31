package com.ringaroos.app

import android.animation.Animator
import android.animation.AnimatorListenerAdapter
import android.annotation.SuppressLint
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Handler
import android.os.Looper
import android.text.TextUtils
import android.text.format.DateFormat
import android.util.Log
import android.util.TypedValue
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.WindowManager
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import java.util.Date
import kotlin.math.abs

/**
 * The fake event's reminder box: shown at the top of the screen over any app,
 * the size of a normal event notification (an icon, "Reminder · now", the
 * title and one line), and it stays until the user acts on it:
 *  - tap: opens the app, like tapping the event notification (capture step);
 *  - swipe left, right or up: declined, like swiping the notification away
 *    (sent to flutter_local_notifications' dismiss handler, which declines it
 *    on the server even when the app is closed);
 *  - after [SHOW_FOR_MS] it goes away by itself (missed).
 * Needs "Display over other apps".
 */
object EventBanner {
    private const val SHOW_FOR_MS = 120_000L
    private const val TAG = "RingaroosBanner"

    // flutter_local_notifications' dismiss broadcast.
    private const val PLUGIN_RECEIVER =
        "com.dexterous.flutterlocalnotifications.ActionBroadcastReceiver"
    private const val ACTION_DISMISSED =
        "com.dexterous.flutterlocalnotifications.ActionBroadcastReceiver.ACTION_DISMISSED"
    private const val EXTRA_DISMISS_ISOLATE = "dismissIsolate"
    private const val DISMISS_ISOLATE_BACKGROUND = 1

    private val handler = Handler(Looper.getMainLooper())
    private var view: View? = null
    private var appContext: Context? = null
    private val timeout = Runnable { hide() }

    /**
     * Shows the box at once and calls [onDone] only when it is on screen.
     *
     * From the alarm receiver, [onDone] ends the broadcast. Ending it first
     * (as before 30 Dec) let Android 14+ freeze the app, which was in the
     * background, before the box was added or had slid in, so it appeared
     * only when Ringaroos was next opened (client test: event "with screen
     * open": "pop-up does not appear"). Once the box is on screen the app
     * counts as visible and isn't frozen.
     */
    fun show(
        context: Context,
        notificationId: Int,
        payload: String,
        title: String,
        body: String,
        onDone: () -> Unit = {},
    ) {
        val work = Runnable {
            hide()
            try {
                val card = build(context, notificationId, payload, title, body)
                val params = WindowManager.LayoutParams(
                    WindowManager.LayoutParams.MATCH_PARENT,
                    WindowManager.LayoutParams.WRAP_CONTENT,
                    FakeCallLauncher.overlayType(),
                    WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                        WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
                    PixelFormat.TRANSLUCENT,
                )
                params.gravity = Gravity.TOP
                params.y = statusBarHeight(context) + dp(context, 6)
                (context.getSystemService(Context.WINDOW_SERVICE) as WindowManager).addView(card, params)
                view = card
                appContext = context
                // No slide-in: it is in place the moment it is added.
                handler.postDelayed(timeout, SHOW_FOR_MS)
                Log.d(TAG, "reminder shown")
            } catch (e: Exception) {
                Log.w(TAG, "could not show the reminder: $e")
            } finally {
                onDone()
            }
        }
        if (Looper.myLooper() == Looper.getMainLooper()) work.run() else handler.post(work)
    }

    fun hide() {
        handler.removeCallbacks(timeout)
        val current = view ?: return
        val context = appContext ?: return
        view = null
        FakeCallLauncher.removeView(context, current)
    }

    private fun opened(context: Context, notificationId: Int, payload: String) {
        hide()
        FakeCallLauncher.openApp(context, notificationId, payload) {}
    }

    private fun swipedAway(context: Context, notificationId: Int, payload: String) {
        hide()
        try {
            (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
                .cancel(notificationId)
            context.sendBroadcast(
                Intent(ACTION_DISMISSED)
                    .setClassName(context, PLUGIN_RECEIVER)
                    .putExtra(FakeCallLauncher.EXTRA_NOTIFICATION_ID, notificationId)
                    .putExtra(FakeCallLauncher.EXTRA_PAYLOAD, payload)
                    .putExtra(EXTRA_DISMISS_ISOLATE, DISMISS_ISOLATE_BACKGROUND),
            )
        } catch (e: Exception) {
            Log.w(TAG, "could not decline: $e")
        }
    }

    @SuppressLint("ClickableViewAccessibility")
    private fun build(
        context: Context,
        notificationId: Int,
        payload: String,
        title: String,
        body: String,
    ): View {
        val dark = (context.resources.configuration.uiMode and
            Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES
        val surface = if (dark) Color.rgb(0x2B, 0x2B, 0x2F) else Color.WHITE
        val primaryText = if (dark) Color.WHITE else Color.rgb(0x1C, 0x1C, 0x1E)
        val secondaryText = if (dark) Color.rgb(0xB0, 0xB0, 0xB5) else Color.rgb(0x5F, 0x5F, 0x66)

        val card = LinearLayout(context).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(context, 16), dp(context, 14), dp(context, 16), dp(context, 14))
            background = GradientDrawable().apply {
                cornerRadius = dp(context, 22).toFloat()
                setColor(surface)
            }
            elevation = dp(context, 8).toFloat()
        }

        val icon = ImageView(context).apply {
            setImageResource(android.R.drawable.ic_menu_my_calendar)
            setColorFilter(Color.rgb(0x1A, 0x73, 0xE8))
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(if (dark) Color.rgb(0x3A, 0x3A, 0x40) else Color.rgb(0xE8, 0xF0, 0xFE))
            }
            val pad = dp(context, 8)
            setPadding(pad, pad, pad, pad)
        }
        card.addView(icon, LinearLayout.LayoutParams(dp(context, 40), dp(context, 40)))

        val texts = LinearLayout(context).apply { orientation = LinearLayout.VERTICAL }
        val time = DateFormat.getTimeFormat(context).format(Date())
        texts.addView(text(context, "Reminder · $time", 12f, secondaryText, false))
        texts.addView(text(context, title, 16f, primaryText, true))
        if (body.isNotEmpty()) texts.addView(text(context, body, 14f, secondaryText, false))
        card.addView(
            texts,
            LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f).apply {
                marginStart = dp(context, 14)
            },
        )

        // Side margins, so it looks like a notification card.
        val frame = LinearLayout(context).apply {
            setPadding(dp(context, 10), 0, dp(context, 10), dp(context, 10))
            addView(
                card,
                LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.MATCH_PARENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                ),
            )
        }

        val slop = ViewConfiguration.get(context).scaledTouchSlop
        val swipe = dp(context, 60)
        var downX = 0f
        var downY = 0f
        card.setOnTouchListener { v, event ->
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    downX = event.rawX
                    downY = event.rawY
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    v.translationX = event.rawX - downX
                    v.translationY = minOf(0f, event.rawY - downY)
                    v.alpha = 1f - minOf(0.7f, abs(v.translationX) / v.width.coerceAtLeast(1))
                    true
                }
                MotionEvent.ACTION_UP -> {
                    val dx = event.rawX - downX
                    val dy = event.rawY - downY
                    when {
                        abs(dx) > swipe || dy < -swipe / 2 -> {
                            v.animate()
                                .translationX(if (abs(dx) > swipe) dx * 3 else 0f)
                                .translationY(if (abs(dx) > swipe) 0f else -v.height.toFloat() * 2)
                                .alpha(0f)
                                .setDuration(180)
                                .setListener(object : AnimatorListenerAdapter() {
                                    override fun onAnimationEnd(animation: Animator) {
                                        swipedAway(context, notificationId, payload)
                                    }
                                })
                                .start()
                        }
                        abs(dx) < slop && abs(dy) < slop -> opened(context, notificationId, payload)
                        else -> v.animate().translationX(0f).translationY(0f).alpha(1f)
                            .setDuration(150).start()
                    }
                    true
                }
                MotionEvent.ACTION_CANCEL -> {
                    v.animate().translationX(0f).translationY(0f).alpha(1f).setDuration(150).start()
                    true
                }
                else -> false
            }
        }
        return frame
    }

    private fun text(context: Context, value: String, size: Float, color: Int, bold: Boolean) =
        TextView(context).apply {
            text = value
            setTextSize(TypedValue.COMPLEX_UNIT_SP, size)
            setTextColor(color)
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
            if (bold) typeface = Typeface.DEFAULT_BOLD
        }

    private fun statusBarHeight(context: Context): Int {
        val id = context.resources.getIdentifier("status_bar_height", "dimen", "android")
        return if (id > 0) context.resources.getDimensionPixelSize(id) else dp(context, 24)
    }

    private fun dp(context: Context, value: Int): Int =
        TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_DIP,
            value.toFloat(),
            context.resources.displayMetrics,
        ).toInt()
}
