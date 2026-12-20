package com.originalstudio.zerotapai

import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class ChatGptHandoffStateTest {
    @Test
    fun submissionRequiresComposerToClearOrGeneratingStateWithoutVisibleDraft() {
        assertFalse(chatGptSubmissionConfirmed(true, "read city_map.tscn", generating = false))
        assertFalse(chatGptSubmissionConfirmed(false, "", generating = false))
        assertTrue(chatGptSubmissionConfirmed(true, "", generating = false))
        assertTrue(chatGptSubmissionConfirmed(false, "", generating = true))
        assertFalse(
            "A visible draft must not be accepted as sent, even if a generation label is present",
            chatGptSubmissionConfirmed(true, "draft still visible", generating = true)
        )
    }

    @Test
    fun retryIsAllowedOnlyWhenTheCompleteOriginalPromptRemainsInComposer() {
        val prompt = "Read scenes/city_map.tscn and project.godot"
        assertTrue(chatGptComposerStillContainsPrompt(prompt, prompt))
        assertTrue(
            chatGptComposerStillContainsPrompt(
                "Read scenes/ city_map.tscn and project.godot",
                prompt
            )
        )
        assertFalse(chatGptComposerStillContainsPrompt("A different draft", prompt))
        assertFalse(chatGptComposerStillContainsPrompt("", prompt))
        assertFalse(chatGptComposerStillContainsPrompt("some text", ""))
    }

    @Test
    fun replyExtractionStartsAfterTheCurrentPromptBoundary() {
        val prompt = "Read scenes/city_map.tscn and project.godot"
        val lines = listOf(
            "Older assistant message",
            prompt,
            "---REPORT---",
            "Both requested files were inspected.",
            "---ENDREPORT---"
        )
        assertEquals(
            listOf("---REPORT---", "Both requested files were inspected.", "---ENDREPORT---"),
            extractFreshChatGptReplyLines(lines, prompt)
        )
    }

    @Test
    fun exactPlainTextHandoffTestReplyCanCompleteWithoutGodotActionBlocks() {
        val task = """
            ZERO TAP FRESH HANDOFF TEST

            Reply with exactly:

            ZEROTAP_FRESH_TEST: PASS
            RESPONSE_CAPTURE: COMPLETE
            TASK_STATUS: COMPLETE

            Do not modify any project files.
        """.trimIndent()
        val reply = "ZEROTAP_FRESH_TEST: PASS\nRESPONSE_CAPTURE: COMPLETE\nTASK_STATUS: COMPLETE"
        assertTrue(isExactZeroTapHandoffTestResponse(task, reply))
        assertFalse(isExactZeroTapHandoffTestResponse(task, reply + "\nExtra text"))
        assertFalse(isExactZeroTapHandoffTestResponse(task, reply.replace("PASS", "FAIL")))
        assertFalse(isExactZeroTapHandoffTestResponse("ordinary Godot task", reply))
    }

    @Test
    fun replyExtractionDoesNotAcceptAReplyWhenPromptBoundaryIsMissing() {
        assertTrue(
            extractFreshChatGptReplyLines(
                listOf("An old answer", "---REPORT---", "Stale content", "---ENDREPORT---"),
                "A completely different current prompt"
            ).isEmpty()
        )
    }
}
