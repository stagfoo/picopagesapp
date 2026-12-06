package com.picopages.app

import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Hands pages shared to PicoPages (ACTION_SEND) or opened with it
 * (ACTION_VIEW) over to Dart on the "picopages/incoming" channel.
 *
 * A content:// URI is only readable while we hold the grant that came with
 * the intent, so the file is copied into cache/incoming first and Dart gets
 * a plain path plus the original display name (which decides .html vs .zip).
 * Shared HTML text (EXTRA_TEXT with text/html) is passed through as text.
 */
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var pending: Map<String, String>? = null
    private var dartReady = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "picopages/incoming").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    // Dart asks once its home screen is up; whatever arrived
                    // with the launch intent is handed over exactly once.
                    "takeInitial" -> {
                        dartReady = true
                        result.success(pending)
                        pending = null
                    }
                    else -> result.notImplemented()
                }
            }
        }
        handleIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIntent(intent)
    }

    private fun handleIntent(intent: Intent?) {
        if (intent == null) return
        val type = intent.type
        when (intent.action) {
            Intent.ACTION_SEND -> {
                @Suppress("DEPRECATION")
                val stream = intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM)
                if (stream != null) {
                    copyInBackground(stream, type)
                } else {
                    val text = intent.getStringExtra(Intent.EXTRA_TEXT)
                    if (!text.isNullOrBlank()) deliver(mapOf("text" to text))
                }
            }
            Intent.ACTION_VIEW -> intent.data?.let { copyInBackground(it, type) }
        }
        // Don't re-handle the same intent on a configuration change.
        intent.action = null
    }

    private fun copyInBackground(uri: Uri, mimeType: String?) {
        Thread {
            val item = try {
                val name = ensureExtension(displayNameOf(uri), mimeType ?: contentResolver.getType(uri))
                val dir = File(cacheDir, "incoming").apply { mkdirs() }
                val out = File(dir, "${System.currentTimeMillis()}_${name}")
                contentResolver.openInputStream(uri)?.use { input ->
                    out.outputStream().use { input.copyTo(it) }
                } ?: throw IllegalStateException("could not open $uri")
                mapOf("path" to out.absolutePath, "name" to name)
            } catch (e: Exception) {
                mapOf("error" to (e.message ?: e.toString()))
            }
            Handler(Looper.getMainLooper()).post { deliver(item) }
        }.start()
    }

    private fun deliver(item: Map<String, String>) {
        if (dartReady) {
            channel?.invokeMethod("incoming", item)
        } else {
            pending = item
        }
    }

    /** The file's own name, reduced to a safe single path segment. */
    private fun displayNameOf(uri: Uri): String {
        var name: String? = null
        if (uri.scheme == "content") {
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
                if (c.moveToFirst()) name = c.getString(0)
            }
        }
        if (name.isNullOrBlank()) name = uri.lastPathSegment
        val safe = (name ?: "page").substringAfterLast('/').replace(Regex("[^A-Za-z0-9._ -]"), "_").trim()
        return safe.ifEmpty { "page" }
    }

    private fun ensureExtension(name: String, mimeType: String?): String {
        val lower = name.lowercase()
        if (lower.endsWith(".html") || lower.endsWith(".htm") || lower.endsWith(".zip")) return name
        return when (mimeType) {
            "text/html" -> "$name.html"
            "application/zip", "application/x-zip-compressed" -> "$name.zip"
            else -> name
        }
    }
}
