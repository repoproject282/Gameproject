package com.originalstudio.zerotapai

import android.content.Context
import android.net.Uri
import androidx.documentfile.provider.DocumentFile
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.Locale
import org.json.JSONArray
import org.json.JSONObject

internal data class GodotProjectWriteResult(
    val summary: String,
    val filesWritten: Int,
    val projects: List<String>,
    val details: List<String> = emptyList()
)

/** Executes ordered, path-validated Godot file actions against the user-authorized SAF tree. */
internal object GodotProjectWriter {
    internal data class FileBlock(val path: String, val contents: String)
    internal sealed class Action {
        data class Write(val path: String, val contents: String) : Action()
        data class Rename(val path: String, val newName: String) : Action()
        data class Delete(val path: String) : Action()
        data class List(val path: String) : Action()
        data class Read(val path: String) : Action()
        data class Report(val contents: String) : Action()
    }

    private val fileStartPattern = Regex("""^---FILE:[ \t]*(.*?)---$""")
    private val reportStartPattern = Regex("""^---REPORT---$""")
    private val reportEndMarker = "---ENDREPORT---"
    private val actionLinePattern = Regex("""^---(RENAME|DELETE|LIST|READ):[ \t]*(.*?)---$""")

    /**
     * ChatGPT's accessibility tree can expose lightweight Markdown/quote wrappers
     * around a literal marker. Remove only those wrappers from marker lines; never
     * normalize or rewrite the source text between FILE and ENDFILE.
     */
    private fun normalizeActionMarkerLine(rawLine: String): String {
        var line = rawLine.trim()
        line = line.replace(
            Regex("""</?(?:escape|WritingBlock|CodeBlock)\b[^>]*>""", RegexOption.IGNORE_CASE),
            ""
        ).trim()
        if (line.startsWith(">")) line = line.removePrefix(">").trimStart()
        if (line.startsWith("- ---") || line.startsWith("* ---") || line.startsWith("• ---")) {
            line = line.substringAfter(' ').trimStart()
        }
        line = line.removePrefix("**").removeSuffix("**").trim()
        line = line.removePrefix("`").removeSuffix("`").trim()
        return line
    }

    fun containsFileBlocks(reply: String): Boolean = containsActionBlocks(reply)

    fun containsActionBlocks(reply: String): Boolean =
        reply.lineSequence().any { rawLine ->
            val marker = normalizeActionMarkerLine(rawLine)
            fileStartPattern.matches(marker) || reportStartPattern.matches(marker) || actionLinePattern.matches(marker)
        }

    fun writeReply(context: Context, treeUri: Uri, reply: String): GodotProjectWriteResult? {
        val actions = parseActions(reply)
        if (hasIncompleteFileBlock(reply)) {
            throw IllegalArgumentException("At least one FILE block is incomplete. No files were written.")
        }
        val writePaths = actions.filterIsInstance<Action.Write>().map { it.path.trim().replace('\\', '/').lowercase(Locale.ROOT) }
        if (writePaths.size != writePaths.distinct().size) {
            throw IllegalArgumentException("The reply contains duplicate FILE targets. No files were written.")
        }
        if (actions.isEmpty()) return null
        val root = DocumentFile.fromTreeUri(context, treeUri)
            ?: throw IllegalStateException("The selected Godot project folder is no longer available.")
        if (!root.isDirectory || !root.canWrite()) {
            throw IllegalStateException("The selected Godot project folder is not writable.")
        }

        val projects = linkedSetOf<String>()
        val errors = mutableListOf<String>()
        val details = mutableListOf<String>()
        var created = 0
        var overwritten = 0
        var renamed = 0
        var deleted = 0
        var listed = 0
        var filesWritten = 0

        for ((index, action) in actions.withIndex()) {
            try {
                when (action) {
                    is Action.Write -> {
                        val path = normalizeSafePath(action.path, allowProjectRoot = false)
                            ?: throw IllegalArgumentException("Rejected unsafe FILE path: ${action.path.take(120)}")
                        val segments = path.split("/")
                        projects.add(segments.first())
                        val parent = ensureParentFolders(root, segments.dropLast(1))
                        val fileName = segments.last()
                        val fileContents = if (fileName.equals("project.godot", ignoreCase = true)) {
                            ensureGodotFileLogging(action.contents)
                        } else action.contents
                        val existing = parent.findFile(fileName)
                        val target = if (existing != null) {
                            if (existing.isDirectory) throw IllegalStateException("A folder already occupies ${path}.")
                            overwritten++
                            existing
                        } else {
                            val made = parent.createFile("application/octet-stream", fileName)
                                ?: throw IllegalStateException("Could not create file: $fileName")
                            if (made.name != fileName && !made.renameTo(fileName)) {
                                throw IllegalStateException("Android changed the new filename to '${made.name}' and rename failed for '$fileName'.")
                            }
                            if (made.name != fileName) {
                                throw IllegalStateException("Android did not preserve the exact filename '$fileName' (actual: '${made.name}').")
                            }
                            created++
                            made
                        }
                        context.contentResolver.openOutputStream(target.uri, "wt")
                            ?.bufferedWriter(Charsets.UTF_8)?.use { it.write(fileContents) }
                            ?: throw IllegalStateException("Could not open $path for writing.")
                        filesWritten++
                    }
                    is Action.Rename -> {
                        val path = normalizeSafePath(action.path, allowProjectRoot = false)
                            ?: throw IllegalArgumentException("Rejected unsafe RENAME source path: ${action.path.take(120)}")
                        val newName = validateSingleName(action.newName)
                            ?: throw IllegalArgumentException("Rejected unsafe RENAME target name.")
                        val segments = path.split("/")
                        projects.add(segments.first())
                        val parent = findDirectory(root, segments.dropLast(1))
                            ?: throw IllegalStateException("Rename source folder does not exist.")
                        val sourceName = segments.last()
                        val source = parent.findFile(sourceName)
                            ?: throw IllegalStateException("Rename source not found: $path")
                        if (parent.findFile(newName) != null) {
                            throw IllegalStateException("Rename target already exists: ${segments.dropLast(1).plus(newName).joinToString("/")}")
                        }
                        if (!source.renameTo(newName) || source.name != newName) {
                            throw IllegalStateException("Document provider could not rename '$sourceName' to '$newName'.")
                        }
                        renamed++
                    }
                    is Action.Delete -> {
                        val path = normalizeSafePath(action.path, allowProjectRoot = true)
                            ?: throw IllegalArgumentException("Rejected unsafe DELETE path: ${action.path.take(120)}")
                        val segments = path.split("/")
                        projects.add(segments.first())
                        val parent = findDirectory(root, segments.dropLast(1))
                            ?: throw IllegalStateException("Delete parent folder does not exist.")
                        val target = parent.findFile(segments.last())
                            ?: throw IllegalStateException("Delete target not found: $path")
                        if (!target.delete()) throw IllegalStateException("Document provider refused to delete: $path")
                        deleted++
                    }
                    is Action.List -> {
                        val path = normalizeSafePath(action.path, allowProjectRoot = true)
                            ?: throw IllegalArgumentException("Rejected unsafe LIST path: ${action.path.take(120)}")
                        val segments = path.split("/")
                        projects.add(segments.first())
                        val directory = findDirectory(root, segments)
                            ?: throw IllegalStateException("List folder not found: $path")
                        val names = directory.listFiles().mapNotNull { it.name }.sorted()
                        details.add("LIST $path: " + if (names.isEmpty()) "(empty)" else names.joinToString(", "))
                        listed++
                    }
                    is Action.Read -> {
                        val path = normalizeSafePath(action.path, allowProjectRoot = false)
                            ?: throw IllegalArgumentException("Rejected unsafe READ path: ${action.path.take(120)}")
                        projects.add(path.substringBefore("/"))
                        val contents = readFileText(context, treeUri, path)
                        details.add("READ $path (${contents.length} chars):\n$contents")
                    }
                    is Action.Report -> {
                        details.add("REPORT:\n${action.contents}")
                    }
                }
            } catch (error: Exception) {
                errors.add("Action ${index + 1}: ${error.localizedMessage ?: error.javaClass.simpleName}")
            }
        }

        val project = projects.singleOrNull() ?: projects.joinToString(", ").ifBlank { "project folder" }
        val summary = "Created $created, updated $overwritten, renamed $renamed, deleted $deleted" +
            (if (listed > 0) ", listed $listed" else "") + " in $project"
        val allDetails = details + errors.map { "ERROR: $it" }
        return GodotProjectWriteResult(summary, filesWritten, projects.toList(), allDetails)
    }

    /**
     * Writes an approved FILE-only batch after saving exact originals to app-private storage.
     * A partial failure triggers rollback before the caller is told that the batch failed.
     */
    fun writeReplyWithBackup(context: Context, treeUri: Uri, reply: String, backupRoot: File): GodotProjectWriteResult? {
        val actions = parseActions(reply)
        val writes = actions.map { action ->
            action as? Action.Write ?: throw IllegalArgumentException("Only approved FILE blocks may use the transactional writer.")
        }
        if (writes.isEmpty()) return null
        val paths = writes.map { normalizeSafePath(it.path, allowProjectRoot = false)
            ?: throw IllegalArgumentException("Rejected unsafe FILE path: ${it.path.take(120)}") }
        if (paths.size != paths.distinctBy { it.lowercase(Locale.ROOT) }.size) {
            throw IllegalArgumentException("The approved batch contains duplicate target paths.")
        }
        val root = DocumentFile.fromTreeUri(context, treeUri)
            ?: throw IllegalStateException("The selected Godot project folder is no longer available.")
        if (!root.isDirectory || !root.canWrite()) throw IllegalStateException("The selected Godot project folder is not writable.")
        if (!backupRoot.exists() && !backupRoot.mkdirs()) throw IllegalStateException("Could not create ZeroTap's private project-backup folder.")
        val stamp = System.currentTimeMillis()
        var batchDirectory = File(backupRoot, "batch-$stamp")
        var suffix = 1
        while (batchDirectory.exists()) { batchDirectory = File(backupRoot, "batch-$stamp-$suffix"); suffix++ }
        if (!batchDirectory.mkdirs()) throw IllegalStateException("Could not create a private backup for this file batch.")

        try {
            val entries = JSONArray()
            var totalBackupBytes = 0L
            for ((index, path) in paths.withIndex()) {
                val segments = path.split("/")
                val parent = findDirectory(root, segments.dropLast(1))
                val existing = parent?.findFile(segments.last())
                if (existing != null && !existing.isFile) throw IllegalArgumentException("A folder occupies the proposed file path: $path")
                val existed = existing != null
                val backupName = if (existed) index.toString().padStart(4, '0') + ".bin" else ""
                if (existing != null) {
                    val bytes = readBackupBytes(context, existing.uri, MAX_BACKUP_FILE_BYTES)
                    totalBackupBytes += bytes.size
                    if (totalBackupBytes > MAX_BACKUP_BATCH_BYTES) throw IllegalArgumentException("The original files exceed ZeroTap's 32 MiB backup limit. No changes were made.")
                    File(batchDirectory, backupName).writeBytes(bytes)
                }
                entries.put(JSONObject().put("path", path).put("existed", existed).put("backup", backupName))
            }
            val manifest = JSONObject().put("treeUri", treeUri.toString()).put("createdAt", stamp).put("entries", entries)
            val manifestFile = File(batchDirectory, "manifest.json")
            val tempManifest = File(batchDirectory, "manifest.json.tmp")
            tempManifest.writeText(manifest.toString(), Charsets.UTF_8)
            if (!tempManifest.renameTo(manifestFile)) { tempManifest.copyTo(manifestFile, overwrite = true); tempManifest.delete() }

            val result = try {
                writeReply(context, treeUri, reply) ?: throw IllegalStateException("The approved file batch contained no complete FILE blocks.")
            } catch (error: Exception) {
                val rollbackError = runCatching { restoreBackupFolder(context, treeUri, batchDirectory) }.exceptionOrNull()
                if (rollbackError == null) {
                    File(batchDirectory, "restored").writeText("rolled back after write exception", Charsets.UTF_8)
                    throw IllegalStateException("File batch failed and original files were restored: ${error.localizedMessage ?: error.javaClass.simpleName}", error)
                }
                throw IllegalStateException("File batch failed and automatic rollback also failed: ${rollbackError.localizedMessage ?: rollbackError.javaClass.simpleName}. Keep the private backup for recovery.", error)
            }
            if (result.filesWritten != writes.size || result.details.any { it.startsWith("ERROR:") }) {
                val rollbackError = runCatching { restoreBackupFolder(context, treeUri, batchDirectory) }.exceptionOrNull()
                val status = if (rollbackError == null) {
                    File(batchDirectory, "restored").writeText("rolled back after partial write", Charsets.UTF_8)
                    "ROLLBACK: original versions restored; no partial GPT batch was left applied."
                } else "ROLLBACK_FAILED: ${rollbackError.localizedMessage ?: rollbackError.javaClass.simpleName}. Backup retained at ${batchDirectory.name}."
                return result.copy(details = result.details + status)
            }
            return result.copy(details = result.details + "BACKUP_SAVED: ${batchDirectory.name}")
        } catch (error: Exception) {
            if (!File(batchDirectory, "manifest.json").exists()) batchDirectory.deleteRecursively()
            throw error
        }
    }

    fun restoreLatestBackup(context: Context, treeUri: Uri, backupRoot: File): String {
        val candidates = backupRoot.listFiles()
            ?.filter { it.isDirectory && it.name.startsWith("batch-") && !File(it, "restored").exists() }
            ?.sortedByDescending { it.lastModified() }.orEmpty()
        val folder = candidates.firstOrNull { candidate ->
            val manifest = runCatching { JSONObject(File(candidate, "manifest.json").readText(Charsets.UTF_8)) }.getOrNull()
            manifest?.optString("treeUri") == treeUri.toString()
        } ?: return "No unused GPT project backup exists for this selected project folder."
        val count = restoreBackupFolder(context, treeUri, folder)
        File(folder, "restored").writeText("restored at ${System.currentTimeMillis()}", Charsets.UTF_8)
        return "Restored $count project file(s) from the previous approved GPT batch."
    }

    private fun restoreBackupFolder(context: Context, treeUri: Uri, folder: File): Int {
        val manifestFile = File(folder, "manifest.json")
        if (!manifestFile.isFile) throw IllegalStateException("The private project backup manifest is missing.")
        val manifest = JSONObject(manifestFile.readText(Charsets.UTF_8))
        if (manifest.optString("treeUri") != treeUri.toString()) throw IllegalArgumentException("This backup belongs to a different selected project folder.")
        val root = DocumentFile.fromTreeUri(context, treeUri)
            ?: throw IllegalStateException("The selected Godot project folder is no longer available.")
        if (!root.isDirectory || !root.canWrite()) throw IllegalStateException("The selected Godot project folder is not writable.")
        val entries = manifest.optJSONArray("entries") ?: throw IllegalStateException("The private backup manifest has no file entries.")
        var restored = 0
        for (index in entries.length() - 1 downTo 0) {
            val entry = entries.getJSONObject(index)
            val path = normalizeSafePath(entry.optString("path"), allowProjectRoot = false)
                ?: throw IllegalStateException("The backup contains an unsafe project path.")
            val parts = path.split("/")
            val parent = ensureParentFolders(root, parts.dropLast(1))
            val name = parts.last()
            val current = parent.findFile(name)
            if (entry.optBoolean("existed", false)) {
                if (current != null && !current.isFile) throw IllegalStateException("Cannot restore $path because a folder now occupies its path.")
                val backupName = entry.optString("backup")
                val backup = File(folder, backupName)
                if (backupName.isBlank() || !backup.isFile) throw IllegalStateException("The saved original for $path is missing.")
                val target = current ?: parent.createFile("application/octet-stream", name)
                    ?: throw IllegalStateException("Could not recreate the original file $path.")
                context.contentResolver.openOutputStream(target.uri, "wt")?.use { it.write(backup.readBytes()) }
                    ?: throw IllegalStateException("Could not restore original file $path.")
            } else if (current != null && !current.delete()) {
                throw IllegalStateException("Could not remove newly created file $path during rollback.")
            }
            restored++
        }
        return restored
    }

    private fun readBackupBytes(context: Context, uri: Uri, maxBytes: Int): ByteArray {
        val input = context.contentResolver.openInputStream(uri) ?: throw IllegalStateException("Could not read an existing project file for backup.")
        input.use { stream ->
            val output = ByteArrayOutputStream()
            val buffer = ByteArray(8192)
            while (true) {
                val read = stream.read(buffer)
                if (read < 0) break
                if (output.size() + read > maxBytes) throw IllegalArgumentException("An existing project file is larger than the 16 MiB backup limit.")
                output.write(buffer, 0, read)
            }
            return output.toByteArray()
        }
    }

    private const val MAX_BACKUP_FILE_BYTES = 16 * 1024 * 1024
    private const val MAX_BACKUP_BATCH_BYTES = 32L * 1024L * 1024L

    internal fun parseBlocks(reply: String): List<FileBlock> =
        parseActions(reply).filterIsInstance<Action.Write>().map { FileBlock(it.path, it.contents) }

    internal fun hasIncompleteFileBlock(reply: String): Boolean {
        val lines = reply.replace("\r\n", "\n").replace('\r', '\n').split('\n')
        var index = 0
        while (index < lines.size) {
            if (fileStartPattern.matches(normalizeActionMarkerLine(lines[index]))) {
                index++
                while (index < lines.size && normalizeActionMarkerLine(lines[index]) != "---ENDFILE---") index++
                if (index >= lines.size) return true
            }
            index++
        }
        return false
    }

    /** Returns true when a READ marker was started but is not a complete, parseable line. */
    internal fun hasIncompleteReadMarker(reply: String): Boolean =
        reply.replace("\r\n", "\n").replace('\r', '\n').lineSequence().any { rawLine ->
            val marker = normalizeActionMarkerLine(rawLine)
            marker.startsWith("---READ:", ignoreCase = true) && !actionLinePattern.matches(marker)
        }

    /** A REPORT block is executable only when its explicit closing marker is present. */
    internal fun hasIncompleteReportBlock(reply: String): Boolean {
        val lines = reply.replace("\r\n", "\n").replace('\r', '\n').lineSequence()
            .map(::normalizeActionMarkerLine).toList()
        var open = false
        for (line in lines) {
            if (reportStartPattern.matches(line)) {
                if (open) return true
                open = true
            } else if (line == reportEndMarker && open) {
                open = false
            }
        }
        return open
    }

    internal fun parseActions(reply: String): List<Action> {
        val lines = reply.replace("\r\n", "\n").replace('\r', '\n').split('\n')
        val actions = mutableListOf<Action>()
        var index = 0
        while (index < lines.size) {
            val marker = normalizeActionMarkerLine(lines[index])
            val fileMatch = fileStartPattern.matchEntire(marker)
            if (fileMatch != null) {
                val path = fileMatch.groupValues[1].trim()
                val contentStart = index + 1
                index = contentStart
                while (index < lines.size && normalizeActionMarkerLine(lines[index]) != "---ENDFILE---") {
                    index++
                }
                if (index >= lines.size) break // An incomplete FILE block is never executable.
                if (path.isNotBlank()) {
                    actions.add(Action.Write(path, lines.subList(contentStart, index).joinToString("\n")))
                }
                index++ // Skip ENDFILE.
                continue
            }

            if (reportStartPattern.matches(marker)) {
                val contentStart = index + 1
                index = contentStart
                while (index < lines.size && normalizeActionMarkerLine(lines[index]) != reportEndMarker) {
                    index++
                }
                if (index >= lines.size) break
                actions.add(Action.Report(lines.subList(contentStart, index).joinToString("\n").trim()))
                index++
                continue
            }

            val actionMatch = actionLinePattern.matchEntire(marker)
            if (actionMatch != null) {
                val kind = actionMatch.groupValues[1]
                val value = actionMatch.groupValues[2].trim()
                when (kind) {
                    "RENAME" -> {
                        val separator = value.indexOf("->")
                        if (separator >= 0) actions.add(
                            Action.Rename(
                                value.substring(0, separator).trim(),
                                value.substring(separator + 2).trim()
                            )
                        )
                    }
                    "DELETE" -> actions.add(Action.Delete(value))
                    "LIST" -> actions.add(Action.List(value))
                    "READ" -> actions.add(Action.Read(value))
                }
            }
            index++
        }
        return actions
    }

    /**
     * Reads a single project file through the user-authorized SAF tree. Cache paths are
     * deliberately excluded so Groq only inspects source/config/log files.
     */
    fun readFileText(
        context: Context,
        treeUri: Uri,
        relativePath: String,
        maxChars: Int = 12000
    ): String {
        require(maxChars > 0) { "maxChars must be greater than zero." }
        // READ may target project.godot or another file at the selected project root.
        val path = normalizeSafePath(relativePath, allowProjectRoot = true)
            ?: throw IllegalArgumentException("Rejected unsafe READ path: ${relativePath.take(120)}")
        val root = DocumentFile.fromTreeUri(context, treeUri)
            ?: throw IllegalStateException("The selected Godot project folder is no longer available.")
        if (!root.isDirectory) throw IllegalStateException("The selected SAF location is not a folder.")
        val segments = path.split("/")
        val parent = findDirectory(root, segments.dropLast(1))
            ?: throw IllegalStateException("READ parent folder does not exist: ${segments.dropLast(1).joinToString("/")}")
        val file = parent.findFile(segments.last())
            ?: throw IllegalStateException("READ file not found: $path")
        if (!file.isFile) throw IllegalArgumentException("READ target is not a file: $path")
        val contents = context.contentResolver.openInputStream(file.uri)
            ?.bufferedReader(Charsets.UTF_8)?.use { it.readText() }
            ?: throw IllegalStateException("Could not open $path for reading.")
        return if (contents.length > maxChars) {
            contents.take(maxChars) + "\n[TRUNCATED at $maxChars characters]"
        } else contents
    }

    /** Ensures Godot writes runtime errors to res://godot.log without duplicating keys. */
    internal fun ensureGodotFileLogging(contents: String): String {
        val lines = contents.replace("\r\n", "\n").replace('\r', '\n').split("\n").toMutableList()
        val debugIndex = lines.indexOfFirst { it.trim().equals("[debug]", ignoreCase = true) }
        val required = listOf(
            "file_logging/enable_file_logging=true",
            "file_logging/log_path=\"res://godot.log\""
        )
        if (debugIndex < 0) {
            val base = lines.joinToString("\n").trimEnd()
            return (if (base.isEmpty()) "" else "$base\n\n") + "[debug]\n" + required.joinToString("\n") + "\n"
        }
        var sectionEnd = lines.size
        for (index in debugIndex + 1 until lines.size) {
            if (lines[index].trim().startsWith("[") && lines[index].trim().endsWith("]")) {
                sectionEnd = index
                break
            }
        }
        val section = lines.subList(debugIndex + 1, sectionEnd)
        section.removeAll { line ->
            val key = line.substringBefore("=").trim()
            key == "file_logging/enable_file_logging" || key == "file_logging/log_path"
        }
        section.addAll(required)
        return lines.joinToString("\n").trimEnd() + "\n"
    }

    private fun ensureParentFolders(root: DocumentFile, folders: List<String>): DocumentFile {
        var current = root
        for (segment in folders) {
            val existing = current.findFile(segment)
            current = when {
                existing == null -> current.createDirectory(segment)
                    ?: throw IllegalStateException("Could not create folder: $segment")
                existing.isDirectory -> existing
                else -> throw IllegalStateException("A file already occupies folder path: $segment")
            }
        }
        return current
    }

    private fun findDirectory(root: DocumentFile, folders: List<String>): DocumentFile? {
        var current = root
        for (segment in folders) {
            val child = current.findFile(segment) ?: return null
            if (!child.isDirectory) return null
            current = child
        }
        return current
    }

    private fun validateSingleName(raw: String): String? {
        val name = raw.trim()
        if (name.isBlank() || name == "." || name == ".." || name.contains('/') ||
            name.contains('\\') || name.contains(':') || name.any { it.code < 32 }) return null
        return name
    }

    internal fun normalizeSafePath(rawPath: String, allowProjectRoot: Boolean = false): String? {
        val path = rawPath.trim().replace('\\', '/')
        if (path.isBlank() || path.startsWith("/") || path.startsWith("\\\\")) return null
        val segments = path.split("/")
        if ((!allowProjectRoot && segments.size < 2) || segments.isEmpty() || segments.any {
                it.isBlank() || it == "." || it == ".." || it.equals(".godot", ignoreCase = true) ||
                    it.contains(':') || it.any { char -> char.code < 32 }
            }) return null
        return segments.joinToString("/")
    }
}
