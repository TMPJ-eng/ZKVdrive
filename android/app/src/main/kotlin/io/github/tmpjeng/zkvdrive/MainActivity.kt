package io.github.tmpjeng.zkvdrive

import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Prevent screenshots and recent-apps task switcher thumbnails from
        // leaking decrypted vault previews.
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
    }
}
