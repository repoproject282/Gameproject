package com.originalstudio.zerotapai

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.GestureDescription
import android.graphics.Path
import android.os.Bundle
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo

/**
 * User-enabled Android accessibility bridge.
 * Screen text is queried only when requested; no background capture or upload.
 */
class ZeroTapAccessibilityService : AccessibilityService() {
    override fun onServiceConnected() { instance = this }
    override fun onAccessibilityEvent(event: AccessibilityEvent?) { /* No background capture. */ }
    override fun onInterrupt() { }

    fun readVisibleText(): String {
        val appWindow = windows.firstOrNull { it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION }
        val root = appWindow?.root ?: rootInActiveWindow
            ?: return "No accessible screen content. Open the target app and try again."
        val lines = linkedSetOf<String>()
        fun walk(node: AccessibilityNodeInfo?) {
            if (node == null || lines.size >= 250) return
            val value = node.text?.toString()?.trim().orEmpty()
            if (value.isNotEmpty()) lines.add(value)
            val description = node.contentDescription?.toString()?.trim().orEmpty()
            if (description.isNotEmpty()) lines.add(description)
            for (i in 0 until node.childCount) walk(node.getChild(i))
        }
        walk(root)
        return lines.joinToString("\n").ifBlank {
            "No readable text exposed by this app. Godot canvas/editor areas will need the on-device OCR fallback."
        }
    }

    fun clickVisibleText(label: String): Boolean {
        val root = windows.firstOrNull { it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION }?.root
            ?: rootInActiveWindow ?: return false
        val matches = root.findAccessibilityNodeInfosByText(label)
        val target = matches.firstOrNull { it.isClickable } ?: matches.firstOrNull()
        var node = target
        while (node != null) {
            if (node.isClickable) return node.performAction(AccessibilityNodeInfo.ACTION_CLICK)
            node = node.parent
        }
        return false
    }

    fun typeIntoFocusedField(value: String): Boolean {
        val root = windows.firstOrNull { it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION }?.root
            ?: rootInActiveWindow ?: return false
        val focused = root.findFocus(AccessibilityNodeInfo.FOCUS_INPUT) ?: return false
        val args = Bundle().apply {
            putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE, value)
        }
        return focused.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, args)
    }

    fun swipe(startX: Float, startY: Float, endX: Float, endY: Float): Boolean {
        if (android.os.Build.VERSION.SDK_INT < 24) return false
        val path = Path().apply {
            moveTo(startX, startY)
            lineTo(endX, endY)
        }
        val gesture = GestureDescription.Builder()
            .addStroke(GestureDescription.StrokeDescription(path, 0, 350))
            .build()
        return dispatchGesture(gesture, null, null)
    }

    override fun onDestroy() {
        if (instance === this) instance = null
        super.onDestroy()
    }

    companion object {
        @Volatile var instance: ZeroTapAccessibilityService? = null
            private set
    }
}
