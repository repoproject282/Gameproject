pluginManagement {
    // Use a current D8/R8 compiler: LiteRT-LM 0.20.0 includes Java 25 class files.
    // AGP 8.7 bundles an older D8 that fails with "Unsupported class file major version 69".
    buildscript {
        repositories {
            google()
            maven { url = uri("https://storage.googleapis.com/r8-releases/raw") }
        }
        dependencies {
            classpath("com.android.tools:r8:9.1.29")
        }
    }
    repositories {
        google()
        // Google-hosted mirror avoids transient Maven Central HTTP 429 responses in CI.
        maven { url = uri("https://maven-central.storage-download.googleapis.com/maven2/") }
        mavenCentral()
        gradlePluginPortal()
    }
}
dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        google()
        // Prefer the mirror before Maven Central for the app's transitive dependencies.
        maven { url = uri("https://maven-central.storage-download.googleapis.com/maven2/") }
        mavenCentral()
        exclusiveContent {
            forRepository { maven("https://jitpack.io") }
            filter { includeGroupByRegex("com\\.github\\.holepunchto\\..*") }
        }
        maven { url = uri("$rootDir/qvac-maven-repository") }
    }
}
rootProject.name = "ZeroTapAI"
include(":app")
