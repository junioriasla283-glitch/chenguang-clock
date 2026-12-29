package com.oledclock.oled_landscape_clock

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val channelName = "com.chenguang.clock/apk_install"

    /// 授权页返回后待续装的 APK 路径；未授权时先记下，onResume 自动拉起。
    private var pendingApkPath: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // 真实安装包版本：不再靠代码里写死的字符串，
                    // 否则改了 pubspec 忘了改常量，就会一直提示“有新版本”。
                    "appVersion" -> {
                        val info = packageManager.getPackageInfo(packageName, 0)
                        val code = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                            info.longVersionCode
                        } else {
                            @Suppress("DEPRECATION")
                            info.versionCode.toLong()
                        }
                        result.success(
                            mapOf(
                                "name" to info.versionName,
                                "code" to code,
                            ),
                        )
                    }
                    "canInstallUnknown" -> result.success(canInstallUnknown())
                    "openInstallSettings" -> {
                        openUnknownSourcesSettings()
                        result.success(true)
                    }
                    "installApk" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrEmpty()) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        pendingApkPath = path
                        if (canInstallUnknown()) {
                            launchInstaller(path)
                            pendingApkPath = null
                            result.success(true)
                        } else {
                            // 跳到“安装未知应用”授权页；用户返回时 onResume 续装。
                            openUnknownSourcesSettings()
                            result.success(false)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onResume() {
        super.onResume()
        val path = pendingApkPath
        if (path != null && canInstallUnknown()) {
            launchInstaller(path)
            pendingApkPath = null
        }
    }

    private fun canInstallUnknown(): Boolean {
        // Android 8.0（API 26）起才需要运行时申请“安装未知应用”。
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            packageManager.canRequestPackageInstalls()
        } else {
            true
        }
    }

    private fun openUnknownSourcesSettings() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val uri = Uri.parse("package:$packageName")
            val intent = Intent(
                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                uri,
            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
        }
    }

    private fun launchInstaller(path: String) {
        val file = File(path)
        if (!file.exists()) return
        val authority = "$packageName.fileprovider"
        val uri = FileProvider.getUriForFile(this, authority, file)
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        startActivity(intent)
    }
}
