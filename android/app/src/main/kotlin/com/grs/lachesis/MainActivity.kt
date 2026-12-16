package com.grs.lachesis

import android.content.Intent
import android.content.res.Resources
import android.os.Build
import android.os.Bundle
import androidx.activity.enableEdgeToEdge
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterFragmentActivity() {
    private var channel: NativeChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        DeepLinks.toPath(intent) // go_router wants /tracker/3, not lachesis://app/tracker/3
        enableEdgeToEdge()
        super.onCreate(savedInstanceState)
        syncSplashTheme()
    }

    override fun onNewIntent(intent: Intent) {
        DeepLinks.toPath(intent)
        super.onNewIntent(intent)
    }

    override fun onStop() {
        syncSplashTheme() // the theme may have changed this session: set it for the next launch
        super.onStop()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = NativeChannel(this).also { it.register(flutterEngine.dartExecutor.binaryMessenger) }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        channel?.onPermissionResult(requestCode, grantResults)
    }

    /**
     * The splash is drawn before any app code, from the manifest theme, so it follows the phone. On Android 13+
     * the system can be told which splash theme to use next time. Dart saves the theme mode as an int under
     * `flutter.lachesis_theme_mode`: 0 system, 1 light, 2 dark.
     */
    private fun syncSplashTheme() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return
        val mode = (getSharedPreferences("FlutterSharedPreferences", MODE_PRIVATE)
            .all["flutter.lachesis_theme_mode"] as? Number)?.toInt() ?: 0
        val theme = when (mode) {
            1 -> R.style.LachesisSplashLight
            2 -> R.style.LachesisSplashDark
            else -> Resources.ID_NULL
        }
        try { splashScreen.setSplashScreenTheme(theme) } catch (_: Throwable) { /* best effort */ }
    }
}
