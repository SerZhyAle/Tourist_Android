package com.sza.tourist.util

import android.os.Environment
import java.io.File

/**
 * Destination resolution for the kit's tool text exports, aligned with CAPTURE-OUTPUT rules 9 and 10:
 * text results land in Documents, and only a folder that cannot be created falls back to Downloads.
 *
 * Pure helper - no Android Context, no DI.
 */
object CaptureDestinationPolicy {

    /** The downloads folder as shown to the user. */
    const val DOWNLOADS_FOLDER_LABEL = "Download"

    /** Recognized text and tool export results: Documents. */
    fun resolveDocumentsDestination(): File =
        orDownloads(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOCUMENTS))

    /** The one fallback folder of rule 9, used when a default or a chosen folder cannot be written. */
    fun downloadsDirectory(): File =
        Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)

    private fun orDownloads(dir: File): File = if (existsOrCreated(dir)) dir else downloadsDirectory()

    // A concurrent mkdirs() from another capture can return false while the folder now exists,
    // so the existence check runs again after it.
    private fun existsOrCreated(dir: File): Boolean =
        dir.isDirectory || dir.mkdirs() || dir.isDirectory
}
