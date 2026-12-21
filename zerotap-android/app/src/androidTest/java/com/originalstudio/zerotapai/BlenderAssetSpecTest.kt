package com.originalstudio.zerotapai

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import androidx.test.ext.junit.runners.AndroidJUnit4
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class BlenderAssetSpecTest {
    @Test
    fun screenshotGuidanceRequiresActualAttachmentAndForbidsPretendVisualReview() {
        val guidance = blenderScreenshotAttachmentGuidance()
        assertTrue(guidance.contains("check whether an image attachment is actually visible"))
        assertTrue(guidance.contains("inspect the actual pixels"))
        assertTrue(guidance.contains("explicitly state that pixel-level visual review is unavailable"))
        assertTrue(guidance.contains("Never claim visual success without seeing the image"))
        assertTrue(guidance.contains("OCR_ONLY and TEXT_ONLY observations are text evidence"))
    }

    @Test
    fun acceptsLegacyDataOnlySpecification() {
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
    fun acceptsGeneralVillainCharacterBlueprint() {
        val reply = """
            ---BLENDER_SPEC---
            {
              "asset_type":"character",
              "detail":"high",
              "name":"The Warden",
              "description":"An original armoured supervillain.",
              "materials":[
                {"name":"armor","base_color":[0.035,0.045,0.06],"metallic":0.75,"roughness":0.28,"emission_strength":0},
                {"name":"eyes","base_color":[0.8,0.015,0.02],"metallic":0.1,"roughness":0.2,"emission_strength":5}
              ],
              "objects":[
                {"name":"Torso","primitive":"uv_sphere","location":[0,0,1.15],"dimensions":[0.58,0.34,0.72],"rotation":[0,0,0],"material":"armor","bevel":0,"smooth":true},
                {"name":"Helmet","primitive":"ico_sphere","location":[0,0,1.9],"dimensions":[0.3,0.28,0.34],"rotation":[0,0,0],"material":"armor","bevel":0,"smooth":false},
                {"name":"Eye glow","primitive":"uv_sphere","location":[0,-0.17,1.92],"dimensions":[0.12,0.035,0.045],"rotation":[0,0,0],"material":"eyes","bevel":0,"smooth":true}
              ]
            }
            ---END_BLENDER_SPEC---
        """.trimIndent()
        val spec = BlenderAssetSpec.parseReply(reply)
        assertNotNull(spec)
        assertEquals("character", spec?.assetType)
        assertEquals(3, spec?.toJson()?.getJSONArray("objects")?.length())
        assertEquals(2, spec?.toJson()?.getJSONArray("materials")?.length())
    }

    @Test
    fun acceptsStaticVfxBlueprintWithCurvedEnergyTrail() {
        val reply = """
            ---BLENDER_SPEC---
            {
              "asset_type":"vfx",
              "detail":"high",
              "name":"Impact Ring",
              "description":"A frozen energy impact effect.",
              "materials":[
                {"name":"energy","base_color":[0.02,0.5,1.0],"metallic":0.1,"roughness":0.2,"emission_strength":8}
              ],
              "objects":[
                {"name":"Shockwave","primitive":"torus","location":[0,0,0],"dimensions":[3,3,0.12],"rotation":[0,0,0],"material":"energy","bevel":0.02,"smooth":true},
                {"name":"Energy trail","primitive":"curve","location":[0,0,0],"dimensions":[1,1,1],"rotation":[0,0,0],"material":"energy","bevel":0.035,"smooth":true,"points":[[-1,0,0],[0,0.2,0.5],[1,0,0.8]]}
              ]
            }
            ---END_BLENDER_SPEC---
        """.trimIndent()
        val spec = BlenderAssetSpec.parseReply(reply)
        assertNotNull(spec)
        assertEquals("vfx", spec?.assetType)
        assertEquals("curve", spec?.toJson()?.getJSONArray("objects")?.getJSONObject(1)?.getString("primitive"))
    }


    @Test
    fun referenceImageBoundsPassProducesACompressedJpeg() {
        val source = Bitmap.createBitmap(96, 64, Bitmap.Config.ARGB_8888)
        val originalBytes = try {
            source.eraseColor(android.graphics.Color.rgb(35, 110, 190))
            ByteArrayOutputStream().use { output ->
                assertTrue(source.compress(Bitmap.CompressFormat.JPEG, 92, output))
                output.toByteArray()
            }
        } finally {
            source.recycle()
        }

        val prepared = BlenderAssetStudioActivityV3.BlenderReferenceImageCodec.prepare {
            ByteArrayInputStream(originalBytes)
        }
        assertTrue(prepared.isNotEmpty())
        assertTrue(prepared.size <= 6 * 1024 * 1024)
        val decoded = BitmapFactory.decodeByteArray(prepared, 0, prepared.size)
        assertNotNull(decoded)
        decoded?.recycle()
    }

    @Test
    fun rejectsUnsafeGeometryNamesCountsAndBounds() {
        val invalid = """
            ---BLENDER_SPEC---
            {
              "asset_type":"character",
              "detail":"high",
              "name":"Unsafe",
              "description":"Invalid part bounds.",
              "materials":[{"name":"armor","base_color":[0.1,0.1,0.1],"metallic":0.2,"roughness":0.4,"emission_strength":0}],
              "objects":[{"name":"Torso","primitive":"execute_python","location":[0,0,0],"dimensions":[1,1,1],"rotation":[0,0,0],"material":"armor","bevel":0,"smooth":true}]
            }
            ---END_BLENDER_SPEC---
        """.trimIndent()
        assertNull(BlenderAssetSpec.parseReply(invalid))
        assertNull(BlenderAssetSpec.parseReply("{\"asset_type\":\"rooftop_unit\"}"))
    }
}
