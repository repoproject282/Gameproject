            mainHandler.post {
                try { callback.onFailure(-1) } catch (_: Exception) { }
            }
        }
    }

    private fun restorePanelAfterCapture(view: LinearLayout?, params: WindowManager.LayoutParams?) {
        if (view != null && params != null && panel === view && view.parent == null) {
            safeAddView(view, params)
        }
    }

    fun readVisibleText(): String {
        val appWindow = windows.firstOrNull { it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION }
        val root = appWindow?.root ?: rootInActiveWindow
            ?: return "No accessible screen content. Open the target app and try again."
        try {
            if (isRestrictedScreenOrAction(root)) {
                postActivity("Blocked: screen reading on a purchase or payment screen")
                return "SAFETY_BLOCKED: Purchase/payment screen detected. Screen content was not read."
            }
            val lines = linkedSetOf<String>()
            fun walk(node: AccessibilityNodeInfo?) {
                if (node == null || lines.size >= 250) return
                val value = node.text?.toString()?.trim().orEmpty()
                if (value.isNotEmpty()) lines.add(value)
                val description = node.contentDescription?.toString()?.trim().orEmpty()
                if (description.isNotEmpty()) lines.add(description)
                val childCount = node.childCount
                for (index in 0 until childCount) {
                    if (lines.size >= 250) break
                    val child = node.getChild(index) ?: continue
                    try {
                        walk(child)
                    } finally {
                        child.recycle()
                    }
                }
            }
            walk(root)
            return lines.joinToString("\n").ifBlank {
                "No readable text exposed by this app. Godot canvas/editor areas will need the on-device OCR fallback."
            }
        } finally {
            root.recycle()
        }
    }

    /**
     * Describes visible controls without returning editable-field contents. Bounds
     * are Android screen pixels and can be used to plan precise taps and swipes.
     */
    fun describeInteractiveControls(maxControls: Int = 80): String {
        val root = windows.firstOrNull {
            it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION
        }?.root ?: rootInActiveWindow
            ?: return "No accessible app screen."
        if (isRestrictedScreenOrAction(root)) {
            root.recycle()
            postActivity("Blocked: control inspection on a purchase or payment screen")
            return "SAFETY_BLOCKED: purchase/payment screen."
        }
        val controls = mutableListOf<String>()