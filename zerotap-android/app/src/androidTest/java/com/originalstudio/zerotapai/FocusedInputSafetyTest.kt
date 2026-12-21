package com.originalstudio.zerotapai

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import androidx.test.ext.junit.runners.AndroidJUnit4

@RunWith(AndroidJUnit4::class)
class FocusedInputSafetyTest {
    @Test
    fun textEntryRequiresCurrentVisibleEnabledEditableFocusAndBounds() {
        assertTrue(
            ZeroTapSafetyPolicy.isSafeFocusedEditableTarget(
                isEditable = true,
                isEnabled = true,
                isVisibleToUser = true,
                isFocused = true,
                hasUsableBounds = true
            )
        )
        val invalidTargets = listOf(
            listOf(false, true, true, true, true),
            listOf(true, false, true, true, true),
            listOf(true, true, false, true, true),
            listOf(true, true, true, false, true),
            listOf(true, true, true, true, false)
        )
        invalidTargets.forEach { values ->
            assertFalse(
                ZeroTapSafetyPolicy.isSafeFocusedEditableTarget(
                    isEditable = values[0],
                    isEnabled = values[1],
                    isVisibleToUser = values[2],
                    isFocused = values[3],
                    hasUsableBounds = values[4]
                )
            )
        }
    }
}
