package com.originalstudio.zerotapai

import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class GodotProjectProtocolTest {
    @Test
    fun basicPhoneCommandsDoNotOpenChatGptEvenWhenGemmaIsLoaded() {
        assertFalse(shouldUseGptGodotHandoff("open Godot"))
        assertFalse(shouldUseGptGodotHandoff("open Godot 4.8"))
        assertFalse(shouldUseGptGodotHandoff("read screen"))
        assertFalse(shouldUseGptGodotHandoff("tap Settings"))
        assertTrue(shouldUseGptGodotHandoff("make the city bigger"))
        assertTrue(shouldUseGptGodotHandoff("add more buildings and improve lighting"))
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

}
