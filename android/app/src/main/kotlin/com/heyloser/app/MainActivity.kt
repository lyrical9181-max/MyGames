package com.heyloser.app

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * 헤이루저 Android 메인 액티비티.
 *
 * 네이티브 채널 `com.heyloser.app/native`:
 *  - getInitialLink : 앱을 딥링크(heyloser://room?id=XXXX)로 실행했을 때의 초기 링크 반환
 *  - onNewLink (앱 → Dart) : 앱 실행 중 딥링크로 들어왔을 때 전달
 *  - shareText      : Android 기본 공유 시트(카카오톡 등)로 초대 문구 공유
 *
 * 플러그인 의존성 없이(share_plus 없이) 동작하도록 네이티브 Intent 로 구현했습니다.
 */
class MainActivity : FlutterActivity() {
    private val channelName = "com.heyloser.app/native"
    private var channel: MethodChannel? = null
    private var initialLink: String? = null
    private var pendingLink: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        if (savedInstanceState == null) {
            initialLink = intent?.dataString
        }
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        channel = methodChannel
        methodChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialLink" -> {
                    val link = pendingLink ?: initialLink
                    pendingLink = null
                    initialLink = null
                    result.success(link)
                }
                "shareText" -> {
                    val text = call.argument<String>("text") ?: ""
                    val title = call.argument<String>("title") ?: "헤이루저 초대"
                    result.success(shareText(text, title))
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun shareText(text: String, title: String): Boolean {
        return try {
            val sendIntent = Intent(Intent.ACTION_SEND).apply {
                type = "text/plain"
                putExtra(Intent.EXTRA_SUBJECT, title)
                putExtra(Intent.EXTRA_TEXT, text)
            }
            startActivity(Intent.createChooser(sendIntent, title))
            true
        } catch (e: Exception) {
            false
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val link = intent.dataString ?: return
        val ch = channel
        if (ch != null) {
            ch.invokeMethod("onNewLink", link)
        } else {
            pendingLink = link
        }
    }
}
