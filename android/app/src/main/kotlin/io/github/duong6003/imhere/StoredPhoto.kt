package io.github.duong6003.imhere

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.util.LruCache
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import io.github.duong6003.imhere.ui.LocalMediaRevision
import java.io.File
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Semaphore
import kotlinx.coroutines.sync.withPermit
import kotlinx.coroutines.withContext

private data class ThumbnailKey(val file: File, val pixels: Int, val revision: Int, val namespace: Any)

private val thumbnails = object : LruCache<ThumbnailKey, Bitmap>(16 * 1024 * 1024) {
    override fun sizeOf(key: ThumbnailKey, value: Bitmap) = value.allocationByteCount
}
private val decoders = Semaphore(2)

internal data class PhotoThumbnail(val image: ImageBitmap?, val loaded: Boolean)

@Composable
internal fun rememberStoredPhoto(file: File?, maxDimension: Int): ImageBitmap? =
    rememberPhotoThumbnail(file, maxDimension).image

@Composable
internal fun rememberPhotoThumbnail(file: File?, maxDimension: Int): PhotoThumbnail {
    val media = LocalMediaRevision.current
    val key = file?.let { ThumbnailKey(it, maxDimension, media.second, media.first) }
    var bitmap by remember(key) { mutableStateOf(key?.let(thumbnails::get)) }
    var loaded by remember(key) { mutableStateOf(key == null || bitmap != null) }
    LaunchedEffect(key) {
        if (key != null && !loaded) {
            bitmap = withContext(Dispatchers.IO) {
                decoders.withPermit {
                    thumbnails.get(key) ?: decodeThumbnail(key)?.also { thumbnails.put(key, it) }
                }
            }
            loaded = true
        }
    }
    return remember(bitmap, loaded) { PhotoThumbnail(bitmap?.asImageBitmap(), loaded) }
}

private fun decodeThumbnail(key: ThumbnailKey): Bitmap? {
    val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
    BitmapFactory.decodeFile(key.file.path, options)
    val dimension = maxOf(options.outWidth, options.outHeight)
    if (dimension <= 0) return null
    var sample = 1
    while (dimension / sample > key.pixels) sample *= 2
    options.inJustDecodeBounds = false
    options.inSampleSize = sample
    return BitmapFactory.decodeFile(key.file.path, options)
}
