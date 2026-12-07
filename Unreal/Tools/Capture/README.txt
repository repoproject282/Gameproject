INVINCIBLE — UNREAL GAMEPLAY CAPTURE AND REVIEW CONTRACT

PURPOSE
Preserve the existing clip-review workflow after the Unreal Engine migration. Review must be based on actual rendered gameplay and telemetry recorded by that same running build.

REQUIRED REVIEW PACKAGE
1. gameplay.mp4 — actual game-window capture, preferably 1920x1080 at a fixed 60 capture frames per second where the remote GPU can sustain it; record actual capture FPS and dropped-frame evidence rather than assuming it.
2. filmstrip.png — 4 columns x 3 rows, extracted from the MP4 at deterministic timestamps.
3. telemetry.csv — one row per game frame, with monotonic timestamp, engine frame counter, delta seconds, hero world position and velocity, camera world position and rotation, current movement/flight state, and any combat event identifiers exposed by gameplay.
4. events.jsonl — timestamped gameplay events such as takeoff, boost, dive, attack, hit, parry, landing and damage. Emit N/A when a state is not exposed; never invent values.
5. capture-metadata.json — build revision, map, capture start/end, requested and measured frame rate, resolution, frame count, telemetry row count, and artifact hashes.
6. runtime.log — Unreal log for the capture session.

SYNCHRONIZATION RULES
- Use a monotonic clock for telemetry and record the engine frame counter on every telemetry sample.
- Capture the game window externally (FFmpeg or equivalent) so the MP4 contains the real rendered player output, not editor viewport screenshots or synthetic frames.
- Keep the telemetry sample and rendered frame associated by frame counter/timestamp. Record missed samples and dropped capture frames explicitly.
- Deterministic capture routes may be enabled only by an explicit command-line flag; normal gameplay must remain unaffected.
- A capture is invalid if the video is absent, telemetry is empty, the timestamps do not overlap, or the runtime exits before the requested capture completes.

REMOTE BUILD REQUIREMENT
The user works from an Android phone. Unreal Editor, UnrealBuildTool, Android SDK/NDK and a suitable GPU capture display must run on a provisioned remote build machine. A normal GitHub-hosted runner must not be assumed to contain Unreal Engine or the required licence/toolchain. Build automation must publish the complete review package as a downloadable workflow artifact.

CURRENT IMPLEMENTATION STATUS
This file is the acceptance contract only. The runtime telemetry recorder, capture launcher, filmstrip generator, remote Unreal build image, gameplay map and actual capture outputs have not yet been implemented or validated.
