package com.originalstudio.zerotapai

import org.junit.Assert.assertEquals
import org.junit.Test

class VisibleControlSnapshotTest {
    @Test
    fun descriptionAndTapValidationUseOneCanonicalRowFormat() {
        assertEquals(
            "6. googleapp_facade_search_box bounds=45,477,1203,691 click=true scroll=false edit=false focused=false enabled=true",
            formatVisibleControlSnapshotRow(
                index = 6,
                label = "googleapp_facade_search_box",
                left = 45,
                top = 477,
                right = 1203,
                bottom = 691,
                clickable = true,
                scrollable = false,
                editable = false,
                focused = false,
                enabled = true
            )
        )
    }

    @Test
    fun snapshotFormatPreservesFocusedStateForEditableFields() {
        assertEquals(
            "4. editable field bounds=1091,410,1220,535 click=true scroll=false edit=true focused=true enabled=true",
            formatVisibleControlSnapshotRow(
                4, "editable field", 1091, 410, 1220, 535,
                true, false, true, true, true
            )
        )
    }
}
