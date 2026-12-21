package com.originalstudio.zerotapai

import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import android.net.Uri
import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class GodotProjectProtocolTest {
    @Test
    fun transactionalWriterRejectsDestructiveActionsBeforeAccessingProjectTree() {
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        val backupRoot = File(context.cacheDir, "zerotap-test-backups")
        val thrown = runCatching {
            GodotProjectWriter.writeReplyWithBackup(
                context,
                Uri.EMPTY,
                "---DELETE: StarterCity/scripts/old.gd---",
                backupRoot
            )
        }.exceptionOrNull()
        assertTrue(thrown is IllegalArgumentException)
        assertTrue(thrown?.message.orEmpty().contains("Only approved FILE blocks"))
    }

    @Test
    fun transactionalWriterRejectsDuplicateFileTargetsBeforeWriting() {
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        val backupRoot = File(context.cacheDir, "zerotap-test-backups")
        val reply = """
            ---FILE: StarterCity/scripts/same.gd---
            extends Node
            ---ENDFILE---
            ---FILE: StarterCity/scripts/same.gd---
            extends Node3D
            ---ENDFILE---
        """.trimIndent()
        val thrown = runCatching {
            GodotProjectWriter.writeReplyWithBackup(context, Uri.EMPTY, reply, backupRoot)
        }.exceptionOrNull()
        assertTrue(thrown is IllegalArgumentException)
        assertTrue(thrown?.message.orEmpty().contains("duplicate target paths"))
    }

    @Test
    fun everyNonEmptyPhoneCommandRequiresGptFirstEvenWhenGemmaIsLoaded() {
        listOf(
            "open Godot",
            "open Godot 4.8",
            "read screen",
            "tap Settings",
            "make the city bigger",
            "add more buildings and improve lighting"
        ).forEach { command ->
            assertTrue("Every non-empty command must reach GPT first: $command", shouldUseGptGodotHandoff(command))
        }
        assertFalse(shouldUseGptGodotHandoff("   "))
    }

    @Test
    fun appLaunchCommandExtractionIsCaseInsensitiveAndKeepsTarget() {
        assertEquals("godot", extractAppLabelFromCommand("Open godot"))
        assertEquals("Godot 4.8", extractAppLabelFromCommand("OPEN Godot 4.8"))
        assertEquals("Godot", extractAppLabelFromCommand("switch to Godot"))
        assertEquals("ChatGPT", extractAppLabelFromCommand("Switch To ChatGPT"))
        assertEquals(null, extractAppLabelFromCommand("open"))
        assertEquals(null, extractAppLabelFromCommand("read screen"))
    }

    @Test
    fun parserFindsReadMarkersInsideChatGptPresentationWrappers() {
        val reply = """
            CHATGPT_FULL_REPLY_CAPTURED: ZeroTap captured the complete reply.
            ```text
            > **---READ: scenes/city_map.tscn---**
            ```
        """.trimIndent()

        assertEquals(
            listOf(GodotProjectWriter.Action.Read("scenes/city_map.tscn")),
            GodotProjectWriter.parseActions(reply)
        )
    }

    @Test
    fun parserPreservesCompleteFileContentsInsideChatGptCodeAndWritingBlocks() {
        val expected = """extends Node3D

func _ready():
    print("Generated city ready")"""
        val reply = """
            <WritingBlock id="12345" variant="document">
            ```gdscript
            **---FILE: scripts/city_builder.gd---**
            extends Node3D

            func _ready():
                print("Generated city ready")
            > ---ENDFILE---
            ```
            </WritingBlock>
        """.trimIndent()

        val actions = GodotProjectWriter.parseActions(reply)
        assertEquals(1, actions.size)
        assertTrue(actions.single() is GodotProjectWriter.Action.Write)
        val write = actions.single() as GodotProjectWriter.Action.Write
        assertEquals("scripts/city_builder.gd", write.path)
        assertEquals(expected, write.contents)
    }

    @Test
    fun incompleteFileBlocksAreNeverParsedAsExecutableWrites() {
        val reply = """
            ---FILE: scripts/unfinished.gd---
            extends Node
            func _ready():
                pass
        """.trimIndent()
        assertTrue(GodotProjectWriter.containsActionBlocks(reply))
        assertTrue(GodotProjectWriter.parseActions(reply).isEmpty())
    }
    @Test
    fun parserRecognizesReportOnlyRepliesWithoutFileActions() {
        val reply = """
            ---REPORT---
            Scene: CityMap
            Buildings: 6
            Files modified: None.
            ---ENDREPORT---
        """.trimIndent()
        assertEquals(
            listOf(GodotProjectWriter.Action.Report("Scene: CityMap\nBuildings: 6\nFiles modified: None.")),
            GodotProjectWriter.parseActions(reply)
        )
        assertTrue(GodotProjectWriter.containsActionBlocks(reply))
    }

    @Test
    fun incompleteReportIsNotAcceptedAsACompleteReport() {
        val reply = """
            ---REPORT---
            Scene: CityMap
        """.trimIndent()
        assertTrue(GodotProjectWriter.containsActionBlocks(reply))
        assertTrue(GodotProjectWriter.parseActions(reply).isEmpty())
    }

    @Test
    fun incompleteFileBlockIsDetectedEvenWhenAnotherFileBlockIsComplete() {
        val reply = """
            ---FILE: scripts/first.gd---
            extends Node
            ---ENDFILE---
            ---FILE: scripts/second.gd---
            extends Node
        """.trimIndent()
        assertTrue(GodotProjectWriter.hasIncompleteFileBlock(reply))
    }


    @Test
    fun explicitAppLaunchReportRequiresMatchingFreshForegroundPackage() {
        assertTrue(
            isExplicitAppLaunchReportVerified(
                "Open Calculator",
                "com.sec.android.app.popupcalculator",
                "com.sec.android.app.popupcalculator"
            )
        )
        assertTrue(
            isExplicitAppLaunchReportVerified(
                "Switch to ChatGPT",
                "com.openai.chatgpt",
                "com.openai.chatgpt"
            )
        )
        assertFalse(
            isExplicitAppLaunchReportVerified(
                "Open Calculator",
                "com.sec.android.app.popupcalculator",
                "com.openai.chatgpt"
            )
        )
        assertFalse(
            isExplicitAppLaunchReportVerified(
                "Open Calculator",
                null,
                "com.sec.android.app.popupcalculator"
            )
        )
        assertFalse(
            isExplicitAppLaunchReportVerified(
                "Open Calculator",
                "com.sec.android.app.popupcalculator",
                null
            )
        )
        assertTrue(isExplicitAppLaunchReportVerified("read screen", null, null))
    }

}
