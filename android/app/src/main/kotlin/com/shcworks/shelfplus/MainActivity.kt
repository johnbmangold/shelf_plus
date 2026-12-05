package com.shcworks.shelfplus

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.ryanheise.audioservice.AudioServiceActivity
import com.shcworks.shelfplus.cast.CastFlutterApi
import com.shcworks.shelfplus.cast.CastHostApi
import com.shcworks.shelfplus.cast.CastHostApiImpl
import com.shcworks.shelfplus.widget.HomeWidgetHostApi
import com.shcworks.shelfplus.widget.HomeWidgetHostApiImpl
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : AudioServiceActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.POST_NOTIFICATIONS,
            ) != PackageManager.PERMISSION_GRANTED
        ) {
            ActivityCompat.requestPermissions(
                this,
                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                REQUEST_CODE_POST_NOTIFICATIONS,
            )
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        HomeWidgetHostApi.setUp(
            messenger,
            HomeWidgetHostApiImpl(applicationContext),
        )
        CastHostApi.setUp(
            messenger,
            CastHostApiImpl(this, CastFlutterApi(messenger)),
        )
    }

    companion object {
        private const val REQUEST_CODE_POST_NOTIFICATIONS = 1001
    }
}
