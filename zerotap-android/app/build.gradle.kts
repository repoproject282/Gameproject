plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

android {
    namespace = "com.originalstudio.zerotapai"
    compileSdk = 36

    defaultConfig {
        applicationId = "com.originalstudio.zerotapai"
        minSdk = 29
        targetSdk = 35
        versionCode = 14
        versionName = "0.2.12"
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
    }

    flavorDimensions += "vision-runtime"
    productFlavors {
        create("standard") {
            dimension = "vision-runtime"
            applicationIdSuffix = ".dev"
            versionNameSuffix = "-dev"
        }
        create("visionPsy2") {
            dimension = "vision-runtime"
            applicationIdSuffix = ".dev"
            versionNameSuffix = "-dev"
            ndk { abiFilters += "arm64-v8a" }
        }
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
    // SAF tree/document access for multi-file Godot project generation.
    implementation("androidx.documentfile:documentfile:1.0.1")
    // Bundled on-device text recognition; no cloud OCR requests at runtime.
    implementation("com.google.mlkit:text-recognition:16.0.1")
    // Local LLM runtime. The model is imported by the user and is never bundled or downloaded by ZeroTap.
    implementation("com.google.ai.edge.litertlm:litertlm-android:0.21.0")

    // QVAC vision runtime is isolated to the ARM64 VisionPsy2 flavor. The standard flavor
    // remains emulator-testable because QVAC's Android native addons are ARM64-only.
    add("visionPsy2Implementation", "io.tether:qvac-sdk-android-vision:0.27.0")

    // Instrumented smoke tests run on the standard flavor in CI.
    androidTestImplementation("androidx.test:runner:1.6.2")
    androidTestImplementation("androidx.test.ext:junit:1.2.1")
    androidTestImplementation("androidx.test.espresso:espresso-core:3.6.1")
    // Kotlin androidTest classes run in a separate APK and need their own stdlib runtime.
    androidTestImplementation("org.jetbrains.kotlin:kotlin-stdlib:2.4.0")
}
