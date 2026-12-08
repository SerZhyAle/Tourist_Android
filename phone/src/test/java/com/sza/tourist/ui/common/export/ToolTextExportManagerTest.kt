package com.sza.tourist.ui.common.export

import android.app.Application
import android.os.Environment
import com.sza.tourist.R
import com.sza.tourist.domain.usecase.WriteCaptureFileUseCase
import com.sza.tourist.testing.MainDispatcherRule
import com.sza.tourist.utils.MediaStoreNotifier
import io.mockk.coEvery
import io.mockk.every
import io.mockk.mockk
import io.mockk.mockkObject
import io.mockk.unmockkObject
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.test.UnconfinedTestDispatcher
import kotlinx.coroutines.test.runTest
import org.junit.After
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import org.robolectric.shadows.ShadowToast
import java.io.File
import java.io.IOException

@OptIn(ExperimentalCoroutinesApi::class)
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class ToolTextExportManagerTest {

    @get:Rule
    val mainDispatcherRule = MainDispatcherRule(UnconfinedTestDispatcher())

    private val application: Application = RuntimeEnvironment.getApplication()
    private val documentsDir = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOCUMENTS)
    private val downloadsDir = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)

    @Before
    fun setUp() {
        ShadowToast.reset()
        mockkObject(MediaStoreNotifier)
        every { MediaStoreNotifier.notifyFile(any(), any(), any()) } returns Unit
    }

    @After
    fun tearDown() {
        unmockkObject(MediaStoreNotifier)
    }

    @Test
    fun `export writes UTF-8 LF without BOM to Documents and cleans staging`() = runTest {
        val writeCaptureFile = mockk<WriteCaptureFileUseCase>()
        var capturedName: String? = null
        var capturedBytes: ByteArray? = null
        coEvery { writeCaptureFile(any(), any(), any()) } answers {
            val tempFile = firstArg<File>()
            val folderPath = secondArg<String>()
            val requestedName = thirdArg<String>()
            assertEquals(documentsDir.absolutePath, folderPath)
            capturedName = requestedName
            capturedBytes = tempFile.readBytes()
            Result.success(WriteCaptureFileUseCase.SavedCapture("$folderPath/$requestedName", requestedName))
        }

        val dispatcher = UnconfinedTestDispatcher(testScheduler)
        val manager = ToolTextExportManager(
            context = application,
            writeCaptureFile = writeCaptureFile,
            appScope = CoroutineScope(dispatcher + SupervisorJob()),
            ioDispatcher = dispatcher,
        )

        manager.export("Line 1\r\nLine 2\r\n\n", "stopwatch", R.string.stopwatch_result_save_failed).join()

        val finalName = requireNotNull(capturedName)
        assertTrue(Regex("""^text_\d{6}_\d{6}_stopwatch\.txt$""").matches(finalName))
        val bytes = requireNotNull(capturedBytes)
        assertFalse(bytes.size >= 3 && bytes[0] == 0xEF.toByte() && bytes[1] == 0xBB.toByte() && bytes[2] == 0xBF.toByte())
        assertArrayEquals("Line 1\nLine 2\n".toByteArray(Charsets.UTF_8), bytes)
        assertEquals(
            application.getString(R.string.tool_text_export_saved, "${documentsDir.name}/$finalName"),
            ShadowToast.getTextOfLatestToast(),
        )
        val stagingFiles = File(application.cacheDir, "tool-text-export").listFiles().orEmpty()
        assertTrue("staging files must be cleaned after export", stagingFiles.isEmpty())
    }

    @Test
    fun `export falls back to Download when Documents write fails and reports actual folder`() = runTest {
        documentsDir.mkdirs()
        val writeCaptureFile = mockk<WriteCaptureFileUseCase>()
        coEvery { writeCaptureFile(any(), documentsDir.absolutePath, any()) } returns
            Result.failure(IOException("Documents unavailable"))
        coEvery { writeCaptureFile(any(), downloadsDir.absolutePath, any()) } answers {
            val folderPath = secondArg<String>()
            val requestedName = thirdArg<String>()
            val fallbackName = requestedName.replace(".txt", " (2).txt")
            Result.success(WriteCaptureFileUseCase.SavedCapture("$folderPath/$fallbackName", fallbackName))
        }

        val dispatcher = UnconfinedTestDispatcher(testScheduler)
        val manager = ToolTextExportManager(
            context = application,
            writeCaptureFile = writeCaptureFile,
            appScope = CoroutineScope(dispatcher + SupervisorJob()),
            ioDispatcher = dispatcher,
        )

        manager.export("Stopwatch result", "stopwatch", R.string.stopwatch_result_save_failed).join()

        val toast = ShadowToast.getTextOfLatestToast()
        assertTrue(toast.startsWith("Saved: ${downloadsDir.name}/text_"))
        assertTrue(toast.endsWith("_stopwatch (2).txt"))
    }

    @Test
    fun `export shows failure message when both Documents and Download fail`() = runTest {
        val writeCaptureFile = mockk<WriteCaptureFileUseCase>()
        coEvery { writeCaptureFile(any(), any(), any()) } returns Result.failure(IOException("write denied"))

        val dispatcher = UnconfinedTestDispatcher(testScheduler)
        val manager = ToolTextExportManager(
            context = application,
            writeCaptureFile = writeCaptureFile,
            appScope = CoroutineScope(dispatcher + SupervisorJob()),
            ioDispatcher = dispatcher,
        )

        manager.export("Stopwatch result", "stopwatch", R.string.stopwatch_result_save_failed).join()

        assertEquals(
            application.getString(R.string.stopwatch_result_save_failed),
            ShadowToast.getTextOfLatestToast(),
        )
    }
}
