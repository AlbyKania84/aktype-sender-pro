package org.localsend.localsend_app

import android.content.ContentResolver
import android.content.ContentValues
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.util.Size
import android.webkit.MimeTypeMap
import androidx.annotation.RequiresApi
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.util.Locale

/// Copies a received photo or video to the gallery and returns its URI, so that the app can open it later.
/// Throws for formats that the gallery cannot show.
@RequiresApi(Build.VERSION_CODES.Q)
fun saveToGallery(resolver: ContentResolver, path: String, isImage: Boolean): Uri {
    val file = File(path)
    val mimeType = MimeTypeMap.getSingleton().getMimeTypeFromExtension(file.extension.lowercase(Locale.ROOT))
    if (mimeType == null || !mimeType.startsWith(if (isImage) "image/" else "video/")) {
        throw IOException("Unsupported format: ${file.extension}")
    }
    if (isImage) {
        val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(path, options)
        if (options.outWidth <= 0) {
            throw IOException("Not a readable image: ${file.name}")
        }
    }

    val collection = if (isImage) {
        MediaStore.Images.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
    } else {
        MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
    }
    val uri = insertWithFreeName(resolver, collection, file, ContentValues().apply {
        put(MediaStore.MediaColumns.MIME_TYPE, mimeType)
        put(MediaStore.MediaColumns.RELATIVE_PATH, if (isImage) Environment.DIRECTORY_PICTURES else Environment.DIRECTORY_MOVIES)
        put(MediaStore.MediaColumns.IS_PENDING, 1)
    })
    try {
        val output = resolver.openOutputStream(uri) ?: throw IOException("Could not write to $uri")
        output.use { file.inputStream().use { input -> input.copyTo(it, 1024 * 1024) } }
        // From here on, other apps see the file.
        resolver.update(uri, ContentValues().apply { put(MediaStore.MediaColumns.IS_PENDING, 0) }, null, null)
    } catch (e: Exception) {
        resolver.delete(uri, null, null)
        throw e
    }
    return uri
}

/// Android itself only tries 32 names for a file that already exists.
@RequiresApi(Build.VERSION_CODES.Q)
private fun insertWithFreeName(resolver: ContentResolver, collection: Uri, file: File, values: ContentValues): Uri {
    var suffix = 0
    while (true) {
        values.put(
            MediaStore.MediaColumns.DISPLAY_NAME,
            if (suffix == 0) file.name else "${file.nameWithoutExtension} ($suffix).${file.extension}",
        )
        try {
            return resolver.insert(collection, values) ?: throw IOException("Could not add ${file.name} to the gallery")
        } catch (e: IllegalStateException) {
            if (e.message?.contains("Failed to build unique file") != true || suffix >= 10000) {
                throw e
            }
            suffix += 32
        }
    }
}

/// A small preview of a photo or video as JPEG.
@RequiresApi(Build.VERSION_CODES.Q)
fun loadGalleryThumbnail(resolver: ContentResolver, uri: Uri): ByteArray {
    val bitmap = resolver.loadThumbnail(uri, Size(192, 192), null)
    return ByteArrayOutputStream().also { bitmap.compress(Bitmap.CompressFormat.JPEG, 85, it) }.toByteArray()
}
