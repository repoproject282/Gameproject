package com.originalstudio.zerotapai

import android.content.Context
import android.net.Uri
import androidx.documentfile.provider.DocumentFile
import java.util.Locale

internal data class GodotProjectWriteResult(
    val summary: String,
    val filesWritten: Int,
    val projects: List<String>
)

/**
 * Writes complete Godot source-file blocks into the user-authorized SAF tree.
 * All paths are validated before the first document is created or overwritten.
 */
internal object GodotProjectWriter {
    private data class FileBlock(val path: String, val contents: String)

    private val blockPattern = Regex(
        """(?ms)^---FILE:\s*(.*?)---\r?\n(.*?)\r?\n?---ENDFILE---\s*(?:\r?\n|$)"""
    )

    fun containsFileBlocks(reply: String): Boolean =
        reply.contains("---FILE:", ignoreCase = false)

    fun writeReply(context: Context, treeUri: Uri, reply: String): GodotProjectWriteResult? {
        val blocks = parseBlocks(reply)
        if (blocks.isEmpty()) return null

        val validated = blocks.map { block ->
            val normalized = normalizeSafePath(block.path)
                ?: throw IllegalArgumentException("Rejected unsafe project path: ${block.path.take(120)}")
            block.copy(path = normalized)
        }
        val duplicatePaths = validated.groupBy { it.path.lowercase(Locale.ROOT) }
            .filterValues { it.size > 1 }.keys
        if (duplicatePaths.isNotEmpty()) {
            throw IllegalArgumentException("The reply contains duplicate file paths: ${duplicatePaths.joinToString()}")
        }

        val root = DocumentFile.fromTreeUri(context, treeUri)
            ?: throw IllegalStateException("The selected Godot project folder is no longer available.")
        if (!root.isDirectory || !root.canWrite()) {
            throw IllegalStateException("The selected Godot project folder is not writable.")
        }

        val projects = linkedSetOf<String>()
        var created = 0
        var overwritten = 0
        for (block in validated) {
            val segments = block.path.split("/")
            projects.add(segments.first())
            var directory = root
            for (segment in segments.dropLast(1)) {
                val existing = directory.findFile(segment)
                directory = when {
                    existing == null -> directory.createDirectory(segment)
                        ?: throw IllegalStateException("Could not create folder: $segment")
                    existing.isDirectory -> existing
                    else -> throw IllegalStateException("A file already occupies folder path: $segment")
                }
            }

            val fileName = segments.last()
            val existing = directory.findFile(fileName)
            val target = when {
                existing == null -> {
                    created++
                    directory.createFile("text/plain", fileName)
                        ?: throw IllegalStateException("Could not create file: $fileName")
                }
                existing.isDirectory -> throw IllegalStateException("A folder already occupies file path: ${block.path}")
                else -> {
                    overwritten++
                    existing
                }
            }
            context.contentResolver.openOutputStream(target.uri, "wt")?.bufferedWriter(Charsets.UTF_8)?.use {
                it.write(block.contents)
            } ?: throw IllegalStateException("Could not open ${block.path} for writing.")
        }

        val projectName = projects.singleOrNull()
        val action = if (created > 0 && overwritten == 0) "Created"
            else if (created == 0 && overwritten > 0) "Updated"
            else "Wrote"
        val subject = projectName ?: projects.joinToString(", ")
        val summary = "$action $subject (${validated.size} files)"
        return GodotProjectWriteResult(summary, validated.size, projects.toList())
    }

    internal fun parseBlocks(reply: String): List<FileBlock> =
        blockPattern.findAll(reply).map { match ->
            FileBlock(match.groupValues[1].trim(), match.groupValues[2])
        }.toList()

    internal fun normalizeSafePath(rawPath: String): String? {
        val path = rawPath.trim().replace('\\\\', '/')
        if (path.isBlank() || path.startsWith("/") || path.startsWith("\\\\")) return null
        val segments = path.split("/")
        if (segments.size < 2 || segments.any {
                it.isBlank() || it == "." || it == ".." || it.contains(':') ||
                    it.any { char -> char.code < 32 }
            }) return null
        return segments.joinToString("/")
    }
}
