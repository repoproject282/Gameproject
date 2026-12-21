package com.originalstudio.zerotapai

import org.json.JSONArray
import org.json.JSONObject

/**
 * Validated, data-only Blender build plan. GPT never supplies executable code:
 * every geometry operation is selected from this bounded primitive vocabulary.
 */
internal data class BlenderAssetSpec(
    val assetType: String,
    val detail: String,
    val name: String,
    val description: String,
    private val materials: JSONArray? = null,
    private val objects: JSONArray? = null
) {
    val slug: String
        get() = name.lowercase().replace(Regex("[^a-z0-9_-]+"), "_")
            .trim('_').take(56).ifBlank { "zerotap_asset" }

    fun toJson(): JSONObject {
        val result = JSONObject()
            .put("asset_type", assetType)
            .put("detail", detail)
            .put("name", name)
            .put("description", description)
        materials?.let { result.put("materials", it) }
        objects?.let { result.put("objects", it) }
        return result
    }

    companion object {
        private val legacyTypes = setOf(
            "city_building", "rooftop_unit", "streetlamp", "sci_fi_terminal", "armor_piece"
        )
        private val blueprintTypes = setOf(
            "character", "creature", "prop", "environment", "vfx", "modular_scene"
        )
        private val allowedPrimitives = setOf(
            "cube", "uv_sphere", "ico_sphere", "cylinder", "cone", "torus", "plane", "curve"
        )
        private val safeName = Regex("[A-Za-z0-9][A-Za-z0-9 _-]{0,63}")
        private val safeMaterialName = Regex("[A-Za-z][A-Za-z0-9_]{0,39}")

        fun parseReply(reply: String): BlenderAssetSpec? {
            val start = reply.indexOf("---BLENDER_SPEC---")
            val end = reply.indexOf("---END_BLENDER_SPEC---", startIndex = (start + 1).coerceAtLeast(0))
            if (start < 0 || end <= start) return null
            return try {
                val json = JSONObject(reply.substring(start + "---BLENDER_SPEC---".length, end).trim())
                val type = json.optString("asset_type").trim().lowercase()
                val detail = json.optString("detail", "high").trim().lowercase()
                val name = json.optString("name").trim().take(80)
                val description = json.optString("description").trim().take(500)
                if (type !in legacyTypes && type !in blueprintTypes) return null
                if (detail !in setOf("standard", "high") || name.isBlank() || description.isBlank()) return null

                val rawMaterials = json.optJSONArray("materials")
                val rawObjects = json.optJSONArray("objects")
                val requiresBlueprint = type in blueprintTypes
                if (requiresBlueprint && (rawMaterials == null || rawObjects == null)) return null
                if ((rawMaterials == null) != (rawObjects == null)) return null

                if (rawMaterials == null || rawObjects == null) {
                    BlenderAssetSpec(type, detail, name, description)
                } else {
                    val safeMaterials = validateMaterials(rawMaterials) ?: return null
                    val materialNames = (0 until safeMaterials.length())
                        .mapNotNull { safeMaterials.optJSONObject(it)?.optString("name") }
                        .toSet()
                    val safeObjects = validateObjects(rawObjects, materialNames) ?: return null
                    BlenderAssetSpec(type, detail, name, description, safeMaterials, safeObjects)
                }
            } catch (_: Exception) {
                null
            }
        }

        private fun validateMaterials(raw: JSONArray): JSONArray? {
            if (raw.length() !in 1..24) return null
            val safe = JSONArray()
            val names = HashSet<String>()
            for (index in 0 until raw.length()) {
                val item = raw.optJSONObject(index) ?: return null
                val name = item.optString("name").trim()
                if (!safeMaterialName.matches(name) || !names.add(name)) return null
                val colour = vector(item.optJSONArray("base_color"), 0.0, 1.0) ?: return null
                val metallic = boundedNumber(item, "metallic", 0.0, 1.0) ?: return null
                val roughness = boundedNumber(item, "roughness", 0.04, 1.0) ?: return null
                val emission = boundedNumber(item, "emission_strength", 0.0, 12.0) ?: return null
                safe.put(JSONObject()
                    .put("name", name)
                    .put("base_color", colour)
                    .put("metallic", metallic)
                    .put("roughness", roughness)
                    .put("emission_strength", emission))
            }
            return safe
        }

        private fun validateObjects(raw: JSONArray, materialNames: Set<String>): JSONArray? {
            if (raw.length() !in 1..100) return null
            val safe = JSONArray()
            for (index in 0 until raw.length()) {
                val item = raw.optJSONObject(index) ?: return null
                val name = item.optString("name").trim().take(64)
                val primitive = item.optString("primitive").trim().lowercase()
                val material = item.optString("material").trim()
                if (!safeName.matches(name) || primitive !in allowedPrimitives || material !in materialNames) return null

                val location = vector(item.optJSONArray("location"), -50.0, 50.0) ?: return null
                val dimensions = vector(item.optJSONArray("dimensions"), 0.01, 30.0) ?: return null
                val rotation = vector(item.optJSONArray("rotation"), -6.2832, 6.2832) ?: return null
                val bevel = boundedNumber(item, "bevel", 0.0, 0.4) ?: return null
                val smooth = item.optBoolean("smooth", false)

                val output = JSONObject()
                    .put("name", name)
                    .put("primitive", primitive)
                    .put("location", location)
                    .put("dimensions", dimensions)
                    .put("rotation", rotation)
                    .put("material", material)
                    .put("bevel", bevel)
                    .put("smooth", smooth)

                if (primitive == "curve") {
                    val rawPoints = item.optJSONArray("points") ?: return null
                    if (rawPoints.length() !in 2..16) return null
                    val points = JSONArray()
                    for (pointIndex in 0 until rawPoints.length()) {
                        val point = vector(rawPoints.optJSONArray(pointIndex), -50.0, 50.0) ?: return null
                        points.put(point)
                    }
                    output.put("points", points)
                }
                safe.put(output)
            }
            return safe
        }

        private fun vector(raw: JSONArray?, minimum: Double, maximum: Double): JSONArray? {
            if (raw == null || raw.length() != 3) return null
            val safe = JSONArray()
            for (index in 0..2) {
                val value = raw.optDouble(index, Double.NaN)
                if (!value.isFinite() || value < minimum || value > maximum) return null
                safe.put(value)
            }
            return safe
        }

        private fun boundedNumber(
            item: JSONObject,
            key: String,
            minimum: Double,
            maximum: Double
        ): Double? {
            val value = item.optDouble(key, Double.NaN)
            return value.takeIf { it.isFinite() && it >= minimum && it <= maximum }
        }
    }
}
