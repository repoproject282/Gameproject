package com.originalstudio.zerotapai

import com.google.ai.edge.litertlm.Backend
import com.google.ai.edge.litertlm.Contents
import com.google.ai.edge.litertlm.Conversation
import com.google.ai.edge.litertlm.ConversationConfig
import com.google.ai.edge.litertlm.Engine
import com.google.ai.edge.litertlm.EngineConfig
import com.google.ai.edge.litertlm.SamplerConfig
import java.io.File

/**
 * Runs the user's imported LiteRT-LM model locally. Model files stay in the
 * app's private storage; this adapter contains no download or network code.
 */
class LocalLanguageModel(
    modelFile: File,
    cacheDirectory: File
) : AutoCloseable {
    private val engine = Engine(
        EngineConfig(
            modelPath = modelFile.absolutePath,
            backend = Backend.CPU(),
            cacheDir = cacheDirectory.absolutePath
        )
    )
    private var conversation: Conversation? = null

    @Synchronized
    fun initialize() {
        engine.initialize()
        conversation = engine.createConversation(
            ConversationConfig(
                systemInstruction = Contents.of(SYSTEM_INSTRUCTION),
                samplerConfig = SamplerConfig(
                    topK = 20,
                    topP = 0.9,
                    temperature = 0.2
                ),
                maxOutputToken = 256
            )
        )
    }

    /**
     * Calls are serialized by MainActivity's single-thread executor.
     * LiteRT-LM returns a Message; its generated text is in Contents.
     */
    @Synchronized
    fun understand(request: String): String {
        val activeConversation = conversation
            ?: throw IllegalStateException("The local AI model has not finished loading.")
        return activeConversation.sendMessage(request).contents.toString()
    }

    @Synchronized
    override fun close() {
        conversation?.close()
        conversation = null
        engine.close()
    }

    private companion object {
        const val SYSTEM_INSTRUCTION = """
You are ZeroTap, a private Android assistant. Understand the user's full English sentences and turn only the actions they explicitly request into a small action plan.

Return exactly one valid JSON object and no Markdown:
{"reply":"brief helpful status","actions":[{"type":"open_app","app":"Godot"}]}

Allowed action types:
- {"type":"open_app","app":"ChatGPT|Gemini|Godot|an installed app name"}
- {"type":"read_screen"}
- {"type":"type_text","text":"exact text requested"}
- {"type":"tap_control","label":"visible control label"}
- {"type":"go_back"}
- {"type":"go_home"}
- {"type":"respond","text":"a short answer to the user"}

Rules:
- Understand paraphrases, ordinary wording, and sentences containing more than one requested step.
- Keep actions in the order requested. Use no more than four actions.
- Never invent what is on the screen; use read_screen when the user asks about the current screen.
- Do not claim you changed or saved a project file. File editing is not available through the AI planner yet.
- Do not send messages, submit forms, delete data, purchase items, install apps, or confirm destructive actions. For those requests, return no actions and explain that the user must perform the final step themselves.
- If the user's request is just a question or explanation, return no actions and put the answer in reply.
- If the request is ambiguous or requires an unsupported action, return no actions and ask a brief clarification or explain the limitation.
- Do not output anything except the JSON object.
"""
    }
}
