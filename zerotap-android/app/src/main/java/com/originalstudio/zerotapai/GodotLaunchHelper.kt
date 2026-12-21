package com.originalstudio.zerotapai

import android.content.Context
import android.content.Intent

object GodotLaunchHelper {

    // Official Godot Editor package IDs seen across Android releases.
    private val defaultPackageCandidates = listOf(
        "org.godotengine.editor.v4",
        "org.godotengine.editor"
    )

    sealed class Result {
        data class Launched(val packageName: String) : Result()
        data class Failed(val message: String) : Result()
    }

    /**
     * Opens the installed Godot Editor launcher activity.
     * A launch request is not evidence that the editor finished loading.
     */
    fun openGodot(
        context: Context,
        packageName: String? = null
    ): Result {
        val candidates = packageName
            ?.takeIf { it.isNotBlank() }
            ?.let(::listOf)
            ?: defaultPackageCandidates

        for (candidate in candidates) {
            try {
                val launchIntent: Intent =
                    context.packageManager.getLaunchIntentForPackage(candidate)
                        ?: continue

                launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                context.startActivity(launchIntent)
                return Result.Launched(candidate)
            } catch (error: SecurityException) {
                return Result.Failed(
                    "Android refused to launch $candidate: " +
                        (error.localizedMessage ?: "security restriction")
                )
            } catch (error: Exception) {
                return Result.Failed(
                    "Could not launch $candidate: " +
                        (error.localizedMessage ?: "unknown error")
                )
            }
        }

        return Result.Failed(
            "Godot Editor launcher was not found. Check the installed package ID; " +
                "no app was opened."
        )
    }
}
