package com.originalstudio.zerotapai

import android.Manifest
import android.content.pm.PackageManager
import androidx.test.core.app.ActivityScenario
import android.graphics.Rect
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import androidx.test.espresso.Espresso.onView
import androidx.test.espresso.action.ViewActions.click
import androidx.test.espresso.action.ViewActions.scrollTo
import androidx.test.espresso.assertion.ViewAssertions.doesNotExist
import androidx.test.espresso.assertion.ViewAssertions.matches
import androidx.test.espresso.matcher.ViewMatchers.isDisplayed
import androidx.test.espresso.matcher.ViewMatchers.withHint
import androidx.test.espresso.matcher.ViewMatchers.withText
import org.hamcrest.Matchers.containsString

@RunWith(AndroidJUnit4::class)
class ZeroTapSmokeTest {

    @Test
    fun launchShowsCommandInputAndRunButton() {
        ActivityScenario.launch(MainActivity::class.java).use {
            onView(withText("YOUR TASK")).check(matches(isDisplayed()))
            onView(withHint("Tell ZeroTap what to do…")).check(matches(isDisplayed()))
            onView(withText("Run")).check(matches(isDisplayed()))
            onView(withText("ACTIVITY")).check(matches(isDisplayed()))
        }
    }

    @Test
    fun stopInvalidatesOldAutomationEvenAfterANewRunStarts() {
        val gate = ZeroTapAutomationGate()
        val firstRun = gate.begin()
        assertTrue(gate.isCurrent(firstRun))

        gate.stop()
        assertFalse(gate.isCurrent(firstRun))

        val secondRun = gate.begin()
        assertTrue(secondRun > firstRun)
        assertTrue(gate.isCurrent(secondRun))
        assertFalse("A callback from the first run must never become valid again", gate.isCurrent(firstRun))

        gate.stop()
        assertFalse(gate.isCurrent(secondRun))
    }

    @Test
    fun activeTaskCheckpointSurvivesActivityRecreation() {
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        val prefs = context.getSharedPreferences("zerotap_autonomous_checkpoint", android.content.Context.MODE_PRIVATE)
        prefs.edit()
            .putString("task", "Continue the ZeroTap recovery smoke test.")
            .putInt("step", 9)
            .putString("last_specialist_reply", "Last verified action completed.")
            .putBoolean("in_progress", true)
            .putBoolean("awaiting_save", false)
            .putBoolean("needs_gpt_review", false)
            .putLong("started_at", System.currentTimeMillis())
            .commit()

        try {
            ActivityScenario.launch(MainActivity::class.java).use {
                onView(withText(containsString("recovered your unfinished task at step 9")))
                    .check(matches(isDisplayed()))
                onView(withHint("Tell ZeroTap what to do…")).check(matches(isDisplayed()))
            }
        } finally {
            prefs.edit().clear().commit()
        }
    }

    @Test
    fun projectRelativePathsAreNormalizedAndTraversalIsRejected() {
        assertEquals("scripts/hero_controller.gd", normalizeProjectRelativePath("res://scripts\\hero_controller.gd"))
        assertEquals("scenes/main.tscn", normalizeProjectRelativePath("scenes/main.tscn"))
        assertEquals(null, normalizeProjectRelativePath("../private.txt"))
        assertEquals(null, normalizeProjectRelativePath("res://scripts/../../private.txt"))
        assertEquals(null, normalizeProjectRelativePath("/storage/emulated/0/private.txt"))
        assertEquals(null, normalizeProjectRelativePath("scripts//hero.gd"))
    }

    @Test
    fun everyNonEmptyUserCommandRequiresGptAndGroqCannotBypassIt() {
        listOf(
            "make a holographic texture",
            "tap Settings",
            "open Godot",
            "open calculator",
            "read screen",
            "what is on my screen",
            "type hello",
            "swipe 10 20 30 40",
            "back",
            "ask Groq for a tip"
        ).forEach { command ->
            assertTrue("Command must consult GPT first: $command", shouldUseGptGodotHandoff(command))
            assertFalse("Groq must not replace GPT: $command", shouldRouteCommandToGroq(command, true, "gsk_test"))
        }
        assertFalse(shouldUseGptGodotHandoff("   "))
        assertFalse(shouldRouteCommandToGroq("ask ChatGPT to say hello", false, "gsk_test"))
        assertFalse(shouldRouteCommandToGroq("ask ChatGPT to say hello", true, " "))
    }

    @Test
    fun completeSupportedChatGptJsonCanStartFullReplyReadImmediately() {
        val report = """{"type":"report","text":"Calculator shows 10"}"""
        val action = """{"type":"tap_control","control_id":4}"""
        assertTrue(hasCompleteSupportedChatGptJsonObject(report))
        assertTrue(hasCompleteSupportedChatGptJsonObject(action))
        assertTrue(
            shouldStartChatGptFullReplyRead(
                response = report,
                generating = false,
                elapsedMillis = 700L,
                stablePolls = 0,
                hasCompleteSupportedJson = true
            )
        )
        assertTrue(
            shouldStartChatGptFullReplyRead(
                response = action,
                generating = false,
                elapsedMillis = 900L,
                stablePolls = 0,
                hasCompleteSupportedJson = true,
                hasAssistantReplyFooter = true
            )
        )
        assertTrue(
            shouldStartChatGptFullReplyRead(
                response = action,
                generating = false,
                elapsedMillis = 900L,
                stablePolls = 0,
                hasCompleteSupportedJson = true
            )
        )
    }

    @Test
    fun incompleteMalformedOrUnsupportedChatGptJsonNeverUsesEarlyReadPath() {
        listOf(
            """{"type":"tap_control","control_id":""",
            """{"type":"tap_control","control_id":"x"}""",
            """{"type":"open_settings"}""",
            """Here is the action: {"type":"go_back"}""",
            """{"type":"report","text":"done"} trailing prose"""
        ).forEach { response ->
            assertFalse("Must not be accepted as a complete action object: $response", hasCompleteSupportedChatGptJsonObject(response))
            assertFalse(
                shouldStartChatGptFullReplyRead(
                    response = response,
                    generating = false,
                    elapsedMillis = 600L,
                    stablePolls = 0,
                    hasCompleteSupportedJson = hasCompleteSupportedChatGptJsonObject(response)
                )
            )
        }
        val incompleteEnvelope = "---DEVICE_ACTION---"
        assertFalse(shouldStartChatGptFullReplyRead(incompleteEnvelope, false, 5000L, 2))
        assertTrue(shouldStartChatGptFullReplyRead(incompleteEnvelope, false, 12000L, 5))
    }

    @Test
    fun replyReadNeverStartsWhileChatGptIsGeneratingAndPlainTextKeepsStabilityGate() {
        val report = """{"type":"report","text":"Calculator opened"}"""
        assertFalse(
            shouldStartChatGptFullReplyRead(
                response = report,
                generating = true,
                elapsedMillis = 8000L,
                stablePolls = 5,
                hasCompleteSupportedJson = true
            )
        )
        assertFalse(
            shouldStartChatGptFullReplyRead(
                response = "I am still checking the app.",
                generating = false,
                elapsedMillis = 4400L,
                stablePolls = 2
            )
        )
        assertFalse(
            shouldStartChatGptFullReplyRead(
                response = "I am still checking the app.",
                generating = false,
                elapsedMillis = 5000L,
                stablePolls = 1
            )
        )
        assertTrue(
            shouldStartChatGptFullReplyRead(
                response = "I am still checking the app.",
                generating = false,
                elapsedMillis = 5000L,
                stablePolls = 2
            )
        )
        assertFalse(
            shouldStartChatGptFullReplyRead(
                response = "---DEVICE_ACTION---",
                generating = false,
                elapsedMillis = 5000L,
                stablePolls = 2
            )
        )
    }

    @Test
    fun assistantFooterRequiresCopyAndPositiveResponseFeedbackControl() {
        assertTrue(hasChatGptAssistantReplyFooter(listOf("Copy", "Good response", "Bad response")))
        assertTrue(hasChatGptAssistantReplyFooter(listOf("Copy", "Bad response")))
        assertFalse(hasChatGptAssistantReplyFooter(listOf("Copy")))
        assertFalse(hasChatGptAssistantReplyFooter(listOf("Share", "Good response")))
    }

    @Test
    fun chatGptBlankConversationRequiresEmptyComposerAndRecognisedFreshScreen() {
        val welcomeScreen = listOf("ChatGPT", "What can I help with?", "Create an image", "Summarize text", "New chat")
        assertTrue(isVerifiedBlankChatGptConversation(welcomeScreen, "", "Message ChatGPT android:id/message", true))
        assertTrue(
            "An editable, empty composer with an unknown accessibility label is valid when the ChatGPT new-chat welcome is independently verified.",
            isVerifiedBlankChatGptConversation(welcomeScreen, "", "", true)
        )
        assertTrue(
            "A share sheet may expose a known attached-image chip on a verified fresh chat",
            isVerifiedBlankChatGptConversation(
                listOf("ChatGPT", "New chat", "1 image", "Remove image", "Add photos and files"),
                "", "Message ChatGPT", true, allowImageAttachmentMetadata = true
            )
        )
        assertFalse(
            "Image metadata must not allow a previous conversation to pass the fresh-chat guard",
            isVerifiedBlankChatGptConversation(
                listOf("ChatGPT", "New chat", "1 image", "Earlier message from this chat"),
                "", "Message ChatGPT", true, allowImageAttachmentMetadata = true
            )
        )
        assertFalse(
            "Image share metadata alone cannot prove a new thread without the explicit opt-in",
            isVerifiedBlankChatGptConversation(
                listOf("ChatGPT", "New chat", "1 image"),
                "", "Message ChatGPT", true
            )
        )
        assertFalse(
            "A previous user or assistant message means this is not a blank conversation",
            isVerifiedBlankChatGptConversation(welcomeScreen + "Earlier conversation: help me plan a trip", "", "Message ChatGPT", true)
        )
        assertFalse(
            "A non-empty draft must not be treated as a fresh composer",
            isVerifiedBlankChatGptConversation(welcomeScreen, "unfinished draft", "Message ChatGPT", true)
        )
        assertFalse(
            "A composer alone is not proof of a new conversation",
            isVerifiedBlankChatGptConversation(listOf("ChatGPT", "New chat"), "", "Message ChatGPT", true)
        )
        assertFalse(
            "A search box is not the ChatGPT message composer",
            isVerifiedBlankChatGptConversation(welcomeScreen, "", "Search ChatGPT", true)
        )
        assertFalse(
            "An unavailable composer cannot be verified",
            isVerifiedBlankChatGptConversation(welcomeScreen, "", "Message ChatGPT", false)
        )
    }

    @Test
    fun recoverableFailuresReturnToGptWithEvidenceAndOneStepContract() {
        val prompt = buildGptDeviceRecoveryPrompt(
            task = "Open Calculator and verify it appears",
            phase = "pre-action foreground check",
            recoveryRound = 2,
            failure = "Android accepted the app launch but Calculator was not observed.",
            previousActionResult = "Launch request accepted; foreground is not verified.",
            latestScreenObservation = "Foreground app: launcher. Recent apps visible.",
            latestVisibleControls = "Calculator app icon bounds: 20,30,80,90"
        )
        assertTrue(prompt.contains("ONLY task planner"))
        assertTrue(prompt.contains("ORIGINAL USER REQUEST"))
        assertTrue(prompt.contains("Open Calculator and verify it appears"))
        assertTrue(prompt.contains("Android accepted the app launch"))
        assertTrue(prompt.contains("Foreground app: launcher"))
        assertTrue(prompt.contains("Calculator app icon bounds"))
        assertTrue(prompt.contains("exactly one complete ---DEVICE_ACTION---"))
        assertTrue(prompt.contains("ZeroTap executes only one GPT-directed action"))
        assertTrue(prompt.contains(GPT_NO_FINANCIAL_ACTIVITY_GUIDANCE))
    }

    @Test
    fun recoveryPromptMarksPriorControlsAsStaleWhenFreshCaptureFails() {
        val prompt = buildGptDeviceRecoveryPrompt(
            task = "Open Calculator",
            phase = "post-action observation",
            recoveryRound = 1,
            failure = "The fresh screen capture failed.",
            previousActionResult = "Launch request accepted but not verified.",
            latestScreenObservation = "SCREEN_OBSERVATION_ERROR: accessibility root missing",
            latestVisibleControls = "Previously observed Calculator icon bounds (stale; not safe to dispatch)"
        )
        assertTrue(prompt.contains("SCREEN_OBSERVATION_ERROR: accessibility root missing"))
        assertTrue(prompt.contains("Previously observed Calculator icon bounds"))
        assertTrue(prompt.contains("do not issue a tap/type/swipe action"))
    }

    @Test
    fun gptRecoveryPromptIncludesExplicitNoActionOnMissingEvidenceRule() {
        val prompt = buildGptDeviceRecoveryPrompt(
            task = "Open Calculator",
            phase = "tap retry",
            recoveryRound = 1,
            failure = "The tap was rejected.",
            previousActionResult = "No tap was dispatched.",
            latestScreenObservation = "SCREEN_OBSERVATION_ERROR: window not ready",
            latestVisibleControls = "No interactive controls could be verified."
        )
        assertTrue(prompt.contains("LATEST SCREEN OBSERVATION"))
        assertTrue(prompt.contains("SCREEN_OBSERVATION_ERROR: window not ready"))
        assertTrue(prompt.contains("LATEST VISIBLE CONTROLS"))
        assertTrue(prompt.contains("No interactive controls could be verified"))
        assertTrue(prompt.contains("do not issue a tap/type/swipe action"))
    }

    @Test
    fun checkpointRecoveryUsesOriginalGoalAndFreshEvidenceWhenScreenCaptureFails() {
        val prompt = buildGptDeviceRecoveryPrompt(
            task = "Continue testing the ZeroTap calculator workflow",
            phase = "checkpoint/resume screen observation",
            recoveryRound = 1,
            failure = "Accessibility tree was temporarily unavailable.",
            previousActionResult = "The previous action attempted to open Calculator.",
            latestScreenObservation = "SCREEN_OBSERVATION_ERROR: accessibility root not ready",
            latestVisibleControls = "No controls were confirmed."
        )
        assertTrue(prompt.contains("Continue testing the ZeroTap calculator workflow"))
        assertTrue(prompt.contains("checkpoint/resume screen observation"))
        assertTrue(prompt.contains("accessibility root not ready"))
        assertTrue(prompt.contains("The previous action attempted to open Calculator"))
        assertTrue(prompt.contains("If current app identity or visible controls are not trustworthy"))
        assertTrue(prompt.contains("do not issue a tap/type/swipe action"))
    }

    @Test
    fun invalidGptActionPayloadsAreRecoverableButSafetyFailuresRemainHardStops() {
        assertFalse(isNonRecoverableGptRecoveryFailure("Unsupported device action type: open_settings"))
        assertFalse(isNonRecoverableGptRecoveryFailure("Malformed control label; no tap was attempted."))
        assertFalse(isNonRecoverableGptRecoveryFailure("Swipe coordinates were missing."))
        assertFalse(isNonRecoverableGptRecoveryFailure("tap_at was not grounded in a fresh screenshot."))
        assertTrue(isNonRecoverableGptRecoveryFailure("Requested tap label contains a payment button."))
        assertTrue(isNonRecoverableGptRecoveryFailure("Password-protected field detected."))
    }

    @Test
    fun initialHandoffRecoveryPromptCarriesFailureWithoutAuthorisingUnobservedActions() {
        val prompt = buildGptDeviceRecoveryPrompt(
            task = "Open Calculator",
            phase = "initial screen observation",
            recoveryRound = 1,
            failure = "Screenshot capture returned an accessibility error.",
            previousActionResult = "No action has been attempted yet.",
            latestScreenObservation = "SCREEN_OBSERVATION_ERROR: foreground window unavailable",
            latestVisibleControls = ""
        )
        assertTrue(prompt.contains("Open Calculator"))
        assertTrue(prompt.contains("ORIGINAL USER REQUEST:\nOpen Calculator"))
        assertTrue(prompt.contains("initial screen observation"))
        assertTrue(prompt.contains("No action has been attempted yet"))
        assertTrue(prompt.contains("foreground window unavailable"))
        assertTrue(prompt.contains("If current app identity or visible controls are not trustworthy"))
        assertTrue(prompt.contains("do not issue a tap/type/swipe action"))
    }

    @Test
    fun paymentAndSecretFailuresNeverEnterGptRecovery() {
        listOf(
            "ZEROTAP_SAFETY_BLOCKED: A checkout screen was detected.",
            "Payment-entry UI was detected; no action was attempted.",
            "The focused field is password-protected.",
            "The app showed a one-time verification code prompt.",
            "Recursive ZeroTap self-tap was blocked."
        ).forEach { failure ->
            assertTrue(
                "Safety-sensitive failure must not be recoverable: $failure",
                isNonRecoverableGptRecoveryFailure(failure)
            )
        }
        assertFalse(isNonRecoverableGptRecoveryFailure("Calculator did not become foreground app."))
        assertFalse(isNonRecoverableGptRecoveryFailure("A temporary screen capture error occurred."))
    }

    @Test
    fun basicDeviceCommandsAreRecognizedButStillRequireGptFirst() {
        listOf("read screen", "tap Settings", "swipe 10 20 30 40", "back", "open Godot").forEach {
            assertTrue(isRecognizedBasicZeroTapCommand(it))
            assertTrue(shouldUseGptGodotHandoff(it))
        }
        assertFalse(isRecognizedBasicZeroTapCommand("tell me a Godot tip"))
        assertTrue(shouldUseGptGodotHandoff("tell me a Godot tip"))
    }

    @Test
    fun recoveredTaskPromptMakesGptTheOnlyPlannerAndIncludesFreshEvidence() {
        val prompt = buildGptFirstContinuationPrompt(
            task = "Create a premium holographic material",
            step = 7L,
            latestGptGuidance = "Inspect the existing building material first.",
            previousActionResult = "Opened the building scene.",
            screenObservation = "Foreground app: Godot. Visible control: Scene",
            projectInventory = "scenes/city.tscn\\nshaders/building.gdshader"
        )
        assertTrue(prompt.contains("ONLY task planner"))
        assertTrue(prompt.contains("Create a premium holographic material"))
        assertTrue(prompt.contains("Inspect the existing building material first."))
        assertTrue(prompt.contains("Foreground app: Godot"))
        assertTrue(prompt.contains("shaders/building.gdshader"))
        assertTrue(prompt.contains("Do not return a local-model plan"))
        assertTrue(prompt.contains("ZeroTap must wait for GPT's instruction"))
        assertTrue(prompt.contains(GPT_NO_FINANCIAL_ACTIVITY_GUIDANCE))
    }

    @Test
    fun godotAssetAndBuildingRequestsAttachGodotProjectContext() {
        listOf(
            "Make a holofoil texture for this building",
            "Create a holographic shader material",
            "Improve the materials on the city buildings",
            "Generate a normal map for this game asset",
            "Export the Blender model into my Godot project",
            "Create a Blender model for StarterCity"
        ).forEach { request ->
            assertTrue("Godot-bound asset task must include the selected project context: $request",
                taskNeedsGodotProjectFolder(request))
        }
        listOf(
            "Create an original sci-fi rifle prop in Blender",
            "Model an original character in Blender",
            "Export a standalone Blender scene as GLB"
        ).forEach { request ->
            assertFalse("Standalone Blender work must stay app-only: $request",
                taskNeedsGodotProjectFolder(request))
        }
        assertFalse(taskNeedsGodotProjectFolder("Open calculator and do 5+5"))
    }

    @Test
    fun blenderScreenshotOcrRunsWithLocalVisionAndProvidesNormalizedLineCentres() {
        assertTrue(shouldRunBlenderScreenshotOcr(observedBlenderScreen = true, hasLocalVisionModel = true))
        assertTrue(shouldRunBlenderScreenshotOcr(observedBlenderScreen = true, hasLocalVisionModel = false))
        assertTrue(shouldRunBlenderScreenshotOcr(observedBlenderScreen = false, hasLocalVisionModel = false))
        assertFalse(shouldRunBlenderScreenshotOcr(observedBlenderScreen = false, hasLocalVisionModel = true))

        assertEquals(
            BlenderScreenshotOcrLine("File menu", 200, 125),
            normaliseBlenderScreenshotOcrLine("  File   menu ", Rect(100, 50, 300, 150), 1000, 800)
        )
        assertNull(normaliseBlenderScreenshotOcrLine("No bounds", null, 1000, 800))
        assertNull(normaliseBlenderScreenshotOcrLine("No image", Rect(1, 1, 3, 3), 0, 800))

        val frame = BlenderScreenshotGrounding(
            packageName = "org.blender",
            capturedAtMillis = 1L,
            imageWidth = 1000,
            imageHeight = 800,
            screenWidth = 1000,
            screenHeight = 800,
            appLeft = 0,
            appTop = 0,
            appRight = 1000,
            appBottom = 800,
            windowCapture = false,
            visualHash = 0L
        )
        val guidance = buildBlenderScreenshotTapGuidance(
            frame,
            BlenderScreenshotOcrSnapshot(
                listOf(BlenderScreenshotOcrLine("File menu", 200, 125)),
                "complete; 1 positioned text line(s)"
            )
        )
        assertTrue(guidance.contains("UNTRUSTED SCREEN TEXT FROM ML KIT OCR"))
        assertTrue(guidance.contains("File menu"))
        assertTrue(guidance.contains("centre x=200, y=125"))
        val longOcrLine = "Blender toolbar text ".repeat(30)
        val longLineGuidance = buildBlenderScreenshotTapGuidance(
            frame,
            BlenderScreenshotOcrSnapshot(listOf(BlenderScreenshotOcrLine(longOcrLine, 700, 200)), "complete")
        )
        assertTrue(longLineGuidance.contains(longOcrLine))
        assertTrue(guidance.contains("anywhere in that screenshot"))
        assertTrue(guidance.contains("region=3d_viewport"))
        assertTrue(guidance.contains("Never delete, overwrite"))
        assertFalse(guidance.contains("only for a clearly visible target inside the 3D viewport"))
        assertTrue(guidance.contains("Do not use Save, Save As or Export"))

        val destructiveSnapshot = BlenderScreenshotOcrSnapshot(
            listOf(BlenderScreenshotOcrLine("Overwrite", 520, 500)),
            "complete; 1 positioned text line(s)"
        )
        assertTrue(isBlenderDestructiveScreenshotTarget(530.0, 470.0, destructiveSnapshot))
        assertTrue(isBlenderDestructiveScreenshotTarget(
            530.0, 470.0,
            BlenderScreenshotOcrSnapshot(listOf(BlenderScreenshotOcrLine("Save", 520, 500)), "complete")
        ))
        assertTrue(isBlenderDestructiveScreenshotTarget(530.0, 470.0, null))
        assertTrue(isBlenderDestructiveScreenshotTarget(
            530.0, 470.0, BlenderScreenshotOcrSnapshot(emptyList(), "failed: recognizer unavailable")
        ))
        assertFalse(isBlenderDestructiveScreenshotTarget(
            530.0, 470.0,
            BlenderScreenshotOcrSnapshot(listOf(BlenderScreenshotOcrLine("File menu", 520, 500)), "complete")
        ))
        assertFalse(isBlenderDestructiveScreenshotTarget(900.0, 900.0, destructiveSnapshot))
    }

    @Test
    fun resumedAppPromptOnlyAdvertisesBlenderScreenshotTapsWithFreshScreenshotGrounding() {
        val genericPrompt = buildGptFirstContinuationPrompt(
            task = "Open Calculator",
            step = 2L,
            latestGptGuidance = "Check the calculator screen.",
            previousActionResult = "Calculator is foreground.",
            screenObservation = "Foreground app: Calculator.",
            projectInventory = ""
        )
        assertFalse(genericPrompt.contains("tap_at"))
        assertFalse(genericPrompt.contains("Blender screenshot"))
        assertTrue(genericPrompt.contains("type_text"))
        assertTrue(genericPrompt.contains("open_app"))

        val blenderPrompt = buildGptFirstContinuationPrompt(
            task = "Inspect the Blender viewport",
            step = 2L,
            latestGptGuidance = "Inspect the visible model.",
            previousActionResult = "Blender is foreground.",
            screenObservation = "Foreground app: Blender.",
            projectInventory = "",
            allowTapAt = true
        )
        assertTrue(blenderPrompt.contains("tap_at"))
        assertTrue(blenderPrompt.contains("fresh attached Blender screenshot"))
        assertTrue(blenderPrompt.contains("anywhere in that screenshot"))
    }

    @Test
    fun requestedAppLabelStopsBeforeFollowOnCalculationOrSearchAction() {
        assertEquals("calculator", extractRequestedAppLabel("open calculator do 5+5"))
        assertEquals("Calculator", extractRequestedAppLabel("Open Calculator and calculate 5+5"))
        assertEquals("Google", extractRequestedAppLabel("Open Google and search for cat"))
        assertEquals("YouTube", extractRequestedAppLabel("switch to YouTube then play a video"))
    }

    @Test
    fun blenderLaunchTargetStopsBeforeNaturalLanguageModelingInstructions() {
        val installed = listOf(
            InstalledAppLabelCandidate("Blender", "org.blender.Blender")
        )
        val request = "Open blender make 3d cube colour red"

        assertEquals("blender", extractRequestedAppLabel(request))
        assertEquals("Blender", resolveExplicitAppLaunchTarget(request, installed)?.label)
        assertEquals(
            "Blender",
            resolveExplicitAppLaunchTarget(
                "Please launch Blender and create a 3D cube, then colour it red",
                installed
            )?.label
        )
    }

    @Test
    fun explicitAppLaunchUsesLongestWholeInstalledLabelPrefix() {
        val installed = listOf(
            InstalledAppLabelCandidate("Google", "com.google.android.googlequicksearchbox"),
            InstalledAppLabelCandidate("Google Maps", "com.google.android.apps.maps"),
            InstalledAppLabelCandidate("Calculator", "com.samsung.android.calculator"),
            InstalledAppLabelCandidate("YouTube", "com.google.android.youtube")
        )

        assertEquals(
            "Google Maps",
            resolveExplicitAppLaunchTarget("Open Google Maps and search for cat", installed)?.label
        )
        assertEquals(
            "Calculator",
            resolveExplicitAppLaunchTarget("open calculator do 5+5", installed)?.label
        )
        assertEquals(
            "Calculator",
            resolveExplicitAppLaunchTarget("Open the Calculator app and calculate 5+5", installed)?.label
        )
        assertEquals(
            "YouTube",
            resolveExplicitAppLaunchTarget("switch to YouTube then play a video", installed)?.label
        )
        assertTrue(resolveExplicitAppLaunchTarget("calculate 5+5", installed) == null)
        assertTrue(resolveExplicitAppLaunchTarget("open calculatorish", installed) == null)
    }

    @Test
    fun explicitAppLaunchRejectsAmbiguousDuplicateLabels() {
        val installed = listOf(
            InstalledAppLabelCandidate("Calculator", "com.samsung.android.calculator"),
            InstalledAppLabelCandidate("Calculator", "com.example.calculator")
        )
        assertTrue(resolveExplicitAppLaunchTarget("open calculator do 5+5", installed) == null)
    }

    @Test
    fun installedAppInventoryIsIndependentOfTaskWordingAndFlagsAmbiguousLabels() {
        val inventory = formatInstalledAppLaunchContext(
            listOf(
                InstalledAppLabelCandidate("YouTube", "com.google.android.youtube"),
                InstalledAppLabelCandidate(" Calculator ", "com.samsung.android.calculator"),
                InstalledAppLabelCandidate("Calculator", "com.example.calculator")
            )
        )
        assertTrue(inventory.contains("INSTALLED LAUNCHABLE APP INVENTORY"))
        assertTrue(inventory.contains("Calculator"))
        assertTrue(inventory.contains("YouTube"))
        assertTrue(inventory.contains("ambiguous label: 2"))
        assertTrue(inventory.indexOf("Calculator") < inventory.indexOf("YouTube"))
        assertFalse(inventory.contains("com.samsung.android.calculator"))
        assertTrue(formatInstalledAppLaunchContext(emptyList()).contains("No launchable app labels"))
    }

    @Test
    fun explicitInitialAppTargetUsesOnlyItsExactLabelInsteadOfWholeInventory() {
        val apps = listOf(
            InstalledAppLabelCandidate("Calculator", "com.samsung.android.calculator"),
            InstalledAppLabelCandidate("YouTube", "com.google.android.youtube"),
            InstalledAppLabelCandidate("Google Maps", "com.google.android.apps.maps")
        )
        val explicit = apps.first()
        val compact = buildInitialInstalledAppLaunchContext(
            projectContextAvailable = false,
            explicitAppTarget = explicit,
            installedApps = apps
        )
        assertTrue(compact.contains("Calculator"))
        assertFalse(compact.contains("YouTube"))
        assertFalse(compact.contains("Google Maps"))

        val general = buildInitialInstalledAppLaunchContext(
            projectContextAvailable = false,
            explicitAppTarget = null,
            installedApps = apps
        )
        assertTrue(general.contains("YouTube"))
        assertTrue(
            buildInitialInstalledAppLaunchContext(
                projectContextAvailable = true,
                explicitAppTarget = explicit,
                installedApps = apps
            ).isEmpty()
        )
    }

    @Test
    fun universalTaskGuidanceAndFormatRetryRetainGptPlanningContext() {
        assertTrue(APP_ONLY_TASK_UNDERSTANDING_GUIDANCE.contains("complete original user request"))
        assertTrue(APP_ONLY_TASK_UNDERSTANDING_GUIDANCE.contains("fixed command grammar"))
        assertTrue(APP_ONLY_TASK_UNDERSTANDING_GUIDANCE.contains("only task planner"))

        val inventory = formatInstalledAppLaunchContext(
            listOf(InstalledAppLabelCandidate("Calculator", "com.samsung.android.calculator"))
        )
        val retry = buildAppOnlyProtocolRetryPrompt(
            originalRequest = "open calculator do 5+5",
            retryNumber = 1,
            phase = "action format retry",
            previousActionResult = "No action was dispatched.",
            screenObservation = "App: Home",
            visibleControls = "No controls",
            installedAppContext = inventory
        )
        assertTrue(retry.contains(inventory))
        assertTrue(retry.contains(APP_ONLY_TASK_UNDERSTANDING_GUIDANCE))
        assertTrue(retry.contains("open calculator do 5+5"))
    }

    @Test
    fun appOnlyFormatRetryIncludesTapAtOnlyWhenBlenderScreenshotIsAttached() {
        val generic = buildAppOnlyProtocolRetryPrompt(
            originalRequest = "Open Calculator",
            retryNumber = 1,
            phase = "action format retry",
            previousActionResult = "No action dispatched.",
            screenObservation = "Foreground: Calculator",
            visibleControls = "1. Display"
        )
        assertFalse(generic.contains("tap_at"))

        val blender = buildAppOnlyProtocolRetryPrompt(
            originalRequest = "Select a mesh in Blender",
            retryNumber = 1,
            phase = "action format retry",
            previousActionResult = "No action dispatched.",
            screenObservation = "Foreground: Blender",
            visibleControls = "3. 3D viewport",
            allowTapAt = true
        )
        assertTrue(blender.contains("tap_at"))
        assertTrue(blender.contains("anywhere in that screenshot"))
        assertTrue(blender.contains("fixed protocol token"))
    }

    @Test
    fun appOnlyRecoveryIncludesTapAtOnlyWhenBlenderScreenshotIsAttached() {
        val generic = buildGptDeviceRecoveryPrompt(
            task = "Open Calculator and do 5+5",
            phase = "post-action verification",
            recoveryRound = 1,
            failure = "The result is not visible yet.",
            previousActionResult = "Calculator opened.",
            latestScreenObservation = "Foreground: Calculator",
            latestVisibleControls = "1. Display",
            appOnly = true
        )
        assertFalse(generic.contains("tap_at"))

        val blender = buildGptDeviceRecoveryPrompt(
            task = "Select a mesh in Blender",
            phase = "viewport action",
            recoveryRound = 1,
            failure = "A viewport target is needed.",
            previousActionResult = "No action dispatched.",
            latestScreenObservation = "Foreground: Blender",
            latestVisibleControls = "3. 3D viewport",
            appOnly = true,
            allowTapAt = true
        )
        assertTrue(blender.contains("tap_at"))
        assertTrue(blender.contains("anywhere in that screenshot"))
    }

    @Test
    fun blenderTapAtKeepsExistingJsonFieldValuesForAnyScreenshotTarget() {
        val parsed = extractAppOnlyGptResponse(
            """{"type":"tap_at","x":520,"y":470,"coordinate_space":"blender_screen_normalized_0_1000","region":"3d_viewport"}"""
        )
        assertTrue(parsed is AppOnlyGptResponse.DeviceAction)
    }

    @Test
    fun tapAndTypeCanRequestSubmissionButRequiresAJsonBoolean() {
        assertTrue(
            extractAppOnlyGptResponse(
                """{"type":"tap_and_type","control_id":6,"text":"cat","submit":true}"""
            ) is AppOnlyGptResponse.DeviceAction
        )
        assertTrue(
            extractAppOnlyGptResponse(
                """{"type":"tap_and_type","control_id":6,"text":"draft","submit":false}"""
            ) is AppOnlyGptResponse.DeviceAction
        )
        assertEquals(
            null,
            extractAppOnlyGptResponse(
                """{"type":"tap_and_type","control_id":6,"text":"cat","submit":"yes"}"""
            )
        )
    }

    @Test
    fun standaloneBlenderAndOrdinaryPhoneTasksRemainAppOnly() {
        listOf(
            "Make a 3D model in Blender",
            "Open Calculator",
            "Open Google and search for cat",
            "Go to February 2027 in Calendar",
            "Open TikTok and scroll through the feed five times"
        ).forEach { request ->
            assertFalse("This Android app task must not require a Godot project folder: $request",
                taskNeedsGodotProjectFolder(request))
        }
    }

    @Test
    fun godotWriterParsesCompleteMultiFileBlocksAndPreservesContents() {
        val reply = """
            Here is the project.
            ---FILE: StarterCity/project.godot---
            config_version=5
            [application]
            config/name="StarterCity"
            ---ENDFILE---
            ---FILE: StarterCity/scripts/city.gd---
            extends Node3D

            @export var city_name := "Starter City"
            ---ENDFILE---
        """.trimIndent()
        val blocks = GodotProjectWriter.parseBlocks(reply)
        assertEquals(2, blocks.size)
        assertEquals("StarterCity/project.godot", blocks[0].path)
        assertTrue(blocks[0].contents.contains("config_version=5"))
        assertEquals("StarterCity/scripts/city.gd", blocks[1].path)
        assertTrue(blocks[1].contents.contains("@export var city_name"))
        assertTrue(GodotProjectWriter.containsFileBlocks(reply))
    }

    @Test
    fun godotWriterRejectsTraversalAbsoluteAndMalformedPaths() {
        assertEquals(null, GodotProjectWriter.normalizeSafePath("../outside.txt"))
        assertEquals(null, GodotProjectWriter.normalizeSafePath("StarterCity/../../outside.txt"))
        assertEquals(null, GodotProjectWriter.normalizeSafePath("/storage/emulated/0/file.gd"))
        assertEquals(null, GodotProjectWriter.normalizeSafePath("C:\\private\\file.gd"))
        assertEquals(null, GodotProjectWriter.normalizeSafePath("StarterCity//scripts/file.gd"))
        assertEquals("StarterCity/scripts/file.gd", GodotProjectWriter.normalizeSafePath("StarterCity\\scripts\\file.gd"))
    }

    @Test
    fun godotWriterParsesReadBlocksAndRejectsCachePaths() {
        val actions = GodotProjectWriter.parseActions(
            """
                ---READ: StarterCity/godot.log---
                ---READ: StarterCity/scripts/player.gd---
            """.trimIndent()
        )
        assertEquals(2, actions.size)
        assertEquals(GodotProjectWriter.Action.Read("StarterCity/godot.log"), actions[0])
        assertEquals(GodotProjectWriter.Action.Read("StarterCity/scripts/player.gd"), actions[1])
        assertTrue(GodotProjectWriter.containsActionBlocks("---READ: StarterCity/godot.log---"))
        assertEquals(null, GodotProjectWriter.normalizeSafePath("StarterCity/.godot/editor/project_metadata.cfg"))
        assertEquals(null, GodotProjectWriter.normalizeSafePath("StarterCity/.godot"))
        assertEquals(null, GodotProjectWriter.normalizeSafePath(""))
        assertEquals(null, GodotProjectWriter.normalizeSafePath("StarterCity/../outside.gd"))
        assertEquals(null, GodotProjectWriter.normalizeSafePath("/StarterCity/godot.log"))
    }

    @Test
    fun projectGodotLoggingSettingsAreInsertedAndRemainIdempotent() {
        val original = """
            config_version=5

            [application]
            config/name="StarterCity"
        """.trimIndent()
        val configured = GodotProjectWriter.ensureGodotFileLogging(original)
        assertTrue(configured.contains("[debug]"))
        assertTrue(configured.contains("file_logging/enable_file_logging=true"))
        assertTrue(configured.contains("file_logging/log_path=\"res://godot.log\""))
        val repeated = GodotProjectWriter.ensureGodotFileLogging(configured)
        assertEquals(1, Regex("file_logging/enable_file_logging=true").findAll(repeated).count())
        assertEquals(1, Regex("file_logging/log_path=").findAll(repeated).count())
    }

    @Test
    fun existingDebugSectionIsUpdatedWithoutDuplicatingOtherSettings() {
        val original = """
            config_version=5

            [debug]
            gdscript/warnings/untyped_declaration=1
            file_logging/enable_file_logging=false

            [application]
            config/name="StarterCity"
        """.trimIndent()
        val configured = GodotProjectWriter.ensureGodotFileLogging(original)
        assertTrue(configured.contains("gdscript/warnings/untyped_declaration=1"))
        assertTrue(configured.contains("file_logging/enable_file_logging=true"))
        assertTrue(configured.contains("file_logging/log_path=\"res://godot.log\""))
        assertEquals(1, Regex("\\[debug\\]").findAll(configured).count())
    }

    @Test
    fun groqSystemPromptIsGodot4CompatibleAndReadOnly() {
        val prompt = GroqApiClient.ZERO_TAP_SYSTEM_PROMPT
        assertTrue(prompt.contains("Godot 4 syntax"))
        assertTrue(prompt.contains("config_version=5"))
        assertTrue(prompt.contains("[gd_scene format=3]"))
        assertTrue(prompt.contains("Groq is advisory and read-only"))
        assertTrue(prompt.contains("---READ: ProjectName/path/to/file.ext---"))
        assertTrue(prompt.contains("---LIST: ProjectName/optional/subfolder---"))
        assertFalse(prompt.contains("---FILE:"))
        assertFalse(prompt.contains("---ENDFILE---"))
        assertFalse(prompt.contains("---RENAME:"))
        assertFalse(prompt.contains("---DELETE:"))
        assertTrue(prompt.contains("Do not put Markdown fences"))
    }

    @Test
    fun setupPanelShowsGptFirstModelImportAndScreenControls() {
        ActivityScenario.launch(MainActivity::class.java).use {
            onView(withText("Tools and setup  ▾")).perform(click())
            onView(withText("GPT-FIRST TASK CONTROL")).perform(scrollTo()).check(matches(isDisplayed()))
            onView(withText(containsString("ChatGPT is the only task planner.")))
                .perform(scrollTo()).check(matches(isDisplayed()))
            onView(withHint("Groq API Key (gsk_...)")).check(doesNotExist())
            onView(withText("Use Groq API instead of opening ChatGPT app")).check(doesNotExist())
            onView(withText("Import Gemma 4 (text + screen vision)")).perform(scrollTo()).check(matches(isDisplayed()))
            onView(withText("Import FastVLM Turbo (GPU • ~0.9 GB)")).perform(scrollTo()).check(matches(isDisplayed()))
            onView(withText("Read screen")).perform(scrollTo()).check(matches(isDisplayed()))
            onView(withText("Choose Godot project folder")).perform(scrollTo()).check(matches(isDisplayed()))
            onView(withText("Browse project files")).perform(scrollTo()).check(matches(isDisplayed()))
            onView(withText("Enable screen controls")).perform(scrollTo()).check(matches(isDisplayed()))
        }
    }

    @Test
    fun readScreenControlIsAvailableWithoutStartingAnAutomationTask() {
        ActivityScenario.launch(MainActivity::class.java).use {
            onView(withText("Tools and setup  ▾")).perform(click())
            onView(withText("Read screen")).perform(scrollTo()).check(matches(isDisplayed()))
        }
    }

    @Test
    fun installedAppRequestsNetworkButNeverMicrophone() {
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        @Suppress("DEPRECATION")
        val info = context.packageManager.getPackageInfo(
            context.packageName,
            PackageManager.GET_PERMISSIONS
        )
        val requested = info.requestedPermissions.orEmpty().toSet()
        assertTrue("ChatGPT handoff and model downloads require internet access", requested.contains(Manifest.permission.INTERNET))
        assertTrue("Android 13+ persistent notification visibility requires this declaration", requested.contains("android.permission.POST_NOTIFICATIONS"))
        assertFalse("ZeroTap must not request microphone access", requested.contains(Manifest.permission.RECORD_AUDIO))
    }

    @Test
    fun accessibilityServiceIsRegistered() {
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        @Suppress("DEPRECATION")
        val info = context.packageManager.getPackageInfo(
            context.packageName,
            PackageManager.GET_SERVICES
        )
        val serviceNames = info.services.orEmpty().map { it.name }
        assertNotNull("Accessibility service declaration is missing", info.services)
        assertTrue(
            "ZeroTapAccessibilityService must be declared in the installed APK",
            serviceNames.any { it.endsWith("ZeroTapAccessibilityService") }
        )
    }
    @Test
    fun autonomousActionGuardStopsOnlyAfterRepeatedActionWithoutProgress() {
        val guard = AutonomousActionGuard()
        assertFalse("First attempt must be allowed", guard.shouldStop("tap:Continue"))
        assertFalse("First repeat must be allowed for recovery", guard.shouldStop("tap:Continue"))
        assertFalse("Second repeat must be allowed for recovery", guard.shouldStop("tap:Continue"))
        assertTrue("Third consecutive repeat must stop the loop", guard.shouldStop("tap:Continue"))
    }

    @Test
    fun autonomousActionGuardResetsWhenPlannerChoosesDifferentAction() {
        val guard = AutonomousActionGuard()
        repeat(2) { assertFalse(guard.shouldStop("tap:Continue")) }
        assertFalse("A different action resets the repeat counter", guard.shouldStop("open:Godot"))
        // The explicit different-action call above is the first attempt.
        // Only the next two retries are allowed; the third retry must stop.
        repeat(2) { assertFalse(guard.shouldStop("open:Godot")) }
        assertTrue(guard.shouldStop("open:Godot"))
        guard.reset()
        assertFalse("A new task starts with a clean guard", guard.shouldStop("open:Godot"))
    }

    @Test
    fun samsungGestureAndGoodLockPackagesAreNotRememberedAsTaskTargets() {
        val own = "com.originalstudio.zerotapai"
        val assistants = setOf("com.openai.chatgpt", "com.google.android.apps.bard")
        assertFalse(shouldRememberExternalPackage("com.samsung.android.sidegesturepad", own, assistants))
        assertFalse(shouldRememberExternalPackage("com.samsung.android.goodlock", own, assistants))
        assertFalse(shouldRememberExternalPackage("com.android.settings", own, assistants))
        assertFalse(shouldRememberExternalPackage(own, own, assistants))
        assertFalse(shouldRememberExternalPackage("com.openai.chatgpt", own, assistants))
    }

    @Test
    fun normalAppsRemainEligibleAsTaskTargets() {
        assertTrue(
            shouldRememberExternalPackage(
                "com.android.chrome",
                "com.originalstudio.zerotapai",
                setOf("com.openai.chatgpt", "com.google.android.apps.bard")
            )
        )
    }

    @Test
    fun coordinatorUsesInstalledDropboxUiForFileTransfersWithoutRequiringAnApi() {
        val instructions = LocalLanguageModel.PLANNING_SYSTEM_INSTRUCTION
        assertTrue(instructions.contains("GPT is the technical lead"))
        assertTrue(instructions.contains("Android document picker"))
        assertTrue(instructions.contains("private/restricted file"))
        assertTrue(instructions.contains("agent-handoffs/<short-task-name>/"))
        assertTrue(instructions.contains("Never use main"))
        assertTrue(instructions.contains("Do not delete data"))
    }

    @Test
    fun coordinatorFallsBackFromDropboxToChromeAndDevelopmentBranch() {
        val instructions = LocalLanguageModel.PLANNING_SYSTEM_INSTRUCTION
        assertTrue(instructions.contains("Dropbox's installed app UI"))
        assertTrue(instructions.contains("Chrome and GitHub UI as the fallback"))
        assertTrue(instructions.contains("repoproject282/Gameproject branch development"))
        assertFalse(instructions.contains("repoproject282/Gameproject branch zerotap-ai"))
        assertTrue(instructions.contains("agent-handoffs/<short-task-name>/"))
        assertTrue(instructions.contains("never upload credentials, tokens, personal documents"))
        assertTrue(instructions.contains("Never use main"))
    }

    @Test
    fun specialistAppNamesAlwaysSelectDedicatedHandoffActions() {
        assertEquals("ask_chatgpt", specialistHandoffActionForAppLabel("ChatGPT"))
        assertEquals("ask_chatgpt", specialistHandoffActionForAppLabel("OpenAI Chat GPT"))
        assertEquals("ask_gemini", specialistHandoffActionForAppLabel("Google Gemini"))
        assertEquals(null, specialistHandoffActionForAppLabel("Godot"))
        assertEquals(null, specialistHandoffActionForAppLabel("Chrome"))
    }

    @Test
    fun mistakenGenericLaunchForChatGptIsConvertedToHandoff() {
        val output = """{"done":false,"reply":"Opening GPT","actions":[{"type":"open_app","app":"ChatGPT"}]}"""
        val normalized = normalizeAssistantLaunchAction(output, "Send Continue to ChatGPT and follow its instructions.")
        assertTrue(normalized.contains("\"type\":\"ask_chatgpt\""))
        assertTrue(normalized.contains("Send Continue to ChatGPT and follow its instructions."))
        assertFalse(normalized.contains("\"type\":\"open_app\""))
    }

    @Test
    fun mistakenGenericLaunchForGeminiIsConvertedToHandoff() {
        val output = """{"done":false,"reply":"Opening Gemini","actions":[{"type":"open_app","app":"Google Gemini"}]}"""
        val normalized = normalizeAssistantLaunchAction(output, "Ask Gemini to review the proposed changes.")
        assertTrue(normalized.contains("\"type\":\"ask_gemini\""))
        assertTrue(normalized.contains("Ask Gemini to review the proposed changes."))
        assertFalse(normalized.contains("\"type\":\"open_app\""))
    }

    @Test
    fun normalAppLaunchPlanIsLeftUnchanged() {
        val output = """{"done":false,"actions":[{"type":"open_app","app":"Godot"}]}"""
        assertEquals(output, normalizeAssistantLaunchAction(output, "unused fallback"))
    }

    @Test
    fun godotDevelopmentTaskAutomaticallyStartsWithChatGptLead() {
        val directive = detectExplicitSpecialistDirective("Improve the Godot flight controller and add a boost mechanic.")
        assertEquals("ask_chatgpt", directive?.actionType)
        assertTrue(directive?.prompt?.contains("technical lead and reviewer") == true)
    }

    @Test
    fun specialistGuidanceSurvivesIntermediateActionStatusUpdates() {
        val guidance = "ChatGPT says edit res://scripts/flight.gd, add a boost cooldown, then test it."
        val context = buildSpecialistGuidanceContext(guidance, "Opened res://scripts/flight.gd.")
        assertTrue(context.contains(guidance))
        assertTrue(context.contains("Opened res://scripts/flight.gd."))
        assertTrue(context.contains("not a replacement for the specialist guidance"))
    }

    @Test
    fun explicitContinueInstructionForcesChatGptOnFirstStep() {
        val task = "Open GPT, tell it continue, then do as it says."
        val directive = detectExplicitSpecialistDirective(task)
        assertEquals("ask_chatgpt", directive?.actionType)
        assertTrue(directive?.prompt?.contains("Continue the current task") == true)

        val wrongPlan = """{"done":true,"actions":[{"type":"open_app","app":"Settings"}]}"""
        val forced = enforceExplicitSpecialistHandoff(wrongPlan, task, 1)
        assertTrue(forced.contains("\"done\":false"))
        assertTrue(forced.contains("\"type\":\"ask_chatgpt\""))
        assertFalse(forced.contains("\"type\":\"open_app\""))
    }

    @Test
    fun explicitGptAndGodotCreationRequestStartsWithDetailedGptHandoff() {
        val task = "Use GPT and Godot to make me a 3D custom holo foil skin effect for an unlockable skin."
        val directive = detectExplicitSpecialistDirective(task)
        assertEquals("ask_chatgpt", directive?.actionType)
        assertTrue(directive?.prompt?.contains("technical lead for this Godot development task") == true)
        assertTrue(directive?.prompt?.contains("3D custom holo foil skin effect") == true)

        val forced = enforceExplicitSpecialistHandoff(
            """{"done":true,"actions":[]}""",
            task,
            1
        )
        assertTrue(forced.contains("\"type\":\"ask_chatgpt\""))
        assertTrue(forced.contains("staged plan"))
    }

    @Test
    fun explicitGeminiReviewInstructionRoutesToGeminiOnFirstStep() {
        val task = "Open Gemini and ask it to review these changes."
        val directive = detectExplicitSpecialistDirective(task)
        assertEquals("ask_gemini", directive?.actionType)
        val forced = enforceExplicitSpecialistHandoff(
            """{"done":false,"actions":[{"type":"respond","text":"wrong"}]}""",
            task,
            1
        )
        assertTrue(forced.contains("\"type\":\"ask_gemini\""))
        assertTrue(forced.contains("Review the current task"))
    }

    @Test
    fun explicitSpecialistHandoffIsNotForcedAgainAfterFirstStep() {
        val task = "Open GPT, tell it continue, then do as it says."
        val ordinaryNextStep = """{"done":false,"actions":[{"type":"open_app","app":"Godot"}]}"""
        assertEquals(ordinaryNextStep, enforceExplicitSpecialistHandoff(ordinaryNextStep, task, 2))
    }

    @Test
    fun godotIterationReviewPromptFeedsPreviousAdviceChangeAndObservedResultBackToGpt() {
        val prompt = buildGodotIterationReviewPrompt(
            task = "Improve flight controls and add a boost feature.",
            fileName = "flight_controller.gd",
            changeSummary = "Added boost input and acceleration curve.",
            previousRecommendation = "Add a short boost burst and cooldown.",
            observedScreen = "Godot editor shows flight_controller.gd; no visible parse error."
        )
        assertTrue(prompt.contains("Improve flight controls and add a boost feature."))
        assertTrue(prompt.contains("flight_controller.gd"))
        assertTrue(prompt.contains("Added boost input and acceleration curve."))
        assertTrue(prompt.contains("Add a short boost burst and cooldown."))
        assertTrue(prompt.contains("no visible parse error"))
        assertTrue(prompt.contains("Do not assume the Godot runtime reloaded"))
        assertTrue(prompt.contains("exactly one next concrete action"))
        assertTrue(prompt.contains("implementation/verification instructions"))
    }

    @Test
    fun merelyMentioningGptDoesNotForceAnAssistantHandoff() {
        assertEquals(null, detectExplicitSpecialistDirective("Open the Godot project and inspect its GPT-related script."))
        assertEquals(null, detectExplicitSpecialistDirective("Open ChatGPT."))
    }



    @Test
    fun plannerPromptIsBoundedAndPreservesImportantContextEnds() {
        val goal = "START " + "goal ".repeat(500) + "KEEP THIS FINAL REQUIREMENT"
        val screen = "SCREEN_START " + "screen ".repeat(500) + "SCREEN_END"
        val guidance = "GPT_START " + "guidance ".repeat(500) + "GPT_NEXT_ACTION"
        val prompt = buildBoundedPlannerMessage(
            task = goal,
            screenDescription = screen,
            latestAssistantReply = guidance,
            stepNumber = 12,
            openFileName = "agent_test_holofoil/holofoil_material.gdshader",
            openFileContents = "SOURCE ".repeat(500),
            projectFilesSummary = "PROJECT ".repeat(500)
        )
        assertTrue("Planner message must remain safely bounded", prompt.length < 8000)
        assertTrue(prompt.contains("START"))
        assertTrue(prompt.contains("KEEP THIS FINAL REQUIREMENT"))
        assertTrue(prompt.contains("GPT_NEXT_ACTION"))
        assertTrue(prompt.contains("agent_test_holofoil/holofoil_material.gdshader"))
        assertTrue(prompt.contains("SHORT SOURCE PREVIEW"))
        assertFalse(prompt.contains("SOURCE ".repeat(500)))
    }

    @Test
    fun compactPlannerRetryFurtherReducesPromptWithoutDroppingTaskOrGptGuidance() {
        val prompt = buildBoundedPlannerMessage(
            task = "Create the holographic foil test material.",
            screenDescription = "Visible editor error and open app context.",
            latestAssistantReply = "GPT says inspect renderer, create isolated shader scene and run it.",
            stepNumber = 4,
            openFileName = "agent_test_holofoil/holofoil_material.gdshader",
            openFileContents = "shader source".repeat(500),
            projectFilesSummary = "res://agent_test_holofoil/holofoil_test.tscn",
            compact = true
        )
        assertFalse(prompt.contains("SHORT SOURCE PREVIEW"))
        assertTrue(prompt.contains("Create the holographic foil test material."))
        assertTrue(prompt.contains("GPT says inspect renderer"))
        assertTrue(prompt.contains("agent_test_holofoil/holofoil_test.tscn"))
        assertTrue(prompt.length < 4000)
    }

    @Test
    fun liteRtContextWindowExhaustionIsRecognizedThroughWrappedCause() {
        val error = IllegalStateException(
            "Planner call failed",
            IllegalStateException("RESOURCE_EXHAUSTED: Not enough space left in the context window")
        )
        assertTrue(isLiteRtContextWindowExhaustion(error))
        assertTrue(shouldPreserveAutonomousCheckpoint(error))
        assertFalse(isLiteRtContextWindowExhaustion(IllegalStateException("GPU backend unavailable")))
        assertFalse(shouldPreserveAutonomousCheckpoint(IllegalStateException("GPU backend unavailable")))
    }



    @Test
    fun legacyUnderstandInputIsBoundedAndPreservesItsBeginningAndFinalInstruction() {
        val request = "START " + "detail ".repeat(700) + "KEEP FINAL ACTION"
        val prompt = buildBoundedUnderstandMessage(request, "agent_test_holofoil/holofoil_material.gdshader")
        assertTrue(prompt.length < 3600)
        assertTrue(prompt.contains("START"))
        assertTrue(prompt.contains("KEEP FINAL ACTION"))
        assertTrue(prompt.contains("agent_test_holofoil/holofoil_material.gdshader"))
    }

    @Test
    fun wholeFileEditRejectsSourceThatCannotFitTheSmallModelContext() {
        assertEquals(null, localEditSourceBlocker("x".repeat(MAX_LOCAL_EDIT_SOURCE_CHARS)))
        val blocker = localEditSourceBlocker("x".repeat(MAX_LOCAL_EDIT_SOURCE_CHARS + 1))
        assertTrue(blocker?.contains("Do not truncate or overwrite it") == true)
        assertTrue(blocker?.contains("smaller isolated") == true)
        assertTrue(MAX_LOCAL_EDIT_INSTRUCTION_CHARS <= 1200)
    }



    @Test
    fun screenObservationFailuresAreDistinguishedFromNormalScreenText() {
        assertTrue(isScreenObservationError("SCREEN_OBSERVATION_ERROR: context window exhausted"))
        assertFalse(isScreenObservationError("Godot editor is open with no visible errors."))
    }



    @Test
    fun boundedSpecialistContextKeepsGptsFinalNextStepAheadOfActionStatus() {
        val guidance = "GPT REVIEW START " + "review detail ".repeat(220) +
            "GPT FINAL NEXT ACTION: open the isolated holofoil shader and run its test scene."
        val action = "The last screen observation was completed."
        val context = buildSpecialistGuidanceContext(guidance, action)
        val plannerPrompt = buildBoundedPlannerMessage(
            task = "Create the holographic foil test.",
            screenDescription = "Godot editor is open.",
            latestAssistantReply = context,
            stepNumber = 7
        )
        assertTrue(context.contains("GPT REVIEW START"))
        assertTrue(context.contains("GPT FINAL NEXT ACTION"))
        assertTrue(plannerPrompt.contains("GPT FINAL NEXT ACTION"))
        assertTrue(plannerPrompt.contains("The last screen observation was completed."))
    }



    @Test
    fun continuousRunUsesLongStepCounterAndMigratesExistingCheckpoint() {
        assertEquals(9L, migrateAutonomousStep(9, null))
        assertEquals(2_147_483_700L, migrateAutonomousStep(Int.MAX_VALUE, 2_147_483_700L))
        assertEquals(0L, migrateAutonomousStep(-10, null))
    }

    @Test
    fun recoveredAutonomousRunShowsStopButtonAndUserCanStopIt() {
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        val prefs = context.getSharedPreferences("zerotap_autonomous_checkpoint", android.content.Context.MODE_PRIVATE)
        prefs.edit()
            .putString("task", "Keep the endless-run smoke test active until Stop is pressed.")
            .putInt("step", 12)
            .putString("last_specialist_reply", "Checkpoint restored.")
            .putBoolean("in_progress", true)
            .putBoolean("awaiting_save", false)
            .putBoolean("needs_gpt_review", false)
            .putLong("started_at", System.currentTimeMillis())
            .commit()

        try {
            ActivityScenario.launch(MainActivity::class.java).use {
                onView(withText("Stop running")).perform(scrollTo()).check(matches(isDisplayed())).perform(click())
                onView(withText(containsString("Stopped by you"))).perform(scrollTo()).check(matches(isDisplayed()))
                assertFalse("Explicit Stop must remove the active checkpoint", prefs.contains("in_progress"))
            }
        } finally {
            prefs.edit().clear().commit()
        }
    }

    @Test
    fun foregroundKeepAliveServiceIsRegisteredForAutonomousRuns() {
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        val info = context.packageManager.getServiceInfo(
            android.content.ComponentName(context, AutonomousRunService::class.java),
            0
        )
        assertNotNull(info)
        assertTrue(LocalLanguageModel.PLANNING_SYSTEM_INSTRUCTION.contains("Stop running"))
    }



    @Test
    fun localGemmaKeepsTheEightKContextAndGivesPlanningMoreOutputRoomThanShortReplies() {
        assertEquals(8192, LOCAL_MODEL_CONTEXT_TOKENS)
        assertEquals(1, LOCAL_MODEL_MAX_IMAGES)
        assertEquals(256, LOCAL_MODEL_SHORT_RESPONSE_MAX_OUTPUT_TOKENS)
        assertEquals(512, LOCAL_MODEL_PLANNER_MAX_OUTPUT_TOKENS)
        assertTrue(LOCAL_MODEL_PLANNER_MAX_OUTPUT_TOKENS > LOCAL_MODEL_SHORT_RESPONSE_MAX_OUTPUT_TOKENS)
    }

    @Test
    fun coordinatorUsesTheReplaceableLocalAiEngineContract() {
        assertTrue(LocalAiEngine::class.java.isAssignableFrom(LocalLanguageModel::class.java))
        assertEquals(LocalAiEngine::class.java, MainActivity::class.java.getDeclaredField("localModel").type)
        assertTrue(java.lang.reflect.Modifier.isPublic(LocalAiEngine::class.java.modifiers))
        assertTrue(java.lang.reflect.Modifier.isPublic(LocalAiCapability::class.java.modifiers))
    }

    @Test
    fun plannerSystemContractMatchesImplementedTapAndSwipeActions() {
        val instructions = LocalLanguageModel.PLANNING_SYSTEM_INSTRUCTION
        assertTrue(instructions.contains("describe_controls"))
        assertTrue(instructions.contains("tap_at"))
        assertTrue(instructions.contains("swipe"))
        val prompt = buildBoundedPlannerMessage(
            task = "Navigate the Godot editor and inspect the selected scene.",
            screenDescription = "Godot editor is visible.",
            latestAssistantReply = "Use the visible project dock.",
            stepNumber = 3
        )
        assertTrue(prompt.contains("tap_at {x,y}"))
        assertTrue(prompt.contains("swipe {start_x,start_y,end_x,end_y,duration_ms}"))
        assertTrue(prompt.contains("describe_controls {}"))
    }

    @Test
    fun localModelPrefersGpuAndFallsBackThroughCpuWithoutChangingModels() {
        assertEquals(listOf("GPU+GPU", "CPU+GPU", "CPU+CPU"), localBackendPreferenceOrder())
    }

    @Test
    fun plannerNeverEndsAnAutonomousRunWhenOneMilestoneIsComplete() {
        val planner = LocalLanguageModel.PLANNING_SYSTEM_INSTRUCTION
        assertTrue(planner.contains("NEVER set done=true"))
        assertTrue(planner.contains("Stop running"))
        assertTrue(planner.contains("one user goal across observe"))
        assertTrue(planner.contains("Preserve the latest GPT recommendation and active task"))
    }



    @Test
    fun foldableConfigurationChangesDoNotRecreateTheAutonomousCoordinator() {
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        val info = context.packageManager.getActivityInfo(
            android.content.ComponentName(context, MainActivity::class.java),
            0
        )
        val required = android.content.pm.ActivityInfo.CONFIG_ORIENTATION or
            android.content.pm.ActivityInfo.CONFIG_SCREEN_SIZE or
            android.content.pm.ActivityInfo.CONFIG_SMALLEST_SCREEN_SIZE or
            android.content.pm.ActivityInfo.CONFIG_SCREEN_LAYOUT
        assertEquals("MainActivity should retain the active run across fold/unfold layout changes", required, info.configChanges and required)
    }

    @Test
    fun fullScrolledChatGptReplyMarkerAndExpandedGuidanceReachCoordinator() {
        val guidance = "CHATGPT_FULL_REPLY_CAPTURED: " +
            "GPT opening instruction. " + "Implementation detail. ".repeat(100) +
            "FINAL NEXT STEP: run the visual test."
        val context = buildSpecialistGuidanceContext(guidance, "Screenshot review complete.")
        assertTrue(context.contains("CHATGPT_FULL_REPLY_CAPTURED"))
        assertTrue(context.length > 1250)
        assertTrue(context.contains("FINAL NEXT STEP: run the visual test."))
        assertTrue(context.contains("Screenshot review complete."))
    }

    @Test
    fun incompleteScrolledChatGptReplyRequiresFullRestatement() {
        val guidance = "CHATGPT_CONTEXT_INCOMPLETE: Only the visible tail was read."
        val context = buildSpecialistGuidanceContext(guidance, "Do not edit yet.")
        assertTrue(context.contains("not fully captured"))
        assertTrue(context.contains("self-contained restatement"))
        assertTrue(context.contains("CHATGPT_CONTEXT_INCOMPLETE"))
    }

    @Test
    fun chatGptReplyPagesAreMergedInReadingOrderAndOnlyViewportOverlapIsRemoved() {
        val prompt = "Continue the user goal and create the isolated holographic foil test."
        val pagesBottomToTop = listOf(
            listOf("GPT middle section", "GPT final instruction", "Copy"),
            listOf("GPT opening section", "GPT middle section"),
            listOf("Old unrelated chat history", prompt, "GPT opening section")
        )
        val merged = mergeChatGptReplyPages(pagesBottomToTop, prompt)
        assertTrue(merged.promptBoundaryFound)
        assertTrue(merged.text.indexOf("GPT opening section") < merged.text.indexOf("GPT middle section"))
        assertTrue(merged.text.indexOf("GPT middle section") < merged.text.indexOf("GPT final instruction"))
        assertFalse(merged.text.contains("Old unrelated chat history"))
        assertEquals(1, Regex("GPT middle section").findAll(merged.text).count())
    }

    @Test
    fun chatGptReplyReadinessIgnoresPromptAndKeepsShortCodeLines() {
        val prompt = "Create the isolated holographic foil scene and test it."
        val lines = listOf(
            "Create the isolated holographic foil scene and test it.",
            "extends Node3D",
            "func _ready():",
            "pass"
        )
        val reply = extractFreshChatGptReplyLines(lines, prompt)
        assertEquals(listOf("extends Node3D", "func _ready():", "pass"), reply)
    }

    @Test
    fun chatGptReplyReadinessFindsSplitPromptAndKeepsSameNodeTail() {
        val prompt = "Create the full test scene now."
        val lines = listOf(
            "Create the full",
            "test scene now. Assistant first sentence.",
            "func _ready():",
            "pass"
        )
        val reply = extractFreshChatGptReplyLines(lines, prompt)
        assertEquals(listOf("Assistant first sentence.", "func _ready():", "pass"), reply)
    }

    @Test
    fun chatGptReplyReadinessUsesPromptBoundaryAndPreservesRepeatedCodeLines() {
        val prompt = "Please review the latest code."
        val repeated = "extends Node3D"
        val lines = listOf(
            "Old assistant answer from before this handoff.",
            prompt,
            repeated,
            "New assistant answer.",
            repeated
        )
        val reply = extractFreshChatGptReplyLines(lines, prompt)
        assertEquals(listOf(repeated, "New assistant answer.", repeated), reply)
    }

    @Test
    fun chatGptPromptBoundaryCanBeSplitAcrossAccessibilityTextNodes() {
        val prompt = "Continue the user goal and create the complete test scene."
        val pagesBottomToTop = listOf(
            listOf("Assistant middle paragraph.", "Assistant final action."),
            listOf("Continue the user goal and create the", "complete test scene.", "Assistant opening paragraph.")
        )
        assertTrue(chatGptPromptIsVisible(pagesBottomToTop.last(), prompt))
        val merged = mergeChatGptReplyPages(pagesBottomToTop, prompt)
        assertTrue(merged.promptBoundaryFound)
        assertTrue(merged.text.startsWith("Assistant opening paragraph."))
        assertTrue(merged.text.contains("Assistant final action."))
    }

    @Test
    fun submittedTaskIsRecognisedWhenEitherUniquePromptMarkerIsVisible() {
        val start = "[[ZERO_TAP_PROMPT_START:task-123]]"
        val end = "[[ZERO_TAP_REPLY_BOUNDARY:task-123]]"
        assertTrue(
            chatGptTaskMessageMarkerVisible(
                lines = listOf("$start Current user task text"),
                promptStartAnchor = start,
                promptEndAnchor = end
            )
        )
        assertTrue(
            chatGptTaskMessageMarkerVisible(
                lines = listOf("Current user task text $end"),
                promptStartAnchor = start,
                promptEndAnchor = end
            )
        )
        assertFalse(
            chatGptTaskMessageMarkerVisible(
                lines = listOf("An older task with a different token"),
                promptStartAnchor = start,
                promptEndAnchor = end
            )
        )
    }

    @Test
    fun chatGptLivePromptVisibilityUsesNormalisedTextAndRejectsOlderPages() {
        assertTrue(
            chatGptPromptIsVisible(
                listOf("Continue the user goal and create the", "complete test scene."),
                "Continue the user goal and create the complete test scene."
            )
        )
        assertFalse(
            chatGptPromptIsVisible(
                listOf("Only an older conversation message is visible."),
                "The new prompt that must be found."
            )
        )
    }

    @Test
    fun chatGptReplyMergePreservesRepeatedInstructionsOutsideViewportOverlap() {
        val prompt = "Review the implementation and provide exact next steps."
        val repeated = "Important: preserve the original user task."
        val pagesBottomToTop = listOf(
            listOf(repeated, "Final next action."),
            listOf("Older conversation", prompt, repeated, "Intermediate action.")
        )
        val merged = mergeChatGptReplyPages(pagesBottomToTop, prompt)
        assertTrue(merged.promptBoundaryFound)
        assertEquals(2, Regex("Important: preserve the original user task.").findAll(merged.text).count())
        assertTrue(merged.text.indexOf(repeated) < merged.text.lastIndexOf(repeated))
    }

    @Test
    fun chatGptPromptAndFirstReplyTextInSameAccessibilityNodeAreBothKept() {
        val prompt = "Review the complete implementation and suggest the next improvement."
        val merged = mergeChatGptReplyPages(
            pagesBottomToTop = listOf(
                listOf("Later answer section."),
                listOf(prompt + " First assistant sentence in the same node.")
            ),
            promptAnchor = prompt
        )
        assertTrue(merged.promptBoundaryFound)
        assertTrue(merged.text.startsWith("First assistant sentence in the same node."))
        assertTrue(merged.text.contains("Later answer section."))
    }

    @Test
    fun chatGptReplyPagesReportIncompleteWhenPromptBoundaryWasNotFound() {
        val pages = listOf(
            listOf("Only the currently visible tail of the answer."),
            listOf("An older message from the conversation.")
        )
        val merged = mergeChatGptReplyPages(pages, "The unique new prompt anchor.")
        assertFalse(merged.promptBoundaryFound)
        assertTrue(merged.text.isEmpty())
    }

    @Test
    fun chatGptReplyPageMergePreservesOpeningAndFinalInstructionsWhenBounded() {
        val prompt = "Please review this complete project task."
        val pages = listOf(
            listOf("FINAL NEXT ACTION: verify on Fold 8."),
            listOf(prompt, "Opening design instruction.", "Middle detail. ".repeat(80))
        )
        val merged = mergeChatGptReplyPages(pages, prompt, maxChars = 200)
        assertTrue(merged.promptBoundaryFound)
        assertTrue(merged.text.startsWith("Opening design instruction."))
        assertTrue(merged.text.endsWith("FINAL NEXT ACTION: verify on Fold 8."))
    }

    @Test
    fun longChatGptHandoffPreservesOriginalGoalAndFinalInstructions() {
        val prompt = "ORIGINAL USER GOAL: build and visually test the holofoil material.\n" +
            "SCREEN AND FILE MIDDLE: " + "temporary context ".repeat(3000) +
            "\nFINAL REVIEW REQUEST: inspect the actual result and recommend the next improvement."
        val bounded = compactPlannerText(prompt, 20000)
        assertTrue(bounded.length <= 20000)
        assertTrue(bounded.startsWith("ORIGINAL USER GOAL:"))
        assertTrue(bounded.contains("FINAL REVIEW REQUEST: inspect the actual result"))
        assertTrue(bounded.contains("middle context trimmed"))
    }

    @Test
    fun turboScreenPerceptionUsesGemmaFallbackWhenTurboThrows() {
        var gemmaCalls = 0
        val result = describeScreenWithFallback(
            turboDescribe = { throw IllegalStateException("Turbo context exhausted") },
            gemmaDescribe = {
                gemmaCalls += 1
                "Godot editor is open."
            }
        )
        assertTrue(result.usedGemmaFallback)
        assertTrue(result.description.contains("Gemma fallback used"))
        assertTrue(result.description.contains("Godot editor is open."))
        assertEquals(1, gemmaCalls)
    }

    @Test
    fun turboScreenPerceptionUsesGemmaFallbackWhenTurboReturnsBlank() {
        var gemmaCalls = 0
        val result = describeScreenWithFallback(
            turboDescribe = { "   " },
            gemmaDescribe = {
                gemmaCalls += 1
                "Dropbox file picker is visible."
            }
        )
        assertTrue(result.usedGemmaFallback)
        assertTrue(result.description.contains("Dropbox file picker is visible."))
        assertEquals(1, gemmaCalls)
    }

    @Test
    fun successfulTurboScreenPerceptionDoesNotCallGemma() {
        var gemmaCalls = 0
        val result = describeScreenWithFallback(
            turboDescribe = { "Godot project manager is open." },
            gemmaDescribe = {
                gemmaCalls += 1
                "Unexpected fallback."
            }
        )
        assertFalse(result.usedGemmaFallback)
        assertEquals("Godot project manager is open.", result.description)
        assertEquals(0, gemmaCalls)
    }

    @Test
    fun appOnlyResponseAcceptsAtomicTapAndTypeWithExactControlAndText() {
        val response = extractAppOnlyGptResponse(
            """{"type":"tap_and_type","control_id":6,"text":"cat"}"""
        )
        assertTrue(response is AppOnlyGptResponse.DeviceAction)
        assertTrue(isSupportedZeroTapDeviceAction("tap_and_type"))
        assertTrue(
            hasClickableEnabledControlInSnapshot(
                "6. googleapp_facade_search_box bounds=45,477,1203,691 click=true scroll=false edit=false focused=false enabled=true",
                6
            )
        )
    }

    @Test
    fun tapAndTypeRejectsMissingDisabledOrNonClickableObservedTargets() {
        assertFalse(hasClickableEnabledControlInSnapshot("", 6))
        assertFalse(
            hasClickableEnabledControlInSnapshot(
                "6. Search bounds=0,0,100,100 click=false scroll=false edit=false focused=false enabled=true",
                6
            )
        )
        assertFalse(
            hasClickableEnabledControlInSnapshot(
                "6. Search bounds=0,0,100,100 click=true scroll=false edit=false focused=false enabled=false",
                6
            )
        )
        assertFalse(
            hasClickableEnabledControlInSnapshot(
                "5. Search bounds=0,0,100,100 click=true scroll=false edit=false focused=false enabled=true",
                6
            )
        )
    }

    @Test
    fun appOnlyParserRejectsExtraOrEmptyTapAndTypePayloadFields() {
        assertEquals(
            null,
            extractAppOnlyGptResponse(
                """{"type":"tap_and_type","control_id":6,"text":"cat","extra":true}"""
            )
        )
        assertEquals(
            null,
            extractAppOnlyGptResponse(
                """{"type":"tap_and_type","control_id":6,"text":""}"""
            )
        )
    }

    @Test
    fun foregroundRunServiceIsNotConfiguredToStopWhenAppTaskIsRemoved() {
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        val info = context.packageManager.getServiceInfo(
            android.content.ComponentName(context, AutonomousRunService::class.java),
            0
        )
        assertEquals(0, info.flags and android.content.pm.ServiceInfo.FLAG_STOP_WITH_TASK)
    }


}
