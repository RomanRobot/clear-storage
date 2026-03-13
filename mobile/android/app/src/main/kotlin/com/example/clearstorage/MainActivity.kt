package com.example.clearstorage

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.*
import java.io.File

/**
 * Android host activity that wires Flutter method/event channels to native
 * file-system scanning logic.
 *
 * Channels:
 *   com.example.clearstorage/scanner          — MethodChannel (startScan / cancelScan)
 *   com.example.clearstorage/scanner_progress — EventChannel  (ScanProgress events)
 *   com.example.clearstorage/scanner_entries  — EventChannel  (Entry batch events)
 *
 * iOS adapter placeholder: this file has no iOS equivalent. When adding iOS
 * support, implement the same channel contracts in a Swift/ObjC FlutterPlugin.
 */
class MainActivity : FlutterActivity() {

    private val scope = CoroutineScope(Dispatchers.IO + SupervisorJob())
    private var scanJob: Job? = null

    private var progressSink: EventChannel.EventSink? = null
    private var entrySink: EventChannel.EventSink? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val messenger = flutterEngine.dartExecutor.binaryMessenger

        // ── Method channel ──────────────────────────────────────────────────
        MethodChannel(messenger, SCANNER_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "startScan" -> {
                    val rootPath = call.argument<String>("rootPath")
                        ?: Environment.getExternalStorageDirectory().absolutePath
                    val sessionId = call.argument<String>("sessionId") ?: ""
                    startScan(rootPath, sessionId)
                    result.success(null)
                }
                "cancelScan" -> {
                    cancelScan()
                    result.success(null)
                }
                "requestManageStorage" -> {
                    requestManageStoragePermission()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        // ── Progress event channel ──────────────────────────────────────────
        EventChannel(messenger, PROGRESS_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(args: Any?, sink: EventChannel.EventSink?) {
                    progressSink = sink
                }
                override fun onCancel(args: Any?) {
                    progressSink = null
                }
            }
        )

        // ── Entry batch event channel ───────────────────────────────────────
        EventChannel(messenger, ENTRY_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(args: Any?, sink: EventChannel.EventSink?) {
                    entrySink = sink
                }
                override fun onCancel(args: Any?) {
                    entrySink = null
                }
            }
        )
    }

    // ── Scan logic ─────────────────────────────────────────────────────────

    private fun startScan(rootPath: String, sessionId: String) {
        scanJob?.cancel()
        scanJob = scope.launch {
            try {
                walkDirectory(File(rootPath))
                // Signal completion by closing the progress stream.
                withContext(Dispatchers.Main) { progressSink?.endOfStream() }
            } catch (e: CancellationException) {
                // Scan was cancelled — do not report error.
            } catch (e: Exception) {
                withContext(Dispatchers.Main) {
                    progressSink?.error("SCAN_ERROR", e.message, null)
                }
            }
        }
    }

    private suspend fun walkDirectory(root: File) {
        var fileCount = 0
        var dirCount = 0
        var totalBytes = 0L

        val stack = ArrayDeque<File>()
        stack.addLast(root)

        while (stack.isNotEmpty()) {
            ensureActive()
            val current = stack.removeLast()
            val children = current.listFiles() ?: continue

            val batchEntries = mutableListOf<Map<String, Any>>()

            for (child in children) {
                ensureActive()
                val isDir = child.isDirectory
                val size = if (isDir) 0L else child.length()

                if (isDir) {
                    dirCount++
                    stack.addLast(child)
                } else {
                    fileCount++
                    totalBytes += size
                }

                batchEntries.add(
                    mapOf(
                        "path" to child.absolutePath,
                        "name" to child.name,
                        "size_bytes" to size,
                        "is_dir" to if (isDir) 1 else 0,
                        "parent_path" to (child.parentFile?.absolutePath ?: ""),
                    )
                )
            }

            if (batchEntries.isNotEmpty()) {
                withContext(Dispatchers.Main) { entrySink?.success(batchEntries) }
            }

            withContext(Dispatchers.Main) {
                progressSink?.success(
                    mapOf(
                        "scannedFiles" to fileCount,
                        "scannedDirs" to dirCount,
                        "totalBytesFound" to totalBytes,
                        "currentPath" to current.absolutePath,
                    )
                )
            }
        }
    }

    private fun cancelScan() {
        scanJob?.cancel()
        scanJob = null
    }

    /**
     * Requests MANAGE_EXTERNAL_STORAGE special permission (API 30+).
     * This opens the system Settings page; the user must toggle it manually.
     */
    private fun requestManageStoragePermission() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            if (!Environment.isExternalStorageManager()) {
                val intent = Intent(Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION).apply {
                    data = Uri.parse("package:$packageName")
                }
                startActivity(intent)
            }
        }
    }

    override fun onDestroy() {
        scope.cancel()
        super.onDestroy()
    }

    companion object {
        private const val SCANNER_CHANNEL = "com.example.clearstorage/scanner"
        private const val PROGRESS_CHANNEL = "com.example.clearstorage/scanner_progress"
        private const val ENTRY_CHANNEL = "com.example.clearstorage/scanner_entries"
    }
}
