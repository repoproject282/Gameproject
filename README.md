# Invincible

An original 3D open-world superhero action game built with Godot 4.7.2 Stable.

## Project baseline

This repository contains the recovered project source and its original development workflow. It is a playable prototype with a procedural comic-book city, original hero placeholder, third-person movement and camera, momentum-based flight, combat, mobile touch controls, gamepad support, cosmetics, regional travel systems and automated QA/capture tooling.

It is still an evolving prototype, not a finished game or release build. See [CURRENT_STATE.md](CURRENT_STATE.md), [ROADMAP.md](ROADMAP.md), [BACKLOG.md](BACKLOG.md) and [CHANGELOG.md](CHANGELOG.md) for the recorded state and next milestones.

## Engine and Android target

- Godot 4.7.2 Stable.
- Android ARM64 is the primary export target.
- Android package ID: `com.originalstudio.superherogame`.
- Renderer baseline: `gl_compatibility`; do not change without device/CI compatibility evidence.
- An x86_64 Android emulator export is used only for CI smoke testing.

Open this folder in Godot 4.7.2 Stable. The project entry scene is `scenes/android_bootstrap.tscn`; the main gameplay scene is `scenes/main.tscn`.

## Development workflow

Read [AGENTS.md](AGENTS.md) before making changes. Work on the `development` branch; keep `main` stable. The original GitHub Actions workflows are preserved:

- `.github/workflows/ci.yml` — Godot import, runtime and self-tests, boot preview, traversal/world QA, optional expanded gameplay capture suite and recovery snapshots.
- `.github/workflows/android-apk.yml` — Android ARM64 debug APK export and verification, plus emulator-only x86_64 smoke testing.

Follow [docs/MASTER_LOOP_PROMPT.md](docs/MASTER_LOOP_PROMPT.md) for the full autonomous development, evidence, QA and recovery process.

## Recovery and evidence

The recovered ZIP did not include `.git` history or a Git bundle. Historical commit hashes and CI run references in the project notes are retained as historical records, not as validation of the new repository. The first CI run on the imported `development` HEAD must establish the new baseline.

Keep the original root-level `BACKUP RECOVERY .zip` until the source import and an independent second backup have both been verified. Never report builds, tests, CI, device performance or APK results without inspecting evidence for the exact commit being discussed.

## Project rules

- This is an original superhero game and is separate from any other project.
- Use original or properly licensed assets and verify redistribution rights.
- Preserve mobile-first controls and the existing `gl_compatibility` renderer baseline.
- Do not claim physical-device FPS, thermals, memory or battery results without measurements on the target device.
