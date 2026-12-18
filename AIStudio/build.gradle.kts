plugins {
    id("com.android.application") version "8.9.2"
    id("org.jetbrains.kotlin.android") version "2.0.21"
}

android {
    namespace = "com.originalstudio.aistudio"
    compileSdk = 35

    defaultConfig {
        ndk {
            abiFilters += listOf("arm64-v8a")
        }
        applicationId = "com.originalstudio.aistudio"
        minSdk = 28
        targetSdk = 35
        versionCode = 1
        versionName = "0.1.0"
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }


    sourceSets.getByName("main").manifest.srcFile(
        layout.buildDirectory.file("generated/aistudio/AndroidManifest.xml")
    )
}

dependencies {
    implementation("com.microsoft.onnxruntime:onnxruntime-android:1.30.0")
    implementation("com.qualcomm.qti:qnn-runtime:2.51.0")
    implementation("com.qualcomm.qti:onnxruntime-android-qnn:2.7.0")
}

val generateOfflineManifest by tasks.registering {
    val output = layout.buildDirectory.file("generated/aistudio/AndroidManifest.xml")
    outputs.file(output)
    doLast {
        val manifest = output.get().asFile
        manifest.parentFile.mkdirs()
        manifest.writeText(
            """<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android"
    xmlns:tools="http://schemas.android.com/tools">
    <uses-permission android:name="android.permission.INTERNET" tools:node="remove" />
    <uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" tools:node="remove" />
    <application
        android:allowBackup="false"
        android:label="AI Studio"
        android:supportsRtl="true"
        android:theme="@android:style/Theme.Material.NoActionBar"
        android:usesCleartextTraffic="false">
        <uses-native-library android:name="libcdsprpc.so" android:required="false" />
        <activity
            android:name="com.originalstudio.aistudio.MainActivity"
            android:configChanges="orientation|screenSize|screenLayout"
            android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.LAUNCHER" />
            </intent-filter>
        </activity>
    </application>
</manifest>
"""
        )
    }
}

tasks.named("preBuild").configure {
    dependsOn(generateOfflineManifest)
}
