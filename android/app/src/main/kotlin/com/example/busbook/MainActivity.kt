package com.example.busbook

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.content.Context
import android.print.PrintManager
import android.net.Uri
import io.flutter.plugins.webviewflutter.WebViewFlutterAndroidExternalApi

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "busbook/ticket_print")
            .setMethodCallHandler { call, result ->
                if (call.method != "printTicket") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val identifier = call.argument<Number>("webViewId")?.toLong()
                val webView = if (identifier != null) WebViewFlutterAndroidExternalApi.getWebView(flutterEngine, identifier) else null
                if (webView == null || Uri.parse(webView.url ?: "").host != "npublic.msrtcors.com") {
                    result.error("NO_TICKET", "Open the official ticket first", null)
                } else {
                    try {
                        val name = "MSRTC ticket"
                        val manager = getSystemService(Context.PRINT_SERVICE) as PrintManager
                        manager.print(name, webView.createPrintDocumentAdapter(name), null)
                        result.success(null)
                    } catch (exception: Exception) {
                        result.error("PRINT_FAILED", "Could not open ticket printing", null)
                    }
                }
            }
    }
}
