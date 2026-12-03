package com.shcworks.shelfplus

import com.ryanheise.audioservice.AudioServiceActivity
import com.shcworks.shelfplus.widget.HomeWidgetHostApi
import com.shcworks.shelfplus.widget.HomeWidgetHostApiImpl
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        HomeWidgetHostApi.setUp(
            flutterEngine.dartExecutor.binaryMessenger,
            HomeWidgetHostApiImpl(applicationContext),
        )
    }
}
