package org.moonfin.androidtv

import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.core.content.FileProvider
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Handles the Dart `moonfin/updater` channel: fires the system package installer
 * for an APK the Flutter side already downloaded (from the terfin build server)
 * and checksum-verified. Android shows its own "Install?" confirmation, and the
 * app needs REQUEST_INSTALL_PACKAGES + the user's "install unknown apps" grant —
 * the ACTION_VIEW intent routes the user through that automatically when needed.
 *
 * The APK lands in the app cache dir (Dart's getTemporaryDirectory()), exposed to
 * the installer through the `${applicationId}.updateprovider` FileProvider
 * (see AndroidManifest.xml + res/xml/update_file_paths.xml).
 */
class UpdateInstaller(private val context: Context) : MethodChannel.MethodCallHandler {
    companion object {
        const val CHANNEL = "moonfin/updater"
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "installApk" -> {
                val path = call.argument<String>("path")
                if (path.isNullOrEmpty()) {
                    result.error("no_path", "Missing apk path", null)
                    return
                }
                try {
                    installApk(path)
                    result.success(true)
                } catch (e: Exception) {
                    result.error("install_failed", e.message, null)
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun installApk(path: String) {
        val file = File(path)
        val uri: Uri = FileProvider.getUriForFile(
            context,
            "${context.packageName}.updateprovider",
            file,
        )
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        context.startActivity(intent)
    }
}
