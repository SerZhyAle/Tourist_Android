package com.sza.tourist.ui.settings.fragments

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.provider.Settings
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.widget.Button
import androidx.activity.result.contract.ActivityResultContracts
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.isVisible
import androidx.core.view.updatePadding
import androidx.fragment.app.Fragment
import androidx.recyclerview.widget.LinearLayoutManager
import androidx.recyclerview.widget.RecyclerView
import com.google.android.material.dialog.MaterialAlertDialogBuilder
import com.sza.tourist.R
import com.sza.tourist.data.permissions.PermissionGrantIntentFactory
import com.sza.tourist.databinding.FragmentPermissionsManagementBinding
import com.sza.tourist.domain.model.PermissionEntry
import com.sza.tourist.domain.model.PermissionRow
import com.sza.tourist.domain.model.PermissionStatus
import com.sza.tourist.domain.repository.PermissionRegistryRepository
import com.sza.tourist.domain.repository.PermissionRequestMarkerRepository
import com.sza.tourist.domain.usecase.BuildPermissionRowsUseCase
import com.sza.tourist.domain.usecase.CheckPermissionStatusUseCase
import com.sza.tourist.domain.usecase.PermissionAction
import com.sza.tourist.domain.usecase.ResolvePermissionActionUseCase
import com.sza.tourist.ui.common.OverlayFocusTrap
import com.sza.tourist.ui.common.permissions.PermissionDenialHandler
import com.sza.tourist.ui.common.permissions.permissionRationale
import com.sza.tourist.ui.common.widget.StandardToolbar
import com.sza.tourist.util.focusPositiveButtonByDefault
import com.sza.tourist.util.showBoundTo
import dagger.hilt.android.AndroidEntryPoint
import timber.log.Timber
import javax.inject.Inject

@AndroidEntryPoint
class PermissionsManagementFragment : Fragment() {

    companion object {
        private const val STATE_GRANT_ALL_IN_PROGRESS = "grant_all_in_progress"
        private const val STATE_SHOWN_SPECIAL_IN_RUN = "shown_special_in_run"
    }

    @Inject lateinit var registry: PermissionRegistryRepository

    @Inject lateinit var checkStatus: CheckPermissionStatusUseCase

    @Inject lateinit var buildRows: BuildPermissionRowsUseCase

    @Inject lateinit var resolveAction: ResolvePermissionActionUseCase

    @Inject lateinit var requestMarker: PermissionRequestMarkerRepository

    @Inject lateinit var grantIntentFactory: PermissionGrantIntentFactory

    private lateinit var adapter: PermissionRowAdapter

    private var hiddenSiblings: List<View> = emptyList()

    // True while a "Grant all" run is walking the user through every denied permission:
    // 1) one requestMultiplePermissions() dialog for regular permissions, then
    // 2) special-permission system screens, opened one at a time after an explanation dialog.
    private var grantAllInProgress = false

    private val shownSpecialInRun = mutableSetOf<String>()

    private val requestMultiple = registerForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) {
        refreshPermissionState()
        if (grantAllInProgress) {
            launchNextSpecialPermission()
        }
    }

    private val requestSingle = registerForActivityResult(ActivityResultContracts.RequestPermission()) {
        refreshPermissionState()
    }

    private val specialSettingsLauncher =
        registerForActivityResult(ActivityResultContracts.StartActivityForResult()) { _ ->
            refreshPermissionState()
            if (grantAllInProgress) {
                launchNextSpecialPermission()
            }
        }

    override fun onCreateView(inflater: LayoutInflater, container: ViewGroup?, savedInstanceState: Bundle?): View =
        inflater.inflate(R.layout.fragment_permissions_management, container, false)

    override fun onViewCreated(view: View, savedInstanceState: Bundle?) {
        super.onViewCreated(view, savedInstanceState)

        // S2899: hide non-fragment siblings in android.R.id.content so D-pad focus stays inside this overlay.
        hiddenSiblings = OverlayFocusTrap.hideSiblings(view)

        applyWindowInsets(view)

        savedInstanceState?.let { state ->
            grantAllInProgress = state.getBoolean(STATE_GRANT_ALL_IN_PROGRESS, false)
            state.getStringArrayList(STATE_SHOWN_SPECIAL_IN_RUN)?.let { shownSpecialInRun.addAll(it) }
        }

        adapter = PermissionRowAdapter { entry, status ->
            when (resolveAction(entry, status)) {
                PermissionAction.RequestFromSystem -> requestPermission(entry)
                PermissionAction.OpenSpecialGrantScreen -> explainThenLaunchSpecialGrant(entry)
                PermissionAction.OpenAppSettings ->
                    if (status == PermissionStatus.PERMANENTLY_DENIED) {
                        PermissionDenialHandler.handle(this, entry, status)
                    } else {
                        openAppSettings()
                    }
                PermissionAction.None -> Unit
            }
        }

        view.findViewById<RecyclerView>(R.id.rv_permissions).apply {
            layoutManager = LinearLayoutManager(requireContext())
            adapter = this@PermissionsManagementFragment.adapter
        }

        view.findViewById<Button>(R.id.btn_grant_all).setOnClickListener {
            grantAllInProgress = true
            shownSpecialInRun.clear()
            val requestable = registry.getEntries()
                .filterNot { resolveAction.isSpecialGrant(it) }
                .filter { isRequestable(checkStatus(requireContext(), it)) }
            if (requestable.isNotEmpty()) {
                requestable.forEach { requestMarker.markRequested(it.id) }
                requestMultiple.launch(requestable.map { it.manifestName }.toTypedArray())
            } else {
                launchNextSpecialPermission()
            }
        }

        view.findViewById<Button>(R.id.btn_open_system_settings).setOnClickListener {
            openAppSettings()
        }

        view.findViewById<StandardToolbar>(R.id.toolbar).setUpNavigation(requireActivity())

        refreshPermissionState()

        view.post {
            if (isAdded && this.view != null) {
                requestInitialFocus()
            }
        }
    }

    override fun onDestroyView() {
        OverlayFocusTrap.restore(hiddenSiblings)
        hiddenSiblings = emptyList()
        super.onDestroyView()
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        outState.putBoolean(STATE_GRANT_ALL_IN_PROGRESS, grantAllInProgress)
        outState.putStringArrayList(STATE_SHOWN_SPECIAL_IN_RUN, ArrayList(shownSpecialInRun))
    }

    override fun onResume() {
        super.onResume()
        refreshPermissionState()
        if (activity?.currentFocus == null) {
            requestInitialFocus()
        }
    }

    private fun requestInitialFocus() {
        val root = view ?: return
        val grantAllBtn = root.findViewById<Button>(R.id.btn_grant_all)
        val openSettingsBtn = root.findViewById<Button>(R.id.btn_open_system_settings)
        val toolbar = root.findViewById<StandardToolbar>(R.id.toolbar)
        val target = when {
            grantAllBtn?.isVisible == true -> grantAllBtn
            openSettingsBtn?.isVisible == true -> openSettingsBtn
            else -> toolbar
        }
        target?.requestFocus()
    }

    private fun refreshPermissionState() {
        val context = requireContext()
        val entries = registry.getEntries()
        val rows = buildRows(entries, context)
        adapter.refresh(rows)
        val shown = rows.filterIsInstance<PermissionRow.Entry>().associate { it.entry.id to it.status }
        val hasPending = entries.any { isRequestable(shown[it.id] ?: checkStatus(context, it)) }
        view?.findViewById<Button>(R.id.btn_grant_all)?.visibility = if (hasPending) View.VISIBLE else View.GONE
    }

    private fun isRequestable(status: PermissionStatus): Boolean =
        status == PermissionStatus.NOT_YET_REQUESTED || status == PermissionStatus.DENIED

    private fun requestPermission(entry: PermissionEntry) {
        if (entry.manifestName == Manifest.permission.ACCESS_FINE_LOCATION) {
            requestMarker.markRequested(entry.id)
            requestMarker.markRequested("access_coarse_location")
            requestMultiple.launch(
                arrayOf(
                    Manifest.permission.ACCESS_FINE_LOCATION,
                    Manifest.permission.ACCESS_COARSE_LOCATION,
                ),
            )
        } else {
            requestMarker.markRequested(entry.id)
            requestSingle.launch(entry.manifestName)
        }
    }

    private fun launchNextSpecialPermission() {
        val entry = registry.getEntries()
            .filter { resolveAction.isSpecialGrant(it) }
            .filter { it.manifestName !in shownSpecialInRun }
            .firstOrNull { checkStatus(requireContext(), it) == PermissionStatus.DENIED }
        if (entry != null) {
            shownSpecialInRun += entry.manifestName
            explainThenLaunchSpecialGrant(entry, onDeclined = ::launchNextSpecialPermission)
        } else {
            Timber.d(
                "PermissionsManagement: grant-all run finished (shown %d special permissions)",
                shownSpecialInRun.size,
            )
            grantAllInProgress = false
            shownSpecialInRun.clear()
        }
    }

    /**
     * S4008: a system settings screen never says why this app wants the grant, so the registry's own
     * paragraph comes first. A declined explanation hands over to [onDeclined], which lets a Grant-all
     * run move on to the next permission instead of stalling.
     */
    private fun explainThenLaunchSpecialGrant(entry: PermissionEntry, onDeclined: () -> Unit = {}) {
        if (entry.rationaleRes == null) {
            launchSpecialGrantSettings(entry)
            return
        }
        val context = requireContext()
        val negativeLabel = if (grantAllInProgress) R.string.welcome_skip else R.string.cancel
        MaterialAlertDialogBuilder(context)
            .setTitle(entry.titleRes)
            .setMessage(context.permissionRationale(entry.manifestName))
            .setPositiveButton(R.string.grant_permission) { _, _ -> launchSpecialGrantSettings(entry) }
            .setNegativeButton(negativeLabel) { _, _ -> onDeclined() }
            .setOnCancelListener { onDeclined() }
            .create()
            .showBoundTo(viewLifecycleOwner)
            ?.focusPositiveButtonByDefault()
    }

    private fun launchSpecialGrantSettings(entry: PermissionEntry) {
        val target = grantIntentFactory.grantIntent(entry)
        try {
            specialSettingsLauncher.launch(target)
        } catch (e: ActivityNotFoundException) {
            Timber.e(e, "launchSpecialGrantSettings: no activity for %s, falling back to app settings", target.action)
            specialSettingsLauncher.launch(grantIntentFactory.appDetailsIntent())
        }
    }

    private fun openAppSettings() {
        startActivity(
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                data = Uri.fromParts("package", requireContext().packageName, null)
            }
        )
    }

    private fun applyWindowInsets(view: View) {
        val viewBinding = FragmentPermissionsManagementBinding.bind(view)
        val toolbarContainer = viewBinding.toolbarContainer
        val rvPermissions = viewBinding.rvPermissions
        val baseRootBottom = view.paddingBottom
        val baseToolbarLeft = toolbarContainer.paddingLeft
        val baseToolbarRight = toolbarContainer.paddingRight
        ViewCompat.setOnApplyWindowInsetsListener(view) { _, insets ->
            val bars = insets.getInsets(
                WindowInsetsCompat.Type.systemBars() or WindowInsetsCompat.Type.displayCutout()
            )
            toolbarContainer.updatePadding(
                left = baseToolbarLeft + bars.left,
                top = bars.top,
                right = baseToolbarRight + bars.right
            )
            rvPermissions.updatePadding(left = bars.left, right = bars.right)
            // The root, not the list: list padding lets rows scroll under the gesture handle.
            view.updatePadding(bottom = baseRootBottom + bars.bottom)
            insets
        }
        ViewCompat.requestApplyInsets(view)
    }
}
