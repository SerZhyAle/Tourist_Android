package com.sza.tourist.util

import android.os.Environment
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

/**
 * CAPTURE-OUTPUT rules 9 and 10 for the kit's tool text exports. Robolectric so [Environment]
 * public-directory lookups resolve against a sandboxed filesystem.
 */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class CaptureDestinationPolicyTest {

    @Test
    fun `resolveDocumentsDestination is the public Documents folder`() {
        val expected = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOCUMENTS)

        assertEquals(expected.absolutePath, CaptureDestinationPolicy.resolveDocumentsDestination().absolutePath)
    }

    @Test
    fun `downloadsDirectory is the public Download folder`() {
        val expected = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)

        assertEquals(expected.absolutePath, CaptureDestinationPolicy.downloadsDirectory().absolutePath)
    }
}
