package com.originalstudio.zerotapai

import android.content.Context
import android.os.Handler
import android.os.Looper
import java.util.concurrent.Executor

/**
 * Minimal visual-agent boundary for the first closed-loop milestone.
 *
 * A monotonically increasing GPT/coordinator turn ID receives one mutating
 * device-action token. Screenshots are observations and do not consume it.
 * Every tap is followed by a fresh screenshot attempt; launch is followed
 * by a delayed screenshot attempt. A screenshot is evidence, not proof that
 * a Godot feature or engine operation succeeded.
 */
class VisualAgentLoop(
    context: Context,
    private val serviceProvider: () -> ZeroTapAccessibilityService? = {
        ZeroTapAccessibilityService.instance
    }
) {
    sealed class Action {
        data class Tap(val result: ZeroTapAccessibilityService.VisualTapResult) : Action()
        data class GodotLaunch(val result: GodotLaunchHelper.Result) : Action()
        data class Rejected(val reason: String) : Action()
    }

    data class TurnReport(
        val turnId: Long,
        val action: Action?,
        val observation: AccessibilityScreenshotCapture.Result?
    )

    private val appContext = context.applicationContext
    private val mainHandler = Handler(Looper.getMainLooper())
    private val lock = Any()
    private var latestTurnId = -1L
    private var actionConsumed = false

    /** Arm only from an explicit user-started task, never from a model reply. */
    fun armAfterUserStartsTask(): Boolean {
        val service = serviceProvider() ?: return false
        return service.armVisualActions()
    }

    fun stopImmediately() {
        serviceProvider()?.cancelActiveAutomation()
    }

    /**
     * Starts a fresh coordinator/GPT turn. Replayed or out-of-order IDs fail.
     */
    fun beginTurn(turnId: Long): Boolean = synchronized(lock) {
        if (turnId < 0L || turnId <= latestTurnId) {
            false
        } else {
            latestTurnId = turnId
            actionConsumed = false
            true
        }
    }

    /** Observation-only call; does not consume the one-action budget. */
    fun observe(
        callbackExecutor: Executor,
        callback: (AccessibilityScreenshotCapture.Result) -> Unit
    ) {
        AccessibilityScreenshotCapture.capture(
            serviceProvider(),
            callbackExecutor,
            callback
        )
    }

    /** At most one tap attempt can be accepted for this turn ID. */
    fun tap(
        turnId: Long,
        x: Float,
        y: Float,
        callbackExecutor: Executor,
        callback: (TurnReport) -> Unit
    ) {
        if (!claimAction(turnId)) {
            callbackExecutor.execute {
                callback(
                    TurnReport(
                        turnId,
                        Action.Rejected("This turn has already used its one action, or is not current."),
                        null
                    )
                )
            }
            return
        }

        val service = serviceProvider()
        if (service == null) {
            callbackExecutor.execute {
                callback(
                    TurnReport(
                        turnId,
                        Action.Rejected("Accessibility service is not connected."),
                        null
                    )
                )
            }
            return
        }

        service.dispatchVisualTap(x, y) { tapResult ->
            val action = Action.Tap(tapResult)
            when (tapResult) {
                ZeroTapAccessibilityService.VisualTapResult.Dispatched -> {
                    // Android accepted the tap request. This is not completion
                    // and is not evidence of a Godot/editor visual result.
                    callbackExecutor.execute {
                        callback(TurnReport(turnId, action, null))
                    }
                }

                ZeroTapAccessibilityService.VisualTapResult.Completed -> {
                    // The gesture completed. Now collect a fresh frame; its
                    // foregroundPackage identifies which app was actually seen.
                    AccessibilityScreenshotCapture.capture(
                        service,
                        callbackExecutor
                    ) { observation ->
                        callback(TurnReport(turnId, action, observation))
                    }
                }

                else -> callbackExecutor.execute {
                    callback(TurnReport(turnId, action, null))
                }
            }
        }
    }

    /** Godot launch also consumes the turn's single mutating-action allowance. */
    fun openGodot(
        turnId: Long,
        callbackExecutor: Executor,
        callback: (TurnReport) -> Unit
    ) {
        if (!claimAction(turnId)) {
            callbackExecutor.execute {
                callback(
                    TurnReport(
                        turnId,
                        Action.Rejected("This turn has already used its one action, or is not current."),
                        null
                    )
                )
            }
            return
        }

        when (val launch = GodotLaunchHelper.openGodot(appContext)) {
            is GodotLaunchHelper.Result.Failed -> {
                callbackExecutor.execute {
                    callback(TurnReport(turnId, Action.GodotLaunch(launch), null))
                }
            }

            is GodotLaunchHelper.Result.Launched -> {
                // Allow the launcher/editor window to become foreground before observing.
                mainHandler.postDelayed({
                    AccessibilityScreenshotCapture.capture(
                        serviceProvider(),
                        callbackExecutor
                    ) { observation ->
                        callback(
                            TurnReport(
                                turnId,
                                Action.GodotLaunch(launch),
                                observation
                            )
                        )
                    }
                }, 1200L)
            }
        }
    }

    private fun claimAction(turnId: Long): Boolean = synchronized(lock) {
        if (turnId != latestTurnId || actionConsumed) {
            false
        } else {
            actionConsumed = true
            true
        }
    }
}
