package com.example.arpuro

import android.Manifest
import android.content.ContentValues
import android.content.pm.PackageManager
import android.media.MediaScannerConnection
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Salva os relatórios exportados (PDF/CSV) na pasta pública Downloads do
 * aparelho, onde o usuário encontra o arquivo pelo app de arquivos.
 *
 * - Android 10+ (API 29+): MediaStore.Downloads, sem pedir permissão.
 * - Android 8 e 9 (API 26–28): pede WRITE_EXTERNAL_STORAGE e grava direto
 *   em Download/, avisando a galeria de arquivos (MediaScanner).
 */
class MainActivity : FlutterActivity() {
    private class PendingSave(
        val filename: String,
        val mimeType: String,
        val bytes: ByteArray,
        val result: MethodChannel.Result,
    )

    private var pendingSave: PendingSave? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method != "saveToDownloads") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val filename = call.argument<String>("filename")
                val mimeType = call.argument<String>("mimeType")
                val bytes = call.argument<ByteArray>("bytes")
                if (filename == null || mimeType == null || bytes == null) {
                    result.error("BAD_ARGS", "Arquivo inválido.", null)
                    return@setMethodCallHandler
                }
                val save = PendingSave(filename, mimeType, bytes, result)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    saveWithMediaStore(save)
                } else if (checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) ==
                    PackageManager.PERMISSION_GRANTED
                ) {
                    saveLegacy(save)
                } else {
                    pendingSave = save
                    requestPermissions(
                        arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE),
                        REQUEST_WRITE_STORAGE,
                    )
                }
            }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != REQUEST_WRITE_STORAGE) return
        val save = pendingSave ?: return
        pendingSave = null
        if (grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        ) {
            saveLegacy(save)
        } else {
            save.result.error(
                "PERMISSION_DENIED",
                "Permissão de armazenamento negada.",
                null,
            )
        }
    }

    private fun saveWithMediaStore(save: PendingSave) {
        try {
            val resolver = contentResolver
            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, save.filename)
                put(MediaStore.MediaColumns.MIME_TYPE, save.mimeType)
                put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
            val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                ?: throw IllegalStateException("MediaStore não criou o arquivo.")
            resolver.openOutputStream(uri)?.use { it.write(save.bytes) }
                ?: throw IllegalStateException("Não foi possível abrir o arquivo.")
            values.clear()
            values.put(MediaStore.MediaColumns.IS_PENDING, 0)
            resolver.update(uri, values, null, null)
            save.result.success("${Environment.DIRECTORY_DOWNLOADS}/${save.filename}")
        } catch (error: Exception) {
            save.result.error("SAVE_FAILED", error.message, null)
        }
    }

    @Suppress("DEPRECATION")
    private fun saveLegacy(save: PendingSave) {
        try {
            val dir = Environment.getExternalStoragePublicDirectory(
                Environment.DIRECTORY_DOWNLOADS,
            )
            if (!dir.exists()) dir.mkdirs()
            val file = uniqueFile(dir, save.filename)
            file.writeBytes(save.bytes)
            MediaScannerConnection.scanFile(
                this,
                arrayOf(file.absolutePath),
                arrayOf(save.mimeType),
                null,
            )
            save.result.success("${Environment.DIRECTORY_DOWNLOADS}/${file.name}")
        } catch (error: Exception) {
            save.result.error("SAVE_FAILED", error.message, null)
        }
    }

    /** Não sobrescreve: "relatorio.pdf" vira "relatorio (1).pdf". */
    private fun uniqueFile(dir: File, filename: String): File {
        var candidate = File(dir, filename)
        if (!candidate.exists()) return candidate
        val dot = filename.lastIndexOf('.')
        val base = if (dot > 0) filename.substring(0, dot) else filename
        val ext = if (dot > 0) filename.substring(dot) else ""
        var n = 1
        while (candidate.exists()) {
            candidate = File(dir, "$base ($n)$ext")
            n++
        }
        return candidate
    }

    companion object {
        private const val CHANNEL = "arpuro/downloads"
        private const val REQUEST_WRITE_STORAGE = 4201
    }
}
