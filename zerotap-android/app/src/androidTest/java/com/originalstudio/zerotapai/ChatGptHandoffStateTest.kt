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
    fun submissionRequiresComposerToClearOrGeneratingStateToAppear() {
        assertFalse(chatGptSubmissionConfirmed(true, "read city_map.tscn", generating = false))
        assertFalse(chatGptSubmissionConfirmed(false, "", generating = false))
        assertTrue(chatGptSubmissionConfirmed(true, "", generating = false))
        assertTrue(chatGptSubmissionConfirmed(false, "draft still visible", generating = true))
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
    fun replyExtractionDoesNotAcceptAReplyWhenPromptBoundaryIsMissing() {
        assertTrue(
            extractFreshChatGptReplyLines(
                listOf("An old answer", "---REPORT---", "Stale content", "---ENDREPORT---"),
                "A completely different current prompt"
            ).isEmpty()
        )
    }
}
