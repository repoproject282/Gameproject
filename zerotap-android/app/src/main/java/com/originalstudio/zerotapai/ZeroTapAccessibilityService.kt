package com.originalstudio.zerotapai

import android.accessibilityservice.AccessibilityService
import android.view.accessibility.AccessibilityEvent

class ZeroTapAccessibilityService : AccessibilityService() {
    override fun onServiceConnected() { instance = this }
    override fun onAccessibilityEvent(event: AccessibilityEvent?) { /* Events intentionally not recorded. */ }
    override fun onInterrupt() { }
    override fun onDestroy() {
        if (instance === this) instance = null
        super.onDestroy()
    }

    companion object {
        @Volatile var instance: ZeroTapAccessibilityService? = null
            private set
    }
}
