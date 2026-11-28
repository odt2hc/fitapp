package com.fitapp.fitapp

import android.content.ClipData
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.annotation.Keep
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream

@Keep
class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.fitapp.fitapp/installer"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "getUpdateDir" -> {
                        val updateDir = File(filesDir, "ota_update")
                        if (!updateDir.exists()) {
                            updateDir.mkdirs()
                        }
                        result.success(updateDir.absolutePath)
                    }
                    "getCacheDir" -> {
                        result.success(cacheDir.absolutePath)
                    }
                    "cleanupOldApks" -> {
                        val keepName = call.argument<String>("keepFileName")
                        var deletedCount = 0
                        val dirs = listOf(File(filesDir, "ota_update"), cacheDir, externalCacheDir)
                        for (dir in dirs) {
                            if (dir != null && dir.exists() && dir.isDirectory) {
                                dir.listFiles()?.forEach { f ->
                                    if (f.isFile && f.name.endsWith(".apk") && f.name != keepName) {
                                        if (runCatching { f.delete() }.getOrDefault(false)) {
                                            deletedCount++
                                        }
                                    }
                                }
                            }
                        }
                        result.success(deletedCount)
                    }
                    "canRequestPackageInstalls" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            result.success(packageManager.canRequestPackageInstalls())
                        } else {
                            result.success(true)
                        }
                    }
                    "openInstallSettings" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            val opened = runCatching {
                                val intent = Intent(
                                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                    Uri.parse("package:$packageName")
                                )
                                startActivity(intent)
                                true
                            }.getOrElse {
                                runCatching {
                                    val fallbackIntent = Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES)
                                    startActivity(fallbackIntent)
                                    true
                                }.getOrDefault(false)
                            }
                            result.success(opened)
                        } else {
                            result.success(true)
                        }
                    }
                    "installApk" -> {
                        val filePath = call.argument<String>("filePath")
                        if (filePath.isNullOrBlank()) {
                            result.error("INVALID_PATH", "Đường dẫn file APK trống.", null)
                            return@setMethodCallHandler
                        }

                        val file = File(filePath)
                        if (!file.exists() || !file.isFile) {
                            result.error("FILE_NOT_FOUND", "Không tìm thấy file APK tại: $filePath", null)
                            return@setMethodCallHandler
                        }

                        if (file.length() < 1024 * 1024) {
                            result.error("CORRUPT_APK", "File APK tải về chưa hoàn chỉnh (${file.length()} bytes).", null)
                            return@setMethodCallHandler
                        }

                        // Kiểm tra chữ ký ZIP header (PK\x03\x04) để tránh đưa file lỗi/HTML vào PackageInstaller
                        val hasZipHeader = runCatching {
                            FileInputStream(file).use { fis ->
                                val header = ByteArray(4)
                                val read = fis.read(header)
                                read == 4 &&
                                    header[0] == 0x50.toByte() &&
                                    header[1] == 0x4B.toByte() &&
                                    header[2] == 0x03.toByte() &&
                                    header[3] == 0x04.toByte()
                            }
                        }.getOrDefault(false)

                        if (!hasZipHeader) {
                            result.error("INVALID_APK_HEADER", "Tệp tải về không phải gói APK hợp lệ.", null)
                            return@setMethodCallHandler
                        }

                        // Xác thực cấu trúc gói APK bằng PackageManager trước khi mở trình cài đặt
                        val archiveInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            packageManager.getPackageArchiveInfo(
                                file.absolutePath,
                                PackageManager.PackageInfoFlags.of(0)
                            )
                        } else {
                            @Suppress("DEPRECATION")
                            packageManager.getPackageArchiveInfo(file.absolutePath, 0)
                        }

                        if (archiveInfo == null) {
                            result.error("INVALID_ARCHIVE", "Gói APK bị hỏng hoặc không tương thích với thiết bị.", null)
                            return@setMethodCallHandler
                        }

                        val authority = "$packageName.fileprovider"
                        val contentUri = FileProvider.getUriForFile(applicationContext, authority, file)

                        val installIntent = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(contentUri, "application/vnd.android.package-archive")
                            clipData = ClipData.newRawUri("", contentUri)
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP)
                        }

                        startActivity(installIntent)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            } catch (t: Throwable) {
                // Bắt mọi Throwable (bao gồm cả SecurityException/Error) để tuyệt đối không bao giờ làm sập (crash) app Android
                result.error("NATIVE_INSTALLER_ERROR", t.localizedMessage ?: t.toString(), null)
            }
        }
    }
}
