package com.shcworks.shelfplus

import com.ryanheise.audioservice.AudioServiceActivity
import com.shcworks.shelfplus.cast.CastFlutterApi
import com.shcworks.shelfplus.cast.CastHostApi
import com.shcworks.shelfplus.cast.CastHostApiImpl
import com.shcworks.shelfplus.widget.HomeWidgetHostApi
import com.shcworks.shelfplus.widget.HomeWidgetHostApiImpl
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : AudioServiceActivity() {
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
}
