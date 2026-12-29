package kh.cybershield.app

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterFragmentActivity() {
    private val shareChannelName = "kh.cybershield.app/share"
    private var shareChannel: MethodChannel? = null
    private var pendingShare: Map<String, String>? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleIncomingIntent(intent, emitImmediately = false)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        shareChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, shareChannelName)
        shareChannel?.setMethodCallHandler { call, result ->
            if (call.method == "getInitialShare") {
                result.success(pendingShare)
                pendingShare = null
            } else {
                result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIncomingIntent(intent, emitImmediately = true)
    }

    private fun detectSourceHint(): String? {
        val pkg = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP_MR1) {
            referrer?.host
        } else {
            null
        } ?: return null

        return when {
            pkg.contains("telegram", ignoreCase = true) ||
                pkg.contains("challegram", ignoreCase = true) -> "telegram"
            pkg.contains("facebook.orca", ignoreCase = true) ||
                pkg.contains("facebook.mlite", ignoreCase = true) -> "messenger"
            pkg.contains("facebook", ignoreCase = true) -> "facebook"
            pkg.contains("whatsapp", ignoreCase = true) -> "whatsapp"
            pkg.contains("messaging", ignoreCase = true) ||
                pkg.contains("mms", ignoreCase = true) -> "sms"
            pkg.contains("android.gm", ignoreCase = true) ||
                pkg.contains("mail", ignoreCase = true) ||
                pkg.contains("outlook", ignoreCase = true) -> "email"
            else -> null
        }
    }

    private fun extractCharSequence(intent: Intent, key: String): String {
        return intent.getCharSequenceExtra(key)?.toString()?.trim()
            ?: intent.getStringExtra(key)?.trim()
            ?: ""
    }

    private fun extractTextFromIntent(intent: Intent): String {
        val subject = extractCharSequence(intent, Intent.EXTRA_SUBJECT)
        val body = extractCharSequence(intent, Intent.EXTRA_TEXT)
        val combined = when {
            body.isEmpty() -> subject
            subject.isNotEmpty() && !body.contains(subject) -> "$subject\n$body"
            else -> body
        }
        if (combined.isNotBlank()) return combined

        // Fallback to ClipData (used by several Android chat/SMS/browser apps)
        val clip = intent.clipData
        if (clip != null && clip.itemCount > 0) {
            val coerced = clip.getItemAt(0)?.coerceToText(this)?.toString()?.trim().orEmpty()
            if (coerced.isNotBlank()) return coerced
        }
        return ""
    }

    private fun extractSingleImageUri(intent: Intent): Uri? {
        val streamUri: Uri? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra(Intent.EXTRA_STREAM)
        }
        if (streamUri != null) return streamUri

        val clip = intent.clipData
        if (clip != null && clip.itemCount > 0) {
            return clip.getItemAt(0)?.uri
        }
        return null
    }

    private fun extractMultipleImageUri(intent: Intent): Uri? {
        val list: ArrayList<Uri>? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM)
        }
        if (!list.isNullOrEmpty()) return list.first()
        val clip = intent.clipData
        if (clip != null && clip.itemCount > 0) {
            return clip.getItemAt(0)?.uri
        }
        return null
    }

    private fun handleIncomingIntent(intent: Intent?, emitImmediately: Boolean) {
        if (intent == null) return
        val action = intent.action ?: return
        val type = intent.type.orEmpty()
        val sourceHint = detectSourceHint()

        val payload: Map<String, String>? = when (action) {
            Intent.ACTION_PROCESS_TEXT -> {
                val selected = extractCharSequence(intent, Intent.EXTRA_PROCESS_TEXT)
                if (selected.isNotBlank()) {
                    buildMap {
                        put("kind", "text")
                        put("text", selected)
                        if (sourceHint != null) put("source", sourceHint)
                    }
                } else {
                    null
                }
            }
            Intent.ACTION_SEND -> {
                if (type.startsWith("image/")) {
                    val uri = extractSingleImageUri(intent)
                    val copied = uri?.let { copyUriToCache(it, type) }
                    val caption = extractCharSequence(intent, Intent.EXTRA_TEXT)
                    if (copied != null) {
                        buildMap {
                            put("kind", "image")
                            put("filePath", copied.absolutePath)
                            if (caption.isNotBlank()) put("text", caption)
                            if (sourceHint != null) put("source", sourceHint)
                        }
                    } else if (caption.isNotBlank()) {
                        buildMap {
                            put("kind", "text")
                            put("text", caption)
                            if (sourceHint != null) put("source", sourceHint)
                        }
                    } else {
                        null
                    }
                } else {
                    val text = extractTextFromIntent(intent)
                    if (text.isNotBlank()) {
                        buildMap {
                            put("kind", "text")
                            put("text", text)
                            if (sourceHint != null) put("source", sourceHint)
                        }
                    } else {
                        null
                    }
                }
            }
            Intent.ACTION_SEND_MULTIPLE -> {
                if (type.startsWith("image/")) {
                    val uri = extractMultipleImageUri(intent)
                    val copied = uri?.let { copyUriToCache(it, type) }
                    val caption = extractCharSequence(intent, Intent.EXTRA_TEXT)
                    if (copied != null) {
                        buildMap {
                            put("kind", "image")
                            put("filePath", copied.absolutePath)
                            if (caption.isNotBlank()) put("text", caption)
                            if (sourceHint != null) put("source", sourceHint)
                        }
                    } else {
                        null
                    }
                } else {
                    null
                }
            }
            else -> null
        }

        if (payload != null) {
            if (emitImmediately && shareChannel != null) {
                runOnUiThread {
                    shareChannel?.invokeMethod(
                        "onShare",
                        payload,
                        object : MethodChannel.Result {
                            override fun success(result: Any?) {}
                            override fun error(code: String, message: String?, details: Any?) {
                                pendingShare = payload
                            }
                            override fun notImplemented() {
                                pendingShare = payload
                            }
                        }
                    )
                }
            } else {
                pendingShare = payload
            }
        }
    }

    private fun copyUriToCache(uri: Uri, fallbackMime: String): File? {
        return try {
            val mime = contentResolver.getType(uri) ?: fallbackMime
            val ext = when {
                mime.contains("png", ignoreCase = true) -> "png"
                mime.contains("webp", ignoreCase = true) -> "webp"
                else -> "jpg"
            }
            val outFile = File(cacheDir, "shared_${System.currentTimeMillis()}.$ext")
            contentResolver.openInputStream(uri)?.use { input ->
                outFile.outputStream().use { output ->
                    input.copyTo(output)
                }
            }
            outFile
        } catch (_: Exception) {
            null
        }
    }
}
