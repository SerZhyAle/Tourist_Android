package com.sza.tourist.ui.wear.helpers

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.widget.Toast
import androidx.appcompat.app.AppCompatActivity
import androidx.lifecycle.ViewModelProvider
import com.sza.tourist.R
import com.sza.tourist.domain.model.WatchFaceLinks
import com.sza.tourist.domain.model.WatchFaceOpenResult
import com.sza.tourist.ui.wear.WatchFaceInstallViewModel
import com.sza.tourist.utils.collectOnLifecycle
import timber.log.Timber

/**
 * S4009: the "Get the watch face" action of the Settings About page.
 *
 * Construct it from the host's `onCreate` or later: it starts collecting on the activity's lifecycle
 * straight away, and the host must be a Hilt entry point for the view model to resolve. When the
 * watch cannot take the request, the web listing opens on the phone instead, so every dead end
 * still leaves the user one step from the face.
 */
class WatchFaceInstallActionManager(private val activity: AppCompatActivity) {

    private val viewModel = ViewModelProvider(activity)[WatchFaceInstallViewModel::class.java]

    init {
        activity.collectOnLifecycle(viewModel.events) { render(it) }
    }

    fun install() {
        viewModel.install()
    }

    private fun render(result: WatchFaceOpenResult) {
        when (result) {
            is WatchFaceOpenResult.OpenedOnWatch ->
                toast(activity.getString(R.string.wear_watchface_opened, result.watchName))
            WatchFaceOpenResult.NoWatch -> {
                toast(activity.getString(R.string.wear_watchface_no_watch))
                openWebListing()
            }
            WatchFaceOpenResult.WatchStoreUnavailable -> {
                toast(activity.getString(R.string.wear_watchface_no_store))
                openWebListing()
            }
            WatchFaceOpenResult.Failed ->
                toast(activity.getString(R.string.wear_install_failed))
        }
    }

    private fun openWebListing() {
        try {
            activity.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(WatchFaceLinks.WEB_URL)))
        } catch (e: ActivityNotFoundException) {
            Timber.w(e, "No browser to open the watch face listing")
            toast(activity.getString(R.string.wear_install_no_browser))
        }
    }

    private fun toast(message: String) {
        Toast.makeText(activity, message, Toast.LENGTH_SHORT).show()
    }
}
