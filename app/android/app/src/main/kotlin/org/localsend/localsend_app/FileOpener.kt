package org.localsend.localsend_app

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.DocumentsContract
import android.webkit.MimeTypeMap
import androidx.core.content.FileProvider
import java.io.File
import java.io.FileNotFoundException
import java.util.Locale

/// Opens a folder in the file manager.
fun openFolderUri(context: Context, uriStr: String) {
    val uri = Uri.parse(uriStr)
    val isTree = DocumentsContract.isTreeUri(uri) && !DocumentsContract.isDocumentUri(context, uri)
    val type = if (isTree) DocumentsContract.Document.MIME_TYPE_DIR else context.contentResolver.getType(uri) ?: "*/*"
    context.startActivity(viewIntent(uri, type, writable = false))
}

/// Opens a file, given by its absolute path or its content URI, in another app.
/// Throws [FileNotFoundException] if the file does not exist anymore and [ActivityNotFoundException] if no app can open it.
fun openFile(context: Context, pathOrUri: String) {
    val isPath = !pathOrUri.startsWith("content://")
    val uri = if (isPath) {
        val file = File(pathOrUri)
        if (!file.exists()) {
            throw FileNotFoundException(pathOrUri)
        }
        // This provider is declared by the open_file plugin and covers the whole storage.
        FileProvider.getUriForFile(context, "${context.packageName}.fileProvider.com.crazecoder.openfile", file)
    } else {
        Uri.parse(pathOrUri)
    }
    val resolver = context.contentResolver
    // Fails here if the file was deleted, instead of in the other app.
    resolver.openFileDescriptor(uri, "r")?.close() ?: throw FileNotFoundException(pathOrUri)

    val extension = (if (isPath) pathOrUri else uri.lastPathSegment.orEmpty())
        .substringAfterLast('/').substringAfterLast('.', "").lowercase(Locale.ROOT)

    // Apps register for different names of the same type, so the first one that an app knows is used.
    val types = listOf(
        MimeTypeMap.getSingleton().getMimeTypeFromExtension(extension),
        if (isPath) null else resolver.getType(uri),
        getFileType(extension),
    ).filterNotNull().filter { it != "application/octet-stream" }.distinct()

    val intent = types.map { viewIntent(uri, it, writable = isPath) }.firstOrNull {
        context.packageManager.queryIntentActivities(it, PackageManager.MATCH_DEFAULT_ONLY).isNotEmpty()
    } ?: Intent.createChooser(viewIntent(uri, "*/*", writable = isPath), null)
    context.startActivity(intent)
}

private fun viewIntent(uri: Uri, type: String, writable: Boolean): Intent {
    return Intent(Intent.ACTION_VIEW).apply {
        setDataAndType(uri, type)
        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        if (writable) {
            addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
        }
    }
}

/// Types that Android does not know, or that apps know under another name.
private fun getFileType(extension: String): String? {
    return when (extension) {
        "3gp" -> "video/3gpp"
        "torrent" -> "application/x-bittorrent"
        "kml" -> "application/vnd.google-earth.kml+xml"
        "gpx" -> "application/gpx+xml"
        "apk" -> "application/vnd.android.package-archive"
        "asf" -> "video/x-ms-asf"
        "avi" -> "video/x-msvideo"
        "bin", "class", "exe" -> "application/octet-stream"
        "bmp" -> "image/bmp"
        "c" -> "text/plain"
        "conf", "csv", "ini", "json", "md", "srt", "yaml", "yml" -> "text/plain"
        "cpp" -> "text/plain"
        "doc" -> "application/msword"
        "docx" -> "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
        "xls" -> "application/vnd.ms-excel"
        "xlsx" -> "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
        "gif" -> "image/gif"
        "gtar" -> "application/x-gtar"
        "gz" -> "application/x-gzip"
        "h" -> "text/plain"
        "htm" -> "text/html"
        "html" -> "text/html"
        "jar" -> "application/java-archive"
        "java" -> "text/plain"
        "jpeg" -> "image/jpeg"
        "jpg" -> "image/jpeg"
        "js" -> "application/x-javascript"
        "log" -> "text/plain"
        "m3u" -> "audio/x-mpegurl"
        "m4a" -> "audio/mp4a-latm"
        "m4b" -> "audio/mp4a-latm"
        "m4p" -> "audio/mp4a-latm"
        "m4u" -> "video/vnd.mpegurl"
        "m4v" -> "video/x-m4v"
        "mov" -> "video/quicktime"
        "mp2" -> "audio/x-mpeg"
        "mp3" -> "audio/x-mpeg"
        "mp4" -> "video/mp4"
        "mpc" -> "application/vnd.mpohun.certificate"
        "mpe" -> "video/mpeg"
        "mpeg" -> "video/mpeg"
        "mpg" -> "video/mpeg"
        "mpg4" -> "video/mp4"
        "mpga" -> "audio/mpeg"
        "msg" -> "application/vnd.ms-outlook"
        "ogg" -> "audio/ogg"
        "pdf" -> "application/pdf"
        "png" -> "image/png"
        "pps" -> "application/vnd.ms-powerpoint"
        "ppt" -> "application/vnd.ms-powerpoint"
        "pptx" -> "application/vnd.openxmlformats-officedocument.presentationml.presentation"
        "prop" -> "text/plain"
        "rc" -> "text/plain"
        "rmvb" -> "audio/x-pn-realaudio"
        "rtf" -> "application/rtf"
        "sh" -> "text/plain"
        "tar" -> "application/x-tar"
        "tgz" -> "application/x-compressed"
        "txt" -> "text/plain"
        "wav" -> "audio/x-wav"
        "wma" -> "audio/x-ms-wma"
        "wmv" -> "audio/x-ms-wmv"
        "wps" -> "application/vnd.ms-works"
        "xml" -> "text/plain"
        "z" -> "application/x-compress"
        "zip" -> "application/x-zip-compressed"
        else -> null
    }
}
