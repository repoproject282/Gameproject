# ZeroTap AI — Android MVP

A free, Android-native assistant prototype. This is a separate app under `zerotap-android/`; it does not alter the Godot game.

## Current MVP scope
- Native Kotlin app shell.
- Permission onboarding for Android Accessibility and display-over-other-apps.
- Accessibility service foundation for user-authorized global navigation and gestures.
- Voice input through Android's speech-recognition intent (availability/offline support depends on the installed speech service).

## Important limits
This first source checkpoint is not a complete autonomous AI agent and is not yet an APK. It does not silently inspect private content, bypass app security, solve CAPTCHAs, or execute sensitive actions. Android requires the user to enable Accessibility and overlay permissions explicitly. Cloud AI is not connected; no API key or paid service is required for the basic shell.

## Build
Open this directory as an Android Gradle project in Android Studio, or use the repository's approved Android build workflow once one is added. Minimum SDK 26; target SDK 35.
