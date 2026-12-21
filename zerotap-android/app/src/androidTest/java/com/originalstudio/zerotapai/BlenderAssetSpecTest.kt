package com.originalstudio.zerotapai

import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class BlenderAssetSpecTest {
    @Test
    fun acceptsOnlySupportedDataOnlySpecification() {
        val reply = """
            ---BLENDER_SPEC---
            {"asset_type":"rooftop_unit","detail":"high","name":"Fold Rooftop HVAC","description":"Graphite housing with ice-blue status lighting"}
            ---END_BLENDER_SPEC---
        """.trimIndent()
        val spec = BlenderAssetSpec.parseReply(reply)
        assertEquals("rooftop_unit", spec?.assetType)
        assertEquals("high", spec?.detail)
        assertEquals("fold_rooftop_hvac", spec?.slug)
    }

    @Test
    fun rejectsUnsupportedTemplateAndMissingMarkers() {
        val unsupported = """
            ---BLENDER_SPEC---
            {"asset_type":"run_arbitrary_python","detail":"high","name":"Unsafe","description":"No"}
            ---END_BLENDER_SPEC---
        """.trimIndent()
        assertNull(BlenderAssetSpec.parseReply(unsupported))
        assertNull(BlenderAssetSpec.parseReply("{\"asset_type\":\"rooftop_unit\"}"))
    }
}
