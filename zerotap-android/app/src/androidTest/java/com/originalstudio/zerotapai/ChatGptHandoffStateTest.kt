package com.originalstudio.zerotapai

import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class ChatGptHandoffStateTest {
    @Test
    fun gptGuidedRecoveryRequiresAnEstablishedOriginalTaskConversation() {
        assertTrue(shouldRequestGptGuidedRecovery(conversationEstablished = true))
        assertFalse(shouldRequestGptGuidedRecovery(conversationEstablished = false))
    }

    @Test
    fun mainAgentAllowsOnlyTheNarrowVerifiedDeviceActionSet() {
        listOf("tap_control", "tap_at", "type_text", "swipe", "go_back", "open_app", "wait")
            .forEach { assertTrue("Expected supported action: $it", isSupportedZeroTapDeviceAction(it)) }
        listOf("", "buy", "delete_file", "launch_intent", "unknown")
            .forEach { assertFalse("Expected unsupported action: $it", isSupportedZeroTapDeviceAction(it)) }
    }

    @Test
    fun verifiedScreenActionBudgetIsTwelveAndStillBounded() {
        assertEquals(12, MAX_GPT_DEVICE_ACTION_ROUNDS)
    }

    @Test
    fun groqProjectMutationBlocksWritesRenamesAndDeletes() {
        val file = """---FILE: StarterCity/scripts/test.gd---
extends Node
---ENDFILE---"""
        val rename = "---RENAME: StarterCity/scripts/old.gd -> new.gd---"
        val delete = "---DELETE: StarterCity/scripts/old.gd---"
        val readOnly = "---READ: StarterCity/scripts/test.gd---"
        assertTrue(groqReplyContainsProjectMutation(file))
        assertTrue(groqReplyContainsProjectMutation(rename))
        assertTrue(groqReplyContainsProjectMutation(delete))
        assertFalse(groqReplyContainsProjectMutation(readOnly))
    }

    @Test
    fun textEntryRejectsPasswordsCredentialsAndFinancialFields() {
        assertTrue(isSensitiveZeroTapTextEntry(true, ""))
        listOf("password", "account passcode", "PIN", "one-time code", "OTP", "verification code",
            "authenticator", "recovery phrase", "credit_card_number", "payment method")
            .forEach { field -> assertTrue("Expected to block sensitive field: $field", isSensitiveZeroTapTextEntry(false, field)) }
        listOf("Search", "Blender object name", "Godot script editor", "File name")
            .forEach { field -> assertFalse("Ordinary field should remain usable: $field", isSensitiveZeroTapTextEntry(false, field)) }
    }

    @Test
    fun blenderScreenshotCoordinatesMapOnlyInsideTheObservedAppWindow() {
        val fullDisplay = BlenderScreenshotGrounding(
            packageName = "com.blender.android",
            capturedAtMillis = 10_000L,
            imageWidth = 800,
            imageHeight = 600,
            screenWidth = 1600,
            screenHeight = 1200,
            appLeft = 100,
            appTop = 50,
            appRight = 1500,
            appBottom = 1150,
            windowCapture = false,
            visualHash = 0L
        )
        val center = fullDisplay.resolveScreenPoint(500.0, 500.0)
        assertEquals(800, center?.x)
        assertEquals(600, center?.y)
        assertNull(fullDisplay.resolveScreenPoint(0.0, 500.0))
        assertNull(fullDisplay.resolveScreenPoint(500.0, 1001.0))

        val windowCapture = fullDisplay.copy(windowCapture = true)
        val windowCenter = windowCapture.resolveScreenPoint(500.0, 500.0)
        assertEquals(800, windowCenter?.x)
        assertEquals(600, windowCenter?.y)
    }

    @Test
    fun blenderScreenshotGroundingRejectsStaleDifferentAppOrChangedFrames() {
        val frame = BlenderScreenshotGrounding(
            packageName = "com.blender.android",
            capturedAtMillis = 10_000L,
            imageWidth = 800,
            imageHeight = 600,
            screenWidth = 1600,
            screenHeight = 1200,
            appLeft = 100,
            appTop = 50,
            appRight = 1500,
            appBottom = 1150,
            windowCapture = false,
            visualHash = 0x00000000000000ffL
        )
        assertTrue(frame.isFreshForForegroundApp("com.blender.android", 20_000L))
        assertFalse(frame.isFreshForForegroundApp("com.android.settings", 20_000L))
        assertFalse(frame.isFreshForForegroundApp("com.blender.android", 60_001L))
        val nearFrame = frame.copy(capturedAtMillis = 10_500L, visualHash = 0x00000000000001ffL)
        assertTrue(frame.isVisuallySimilarTo(nearFrame))
        val changedFrame = frame.copy(visualHash = -1L)
        assertFalse(frame.isVisuallySimilarTo(changedFrame))
        assertFalse(frame.isVisuallySimilarTo(frame.copy(appRight = 1400)))
    }

    @Test
    fun screenshotCoordinateActionRequiresTheExplicitSupportedType() {
        assertTrue(isSupportedZeroTapDeviceAction("tap_at"))
        assertFalse(isSupportedZeroTapDeviceAction("coordinate_tap"))
        assertFalse(isSupportedZeroTapDeviceAction("tap_anywhere"))
        assertTrue(buildBlenderScreenshotTapGuidance(null).contains("Do not return tap_at"))
    }

    @Test
    fun activeChatGptApplicationWindowOutranksInactiveFocusedWindow() {
        assertTrue(chatGptWindowPriority(isActive = true, isFocused = false) >
            chatGptWindowPriority(isActive = false, isFocused = true))
        assertTrue(chatGptWindowPriority(isActive = true, isFocused = true) >
            chatGptWindowPriority(isActive = true, isFocused = false))
        assertTrue(shouldRetryChatGptNewChatVerification(0))
        assertTrue(shouldRetryChatGptNewChatVerification(CHATGPT_NEW_CHAT_VERIFY_MAX_ATTEMPTS - 2))
        assertFalse(shouldRetryChatGptNewChatVerification(CHATGPT_NEW_CHAT_VERIFY_MAX_ATTEMPTS - 1))
    }

    @Test
    fun explicitAppLaunchParserRemovesNaturalLanguageDeviceSuffixes() {
        assertEquals("calculator", extractRequestedAppLabel("Open calculator"))
        assertEquals("Calculator", extractRequestedAppLabel("Open the Calculator app on my phone."))
        assertEquals("Calculator", extractRequestedAppLabel("Switch to the Calculator application on this phone"))
        assertEquals("Google", extractRequestedAppLabel("Open Google and search for cat"))
        assertEquals("TikTok", extractRequestedAppLabel("Open TikTok and scroll through the feed 5 times"))
        assertEquals("Calendar", extractRequestedAppLabel("Open Calendar and navigate to February 2027"))
        assertNull(extractRequestedAppLabel("Read screen"))
        assertNull(extractRequestedAppLabel("Open the app"))
        assertNull(extractRequestedAppLabel("Open app"))
        assertNull(extractRequestedAppLabel("Open application"))
        assertNull(extractRequestedAppLabel("Open app on my phone"))
    }

    @Test
    fun explicitInstalledAppResolutionRequiresAnExactUnambiguousLabel() {
        val calculator = InstalledAppLabelCandidate("Calculator", "com.sec.android.app.popupcalculator")
        val samsungCalculator = InstalledAppLabelCandidate("Samsung Calculator", "com.example.samsungcalc")
        val calendar = InstalledAppLabelCandidate("Calendar", "com.example.calendar")
        assertEquals(
            calculator,
            resolveExplicitAppLaunchTarget(
                "Open Calculator and do 5 + 5",
                listOf(samsungCalculator, calculator, calendar)
            )
        )
        assertEquals(
            null,
            resolveExplicitAppLaunchTarget("Open calc", listOf(calculator, samsungCalculator))
        )
        assertEquals(
            null,
            resolveExplicitAppLaunchTarget(
                "Open Calculator",
                listOf(calculator, InstalledAppLabelCandidate("Calculator", "com.other.calculator"))
            )
        )
    }

    @Test
    fun installedAppContextAdvertisesOnlyExactLabelsAndNoSearchDiscovery() {
        val context = formatInstalledAppLaunchContext(
            listOf(InstalledAppLabelCandidate("Calculator", "com.sec.android.app.popupcalculator"))
        )
        assertTrue(context.contains("INSTALLED LAUNCHABLE APP INVENTORY"))
        assertTrue(context.contains("exact, unambiguous label"))
        assertTrue(context.contains("open_app"))
        assertTrue(context.contains("Calculator"))
    }

    @Test
    fun submissionRequiresVisibleTaskMessageAndClearedComposerOrGeneration() {
        assertFalse(chatGptSubmissionConfirmed(true, "", generating = false, userMessageVisible = false))
        assertFalse(chatGptSubmissionConfirmed(false, "", generating = true, userMessageVisible = false))
        assertFalse(chatGptSubmissionConfirmed(true, "read city_map.tscn", generating = false, userMessageVisible = true))
        assertFalse(chatGptSubmissionConfirmed(true, "draft still visible", generating = true, userMessageVisible = true))
        assertTrue(chatGptSubmissionConfirmed(true, "", generating = false, userMessageVisible = true))
        assertTrue(chatGptSubmissionConfirmed(false, "", generating = true, userMessageVisible = true))
    }

    @Test
    fun retryIsAllowedOnlyWhenTheCompleteOriginalPromptRemainsInComposer() {
        val prompt = "Read scenes/city_map.tscn and project.godot"
        assertTrue(chatGptComposerStillContainsPrompt(prompt, prompt))
        assertTrue(
            chatGptComposerStillContainsPrompt(
                "Read scenes/ city_map.tscn and project.godot",
                prompt
            )
        )
        assertFalse(chatGptComposerStillContainsPrompt("A different draft", prompt))
        assertFalse(chatGptComposerStillContainsPrompt("", prompt))
        assertFalse(chatGptComposerStillContainsPrompt("some text", ""))
    }

    @Test
    fun replyExtractionStartsAfterTheCurrentPromptBoundary() {
        val prompt = "Read scenes/city_map.tscn and project.godot"
        val lines = listOf(
            "Older assistant message",
            prompt,
            "---REPORT---",
            "Both requested files were inspected.",
            "---ENDREPORT---"
        )
        assertEquals(
            listOf("---REPORT---", "Both requested files were inspected.", "---ENDREPORT---"),
            extractFreshChatGptReplyLines(lines, prompt)
        )
    }


    @Test
    fun replyCaptureIgnoresActionTemplateInsideUserPromptAndStartsAfterUniqueEndBoundary() {
        val prompt = """
            You are ZeroTap's Android task agent.
            For a UI action, use this exact format:
            ---DEVICE_ACTION---
            {"type":"tap_control","label":"exact visible control text"}
            ---ENDDEVICE_ACTION---
            The current app is ZeroTap.
        """.trimIndent()
        val boundary = buildChatGptPromptBoundary(prompt, "test-session-42")
        val assistantReply = listOf(
            "---REPORT---",
            "The supplied observation shows the ZeroTap setup screen.",
            "---ENDREPORT---"
        )
        val captured = extractFreshChatGptReplyLines(
            currentLines = listOf("Older assistant text", boundary.prompt) + assistantReply,
            promptAnchor = boundary.anchor
        )

        assertEquals(assistantReply, captured)
        assertFalse(hasDeviceActionMarker(captured.joinToString("\n")))
        assertTrue(boundary.prompt.startsWith(boundary.startAnchor))
        assertTrue(boundary.prompt.endsWith(boundary.anchor))
        assertTrue(boundary.prompt.length <= 20000)
    }

    @Test
    fun activeApplicationWindowPackageWinsOverFirstInactivePane() {
        assertEquals(
            "com.android.chrome",
            selectForegroundApplicationPackage("com.android.chrome", "com.sec.android.app.launcher")
        )
        assertEquals(
            "com.sec.android.app.launcher",
            selectForegroundApplicationPackage(null, "com.sec.android.app.launcher")
        )
        assertNull(selectForegroundApplicationPackage(null, null))
        assertEquals(
            "com.android.chrome",
            selectForegroundApplicationPackage("com.android.chrome", "")
        )
    }

    @Test
    fun foregroundScreenGuardDistinguishesPaymentFromMissingWindow() {
        assertEquals(SCREEN_CAPTURE_BLOCK_PAYMENT, classifyForegroundScreenBlock(true, true))
        assertEquals(SCREEN_CAPTURE_BLOCK_UNVERIFIED, classifyForegroundScreenBlock(false, false))
        assertNull(classifyForegroundScreenBlock(true, false))
    }

    @Test
    fun accessibilityFastPathYieldsToLoadedLocalVisionEvenWhenTextAndControlsExist() {
        assertTrue(shouldUseAccessibilityFastPath(true, false, true, false))
        assertTrue(shouldUseAccessibilityFastPath(true, false, false, true))
        assertFalse(shouldUseAccessibilityFastPath(false, false, true, true))
        assertFalse(shouldUseAccessibilityFastPath(true, true, true, true))
        assertFalse(shouldUseAccessibilityFastPath(true, false, false, false))
        assertFalse(
            shouldUseAccessibilityFastPath(
                preferred = true,
                visualWorkspace = false,
                hasUsefulText = true,
                hasUsefulControls = true,
                hasLocalVisionModel = true
            )
        )
    }

    @Test
    fun collapsedPromptWithoutExposedBoundaryFailsAfterBoundedWait() {
        assertFalse(shouldFailCollapsedPromptCapture(true, false, 14999L))
        assertTrue(shouldFailCollapsedPromptCapture(true, false, 15000L))
        assertFalse(shouldFailCollapsedPromptCapture(true, false, 30000L, isGenerating = true))
        assertFalse(shouldFailCollapsedPromptCapture(true, false, 30000L, awaitingSubmission = true))
        assertFalse(shouldFailCollapsedPromptCapture(true, true, 30000L))
        assertFalse(shouldFailCollapsedPromptCapture(false, false, 30000L))
    }

    @Test
    fun explicitlySelectedNewChatCanUseTitleOnlyEmptyHomeScreen() {
        assertTrue(
            chatGptBlankConversationBlockReason(
                visibleLines = listOf("New chat", "ChatGPT", "Attach files", "Settings"),
                composerText = "",
                composerIdentity = "",
                composerAvailable = true,
                allowExplicitNewChatTitle = true
            ).isBlank()
        )
        assertTrue(
            isVerifiedBlankChatGptConversation(
                visibleLines = listOf("New conversation", "ChatGPT", "Voice"),
                composerText = null,
                composerIdentity = "android.widget.EditText",
                composerAvailable = true,
                allowExplicitNewChatTitle = true
            )
        )
    }

    @Test
    fun selectedNewChatRecognisesTheCurrentTwoCardWelcomeScreen() {
        val welcome = listOf("ChatGPT", "Create an image", "Write or edit", "Ask ChatGPT")
        assertTrue(
            isVerifiedBlankChatGptConversation(
                visibleLines = welcome,
                composerText = "",
                composerIdentity = "Ask ChatGPT",
                composerAvailable = true,
                allowExplicitNewChatTitle = true
            )
        )
        assertFalse(
            isVerifiedBlankChatGptConversation(
                visibleLines = listOf("ChatGPT", "Create an image"),
                composerText = "",
                composerIdentity = "Ask ChatGPT",
                composerAvailable = true,
                allowExplicitNewChatTitle = true
            )
        )
        assertFalse(
            isVerifiedBlankChatGptConversation(
                visibleLines = welcome + "Previous assistant response",
                composerText = "",
                composerIdentity = "Ask ChatGPT",
                composerAvailable = true,
                allowExplicitNewChatTitle = true
            )
        )
    }

    @Test
    fun onDeviceOcrWelcomeCardsCanVerifyAnUnlabelledComposerDespiteExtraScreenText() {
        val welcome = listOf("ChatGPT", "Create an image", "Write or edit")
        assertTrue(hasChatGptWelcomeSuggestionEvidence(welcome))
        assertFalse(hasChatGptWelcomeSuggestionEvidence(listOf("ChatGPT", "Create an image")))

        assertTrue(
            isVerifiedBlankChatGptConversation(
                visibleLines = welcome,
                composerText = "",
                composerIdentity = "",
                composerAvailable = true,
                allowVerifiedWelcomeSuggestions = true
            )
        )
        assertFalse(
            isVerifiedBlankChatGptConversation(
                visibleLines = listOf("ChatGPT", "Create an image"),
                composerText = "",
                composerIdentity = "",
                composerAvailable = true,
                allowVerifiedWelcomeSuggestions = true
            )
        )
        // The two-card OCR signal now unlocks the handoff smoke path even when
        // ChatGPT exposes extra unclassified chrome/accessibility strings.
        assertTrue(
            isVerifiedBlankChatGptConversation(
                visibleLines = welcome + "Additional unclassified screen text",
                composerText = "",
                composerIdentity = "",
                composerAvailable = true,
                allowVerifiedWelcomeSuggestions = true
            )
        )
        assertFalse(
            isVerifiedBlankChatGptConversation(
                visibleLines = welcome,
                composerText = "unfinished draft",
                composerIdentity = "Ask ChatGPT",
                composerAvailable = true,
                allowVerifiedWelcomeSuggestions = true
            )
        )
        assertFalse(
            isVerifiedBlankChatGptConversation(
                visibleLines = welcome,
                composerText = "",
                composerIdentity = "Search chats",
                composerAvailable = true,
                allowVerifiedWelcomeSuggestions = true
            )
        )
        assertFalse(
            isVerifiedBlankChatGptConversation(
                visibleLines = welcome,
                composerText = "",
                composerIdentity = "",
                composerAvailable = false,
                allowVerifiedWelcomeSuggestions = true
            )
        )
    }

    @Test
    fun chatGptOcrEvidenceHelpersCountDistinctLabelsAndRedactText() {
        assertEquals(2, countChatGptWelcomeSuggestionEvidence(listOf("Create an image or sticker", "Write or edit", "Create an image or sticker")))
        assertTrue(hasChatGptWelcomeSuggestionEvidence(listOf("Create an image or sticker", "Write or edit")))
        assertEquals(1, countChatGptWelcomeSuggestionEvidence(listOf("Create an image or sticker", "Create an image or sticker")))
        assertFalse(hasChatGptWelcomeSuggestionEvidence(listOf("Create an image or sticker")))
        assertTrue(hasChatGptComposerIdentity("Ask ChatGPT"))
        assertFalse(hasChatGptComposerIdentity("android.widget.EditText"))
        assertFalse(hasChatGptComposerIdentity("Search chats"))
        val summary = buildChatGptWelcomeOcrEvidenceSummary(10, 4, 0, 0, true, true, false, true, null, "windowActive=true; frame=1248x1814")
        assertTrue(summary.contains("ocrLines=0"))
        assertTrue(summary.contains("composerAvailable=true"))
        assertFalse(summary.contains("Create an image"))
        assertFalse(summary.contains("private draft"))
    }

    @Test
    fun welcomeCardSmokePathStillRejectsDraftSearchAndMissingComposer() {
        val welcome = listOf("ChatGPT", "Create an image or sticker", "Write or edit")
        assertTrue(hasChatGptWelcomeSuggestionEvidence(welcome))
        assertFalse(
            isVerifiedBlankChatGptConversation(
                visibleLines = welcome + "Additional unclassified screen text",
                composerText = "typed but not sent",
                composerIdentity = "Ask ChatGPT",
                composerAvailable = true,
                allowVerifiedWelcomeSuggestions = true
            )
        )
        assertFalse(
            isVerifiedBlankChatGptConversation(
                visibleLines = welcome,
                composerText = "",
                composerIdentity = "Search chats",
                composerAvailable = true,
                allowVerifiedWelcomeSuggestions = true
            )
        )
        assertFalse(
            isVerifiedBlankChatGptConversation(
                visibleLines = welcome,
                composerText = "",
                composerIdentity = "",
                composerAvailable = false,
                allowVerifiedWelcomeSuggestions = true
            )
        )
    }

    @Test
    fun chatGptWelcomeOcrUsesThreeEarlierBoundedChecks() {
        assertTrue(shouldCaptureChatGptWelcomeOcr(0))
        assertTrue(shouldCaptureChatGptWelcomeOcr(6))
        assertTrue(shouldCaptureChatGptWelcomeOcr(12))
        assertFalse(shouldCaptureChatGptWelcomeOcr(1))
        assertFalse(shouldCaptureChatGptWelcomeOcr(5))
        assertFalse(shouldCaptureChatGptWelcomeOcr(13))
        assertEquals(24, CHATGPT_NEW_CHAT_VERIFY_MAX_ATTEMPTS)
        assertEquals(350L, CHATGPT_ACCESSIBILITY_EVENT_POLL_DELAY_MS)
        assertEquals(450L, CHATGPT_NEW_CHAT_VERIFY_RETRY_DELAY_MS)
        assertEquals(450L, CHATGPT_REPLY_POLL_DELAY_MS)
        assertEquals(650L, CHATGPT_ROOT_RETRY_DELAY_MS)
    }

    @Test
    fun titleOnlyNewChatStillRejectsVisibleConversationTextOrDrafts() {
        val labels = listOf("New chat", "ChatGPT", "Attach files", "Settings")
        assertFalse(
            isVerifiedBlankChatGptConversation(
                visibleLines = labels + "A previous assistant answer",
                composerText = "",
                composerIdentity = "message composer",
                composerAvailable = true,
                allowExplicitNewChatTitle = true
            )
        )
        assertFalse(
            isVerifiedBlankChatGptConversation(
                visibleLines = labels,
                composerText = "unfinished draft",
                composerIdentity = "message composer",
                composerAvailable = true,
                allowExplicitNewChatTitle = true
            )
        )
        assertFalse(
            isVerifiedBlankChatGptConversation(
                visibleLines = labels,
                composerText = "",
                composerIdentity = "Search chats",
                composerAvailable = true,
                allowExplicitNewChatTitle = true
            )
        )
    }

    @Test
    fun chatGptFreshChatAndCollapsedPromptControlsAreRecognisedPrecisely() {
        assertTrue(isChatGptNewConversationControl("New chat", null, null))
        assertTrue(isChatGptNewConversationControl(null, "New chat button", null))
        assertTrue(isChatGptNewConversationControl(null, null, "com.openai.chatgpt:id/new_chat"))
        assertFalse(isChatGptNewConversationControl("Chat history", null, null))
        assertFalse(isChatGptNewConversationControl("New conversation history", null, null))
        assertFalse(isChatGptNewConversationControl("New chat history", null, null))

        assertTrue(isChatGptExpandPromptControl("Show more", null, null))
        assertTrue(isChatGptExpandPromptControl(null, "Show more content", null))
        assertFalse(isChatGptExpandPromptControl("More", null, null))
        assertFalse(isChatGptExpandPromptControl("Show less", null, null))

        assertTrue(shouldExpandChatGptPrompt(true, false, true, 0))
        assertTrue(shouldExpandChatGptPrompt(true, false, true, 1))
        assertFalse(shouldExpandChatGptPrompt(false, false, true, 0))
        assertFalse(shouldExpandChatGptPrompt(true, true, true, 0))
        assertFalse(shouldExpandChatGptPrompt(true, false, false, 0))
        assertFalse(shouldExpandChatGptPrompt(true, false, true, 2))
    }

    @Test
    fun replyCaptureStillAcceptsARealDeviceActionAfterTheUniqueEndBoundary() {
        val boundary = buildChatGptPromptBoundary(
            "The prompt itself includes ---DEVICE_ACTION--- as an example.",
            "test-session-43"
        )
        val actionReply = listOf(
            "---DEVICE_ACTION---",
            """{"type":"wait","milliseconds":1000}""",
            "---ENDDEVICE_ACTION---"
        )
        assertEquals(
            actionReply,
            extractFreshChatGptReplyLines(
                currentLines = listOf(boundary.prompt) + actionReply,
                promptAnchor = boundary.anchor
            )
        )
    }

    @Test
    fun exactPlainTextHandoffTestReplyCanCompleteWithoutGodotActionBlocks() {
        val task = """
            ZERO TAP FRESH HANDOFF TEST

            Reply with exactly:

            ZEROTAP_FRESH_TEST: PASS
            RESPONSE_CAPTURE: COMPLETE
            TASK_STATUS: COMPLETE

            Do not modify any project files.
        """.trimIndent()
        val reply = "ZEROTAP_FRESH_TEST: PASS\nRESPONSE_CAPTURE: COMPLETE\nTASK_STATUS: COMPLETE"
        assertTrue(isExactZeroTapHandoffTestResponse(task, reply))
        assertFalse(isExactZeroTapHandoffTestResponse(task, reply + "\nExtra text"))
        assertFalse(isExactZeroTapHandoffTestResponse(task, reply.replace("PASS", "FAIL")))
        assertFalse(isExactZeroTapHandoffTestResponse("ordinary Godot task", reply))
    }

    @Test
    fun appScreenContextIdentifiesAnyForegroundAppWithoutAssumingGodot() {
        val context = formatAppScreenContext(
            appLabel = "Settings",
            packageName = "com.android.settings",
            windowTitle = "App info",
            windowType = "APPLICATION",
            rootClassName = "android.widget.FrameLayout",
            isActive = true,
            isFocused = true
        )
        assertTrue(context.contains("App: Settings"))
        assertTrue(context.contains("Package: com.android.settings"))
        assertTrue(context.contains("Active window: App info"))
        assertFalse(context.contains("Godot"))
        assertTrue(
            includeAppScreenContext(context, "Visible controls: Back, Search")
                .contains("Visible controls: Back, Search")
        )
        val blocked = "SCREEN_OBSERVATION_ERROR: Purchase/payment screen detected."
        assertEquals(blocked, includeAppScreenContext(context, blocked))
    }

    @Test
    fun appOnlyNavigationDoesNotRequireASelectedGodotProjectFolder() {
        assertFalse(
            taskNeedsGodotProjectFolder(
                "Find the StarterCity project row in Godot Project Manager, tap it, and wait for the editor."
            )
        )
        assertFalse(taskNeedsGodotProjectFolder("Open Settings and inspect the current screen."))
        assertTrue(taskNeedsGodotProjectFolder("Fix superhero flight movement in the Godot game."))
        assertTrue(taskNeedsGodotProjectFolder("Make the StarterCity game look more realistic."))
        assertTrue(taskNeedsGodotProjectFolder("Update StarterCity world lighting."))
        assertTrue(taskNeedsGodotProjectFolder("Read scenes/city_map.tscn"))
    }

    @Test
    fun launchingGodotIsAnAppOnlyTaskUnlessProjectFilesAreExplicitlyRequested() {
        val task = "Open the Godot app on this phone."
        assertTrue(isStandaloneAppNavigationTask(task))
        assertFalse(taskNeedsGodotProjectFolder(task))
        assertTrue(isStandaloneAppNavigationTask("Open Godot Project Manager and choose a project."))
        assertFalse(isStandaloneAppNavigationTask("Open Godot and read project.godot."))
        assertTrue(taskNeedsGodotProjectFolder("Open Godot and read project.godot."))
    }

    @Test
    fun selectedProjectPromptUsesOnlyTheCurrentFolderInventory() {
        val context = formatSelectedGodotProjectContext("project.godot")
        assertTrue(context.contains("project.godot"))
        assertTrue(context.contains("Android SAF-selected project root"))
        assertTrue(context.contains("Do not infer the project name, renderer, main scene"))
        assertFalse(context.contains("StarterCity"))
        assertFalse(context.contains("city_map.tscn"))
        assertFalse(context.contains("Forward Mobile"))
        assertFalse(context.contains("UAL1_Standard.glb"))
    }

    @Test
    fun standaloneBlenderCreationDoesNotRequireAGodotProjectFolder() {
        assertFalse(
            taskNeedsGodotProjectFolder(
                "Open Blender and create a detailed superhero character model."
            )
        )
        assertFalse(
            taskNeedsGodotProjectFolder(
                "Use Blender to design and render a sci-fi prop."
            )
        )
        assertFalse(
            taskNeedsGodotProjectFolder(
                "Create a Blender model for my game and save the .blend file."
            )
        )
        assertTrue(
            taskNeedsGodotProjectFolder(
                "Create a Blender model for the StarterCity Godot game."
            )
        )
        assertTrue(
            taskNeedsGodotProjectFolder(
                "Export the Blender model into my Godot project."
            )
        )
    }

    @Test
    fun shortStableCompletedReplyWaitsForCompletionEvidenceBeforeFullCapture() {
        val firstVisibleFragment = "---DEVICE_ACTION---"
        assertTrue(firstVisibleFragment.length < 50)
        assertFalse(shouldStartChatGptFullReplyRead(firstVisibleFragment, false, 4500L, 2))
        assertTrue(shouldStartChatGptFullReplyRead(firstVisibleFragment, false, 4500L, 2, hasAssistantReplyFooter = true))
        assertFalse(shouldStartChatGptFullReplyRead(firstVisibleFragment, true, 12000L, 5, hasAssistantReplyFooter = true))
        assertTrue(shouldStartChatGptFullReplyRead(firstVisibleFragment, false, 12000L, 5))
        assertFalse(shouldStartChatGptFullReplyRead(firstVisibleFragment, false, 11999L, 5))
        assertFalse(shouldStartChatGptFullReplyRead(firstVisibleFragment, false, 12000L, 4))
        assertFalse(shouldStartChatGptFullReplyRead("", false, 12000L, 5))
    }

    @Test
    fun replyPositioningSettlesAtTheLatestViewportBeforeReadingBackwards() {
        assertTrue(shouldContinueChatGptReplyPositioning(null, listOf("answer"), 0, 0))
        assertTrue(shouldContinueChatGptReplyPositioning(listOf("old"), listOf("new"), 0, 3))
        assertTrue(shouldContinueChatGptReplyPositioning(listOf("same"), listOf("same"), 1, 3))
        assertFalse(shouldContinueChatGptReplyPositioning(listOf("same"), listOf("same"), 2, 3))
        assertFalse(shouldContinueChatGptReplyPositioning(listOf("same"), listOf("new"), 0, 18))
        assertTrue(shouldContinueChatGptReplyPageCollection(false, 0, 0))
        assertTrue(shouldContinueChatGptReplyPageCollection(false, 1, 2))
        assertFalse(shouldContinueChatGptReplyPageCollection(false, 2, 2))
        assertFalse(shouldContinueChatGptReplyPageCollection(true, 0, 0))
        assertFalse(shouldContinueChatGptReplyPageCollection(false, 0, 18))
        assertEquals(2, CHATGPT_REPLY_POSITIONING_STABLE_PAGE_LIMIT)
        assertEquals(2, CHATGPT_REPLY_PAGE_REPEAT_LIMIT)
        assertEquals(600L, CHATGPT_REPLY_POSITIONING_POLL_DELAY_MS)
        assertEquals(600L, CHATGPT_REPLY_PAGE_POLL_DELAY_MS)
    }

    @Test
    fun fullReplyCaptureStatusEnvelopeIsStrippedBeforeStrictResponseParsing() {
        val status = "CHATGPT_FULL_REPLY_CAPTURED: ZeroTap scrolled through the complete new reply to its user-prompt boundary."
        val payload = """{"type":"open_app","app":"Godot"}"""
        val captured = status + "\n\n---DEVICE_ACTION---\n" +
            payload + "\n---ENDDEVICE_ACTION---"
        assertEquals("---DEVICE_ACTION---\n" + payload + "\n---ENDDEVICE_ACTION---",
            stripChatGptFullReplyCaptureStatus(captured))
    }

    @Test
    fun replyExtractionDoesNotAcceptAReplyWhenPromptBoundaryIsMissing() {
        assertTrue(
            extractFreshChatGptReplyLines(
                listOf("An old answer", "---REPORT---", "Stale content", "---ENDREPORT---"),
                "A completely different current prompt"
            ).isEmpty()
        )
    }

    @Test
    fun shortDeviceActionSurvivesTheFullReplyCaptureStatusEnvelope() {
        val firstVisibleFragment = "---DEVICE_ACTION---"
        assertFalse(shouldStartChatGptFullReplyRead(firstVisibleFragment, false, 4500L, 2))
        assertTrue(shouldStartChatGptFullReplyRead(firstVisibleFragment, false, 4500L, 2, hasAssistantReplyFooter = true))

        val payload = """{"type":"open_app","app":"Calculator"}"""
        val capturedReply = """
            CHATGPT_FULL_REPLY_CAPTURED: ZeroTap scrolled through the complete new reply to its user-prompt boundary.

            ---DEVICE_ACTION---
            $payload
            ---ENDDEVICE_ACTION---
            Copy
            Good response
            Bad response
            Read aloud
            Share
            More actions
            Is this conversation helpful so far?
            Yes
            No
        """.trimIndent()

        assertEquals(
            payload,
            extractDeviceActionPayload(stripChatGptFullReplyCaptureStatus(capturedReply))
        )
    }

    @Test
    fun unknownReplyCaptureEnvelopeIsNotSilentlyRemoved() {
        val payload = """{"type":"open_app","app":"Calculator"}"""
        val unknown = "UNRECOGNISED_CAPTURE_STATUS: diagnostic\n\n" +
            "---DEVICE_ACTION---\n$payload\n---ENDDEVICE_ACTION---"

        assertEquals(unknown, stripChatGptFullReplyCaptureStatus(unknown))
        assertNull(extractDeviceActionPayload(stripChatGptFullReplyCaptureStatus(unknown)))
    }

    @Test
    fun appOnlyFormatRetryPreservesFreshScreenControlsAndPreviousActionOutcome() {
        val prompt = buildAppOnlyProtocolRetryPrompt(
            originalRequest = "Open Calculator",
            retryNumber = 1,
            phase = "Initial GPT analysis (no supported action block)",
            previousActionResult = "Android accepted a launch request for Settings.",
            screenObservation = "App: Settings\nPackage: com.android.settings\nActive window: App info",
            visibleControls = "Search\nBack\nScreen bounds: 0,0,1080,2400"
        )

        assertTrue(prompt.contains("ORIGINAL USER REQUEST:\nOpen Calculator"))
        assertTrue(prompt.contains("FRESH ANDROID SCREEN OBSERVATION"))
        assertTrue(prompt.contains("Package: com.android.settings"))
        assertTrue(prompt.contains("VISIBLE INTERACTIVE CONTROLS"))
        assertTrue(prompt.contains("Search"))
        assertTrue(prompt.contains("Android accepted a launch request for Settings."))
        assertTrue(prompt.contains("do not repeat any earlier action"))
        assertTrue(prompt.contains("""{"type":"open_app","app":"exact installed app label"}"""))
        assertTrue(prompt.contains("""{"type":"tap_control","control_id":1}"""))
        assertFalse(prompt.contains("\"type\":\"tap_at\""))
        assertTrue(prompt.contains("""{"type":"type_text","text":"ordinary non-sensitive text"}"""))
        assertTrue(prompt.contains("""{"type":"swipe","start_x":120,"start_y":700,"end_x":120,"end_y":300,"duration_ms":350}"""))
        assertTrue(prompt.contains("""{"type":"go_back"}"""))
        assertTrue(prompt.contains("""{"type":"wait","milliseconds":1000}"""))
        assertTrue(prompt.contains("""{"type":"report","text":"only what the fresh observation proves"}"""))
        assertTrue(prompt.contains("one standalone JSON object"))
        assertTrue(prompt.contains("numbered control_id from exactly one visible interactive-control row above"))
        assertFalse(prompt.contains("---DEVICE_ACTION---"))
        assertFalse(prompt.contains("---ENDDEVICE_ACTION---"))
        assertFalse(prompt.contains("---REPORT---"))
        assertFalse(prompt.contains("---READ:"))
        assertFalse(prompt.contains("---FILE:"))
    }

    @Test
    fun appOnlyJsonResponseAcceptsOneActionAndIgnoresChatGptAdChromeAfterCopyControls() {
        val payload = """{"type":"open_app","app":"Calculator"}"""
        val captured = """
            show less
            $payload
            Copy
            Good response
            Bad response
            Read aloud
            Share
            More actions
            This might also interest you.
            ShopForward
            Ad
            Ad options
            Casio HS8VA calculator
        """.trimIndent()

        assertEquals(AppOnlyGptResponse.DeviceAction(payload), extractAppOnlyGptResponse(captured))
    }

    @Test
    fun appOnlyResponseAcceptsACompleteReportBlockWhenAnAppCannotBeOpened() {
        val report = "Godot is not installed or could not be opened from the launcher."
        val captured = """
            ---REPORT---
            $report
            ---ENDREPORT---
            Copy
            Good response
            Bad response
            Read aloud
            Share
        """.trimIndent()
        assertEquals(AppOnlyGptResponse.Report(report), extractAppOnlyGptResponse(captured))
        assertNull(extractAppOnlyGptResponse("---REPORT---\n$report"))
        assertNull(extractAppOnlyGptResponse("---REPORT---\n$report\n---ENDREPORT---\nUnrelated text"))
        assertNull(extractAppOnlyGptResponse("---REPORT---\n$report\n---ENDREPORT---\n---REPORT---\nAgain\n---ENDREPORT---"))
    }

    @Test
    fun appOnlyResponseAcceptsACompleteDeviceActionEnvelopeAsCompatibilityFormat() {
        val payload = """{"type":"open_app","app":"Godot"}"""
        val captured = """
            ---DEVICE_ACTION---
            $payload
            ---ENDDEVICE_ACTION---
            Copy
            Good response
            Bad response
            Read aloud
            Share
            More actions
        """.trimIndent()
        assertEquals(AppOnlyGptResponse.DeviceAction(payload), extractAppOnlyGptResponse(captured))
        assertNull(extractAppOnlyGptResponse("---DEVICE_ACTION---\n" + payload + "\nCopy\nGood response\nBad response"))
        assertNull(extractAppOnlyGptResponse("---DEVICE_ACTION---\n" + payload + "\n---ENDDEVICE_ACTION---\nUnrelated text"))
    }

    @Test
    fun explicitAppLaunchReportRequiresTheRequestedAppInTheFreshForegroundObservation() {
        assertFalse(
            isExplicitAppLaunchReportVerified(
                "Open calculator",
                "com.android.calculator2",
                "com.android.googlequicksearchbox"
            )
        )
        assertFalse(isExplicitAppLaunchReportVerified("Open calculator", null, "com.android.calculator2"))
        assertFalse(isExplicitAppLaunchReportVerified("Open calculator", "com.android.calculator2", null))
        assertTrue(
            isExplicitAppLaunchReportVerified(
                "Open calculator",
                "com.android.calculator2",
                "com.android.calculator2"
            )
        )
        assertTrue(isExplicitAppLaunchReportVerified("Read screen", null, null))
    }

    @Test
    fun numberedControlIdsAreStrictIntegersWithinTheVisibleControlLimit() {
        assertEquals(1, parseVisibleControlId(1))
        assertEquals(80, parseVisibleControlId(80))
        assertNull(parseVisibleControlId(0))
        assertNull(parseVisibleControlId(81))
        assertNull(parseVisibleControlId(1.5))
        assertNull(parseVisibleControlId("1"))
        assertNull(parseVisibleControlId(null))
        assertNull(parseVisibleControlId(Double.NaN))
    }

    @Test
    fun numberedControlIdsResolveDuplicateLabelsOnlyInsideTheObservedSnapshot() {
        val snapshot = """
            1. Search bounds=0,0,100,40 click=true scroll=false edit=false enabled=true
            2. Search bounds=0,50,100,90 click=true scroll=false edit=false enabled=true
        """.trimIndent()
        assertTrue(hasVisibleControlIdInSnapshot(snapshot, 1))
        assertTrue(hasVisibleControlIdInSnapshot(snapshot, 2))
        assertFalse(hasVisibleControlIdInSnapshot(snapshot, 3))
        assertFalse(hasVisibleControlIdInSnapshot(snapshot, 0))
        assertFalse(hasVisibleControlIdInSnapshot("2. Search", 1))
        assertFalse(hasVisibleControlIdInSnapshot(null, 1))
    }

    @Test
    fun appOnlyTypingRequiresFreshEnabledEditableFocusedControlRow() {
        val focused = """
            1. Search bounds=0,0,100,40 click=true scroll=false edit=true focused=true enabled=true
        """.trimIndent()
        val unfocused = """
            1. Search bounds=0,0,100,40 click=true scroll=false edit=true focused=false enabled=true
        """.trimIndent()
        val disabled = """
            1. Search bounds=0,0,100,40 click=true scroll=false edit=true focused=true enabled=false
        """.trimIndent()
        val nonEditable = """
            1. Search bounds=0,0,100,40 click=true scroll=false edit=false focused=true enabled=true
        """.trimIndent()

        assertTrue(hasFocusedEditableControlInSnapshot(focused))
        assertFalse(hasFocusedEditableControlInSnapshot(unfocused))
        assertFalse(hasFocusedEditableControlInSnapshot(disabled))
        assertFalse(hasFocusedEditableControlInSnapshot(nonEditable))
        assertFalse(hasFocusedEditableControlInSnapshot("No controls were exposed."))
        assertFalse(hasFocusedEditableControlInSnapshot(null))
    }

    @Test
    fun appOnlyFormatRetryIncludesTapAtOnlyWhenScreenshotGateIsEnabled() {
        val ordinaryPrompt = buildAppOnlyProtocolRetryPrompt(
            originalRequest = "Open Calculator",
            retryNumber = 1,
            phase = "format retry",
            previousActionResult = "",
            screenObservation = "Foreground app: Calculator",
            visibleControls = "1. Calculator icon",
            allowTapAt = false
        )
        assertFalse(ordinaryPrompt.contains("\"type\":\"tap_at\""))

        val blenderPrompt = buildAppOnlyProtocolRetryPrompt(
            originalRequest = "Create a red cube in Blender",
            retryNumber = 1,
            phase = "format retry",
            previousActionResult = "",
            screenObservation = "Foreground app: Blender",
            visibleControls = "1. 3D View",
            allowTapAt = true
        )
        assertTrue(blenderPrompt.contains("""{"type":"tap_at","x":520,"y":470,"coordinate_space":"blender_screen_normalized_0_1000","region":"3d_viewport"}"""))
        assertTrue(blenderPrompt.contains("fresh attached Blender screenshot"))
    }

    @Test
    fun appOnlyJsonResponseAcceptsNumberedControlIdsAndRetainsLegacyLabelCompatibility() {
        val numbered = """{"type":"tap_control","control_id":2}"""
        assertEquals(AppOnlyGptResponse.DeviceAction(numbered), extractAppOnlyGptResponse(numbered))
        assertNull(extractAppOnlyGptResponse("""{"type":"tap_control","control_id":0}"""))
        assertNull(extractAppOnlyGptResponse("""{"type":"tap_control","control_id":2.5}"""))
        assertNull(extractAppOnlyGptResponse("""{"type":"tap_control","control_id":81}"""))
        assertNull(extractAppOnlyGptResponse("""{"type":"tap_control","control_id":2,"label":"Search"}"""))
        val legacy = """{"type":"tap_control","label":"Search"}"""
        assertEquals(AppOnlyGptResponse.DeviceAction(legacy), extractAppOnlyGptResponse(legacy))
    }

    @Test
    fun appOnlyJsonResponseAcceptsOnlyAnExactEvidenceBasedReportObject() {
        val report = """{"type":"report","text":"The requested screen is already visible."}"""
        assertEquals(
            AppOnlyGptResponse.Report("The requested screen is already visible."),
            extractAppOnlyGptResponse(report)
        )
        assertNull(extractAppOnlyGptResponse("""{"type":"report","text":" "}"""))
        assertNull(extractAppOnlyGptResponse("""{"type":"report","text":"done","extra":true}"""))
    }

    @Test
    fun appOnlyJsonResponseRejectsProseIncompleteAndUnsupportedPayloads() {
        assertNull(extractAppOnlyGptResponse("""Use this action: {"type":"open_app","app":"Calculator"}"""))
        assertNull(extractAppOnlyGptResponse("""{"type":"open_app","app":"Calculator"} trailing prose"""))
        assertNull(extractAppOnlyGptResponse("""{"type":"open_app","app":"Calculator"}{"type":"go_back"}"""))
        assertNull(extractAppOnlyGptResponse("""{"type":"unknown_action","app":"Calculator"}"""))
        assertNull(extractAppOnlyGptResponse("""{"type":"open_app"}"""))
        assertNull(extractAppOnlyGptResponse("""{"type":"open_app","app":"Calculator"}""".dropLast(1)))
        assertNull(extractAppOnlyGptResponse("""{"type":"go_back","app":"Calculator"}"""))
    }

    @Test
    fun deviceActionParserAcceptsCanonicalAndLegacyEndMarkersButRejectsTypos() {
        val payload = """{"type":"tap_control","label":"Run"}"""
        val canonical = "---DEVICE_ACTION---\n$payload\n---ENDDEVICE_ACTION---"
        val legacy = "---DEVICE_ACTION---\n$payload\n---END_DEVICE_ACTION---"
        val misspelled = "---DEVICE_ACTION---\n$payload\n---ENDEVICE_ACTION---"

        assertTrue(hasDeviceActionMarker(canonical))
        assertEquals(payload, extractDeviceActionPayload(canonical))
        assertEquals(payload, extractDeviceActionPayload(legacy))
        assertTrue(hasDeviceActionMarker(misspelled))
        assertNull(extractDeviceActionPayload(misspelled))
        assertNull(extractDeviceActionPayload("---DEVICE_ACTION---\n$payload"))
    }

    @Test
    fun deviceActionParserIgnoresOnlyKnownChatGptControlsAroundACompleteBlock() {
        val payload = """{"type":"open_app","app":"Calculator"}"""
        val reply = """
            show less
            ---DEVICE_ACTION---
            $payload
            ---ENDDEVICE_ACTION---
            Copy
            Good response
            Bad response
            Read aloud
            Share
            More actions
            Is this conversation helpful so far?
            Yes
            No
            Navigation menu
            Edit Menu
            Reply to ChatGPT
            Attachment
            Dictation
            Start a voice conversation
        """.trimIndent()

        assertEquals(payload, extractDeviceActionPayload(reply))
    }

    @Test
    fun replyCaptureStripsAssistantChromeAndRecommendationAdsButPreservesReplyBody() {
        val body = """---DEVICE_ACTION---
{"type":"go_back"}
---ENDDEVICE_ACTION---"""
        val captured = body + "\n" + """
            Copy
            Good response
            Bad response
            Read aloud
            Share
            More actions
            This might also interest you.
            Laptop Station
            Ad
            Ad options
            Learn more
            Navigation menu
        """.trimIndent()
        assertEquals(body, stripChatGptReplyEdgeUiLabels(captured))

        val chromeOnly = """
            Copy
            Good response
            Bad response
            Read aloud
            Share
            More actions
            Navigation menu
            Reply to ChatGPT
            Attachment
        """.trimIndent()
        assertEquals("", stripChatGptReplyEdgeUiLabels(chromeOnly))
    }

    @Test
    fun replyCaptureDoesNotStripUnrecognisedTextInsideTheAssistantBody() {
        val reply = "The laptop station is visible in the scene. It is not an instruction."
        assertEquals(reply, stripChatGptReplyEdgeUiLabels(reply))
    }

    @Test
    fun deviceActionParserStillRejectsUnrecognisedTextOutsideTheBlock() {
        val payload = """{"type":"open_app","app":"Calculator"}"""
        val block = "---DEVICE_ACTION---\n$payload\n---ENDDEVICE_ACTION---"

        assertNull(extractDeviceActionPayload("Here is the action:\n$block"))
        assertNull(extractDeviceActionPayload("$block\nI have also completed the task."))
    }

    @Test
    fun visibleControlTapRequiresAnExactLabelAndOneDistinctTarget() {
        assertTrue(isExactVisibleControlLabelMatch("Run", "Run"))
        assertTrue(isExactVisibleControlLabelMatch(" run ", "Run"))
        assertFalse(isExactVisibleControlLabelMatch("Run", "Stop running"))
        assertFalse(isExactVisibleControlLabelMatch("Run", "Running"))
        assertFalse(isExactVisibleControlLabelMatch("Run", "Run game"))
        assertFalse(isExactVisibleControlLabelMatch("", "Run"))

        assertEquals(
            "godot-run-control",
            uniqueVisibleControlTargetKey(listOf("godot-run-control", "godot-run-control"))
        )
        assertNull(uniqueVisibleControlTargetKey(listOf("godot-run-control", "godot-stop-control")))
        assertNull(uniqueVisibleControlTargetKey(emptyList()))
    }

    @Test
    fun visibleControlTapMustStayInTheObservedForegroundPackage() {
        assertTrue(isExpectedForegroundPackage("org.godotengine.editor", "org.godotengine.editor"))
        assertFalse(isExpectedForegroundPackage("com.originalstudio.zerotapai", "org.godotengine.editor"))
        assertFalse(isExpectedForegroundPackage(null, "org.godotengine.editor"))
        assertFalse(isExpectedForegroundPackage("org.godotengine.editor", null))
        assertFalse(isExpectedForegroundPackage("org.godotengine.editor", ""))
    }

    @Test
    fun recursiveRunTapIsBlockedOnlyWhenZeroTapItselfIsForeground() {
        val ownPackage = BuildConfig.APPLICATION_ID
        val zeroTapScreen = "App: ZeroTap AI\nPackage: $ownPackage\nActive window: ZeroTap AI"
        val godotScreen = "App: Godot\nPackage: org.godotengine.editor\nActive window: Project Manager"

        assertEquals(ownPackage, extractObservedAppPackage(zeroTapScreen))
        assertTrue(isZeroTapSelfRunControl(ownPackage, "Run"))
        assertFalse(isZeroTapSelfRunControl("org.godotengine.editor", "Run"))
        assertFalse(isZeroTapSelfRunControl(ownPackage, "Open StarterCity"))
        assertNull(extractObservedAppPackage("SCREEN_OBSERVATION_ERROR: unavailable"))
        assertFalse(isZeroTapSelfRunControl(extractObservedAppPackage(godotScreen).orEmpty(), "Run"))
    }


    @Test
    fun normalTaskTapRequiresTheSameFreshlyObservedForegroundApp() {
        val godotScreen =
            "App: Godot\nPackage: org.godotengine.editor\nActive window: Project Manager"
        val changedToZeroTap =
            "App: ZeroTap AI\nPackage: ${BuildConfig.APPLICATION_ID}\nActive window: ZeroTap AI"
        val changedToSettings =
            "App: Settings\nPackage: com.android.settings\nActive window: App info"
        val unknownPackage =
            "App: Unknown\nPackage: unavailable\nActive window: untitled"

        assertTrue(canDispatchControlFromObservedApp(godotScreen, godotScreen, "Run"))
        assertFalse(canDispatchControlFromObservedApp(godotScreen, changedToZeroTap, "Run"))
        assertFalse(canDispatchControlFromObservedApp(godotScreen, changedToSettings, "Run"))
        assertFalse(canDispatchControlFromObservedApp(godotScreen, unknownPackage, "Run"))
        assertFalse(
            canDispatchControlFromObservedApp(
                "SCREEN_OBSERVATION_ERROR: unavailable",
                godotScreen,
                "Run"
            )
        )
        assertFalse(canDispatchControlFromObservedApp(changedToZeroTap, changedToZeroTap, "Run"))
        assertTrue(
            canDispatchControlFromObservedApp(
                changedToZeroTap,
                changedToZeroTap,
                "Tools and setup"
            )
        )
    }
    @Test
    fun blenderScreenshotHandoffRejectsStaleMismatchedOrOversizedFrames() {
        val capturedAt = 10_000L
        assertTrue(
            BlenderScreenshotHandoff.isFreshForSameForegroundApp(
                "com.blender.android", "com.blender.android", capturedAt, capturedAt + 20_000L, 2048
            )
        )
        assertFalse(
            BlenderScreenshotHandoff.isFreshForSameForegroundApp(
                "com.blender.android", "com.android.settings", capturedAt, capturedAt + 100L, 2048
            )
        )
        assertFalse(
            BlenderScreenshotHandoff.isFreshForSameForegroundApp(
                "com.blender.android", "com.blender.android", capturedAt, capturedAt + 45_001L, 2048
            )
        )
        assertFalse(
            BlenderScreenshotHandoff.isFreshForSameForegroundApp(
                "com.blender.android", "com.blender.android", capturedAt, capturedAt - 1L, 2048
            )
        )
        assertFalse(
            BlenderScreenshotHandoff.isFreshForSameForegroundApp(
                "com.blender.android", "com.blender.android", capturedAt, capturedAt + 100L,
                BlenderScreenshotHandoff.MAX_SCREENSHOT_BYTES + 1
            )
        )
        assertFalse(
            BlenderScreenshotHandoff.isFreshForSameForegroundApp(
                " ", "com.blender.android", capturedAt, capturedAt + 100L, 2048
            )
        )
    }

    @Test
    fun blenderScreenshotShareIntentIncludesImageTextAndTemporaryReadGrant() {
        val imageUri = android.net.Uri.parse("content://com.originalstudio.zerotapai.fileprovider/zerotap-shares/frame.jpg")
        val prompt = "Review this Blender screenshot visually."
        val intent = BlenderScreenshotHandoff.createShareIntent(
            chatGptPackageName = "com.openai.chatgpt",
            imageUri = imageUri,
            prompt = prompt
        )
        assertEquals(android.content.Intent.ACTION_SEND, intent.action)
        assertEquals("image/jpeg", intent.type)
        assertEquals("com.openai.chatgpt", intent.getPackage())
        assertEquals(imageUri, intent.getParcelableExtra(android.content.Intent.EXTRA_STREAM))
        assertEquals(prompt, intent.getStringExtra(android.content.Intent.EXTRA_TEXT))
        assertEquals(imageUri, intent.clipData?.getItemAt(0)?.uri)
        assertTrue(intent.flags and android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION != 0)
        assertTrue(intent.flags and android.content.Intent.FLAG_ACTIVITY_NEW_TASK != 0)
    }

}
