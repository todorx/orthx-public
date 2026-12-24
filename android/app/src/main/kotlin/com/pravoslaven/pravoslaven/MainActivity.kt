package com.pravoslaven.pravoslaven

import android.content.Intent
import android.graphics.Color
import android.os.Build
import android.provider.Settings
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var isProtected = false
    private var cover: View? = null
    private var readAloud: ReadAloudChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // The voice for lib/services/read_aloud.dart: RHVoice and Suze.
        readAloud?.release()
        readAloud = ReadAloudChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        // Driven by lib/services/screen_protection.dart while the Bible text is
        // on screen. FLAG_SECURE blocks screenshots and screen recording.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "orthx/screen_protection")
            .setMethodCallHandler { call, result ->
                val protect = call.arguments as? Boolean
                if (call.method != "setProtected" || protect == null) {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                isProtected = protect
                if (protect) {
                    window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                } else {
                    window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    hideCover()
                }
                // From Android 13 FLAG_SECURE only keeps the recents card out
                // of captures; the card itself still shows the text. This
                // stops the system keeping a snapshot of it.
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    setRecentsScreenshotEnabled(!protect)
                }
                result.success(null)
            }
        // Driven by the holy-sites map when it finds no network. Android has
        // let no app switch Wi-Fi itself since Android 10; this panel is the
        // system's own sheet with the Wi-Fi and mobile data switches, over the
        // app, one tap from either.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "orthx/connectivity")
            .setMethodCallHandler { call, result ->
                if (call.method != "openInternetPanel") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val action = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    Settings.Panel.ACTION_INTERNET_CONNECTIVITY
                } else {
                    Settings.ACTION_WIRELESS_SETTINGS
                }
                result.success(
                    try {
                        startActivity(Intent(action))
                        true
                    } catch (e: Exception) {
                        false
                    },
                )
            }
    }

    // The recents screen shows the app it was opened from as a live view, not
    // a snapshot, so neither of the above hides the text there. Black the app
    // out whenever it leaves the foreground while the Bible is showing.
    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) hideCover() else if (isProtected) showCover()
    }

    override fun onPause() {
        super.onPause()
        if (isProtected) showCover()
    }

    // Reading pauses when the app leaves the screen, as on iOS.
    override fun onStop() {
        super.onStop()
        readAloud?.onBackground()
    }

    override fun onDestroy() {
        readAloud?.release()
        readAloud = null
        super.onDestroy()
    }

    private fun showCover() {
        if (cover != null) return
        cover = View(this).apply { setBackgroundColor(Color.BLACK) }
        addContentView(
            cover,
            ViewGroup.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT),
        )
    }

    private fun hideCover() {
        val view = cover ?: return
        (view.parent as? ViewGroup)?.removeView(view)
        cover = null
    }
}
