package com.example.drive

import android.content.ContentProvider
import android.content.ContentValues
import android.content.Context
import android.content.pm.PackageManager
import android.database.Cursor
import android.net.Uri
import android.os.Binder
import android.os.Bundle
import android.os.Process
import java.io.File

/** Nhận tài liệu từ app Docs và lưu vào thư mục "Docs". */
class InboxProvider : ContentProvider() {
    override fun call(method: String, arg: String?, extras: Bundle?): Bundle {
        val context = context!!
        // Chỉ nhận từ app được ký cùng khóa với Drive.
        if (context.packageManager.checkSignatures(Binder.getCallingUid(), Process.myUid())
            != PackageManager.SIGNATURE_MATCH
        ) throw SecurityException("Khác chữ ký")

        val text = extras?.getString("text")
        if (method != "save" || arg == null || text == null) return reply(false)

        val folder = File(context.getDir("flutter", Context.MODE_PRIVATE), "drive/Docs")
        folder.mkdirs()
        val name = (extras.getString("name") ?: "")
            .replace(Regex("[/\\\\\\u0000-\\u001f]"), " ")
            .trim().take(60).ifEmpty { "Chưa đặt tên" }

        // Nhớ file của từng tài liệu để đổi tên thì không sinh bản trùng.
        val ids = context.getSharedPreferences("inbox", Context.MODE_PRIVATE)
        val old = ids.getString(arg, null)?.let { File(folder, it) }
        var target = File(folder, "$name.txt")
        var i = 1
        while (target.exists() && target.name != old?.name) {
            target = File(folder, "$name (${i++}).txt")
        }
        target.writeText(text)
        if (old != null && old.name != target.name) old.delete()
        ids.edit().putString(arg, target.name).apply()
        return reply(true)
    }

    private fun reply(ok: Boolean) = Bundle().apply { putBoolean("ok", ok) }

    override fun onCreate() = true
    override fun getType(uri: Uri): String? = null
    override fun insert(uri: Uri, values: ContentValues?): Uri? = null
    override fun delete(uri: Uri, selection: String?, args: Array<String>?) = 0
    override fun update(uri: Uri, values: ContentValues?, selection: String?, args: Array<String>?) = 0
    override fun query(
        uri: Uri, projection: Array<String>?, selection: String?,
        args: Array<String>?, sort: String?
    ): Cursor? = null
}
