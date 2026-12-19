plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

android {
    namespace = "com.originalstudio.zerotapai"
    compileSdk = 35

    defaultConfig {
        applicationId = "com.originalstudio.zerotapai"
        minSdk = 26
        targetSdk = 35
        versionCode = 1
        versionName = "0.1.0"
    }

    buildFeatures { buildConfig = true }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }
}

dependencies {
    implementation("androidx.core:core:1.15.0")
    // Bundled on-device text recognition; no cloud OCR requests at runtime.
    implementation("com.google.mlkit:text-recognition:16.0.1")
    // Local LLM runtime. The model is imported by the user and is never bundled or downloaded by ZeroTap.
    implementation("com.google.ai.edge.litertlm:litertlm-android:0.20.0")
}
