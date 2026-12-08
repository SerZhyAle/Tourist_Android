package com.sza.tourist.core.torch

import android.content.Context
import android.hardware.camera2.CameraAccessException
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraManager
import timber.log.Timber
import javax.inject.Inject
import javax.inject.Singleton

/**
 * Drives the physical camera flash - the torch - with no camera preview, via [CameraManager.setTorchMode].
 * Singleton so the best-effort torch state survives across callers.
 *
 * The one torch seam: the SOS blinker, the water flashlight, the toggle and the notification-shade
 * shortcut all go through it rather than reaching for `CameraManager` themselves.
 */
@Singleton
class TorchController @Inject constructor() {

    // The camera framework has no torch-state getter, so this mirrors the state the camera reported:
    // setTorch writes it after a successful call, reportTorchState after a change made elsewhere. The
    // callback that feeds reportTorchState lives in FlashlightShortcutNotifier and is balanced to the
    // entry being shown - a process-lifetime listener here would outlive every subscriber.
    @Volatile
    private var torchEnabled = false

    // The flash camera is looked up once and kept. The lookup is two binder round trips to the camera
    // service, and under a burst of toggles one of them failed (S0019) - the tap was answered "no flash
    // unit", the state parted from the torch by one and a burst of an even length left it lit. A failed
    // lookup is never stored, so a later call tries again.
    @Volatile
    private var flashCameraId: String? = null

    /**
     * The shade shortcut renders "lit" or "dark" and this is the only place that knows which.
     * Read-only on purpose - the state is written by [setTorch] and [reportTorchState] only, and a
     * subscriber that needs it to be authoritative registers its own torch callback while it is showing.
     */
    val isTorchOn: Boolean get() = torchEnabled

    /** Toggles the physical camera flash and reports whether this device could accept the operation. */
    fun toggleFlashlight(context: Context): Boolean = setTorch(context, !torchEnabled)

    /**
     * Drives the physical camera flash to [enabled] and reports whether the device accepted it.
     *
     * Safe to call with the state the torch is already in. A screen that lights the torch on
     * entry must extinguish it on exit whoever lit it, and a toggle cannot promise that - it would
     * hand back a lit torch to a caller that found one already burning.
     */
    fun setTorch(context: Context, enabled: Boolean): Boolean {
        val cameraManager = context.getSystemService(Context.CAMERA_SERVICE) as? CameraManager
        val cameraId = cameraManager?.let(::resolveFlashCameraId)
        return when {
            cameraManager == null -> {
                Timber.w("TorchController: CameraManager unavailable, flashlight ignored")
                false
            }
            cameraId == null -> {
                Timber.w("TorchController: no flash unit found, flashlight ignored")
                false
            }
            else -> runCatching {
                cameraManager.setTorchMode(cameraId, enabled)
                torchEnabled = enabled
                true
            }.onFailure {
                Timber.w(it, "TorchController: setTorchMode failed")
                if (it.isCameraGone()) flashCameraId = null
            }.getOrDefault(false)
        }
    }

    /**
     * S5171: a torch change made outside this controller (quick settings, another app) must reach the state
     * the next toggle starts from, or the first tap re-requests the state the torch is already in.
     */
    fun reportTorchState(enabled: Boolean) {
        torchEnabled = enabled
    }

    /** S5141: whether a flash unit exists at all, readable before any torch call is made. */
    fun hasFlashUnit(context: Context): Boolean {
        val cameraManager = context.getSystemService(Context.CAMERA_SERVICE) as? CameraManager
        return cameraManager?.let(::resolveFlashCameraId) != null
    }

    private fun resolveFlashCameraId(manager: CameraManager): String? =
        flashCameraId ?: findFlashCameraId(manager)?.also { flashCameraId = it }

    /** The first camera carrying a flash unit, or null when this device has none or the lookup failed. */
    private fun findFlashCameraId(manager: CameraManager): String? = runCatching {
        manager.cameraIdList.firstOrNull { id ->
            manager.getCameraCharacteristics(id).get(CameraCharacteristics.FLASH_INFO_AVAILABLE) == true
        }
    }.onFailure { Timber.w(it, "TorchController: flash unit lookup failed") }.getOrNull()

    /** The remembered camera went away (a peripheral flash was unplugged); look the flash up afresh next time. */
    private fun Throwable.isCameraGone(): Boolean =
        this is IllegalArgumentException ||
            (this is CameraAccessException && reason == CameraAccessException.CAMERA_DISCONNECTED)
}
