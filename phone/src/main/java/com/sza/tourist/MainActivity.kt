package com.sza.tourist

import android.content.Intent
import android.os.Bundle
import android.view.View
import androidx.activity.enableEdgeToEdge
import androidx.appcompat.app.AppCompatActivity
import com.sza.tourist.ui.flashlight.LightsActivity
import com.sza.tourist.ui.main.helpers.MainWatchInstallOfferDependencies
import com.sza.tourist.ui.main.helpers.MainWatchInstallOfferManager
import com.sza.tourist.ui.sos.SosActivity
import com.sza.tourist.ui.stopwatch.StopwatchActivity
import com.sza.tourist.ui.tourist.TouristInfoActivity
import dagger.hilt.android.AndroidEntryPoint
import javax.inject.Inject

/**
 * The program home: the start screen the launcher opens, listing the kit's programs. The dashboard
 * ships with S0004, the lights with S0005, SOS with S0006, and the stopwatch with S0007.
 * Widgets and intents open their program directly, past this screen (owner decision, ticket 3.3).
 */
@AndroidEntryPoint
class MainActivity : AppCompatActivity() {

    // S0066: the one-time offer of the watch app and the watch face, reached through use cases only.
    @Inject lateinit var watchInstallOffer: MainWatchInstallOfferDependencies

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // S0076: the system-bar policy of BaseActivity, so the status bar icons follow the light or dark theme.
        enableEdgeToEdge()
        setContentView(R.layout.activity_main)
        findViewById<View>(R.id.row_settings).setOnClickListener {
            startActivity(Intent(this, com.sza.tourist.ui.settings.SettingsActivity::class.java))
        }
        findViewById<View>(R.id.row_dashboard).setOnClickListener {
            startActivity(TouristInfoActivity.createIntent(this))
        }
        findViewById<View>(R.id.row_lights).setOnClickListener {
            startActivity(Intent(this, LightsActivity::class.java))
        }
        findViewById<View>(R.id.row_sos).setOnClickListener {
            startActivity(SosActivity.createIntent(this))
        }
        findViewById<View>(R.id.row_stopwatch).setOnClickListener {
            startActivity(StopwatchActivity.createIntent(this))
        }
        if (savedInstanceState == null) {
            MainWatchInstallOfferManager(
                activity = this,
                findOffer = watchInstallOffer.findOffer,
                openWatchApp = watchInstallOffer.openWatchApp,
                openWatchFace = watchInstallOffer.openWatchFace,
                ioDispatcher = watchInstallOffer.ioDispatcher,
            ).offerIfNeeded()
        }
    }
}
