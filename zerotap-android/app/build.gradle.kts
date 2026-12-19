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
    kotlinOptions { jvmTarget = "17" }
}

dependencies {
    // Bundled on-device text recognition; no cloud OCR requests at runtime.
    implementation("com.google.mlkit:text-recognition:16.0.1")
}
