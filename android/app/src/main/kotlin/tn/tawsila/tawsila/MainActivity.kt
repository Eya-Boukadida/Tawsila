package tn.tawsila.tawsila

import android.app.Activity
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import android.util.Base64
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import kotlin.math.max
import kotlin.math.roundToInt

class MainActivity : FlutterActivity() {
  companion object {
    private const val CHANNEL = "tn.tawsila.tawsila/image_picker"
    private const val REQ_GALLERY = 9101
    private const val REQ_CAMERA = 9102
  }

  private var pendingResult: MethodChannel.Result? = null
  private var pendingMaxSize: Int = 320
  private var pendingMaxBytes: Int = 55_000

  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
      .setMethodCallHandler { call, result ->
        if (pendingResult != null) {
          result.error("BUSY", "Une sélection d'image est déjà en cours.", null)
          return@setMethodCallHandler
        }
        val maxSize = call.argument<Int>("maxSize") ?: 320
        val maxBytes = call.argument<Int>("maxBytes") ?: 55_000

        when (call.method) {
          "pickGallery" -> {
            pendingResult = result
            pendingMaxSize = maxSize
            pendingMaxBytes = maxBytes
            val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
              type = "image/*"
              addCategory(Intent.CATEGORY_OPENABLE)
            }
            startActivityForResult(
              Intent.createChooser(intent, "Choisir une photo"),
              REQ_GALLERY,
            )
          }
          "pickCamera" -> {
            pendingResult = result
            pendingMaxSize = maxSize
            pendingMaxBytes = maxBytes
            val intent = Intent(MediaStore.ACTION_IMAGE_CAPTURE)
            if (intent.resolveActivity(packageManager) != null) {
              startActivityForResult(intent, REQ_CAMERA)
            } else {
              pendingResult = null
              result.error("NO_CAMERA", "Aucun appareil photo disponible.", null)
            }
          }
          else -> result.notImplemented()
        }
      }
  }

  @Suppress("DEPRECATION")
  override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
    if (requestCode != REQ_GALLERY && requestCode != REQ_CAMERA) {
      super.onActivityResult(requestCode, resultCode, data)
      return
    }
    val callback = pendingResult ?: return
    pendingResult = null

    if (resultCode != Activity.RESULT_OK || data == null) {
      callback.success(null)
      return
    }

    try {
      val encoded = when (requestCode) {
        REQ_GALLERY -> {
          val uri: Uri? = data.data
          if (uri == null) null else encodeUri(uri, pendingMaxSize, pendingMaxBytes)
        }
        REQ_CAMERA -> {
          val bitmap: Bitmap? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            data.getParcelableExtra("data", Bitmap::class.java)
          } else {
            data.getParcelableExtra("data")
          }
          if (bitmap == null) null else encodeBitmap(bitmap, pendingMaxSize, pendingMaxBytes)
        }
        else -> null
      }
      callback.success(encoded)
    } catch (e: Exception) {
      callback.error("PICK_ERROR", e.localizedMessage ?: "Lecture de l'image impossible.", null)
    }
  }

  private fun encodeUri(uri: Uri, maxSize: Int, maxBytes: Int): String? {
    val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
    contentResolver.openInputStream(uri)?.use {
      BitmapFactory.decodeStream(it, null, bounds)
    }
    if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null

    var sample = 1
    while ((bounds.outWidth / sample) > maxSize * 2 || (bounds.outHeight / sample) > maxSize * 2) {
      sample *= 2
    }
    val decodeOpts = BitmapFactory.Options().apply { inSampleSize = sample }
    var bitmap = contentResolver.openInputStream(uri)?.use {
      BitmapFactory.decodeStream(it, null, decodeOpts)
    } ?: return null

    val orientation = contentResolver.openInputStream(uri)?.use {
      ExifInterface(it).getAttributeInt(
        ExifInterface.TAG_ORIENTATION,
        ExifInterface.ORIENTATION_NORMAL,
      )
    } ?: ExifInterface.ORIENTATION_NORMAL

    bitmap = rotateIfNeeded(bitmap, orientation)
    return encodeBitmap(bitmap, maxSize, maxBytes)
  }

  private fun rotateIfNeeded(src: Bitmap, orientation: Int): Bitmap {
    val angle = when (orientation) {
      ExifInterface.ORIENTATION_ROTATE_90 -> 90f
      ExifInterface.ORIENTATION_ROTATE_180 -> 180f
      ExifInterface.ORIENTATION_ROTATE_270 -> 270f
      else -> return src
    }
    val matrix = Matrix().apply { postRotate(angle) }
    val rotated = Bitmap.createBitmap(src, 0, 0, src.width, src.height, matrix, true)
    if (rotated != src) src.recycle()
    return rotated
  }

  private fun encodeBitmap(src: Bitmap, maxSize: Int, maxBytes: Int): String {
    val longest = max(src.width, src.height)
    val scaled = if (longest > maxSize) {
      val ratio = maxSize.toFloat() / longest.toFloat()
      val w = max(1, (src.width * ratio).roundToInt())
      val h = max(1, (src.height * ratio).roundToInt())
      Bitmap.createScaledBitmap(src, w, h, true).also {
        if (it != src) src.recycle()
      }
    } else {
      src
    }

    var quality = 78
    val out = ByteArrayOutputStream()
    scaled.compress(Bitmap.CompressFormat.JPEG, quality, out)
    while (out.size() > maxBytes && quality > 30) {
      out.reset()
      quality -= 10
      scaled.compress(Bitmap.CompressFormat.JPEG, quality, out)
    }
    scaled.recycle()

    val b64 = Base64.encodeToString(out.toByteArray(), Base64.NO_WRAP)
    return "data:image/jpeg;base64,$b64"
  }
}
