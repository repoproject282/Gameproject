package com.originalstudio.zerotapai

import android.widget.EditText

/** Compatibility property for Java's setSingleLine(boolean), which has no getter. */
internal var EditText.singleLine: Boolean
    get() = isSingleLine
    set(value) {
        setSingleLine(value)
    }
