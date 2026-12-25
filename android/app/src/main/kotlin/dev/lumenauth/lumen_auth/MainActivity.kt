package dev.lumenauth.lumen_auth

import android.os.Bundle
import android.view.WindowManager.LayoutParams.FLAG_SECURE
import io.flutter.embedding.android.FlutterFragmentActivity

// Biometric prompts require a FragmentActivity.
class MainActivity : FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Keeps codes out of screenshots and the recent apps screen.
        window.setFlags(FLAG_SECURE, FLAG_SECURE)
    }
}
