package com.ringaroos.app

import android.app.KeyguardManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.util.Log
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// FlutterFragmentActivity (not FlutterActivity): Stripe's payment sheet needs
// the support FragmentManager.
class MainActivity : FlutterFragmentActivity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        // The window's show-when-locked flag must be set before the window is
        // attached to the keyguard, i.e. here, not later from Dart. When the
        // app launches from the fake-call notification, show over the lock
        // screen; otherwise behave normally.
        if (isFakeCallIntent(intent)) {
            showOverLockScreen()
        }
        super.onCreate(savedInstanceState)
        val locked = (getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager)
            .isKeyguardLocked
        Log.d(TAG, "onCreate action=${intent?.action} locked=$locked")
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        Log.d(TAG, "onNewIntent action=${intent.action}")
        // The app was already running; it is being brought forward by the
        // full-screen intent. Re-apply so it shows over the lock screen.
        if (isFakeCallIntent(intent)) {
            showOverLockScreen()
        }
    }

    private fun isFakeCallIntent(intent: Intent?): Boolean {
        val action = intent?.action ?: return false
        return action == "SELECT_NOTIFICATION" ||
            action == "SELECT_FOREGROUND_NOTIFICATION"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "androidSdkInt" -> result.success(Build.VERSION.SDK_INT)
                    "deviceId" -> result.success(deviceId())
                    "defaultRingtoneUri" -> result.success(defaultRingtoneUri())
                    "canUseFullScreenIntent" -> result.success(canUseFullScreenIntent())
                    "openFullScreenIntentSettings" -> {
                        openFullScreenIntentSettings()
                        result.success(null)
                    }
                    "isDeviceLocked" -> result.success(
                        (getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager)
                            .isKeyguardLocked
                    )
                    "moveToBackground" -> {
                        // Like pressing Home: the app keeps running and
                        // reopens where it was.
                        moveTaskToBack(true)
                        result.success(null)
                    }
                    "canDrawOverlays" -> result.success(FakeCallLauncher.canDrawOverlays(this))
                    "openOverlaySettings" -> {
                        openOverlaySettings()
                        result.success(null)
                    }
                    "scheduleLaunch" -> {
                        FakeCallLauncher.schedule(
                            applicationContext,
                            call.argument<Number>("atMillis")?.toLong() ?: 0L,
                            call.argument<Number>("notificationId")?.toInt() ?: 0,
                            call.argument<String>("payload") ?: "",
                            call.argument<String>("kind") ?: "",
                            call.argument<String>("title") ?: "",
                            call.argument<String>("body") ?: "",
                        )
                        result.success(null)
                    }
                    "cancelLaunch" -> {
                        FakeCallLauncher.cancel(applicationContext)
                        result.success(null)
                    }
                    "hideEventBanner" -> {
                        EventBanner.hide()
                        result.success(null)
                    }
                    "showEventBanner" -> {
                        val shown = FakeCallLauncher.canDrawOverlays(this)
                        if (shown) {
                            FakeCallLauncher.playNotificationSound(this)
                            EventBanner.show(
                                applicationContext,
                                call.argument<Number>("notificationId")?.toInt() ?: 0,
                                call.argument<String>("payload") ?: "",
                                call.argument<String>("title") ?: "",
                                call.argument<String>("body") ?: "",
                            )
                        }
                        result.success(shown)
                    }
                    "setShowOverLockScreen" -> {
                        setShowOverLockScreen(call.arguments as? Boolean ?: false)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /**
     * Driven from Dart when the incoming-call screen opens. Makes the activity
     * show over the lock screen and turn the screen on. Reset when the call
     * ends so locking hides the app again.
     */
    private fun setShowOverLockScreen(show: Boolean) {
        Log.d(TAG, "setShowOverLockScreen($show) sdk=${Build.VERSION.SDK_INT}")
        if (show) showOverLockScreen() else hideOverLockScreen()
    }

    /**
     * Makes the activity appear over the lock screen and wake the screen,
     * like a real incoming call. The phone deliberately STAYS LOCKED: the call
     * and photo/video capture work over the lock screen, a PIN/pattern prompt
     * would give the fake call away, and an unlocked phone would be open to
     * anyone who grabs it.
     */
    private fun showOverLockScreen() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        }
        // These window flags also help pre-O_MR1 and reinforce O_MR1+.
        @Suppress("DEPRECATION")
        window.addFlags(
            WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON,
        )
    }

    /** Lets locking the phone hide the app again once the call is over. */
    private fun hideOverLockScreen() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(false)
            setTurnScreenOn(false)
        }
        @Suppress("DEPRECATION")
        window.clearFlags(
            WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON,
        )
    }

    /**
     * The device's actual ringtone URI (e.g. content://media/...), which plays
     * reliably as a notification sound across Android versions — unlike the
     * content://settings/system/ringtone alias, which is silent on Android 10.
     */
    private fun defaultRingtoneUri(): String {
        val uri = android.media.RingtoneManager.getActualDefaultRingtoneUri(
            this,
            android.media.RingtoneManager.TYPE_RINGTONE,
        ) ?: android.media.RingtoneManager.getActualDefaultRingtoneUri(
            this,
            android.media.RingtoneManager.TYPE_NOTIFICATION,
        )
        Log.d(TAG, "defaultRingtoneUri=$uri")
        return uri?.toString() ?: ""
    }

    /**
     * ANDROID_ID: unique per device, user and app signing key. It stays the
     * same across app reinstalls (Android 8+) and changes only on a factory
     * reset. Needs no permission.
     */
    private fun deviceId(): String {
        return Settings.Secure.getString(contentResolver, Settings.Secure.ANDROID_ID) ?: ""
    }

    /** Android 14+ only grants full-screen intents to apps the user allows. */
    private fun canUseFullScreenIntent(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) return true
        val manager = getSystemService(NotificationManager::class.java)
        return manager.canUseFullScreenIntent()
    }

    private fun openFullScreenIntentSettings() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) return
        startSafely(
            Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT)
                .setData(Uri.parse("package:$packageName"))
        )
    }

    /** "Display over other apps" for Ringaroos (Android 6+). */
    private fun openOverlaySettings() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return
        if (!startSafely(
                Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION)
                    .setData(Uri.parse("package:$packageName"))
            )
        ) {
            startSafely(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION))
        }
    }

    private fun startSafely(intent: Intent): Boolean {
        return try {
            startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            true
        } catch (e: Exception) {
            false
        }
    }

    companion object {
        private const val CHANNEL = "com.ringaroos.app/device_settings"
        private const val TAG = "Ringaroos"
    }
}
