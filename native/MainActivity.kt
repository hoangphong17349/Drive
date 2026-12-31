package com.example.drive

import android.content.ActivityNotFoundException
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var folder: FolderChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val folder = FolderChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        this.folder = folder
        folder.channel.setMethodCallHandler { call, result ->
            if (call.method == "openInDocs") {
                val docs = Intent("com.example.soan_thao.OPEN")
                    .setClassName("com.example.soan_thao", "com.example.soan_thao.MainActivity")
                    .putExtra("file", call.argument<String>("name"))
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                try {
                    startActivity(docs)
                    result.success(true)
                } catch (e: ActivityNotFoundException) {
                    result.success(false)
                }
            } else if (!folder.handle(call, result)) {
                result.notImplemented()
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        folder?.onActivityResult(requestCode, resultCode, data)
    }
}
