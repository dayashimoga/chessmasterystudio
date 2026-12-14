package com.chessmasterystudio.chess_mastery_studio

import android.os.Build
import android.system.Os
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        private const val ENGINE_CHANNEL = "com.chessmasterystudio.chess_mastery_studio/platform_engine"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ENGINE_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getEnginePaths" -> {
                        val nativeDir = applicationInfo.nativeLibraryDir
                        val filesPath = filesDir.absolutePath
                        val engineBinDir = File(filesDir, "engines").absolutePath
                        result.success(
                            mapOf(
                                "nativeLibraryDir" to nativeDir,
                                "filesDir" to filesPath,
                                "engineBinDir" to engineBinDir,
                                "supportedAbis" to Build.SUPPORTED_ABIS.toList(),
                                "sdkInt" to Build.VERSION.SDK_INT
                            )
                        )
                    }
                    "ensureExecutable" -> {
                        val rawPath = call.argument<String>("path")?.trim().orEmpty()
                        if (rawPath.isEmpty()) {
                            result.error("InvalidPath", "Binary path is empty", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val file = File(rawPath)
                            if (!file.exists()) {
                                result.success(false)
                                return@setMethodCallHandler
                            }
                            try {
                                Os.chmod(file.absolutePath, 493) // 0755 octal
                            } catch (_: Throwable) {
                                file.setExecutable(true, false)
                            }
                            result.success(file.canExecute())
                        } catch (t: Throwable) {
                            result.error("ChmodFailed", t.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
