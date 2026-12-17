package app.mobin.mobin

import android.graphics.Rect
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // The mushaf's pages are turned by a finger moving sideways, and a finger that starts at the screen's edge is
        // taken by the system for its "back" gesture, which draws the app away. The middle of each edge is the page's
        // (the system allows 200dp of an edge at most); back keeps the rest of the edge above and below it.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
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
