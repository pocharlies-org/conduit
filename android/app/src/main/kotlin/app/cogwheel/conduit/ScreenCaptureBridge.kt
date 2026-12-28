package app.cogwheel.conduit

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.media.projection.MediaProjectionManager
import androidx.activity.result.ActivityResultLauncher
import androidx.activity.result.contract.ActivityResultContracts
import androidx.core.content.ContextCompat
import io.flutter.embedding.engine.FlutterEngine

/** The app's side of the screen share: asks for consent and reads [ScreenCaptureService]. */
class ScreenCaptureBridge(private val activity: MainActivity) : ScreenCaptureHostApi {
    private var flutterApi: ScreenCaptureFlutterApi? = null
    private var launcher: ActivityResultLauncher<Intent>? = null
    private var pending: ((Result<PlatformScreenCaptureStart>) -> Unit)? = null

    fun setup(flutterEngine: FlutterEngine) {
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        flutterApi = ScreenCaptureFlutterApi(messenger)
        ScreenCaptureHostApi.setUp(messenger, this)
        launcher = activity.activityResultRegistry.register(
            "conduit.screenCapture",
            ActivityResultContracts.StartActivityForResult(),
        ) { result ->
            val data = result.data
            if (result.resultCode != Activity.RESULT_OK || data == null) {
                finish(PlatformScreenCaptureStart.DENIED)
            } else {
                ContextCompat.startForegroundService(
                    activity,
                    Intent(activity, ScreenCaptureService::class.java)
                        .putExtra(ScreenCaptureService.EXTRA_CODE, result.resultCode)
                        .putExtra(ScreenCaptureService.EXTRA_DATA, data),
                )
            }
        }
        ScreenCaptureService.onSharingChanged = { sharing ->
            if (pending != null) {
                finish(
                    if (sharing) PlatformScreenCaptureStart.STARTED
                    else PlatformScreenCaptureStart.DENIED
                )
            } else {
                flutterApi?.onSharingChanged(sharing) {}
            }
        }
    }

    private fun finish(result: PlatformScreenCaptureStart) {
        pending?.invoke(Result.success(result))
        pending = null
    }

    override fun start(callback: (Result<PlatformScreenCaptureStart>) -> Unit) {
        val manager = activity.getSystemService(Context.MEDIA_PROJECTION_SERVICE)
            as? MediaProjectionManager
        val launcher = launcher
        if (manager == null || launcher == null || pending != null) {
            callback(Result.success(PlatformScreenCaptureStart.DENIED))
            return
        }
        pending = callback
        launcher.launch(manager.createScreenCaptureIntent())
    }

    override fun stop() {
        activity.stopService(Intent(activity, ScreenCaptureService::class.java))
    }

    override fun latestFrame(callback: (Result<ByteArray?>) -> Unit) {
        callback(Result.success(ScreenCaptureService.latestFrame()))
    }

    fun dispose() {
        stop()
        ScreenCaptureService.onSharingChanged = null
        launcher?.unregister()
    }
}
