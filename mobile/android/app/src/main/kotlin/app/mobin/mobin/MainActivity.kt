package app.mobin.mobin

import android.graphics.Rect
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// (AudioServiceActivity: the app's engine is the one the recitation's service keeps, so a recitation heard with the
// screen locked is the same one the app shows when it is opened again)
class MainActivity : AudioServiceActivity() {
    // «إبقاء الشاشة مضاءة»: the app asks that the screen stay lit while it is in front of the reader, or lets it go
    // dark as the device is set to.
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mobin.app/screen").setMethodCallHandler { call, result ->
            if (call.method == "awake") {
                if (call.arguments == true) window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                else window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mobin.app/media").setMethodCallHandler(MediaMaker())
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (intent?.getStringExtra("selftest") == "mp4") MediaSelfTest.run(applicationContext)
        // (with the clock put away in full screen the page goes on beside the camera's hole, and leaves no black band there)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            window.attributes = window.attributes.apply { layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES }
        }
        // The mushaf's pages are turned by a finger moving sideways, and a finger that starts at the screen's edge is
        // taken by the system for its "back" gesture, which draws the app away. The middle of each edge is the page's
        // (the system allows 200dp of an edge at most); back keeps the rest of the edge above and below it.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            // no band of the system's own behind its buttons, from the first instant (lib/app.dart says the rest)
            window.isNavigationBarContrastEnforced = false
            val root = window.decorView
            root.addOnLayoutChangeListener { v, _, _, _, _, _, _, _, _ ->
                val d = resources.displayMetrics.density
                val edge = (40 * d).toInt()
                val tall = (200 * d).toInt()
                val top = (v.height - tall) / 2
                v.systemGestureExclusionRects = listOf(Rect(0, top, edge, top + tall), Rect(v.width - edge, top, v.width, top + tall))
            }
        }
    }
}
