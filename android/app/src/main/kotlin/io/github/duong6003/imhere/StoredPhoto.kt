package io.github.duong6003.imhere

import android.graphics.BitmapFactory
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import java.io.File
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

@Composable
internal fun rememberStoredPhoto(file: File?, sampleSize: Int = 1): ImageBitmap? {
    val bitmap by produceState<ImageBitmap?>(null, file, sampleSize) {
        value = null
        value = withContext(Dispatchers.IO) {
            file?.let {
                val options = BitmapFactory.Options().apply { inSampleSize = sampleSize }
                BitmapFactory.decodeFile(it.path, options)?.asImageBitmap()
            }
        }
    }
    return bitmap
}
