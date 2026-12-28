package app.cogwheel.conduit

import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Bitmap
import android.graphics.PixelFormat
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.ImageReader
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import java.io.ByteArrayOutputStream

/**
 * The foreground service Android requires to capture the screen. It keeps only
 * the last frame, in memory, and encodes it when a turn asks for it.
 */
class ScreenCaptureService : Service() {
    private var projection: MediaProjection? = null
    private var display: VirtualDisplay? = null
    private var reader: ImageReader? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        try {
            startInForeground()
            capture(requireNotNull(intent))
            onSharingChanged?.invoke(true)
        } catch (error: Exception) {
            Log.w(TAG, "Screen capture failed to start", error)
            onSharingChanged?.invoke(false)
            stopSelf()
        }
        return START_NOT_STICKY
    }

    private fun startInForeground() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(TAG, "Screen sharing", NotificationManager.IMPORTANCE_LOW)
            )
        }
        val notification: Notification = NotificationCompat.Builder(this, TAG)
            .setSmallIcon(applicationInfo.icon)
            .setContentTitle(applicationInfo.loadLabel(packageManager))
            .setOngoing(true)
            .build()
        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION
        } else {
            0
        }
        ServiceCompat.startForeground(this, NOTIFICATION_ID, notification, type)
    }

    private fun capture(intent: Intent) {
        @Suppress("DEPRECATION")
        val data = requireNotNull(intent.getParcelableExtra<Intent>(EXTRA_DATA))
        val manager = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
        val projection = requireNotNull(
            manager.getMediaProjection(
                intent.getIntExtra(EXTRA_CODE, Activity.RESULT_CANCELED), data
            )
        )
        this.projection = projection
        // Required before a virtual display from Android 14 on; also how the
        // user ending the capture from the system UI is heard.
        projection.registerCallback(
            object : MediaProjection.Callback() {
                override fun onStop() = stopSelf()
            },
            Handler(Looper.getMainLooper()),
        )
        val metrics = resources.displayMetrics
        val scale = minOf(1f, 1280f / maxOf(metrics.widthPixels, metrics.heightPixels))
        val width = (metrics.widthPixels * scale).toInt()
        val height = (metrics.heightPixels * scale).toInt()
        val reader = ImageReader.newInstance(width, height, PixelFormat.RGBA_8888, 2)
        this.reader = reader
        reader.setOnImageAvailableListener({ source ->
            source.acquireLatestImage()?.use { image ->
                val plane = image.planes[0]
                val stride = plane.rowStride / plane.pixelStride
                val bitmap = frame?.takeIf { it.width == stride && it.height == height }
                    ?: Bitmap.createBitmap(stride, height, Bitmap.Config.ARGB_8888)
                bitmap.copyPixelsFromBuffer(plane.buffer)
                frame = bitmap
                frameWidth = width
            }
        }, Handler(Looper.getMainLooper()))
        display = projection.createVirtualDisplay(
            TAG, width, height, metrics.densityDpi,
            DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR, reader.surface, null, null,
        )
    }

    override fun onDestroy() {
        val wasCapturing = display != null
        display?.release()
        reader?.close()
        projection?.stop()
        display = null
        reader = null
        projection = null
        frame = null
        if (wasCapturing) onSharingChanged?.invoke(false)
        super.onDestroy()
    }

    companion object {
        const val EXTRA_CODE = "code"
        const val EXTRA_DATA = "data"
        private const val TAG = "conduit.screenCapture"
        private const val NOTIFICATION_ID = 4207

        /** Set by the bridge; called on the main thread. */
        var onSharingChanged: ((Boolean) -> Unit)? = null

        private var frame: Bitmap? = null
        private var frameWidth = 0

        fun latestFrame(): ByteArray? {
            val bitmap = frame ?: return null
            // The row padding the reader adds is cut off.
            val visible = Bitmap.createBitmap(bitmap, 0, 0, frameWidth, bitmap.height)
            return ByteArrayOutputStream().use { out ->
                visible.compress(Bitmap.CompressFormat.JPEG, 60, out)
                out.toByteArray()
            }
        }
    }
}
