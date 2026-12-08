package com.sza.tourist.data.capture

import android.content.ContentResolver
import android.content.Context
import android.net.Uri
import androidx.documentfile.provider.DocumentFile
import com.sza.tourist.data.transfer.FileExistsException
import com.sza.tourist.data.transfer.local.LocalDestinationCategory
import com.sza.tourist.data.transfer.local.LocalDestinationClassifier
import com.sza.tourist.data.transfer.local.LocalDestinationWriter
import com.sza.tourist.data.transfer.local.LocalSink
import com.sza.tourist.data.transfer.local.MediaStoreLocalDestinationWriter
import com.sza.tourist.utils.SafHelper
import io.mockk.every
import io.mockk.mockk
import io.mockk.mockkObject
import io.mockk.unmockkObject
import io.mockk.verify
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.async
import kotlinx.coroutines.test.runTest
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.io.OutputStream
import java.util.concurrent.atomic.AtomicInteger

class LocalCaptureDestinationWriterTest {

    @get:Rule
    val tempFolder = TemporaryFolder()

    private val writer = LocalCaptureDestinationWriter(
        mockk<Context>(relaxed = true),
        LocalDestinationClassifier(),
        mockk<LocalDestinationWriter>(relaxed = true),
    )

    @Test
    fun `filesystem path does not select SAF`() {
        assertFalse(writer.isSafDestination("/storage/emulated/0/Movies"))
    }

    @Test
    fun `canonical content URI selects SAF`() {
        assertTrue(writer.isSafDestination("content://provider/tree/primary%3AMovies"))
    }

    @Test
    fun `malformed content URI normalizes before SAF access`() {
        assertEquals(
            "content://provider/tree/primary%3AMovies",
            writer.normalizeSafDestination("content:/provider/tree/primary%3AMovies"),
        )
    }

    @Test
    fun `file path collision gets the contract ordinal instead of overwriting`() = runTest {
        val dir = tempFolder.newFolder("dest")
        File(dir, "photo_260821_123456.jpg").writeText("existing")
        val recording = RecordingWriter()
        val collisionWriter = LocalCaptureDestinationWriter(
            mockk<Context>(relaxed = true),
            PlainPathClassifier(),
            recording,
        )

        val saved = collisionWriter.writeCapture(
            tempFolder.newFile("temp.jpg"),
            dir.absolutePath,
            "photo_260821_123456.jpg",
        ).getOrThrow()

        assertEquals("photo_260821_123456 (2).jpg", saved.displayName)
        assertEquals(File(dir, "photo_260821_123456 (2).jpg").absolutePath, recording.openedPath)
    }

    @Test
    fun `existing file stays byte-identical and the capture takes ordinal 2`() = runTest {
        val dir = tempFolder.newFolder("keep")
        val existing = File(dir, BASE_NAME).apply { writeText("existing", Charsets.UTF_8) }

        val saved = fileSystemWriter(MediaStoreLocalDestinationWriter(mockk<Context>(relaxed = true)))
            .writeCapture(stagedWith("new text"), dir.absolutePath, BASE_NAME)
            .getOrThrow()

        assertEquals(SECOND_NAME, saved.displayName)
        assertEquals("existing", existing.readText(Charsets.UTF_8))
        assertEquals("new text", File(dir, SECOND_NAME).readText(Charsets.UTF_8))
    }

    @Test
    fun `two same-second captures keep their own bytes under the base name and ordinal 2`() = runTest {
        val dir = tempFolder.newFolder("pair")
        val pairWriter = fileSystemWriter(BothOpensGate(MediaStoreLocalDestinationWriter(mockk<Context>(relaxed = true))))

        val first = async { pairWriter.writeCapture(stagedWith("first payload"), dir.absolutePath, BASE_NAME) }
        val second = async { pairWriter.writeCapture(stagedWith("second payload"), dir.absolutePath, BASE_NAME) }
        val firstSaved = first.await().getOrThrow()
        val secondSaved = second.await().getOrThrow()

        assertEquals(setOf(BASE_NAME, SECOND_NAME), setOf(firstSaved.displayName, secondSaved.displayName))
        assertEquals("first payload", File(dir, firstSaved.displayName).readText(Charsets.UTF_8))
        assertEquals("second payload", File(dir, secondSaved.displayName).readText(Charsets.UTF_8))
    }

    @Test
    fun `a name the storage layer refuses moves the capture to the next ordinal`() = runTest {
        val dir = tempFolder.newFolder("hidden")
        val recording = RecordingWriter(refusedNames = setOf(BASE_NAME))

        val saved = fileSystemWriter(recording)
            .writeCapture(stagedWith("text"), dir.absolutePath, BASE_NAME)
            .getOrThrow()

        assertEquals(SECOND_NAME, saved.displayName)
        assertEquals(
            listOf(File(dir, BASE_NAME).absolutePath, File(dir, SECOND_NAME).absolutePath),
            recording.openedPaths,
        )
        assertTrue("a capture must never ask to overwrite", recording.overwriteFlags.none { it })
    }

    @Test
    fun `a failed commit is reported as a failure`() = runTest {
        val dir = tempFolder.newFolder("commit")

        val result = fileSystemWriter(RecordingWriter(commitFails = true))
            .writeCapture(stagedWith("text"), dir.absolutePath, BASE_NAME)

        assertTrue(result.isFailure)
    }

    @After
    fun releaseSafHelper() {
        unmockkObject(SafHelper)
    }

    @Test
    fun `SAF collision probes one tree listing and takes the contract ordinal`() = runTest {
        val root = safRootWith("clip.mp4", "clip (2).mp4")
        val document = mockk<DocumentFile> { every { uri } returns mockk<Uri>() }
        stubSafHelper(root, document)
        val resolver = mockk<ContentResolver> {
            every { openOutputStream(any(), "w") } returns ByteArrayOutputStream()
        }

        val saved = safWriter(resolver).writeCapture(tempFolder.newFile("temp.mp4"), SAF_TREE, "clip.mp4")
            .getOrThrow()

        assertEquals("clip (3).mp4", saved.displayName)
        verify(exactly = 1) { root.listFiles() }
        verify(exactly = 0) { root.findFile(any()) }
    }

    @Test
    fun `SAF copy failure deletes the created document`() = runTest {
        val document = mockk<DocumentFile> {
            every { uri } returns mockk<Uri>()
            every { delete() } returns true
        }
        stubSafHelper(safRootWith(), document)
        val resolver = mockk<ContentResolver> { every { openOutputStream(any(), "w") } returns null }

        val result = safWriter(resolver).writeCapture(tempFolder.newFile("temp.mp4"), SAF_TREE, "clip.mp4")

        assertTrue(result.isFailure)
        verify(exactly = 1) { document.delete() }
    }

    private fun safRootWith(vararg names: String): DocumentFile {
        val children = names.map { childName -> mockk<DocumentFile> { every { name } returns childName } }
        return mockk(relaxed = true) { every { listFiles() } returns children.toTypedArray() }
    }

    private fun stubSafHelper(root: DocumentFile, document: DocumentFile) {
        mockkObject(SafHelper)
        // The default mimeType argument reads MimeTypeMap, which a plain JVM test lacks.
        every { SafHelper.guessMimeType(any()) } returns "video/mp4"
        every { SafHelper.getTreeRoot(any(), any()) } returns root
        every { SafHelper.getOrCreateWritableChildFile(any(), any(), any(), any(), any()) } returns document
    }

    private fun safWriter(resolver: ContentResolver) = LocalCaptureDestinationWriter(
        mockk<Context> { every { contentResolver } returns resolver },
        LocalDestinationClassifier(),
        mockk<LocalDestinationWriter>(relaxed = true),
    )

    // The real classifier resolves MIME types through MimeTypeMap, which a plain JVM test lacks.
    private class PlainPathClassifier : LocalDestinationClassifier() {
        override fun classify(absolutePath: String): LocalDestinationCategory =
            LocalDestinationCategory.NonPublic(absolutePath, File(absolutePath).name, "image/jpeg")
    }

    private fun fileSystemWriter(destinationWriter: LocalDestinationWriter) = LocalCaptureDestinationWriter(
        mockk<Context>(relaxed = true),
        PlainPathClassifier(),
        destinationWriter,
    )

    private fun stagedWith(text: String): File =
        tempFolder.newFile().apply { writeText(text, Charsets.UTF_8) }

    private class RecordingWriter(
        private val refusedNames: Set<String> = emptySet(),
        private val commitFails: Boolean = false,
    ) : LocalDestinationWriter {
        val openedPaths = mutableListOf<String>()
        val overwriteFlags = mutableListOf<Boolean>()
        val openedPath: String? get() = openedPaths.lastOrNull()

        override suspend fun open(destination: LocalDestinationCategory, overwrite: Boolean): Result<LocalSink> {
            val path = (destination as LocalDestinationCategory.NonPublic).absolutePath
            openedPaths += path
            overwriteFlags += overwrite
            if (destination.displayName in refusedNames) {
                return Result.failure(FileExistsException(destination.displayName, path))
            }
            return Result.success(object : LocalSink {
                override val outputStream: OutputStream = ByteArrayOutputStream()
                override suspend fun commit(): Result<String> =
                    if (commitFails) Result.failure(IOException("close failed")) else Result.success(path)
                override suspend fun abort() = Unit
            })
        }
    }

    /**
     * Holds the first open until the second capture opens too, so both have chosen their names before
     * either creates a file - the window in which a listing alone cannot tell them apart.
     */
    private class BothOpensGate(private val delegate: LocalDestinationWriter) : LocalDestinationWriter {
        private val opens = AtomicInteger()
        private val secondOpened = CompletableDeferred<Unit>()

        override suspend fun open(destination: LocalDestinationCategory, overwrite: Boolean): Result<LocalSink> {
            when (opens.incrementAndGet()) {
                1 -> secondOpened.await()
                2 -> secondOpened.complete(Unit)
            }
            return delegate.open(destination, overwrite)
        }
    }

    private companion object {
        const val SAF_TREE = "content://provider/tree/primary%3AMovies"
        const val BASE_NAME = "text_261203_120000_calculator.txt"
        const val SECOND_NAME = "text_261203_120000_calculator (2).txt"
    }
}
