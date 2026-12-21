package com.originalstudio.zerotapai

import org.json.JSONObject

internal data class BlenderAssetSpec(
    val assetType: String,
    val detail: String,
    val name: String,
    val description: String
) {
    val slug: String
        get() = name.lowercase().replace(Regex("[^a-z0-9_-]+"), "_")
            .trim('_').take(56).ifBlank { "zerotap_asset" }

    fun toJson(): JSONObject = JSONObject()
        .put("asset_type", assetType)
        .put("detail", detail)
        .put("name", name)
        .put("description", description)

    companion object {
        private val allowedTypes = setOf(
            "city_building", "rooftop_unit", "streetlamp", "sci_fi_terminal", "armor_piece"
        )

        fun parseReply(reply: String): BlenderAssetSpec? {
            val start = reply.indexOf("---BLENDER_SPEC---")
            val end = reply.indexOf("---END_BLENDER_SPEC---", startIndex = (start + 1).coerceAtLeast(0))
            if (start < 0 || end <= start) return null
            val raw = reply.substring(start + "---BLENDER_SPEC---".length, end).trim()
            return try {
                val json = JSONObject(raw)
                val type = json.optString("asset_type").trim().lowercase()
                val detail = json.optString("detail", "high").trim().lowercase()
                val name = json.optString("name").trim().take(80)
                val description = json.optString("description").trim().take(500)
                if (type !in allowedTypes || detail !in setOf("standard", "high") ||
                    name.isBlank() || description.isBlank()
                ) null else BlenderAssetSpec(type, detail, name, description)
            } catch (_: Exception) { null }
        }
    }
}
