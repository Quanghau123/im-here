package io.github.duong6003.imhere

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import io.github.duong6003.imhere.core.PiPCorner
import java.io.File
import java.io.IOException
import kotlin.math.roundToInt

internal fun shareDualPhoto(
    directory: File, main: File, secondary: File, corner: PiPCorner, displayWidth: Float,
): File {
    val base = BitmapFactory.decodeFile(main.path) ?: throw IOException("Primary photo is missing")
    try {
        val pip = BitmapFactory.decodeFile(secondary.path) ?: throw IOException("Secondary photo is missing")
        try {
            val height = maxOf(base.height, pip.height).coerceAtMost(1600)
            val width = (height * selfieRatio).roundToInt().coerceAtLeast(1)
            val output = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
            try {
                val canvas = Canvas(output)
                val photo = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
                canvas.drawCropped(base, RectF(0f, 0f, width.toFloat(), height.toFloat()), photo)

                val style = PiPSurface.Detail
                val scale = width / displayWidth
                val pipWidth = width * style.fraction
                val pipHeight = pipWidth / selfieRatio
                val inset = style.inset * scale
                val left = if (corner.isTrailing) width - inset - pipWidth else inset
                val top = if (corner.isBottom) (height - style.bottomInset(corner) * scale - pipHeight).coerceAtLeast(inset) else inset
                val rect = RectF(left, top, left + pipWidth, top + pipHeight)
                val radius = style.radius(corner) * scale
                val border = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    color = Color.BLACK
                    setShadowLayer(12 * scale, 0f, 5 * scale, 0x59000000)
                }
                canvas.drawRoundRect(rect, radius, radius, border)
                canvas.save()
                canvas.clipPath(Path().apply { addRoundRect(rect, radius, radius, Path.Direction.CW) })
                canvas.drawCropped(pip, rect, photo)
                canvas.restore()
                border.clearShadowLayer()
                border.color = 0xEBFFFFFF.toInt()
                border.style = Paint.Style.STROKE
                border.strokeWidth = style.stroke * scale
                val halfStroke = border.strokeWidth / 2
                rect.inset(halfStroke, halfStroke)
                canvas.drawRoundRect(rect, radius - halfStroke, radius - halfStroke, border)

                directory.mkdirs()
                val cutoff = System.currentTimeMillis() - 86_400_000
                directory.listFiles()?.filter { it.lastModified() < cutoff }?.forEach(File::delete)
                val file = File.createTempFile("imin-", ".jpg", directory)
                try {
                    file.outputStream().use {
                        if (!output.compress(Bitmap.CompressFormat.JPEG, 90, it)) throw IOException("JPEG compression failed")
                    }
                    return file
                } catch (error: Exception) {
                    file.delete()
                    throw error
                }
            } finally {
                output.recycle()
            }
        } finally {
            pip.recycle()
        }
    } finally {
        base.recycle()
    }
}

private fun Canvas.drawCropped(bitmap: Bitmap, target: RectF, paint: Paint) {
    val scale = maxOf(target.width() / bitmap.width, target.height() / bitmap.height)
    val halfWidth = bitmap.width * scale / 2
    val halfHeight = bitmap.height * scale / 2
    val drawn = RectF(target.centerX() - halfWidth, target.centerY() - halfHeight,
        target.centerX() + halfWidth, target.centerY() + halfHeight)
    save()
    clipRect(target)
    drawBitmap(bitmap, null, drawn, paint)
    restore()
}
