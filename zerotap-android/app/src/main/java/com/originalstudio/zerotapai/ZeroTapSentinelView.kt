package com.originalstudio.zerotapai

import android.animation.ValueAnimator
import android.content.Context
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.util.AttributeSet
import android.view.View
import android.view.accessibility.AccessibilityNodeInfo
import kotlin.math.PI
import kotlin.math.sin

/**
 * ZeroTap's lightweight holographic companion. It is drawn natively so it can
 * live in the Android app without embedding a second Godot runtime.
 */
internal class ZeroTapSentinelView @JvmOverloads constructor(
    context: Context,
    attrs: AttributeSet? = null
) : View(context, attrs) {
    enum class State { IDLE, THINKING, SCANNING, WORKING, SUCCESS, WARNING }

    private val density = resources.displayMetrics.density
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    private var phase = 0f
    private var state = State.IDLE
    private val cyan = 0xFF57D8FF.toInt()
    private val pale = 0xFFC5F4FF.toInt()
    private val deep = 0xFF10263A.toInt()
    private val animator = ValueAnimator.ofFloat(0f, 1f).apply {
        duration = 2600L
        repeatCount = ValueAnimator.INFINITE
        addUpdateListener {
            phase = it.animatedValue as Float
            invalidate()
        }
    }

    init {
        contentDescription = "ZeroTap Sentinel holographic assistant, idle"
        importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_YES
        minimumHeight = (118 * density).toInt()
        setLayerType(View.LAYER_TYPE_HARDWARE, null)
    }

    private fun shouldAnimate(current: State = state): Boolean =
        current == State.THINKING || current == State.SCANNING || current == State.WORKING

    fun setAgentState(next: State) {
        if (state == next) return
        state = next
        contentDescription = "ZeroTap Sentinel holographic assistant, ${next.name.lowercase()}"
        if (isAttachedToWindow && shouldAnimate(next)) {
            if (!animator.isStarted) animator.start()
        } else {
            animator.cancel()
            phase = 0f
        }
        invalidate()
    }

    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        if (shouldAnimate() && !animator.isStarted) animator.start()
    }

    override fun onDetachedFromWindow() {
        animator.cancel()
        super.onDetachedFromWindow()
    }

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        val w = width.toFloat()
        val h = height.toFloat()
        if (w <= 0f || h <= 0f) return
        val save = canvas.save()
        // Keep the Sentinel artwork proportional on narrow cover screens and wide unfolded displays.
        val scale = minOf(w / 340f, h / 132f)
        val left = (w - 340f * scale) / 2f
        val top = (h - 132f * scale) / 2f
        canvas.translate(left, top)
        canvas.scale(scale, scale)

        paint.style = Paint.Style.FILL
        paint.color = 0xFF101C2A.toInt()
        canvas.drawRoundRect(RectF(0f, 0f, 340f, 132f), 19f, 19f, paint)
        paint.style = Paint.Style.STROKE
        paint.strokeWidth = 1f
        paint.color = 0xFF29445E.toInt()
        canvas.drawRoundRect(RectF(0.5f, 0.5f, 339.5f, 131.5f), 19f, 19f, paint)

        // Subtle holographic scan lines.
        paint.strokeWidth = 0.6f
        paint.color = 0x183DBDEB.toInt()
        for (y in 13..119 step 9) canvas.drawLine(16f, y.toFloat(), 324f, y.toFloat(), paint)

        val pulse = 0.5f + 0.5f * sin(phase * 2f * PI).toFloat()
        val bob = sin(phase * 2f * PI).toFloat() * 2.2f
        val cx = 91f

        // Orbital rings and scanning sweep.
        paint.color = 0x6657D8FF.toInt()
        paint.strokeWidth = 1.4f
        paint.style = Paint.Style.STROKE
        canvas.drawOval(RectF(34f, 8f + bob, 148f, 120f + bob), paint)
        paint.color = 0x3357D8FF.toInt()
        canvas.drawOval(RectF(44f, 17f + bob, 138f, 111f + bob), paint)
        if (state == State.SCANNING || state == State.THINKING) {
            paint.color = 0xAA7CEAFF.toInt()
            paint.strokeWidth = 2.4f
            val sweepY = 18f + ((phase * 94f) % 94f)
            canvas.drawLine(45f, sweepY + bob, 137f, sweepY + bob, paint)
        }

        // Floating side nodes.
        paint.style = Paint.Style.FILL
        paint.color = 0xFF17364C.toInt()
        canvas.drawCircle(42f, 57f - bob * 0.4f, 5f, paint)
        canvas.drawCircle(139f, 72f + bob * 0.4f, 4f, paint)
        paint.color = cyan
        canvas.drawCircle(42f, 57f - bob * 0.4f, 2f + pulse, paint)
        canvas.drawCircle(139f, 72f + bob * 0.4f, 1.7f + pulse * 0.7f, paint)

        // Torso silhouette with layered metallic panels.
        val torso = Path().apply {
            moveTo(56f, 112f + bob)
            lineTo(62f, 88f + bob)
            quadTo(91f, 75f + bob, 120f, 88f + bob)
            lineTo(128f, 121f + bob)
            close()
        }
        paint.color = deep
        canvas.drawPath(torso, paint)
        paint.style = Paint.Style.STROKE
        paint.strokeWidth = 2f
        paint.color = 0xFF4E9DBB.toInt()
        canvas.drawPath(torso, paint)
        paint.style = Paint.Style.FILL
        paint.color = 0xFF1A3B51.toInt()
        canvas.drawRoundRect(RectF(76f, 89f + bob, 106f, 116f + bob), 7f, 7f, paint)

        // Chest reactor.
        paint.color = 0x8857D8FF.toInt()
        canvas.drawCircle(cx, 101f + bob, 11f + pulse * 1.5f, paint)
        paint.color = pale
        canvas.drawCircle(cx, 101f + bob, 4.2f + pulse, paint)

        // Neck and helmet.
        paint.color = 0xFF18364B.toInt()
        canvas.drawRoundRect(RectF(82f, 73f + bob, 100f, 91f + bob), 5f, 5f, paint)
        val helmet = Path().apply {
            moveTo(62f, 62f + bob)
            lineTo(64f, 37f + bob)
            quadTo(67f, 17f + bob, 91f, 16f + bob)
            quadTo(115f, 17f + bob, 118f, 39f + bob)
            lineTo(120f, 62f + bob)
            lineTo(108f, 76f + bob)
            lineTo(74f, 76f + bob)
            close()
        }
        paint.color = 0xFF19364B.toInt()
        canvas.drawPath(helmet, paint)
        paint.style = Paint.Style.STROKE
        paint.strokeWidth = 2f
        paint.color = 0xFF75CDEB.toInt()
        canvas.drawPath(helmet, paint)
        paint.style = Paint.Style.FILL
        paint.color = 0xFF071522.toInt()
        canvas.drawRoundRect(RectF(69f, 43f + bob, 113f, 59f + bob), 7f, 7f, paint)
        paint.color = if (state == State.WARNING) 0xFFFFA36B.toInt() else pale
        val eyePulse = if (state == State.THINKING) 2.5f + pulse * 2f else 3.2f
        canvas.drawRoundRect(RectF(75f, 48f + bob, 86f, 53f + bob), eyePulse, eyePulse, paint)
        canvas.drawRoundRect(RectF(96f, 48f + bob, 107f, 53f + bob), eyePulse, eyePulse, paint)

        // Small shoulder light bars indicate activity intensity.
        paint.color = cyan
        for (i in 0..2) {
            val barH = 4f + if (state == State.WORKING) ((phase * 19f + i * 7f) % 12f) else pulse * 4f
            canvas.drawRoundRect(RectF(53f + i * 5f, 94f - barH + bob, 56f + i * 5f, 94f + bob), 1.5f, 1.5f, paint)
        }

        // Label and state caption.
        paint.textAlign = Paint.Align.LEFT
        paint.typeface = android.graphics.Typeface.create("sans-serif-medium", android.graphics.Typeface.BOLD)
        paint.textSize = 13f
        paint.color = pale
        canvas.drawText("ZEROTAP SENTINEL", 174f, 48f, paint)
        paint.typeface = android.graphics.Typeface.create("sans-serif", android.graphics.Typeface.NORMAL)
        paint.textSize = 11f
        paint.color = 0xFF91AFC4.toInt()
        canvas.drawText("LIVE AGENT STATUS", 174f, 66f, paint)
        paint.textSize = 12f
        paint.color = when (state) {
            State.SUCCESS -> 0xFF8FF0C0.toInt()
            State.WARNING -> 0xFFFFB28A.toInt()
            else -> cyan
        }
        val caption = when (state) {
            State.IDLE -> "Standing by"
            State.THINKING -> "Thinking"
            State.SCANNING -> "Scanning screen"
            State.WORKING -> "Executing task"
            State.SUCCESS -> "Task complete"
            State.WARNING -> "Needs attention"
        }
        canvas.drawText(caption, 174f, 91f, paint)
        paint.color = 0xFF28485D.toInt()
        canvas.drawRoundRect(RectF(174f, 103f, 311f, 107f), 2f, 2f, paint)
        paint.color = when (state) {
            State.SUCCESS -> 0xFF7DE5B1.toInt()
            State.WARNING -> 0xFFFFA36B.toInt()
            else -> cyan
        }
        val progress = when (state) {
            State.IDLE -> 0.18f
            State.THINKING, State.SCANNING -> 0.35f + pulse * 0.5f
            State.WORKING -> 0.55f + pulse * 0.4f
            State.SUCCESS -> 1f
            State.WARNING -> 0.28f
        }
        canvas.drawRoundRect(RectF(174f, 103f, 174f + 137f * progress, 107f), 2f, 2f, paint)

        canvas.restoreToCount(save)
    }
}
