package com.ringaroos.app

import android.app.AlarmManager
import android.app.KeyguardManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.graphics.PixelFormat
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.util.Log
import android.view.Gravity
import android.view.View
import android.view.WindowManager

/**
 * Makes the fake call / alarm fill the screen and keeps the event reminder on
 * screen, even while the phone is unlocked and in use.
 *
 * Android only opens an app's screen by itself (a full-screen notification)
 * when the phone is locked; while it is in use the notification becomes a
 * small pop-up that slides away after a few seconds (on Samsung even a tiny
 * "brief" one). With the user's "Display over other apps" permission an app
 * may open itself at any time, so at the scheduled moment an alarm here:
 *  - call / alarm: opens the app with the same intent the notification's
 *    full-screen intent uses (action SELECT_NOTIFICATION, extras
 *    notificationId and payload), so the app shows the ringing screen exactly
 *    as when the notification opens it;
 *  - event: shows [EventBanner], a reminder box that stays until it is tapped
 *    or swiped away (on a locked phone the app opens instead, as before).
 * The notification is still posted by flutter_local_notifications: without
 * the permission, or if this alarm is late, it works as before.
 */
object FakeCallLauncher {
    const val ACTION_FIRE = "com.ringaroos.app.FAKE_CALL_FIRE"
    const val KIND_EVENT = "event"

    // flutter_local_notifications' tap / full-screen intent.
    const val ACTION_SELECT_NOTIFICATION = "SELECT_NOTIFICATION"
    const val EXTRA_NOTIFICATION_ID = "notificationId"
    const val EXTRA_PAYLOAD = "payload"

    private const val EXTRA_KIND = "ringaroosKind"
    private const val EXTRA_TITLE = "ringaroosTitle"
    private const val EXTRA_BODY = "ringaroosBody"
    private const val REQUEST_CODE = 7101
    private const val TAG = "RingaroosLauncher"

    fun canDrawOverlays(context: Context): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.M || Settings.canDrawOverlays(context)

    /** Sets the alarm for [atMillis]; replaces any earlier one. */
    fun schedule(
        context: Context,
        atMillis: Long,
        notificationId: Int,
        payload: String,
        kind: String,
        title: String,
        body: String,
    ) {
        val intent = Intent(context, FakeCallAlarmReceiver::class.java)
            .setAction(ACTION_FIRE)
            .putExtra(EXTRA_NOTIFICATION_ID, notificationId)
            .putExtra(EXTRA_PAYLOAD, payload)
            .putExtra(EXTRA_KIND, kind)
            .putExtra(EXTRA_TITLE, title)
            .putExtra(EXTRA_BODY, body)
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pending = pendingIntent(context, intent)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !alarms.canScheduleExactAlarms()) {
                alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, atMillis, pending)
            } else {
                alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, atMillis, pending)
            }
            Log.d(TAG, "scheduled $kind at $atMillis")
        } catch (e: Exception) {
            Log.w(TAG, "could not schedule: $e")
        }
    }

    /** Cancels the alarm and removes the event reminder box. */
    fun cancel(context: Context) {
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        alarms.cancel(
            pendingIntent(
                context,
                Intent(context, FakeCallAlarmReceiver::class.java).setAction(ACTION_FIRE),
            ),
        )
        EventBanner.hide()
    }

    private fun pendingIntent(context: Context, intent: Intent): PendingIntent {
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) flags = flags or PendingIntent.FLAG_IMMUTABLE
        return PendingIntent.getBroadcast(context, REQUEST_CODE, intent, flags)
    }

    fun isLocked(context: Context): Boolean =
        (context.getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager).isKeyguardLocked

    /**
     * Opens the app as the notification's full-screen intent would. Android 15
     * only lets an app with "Display over other apps" open itself while it
     * shows a window over other apps, so a 1-pixel invisible one is shown for
     * a moment.
     */
    fun openApp(context: Context, notificationId: Int, payload: String, onDone: () -> Unit) {
        val app = context.applicationContext
        val anchor = showAnchor(app)
        try {
            app.startActivity(
                Intent(app, MainActivity::class.java)
                    .setAction(ACTION_SELECT_NOTIFICATION)
                    .putExtra(EXTRA_NOTIFICATION_ID, notificationId)
                    .putExtra(EXTRA_PAYLOAD, payload)
                    .addFlags(
                        Intent.FLAG_ACTIVITY_NEW_TASK or
                            Intent.FLAG_ACTIVITY_SINGLE_TOP or
                            Intent.FLAG_ACTIVITY_REORDER_TO_FRONT,
                    ),
            )
        } catch (e: Exception) {
            Log.w(TAG, "could not open the app: $e")
        }
        Handler(Looper.getMainLooper()).postDelayed({
            removeView(app, anchor)
            onDone()
        }, 3000)
    }

    private fun showAnchor(context: Context): View? {
        if (!canDrawOverlays(context)) return null
        return try {
            val view = View(context)
            val params = WindowManager.LayoutParams(
                1,
                1,
                overlayType(),
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                    WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE,
                PixelFormat.TRANSLUCENT,
            )
            params.gravity = Gravity.TOP or Gravity.START
            (context.getSystemService(Context.WINDOW_SERVICE) as WindowManager).addView(view, params)
            view
        } catch (e: Exception) {
            Log.w(TAG, "could not add the anchor window: $e")
            null
        }
    }

    fun removeView(context: Context, view: View?) {
        if (view == null) return
        try {
            (context.getSystemService(Context.WINDOW_SERVICE) as WindowManager).removeView(view)
        } catch (e: Exception) {
            // Already removed.
        }
    }

    @Suppress("DEPRECATION")
    fun overlayType(): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            WindowManager.LayoutParams.TYPE_PHONE
        }

    /**
     * The phone's notification sound, once, on the alarm volume, so it is heard
     * on silent / vibrate too, like an alarm clock (the event's notification
     * is silent when the reminder box is shown).
     */
    fun playNotificationSound(context: Context) {
        try {
            val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                ?: return
            val ringtone = RingtoneManager.getRingtone(context.applicationContext, uri) ?: return
            ringtone.audioAttributes = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ALARM)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            ringtone.play()
        } catch (e: Exception) {
            Log.w(TAG, "could not play the sound: $e")
        }
    }

    /** Turns the screen on for a few seconds (the phone is not locked). */
    @Suppress("DEPRECATION")
    fun wakeScreen(context: Context) {
        try {
            val power = context.getSystemService(Context.POWER_SERVICE) as PowerManager
            if (power.isInteractive) return
            power.newWakeLock(
                PowerManager.SCREEN_BRIGHT_WAKE_LOCK or PowerManager.ACQUIRE_CAUSES_WAKEUP,
                "Ringaroos:event",
            ).acquire(10_000)
        } catch (e: Exception) {
            Log.w(TAG, "could not wake the screen: $e")
        }
    }

    internal fun handleFire(context: Context, intent: Intent, onDone: () -> Unit) {
        val id = intent.getIntExtra(EXTRA_NOTIFICATION_ID, 0)
        val payload = intent.getStringExtra(EXTRA_PAYLOAD) ?: ""
        val kind = intent.getStringExtra(EXTRA_KIND) ?: ""
        Log.d(TAG, "fire $kind overlay=${canDrawOverlays(context)} locked=${isLocked(context)}")
        if (!canDrawOverlays(context)) {
            // The notification does it all, as before. (An event scheduled
            // while the permission was on has a silent notification: at least
            // make its sound.)
            if (kind == KIND_EVENT) playNotificationSound(context)
            onDone()
            return
        }
        if (kind == KIND_EVENT) {
            playNotificationSound(context)
            if (isLocked(context)) {
                // Locked: the reminder screen over the lock screen, as before.
                openApp(context, id, payload, onDone)
            } else {
                wakeScreen(context)
                // The broadcast ends only once the box is on screen.
                EventBanner.show(
                    context.applicationContext,
                    id,
                    payload,
                    intent.getStringExtra(EXTRA_TITLE) ?: "",
                    intent.getStringExtra(EXTRA_BODY) ?: "",
                    onDone,
                )
            }
            return
        }
        openApp(context, id, payload, onDone)
    }
}

/** Receives [FakeCallLauncher]'s alarm. */
class FakeCallAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != FakeCallLauncher.ACTION_FIRE) return
        val pending = goAsync()
        try {
            FakeCallLauncher.handleFire(context, intent) { pending.finish() }
        } catch (e: Exception) {
            Log.w("RingaroosLauncher", "fire failed: $e")
            pending.finish()
        }
    }
}
