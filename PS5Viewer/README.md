# PS5 Viewer

Android USB HDMI-capture viewer, initially targeting the Samsung Galaxy Z Fold 8.

## Implemented in source

- Native Android fullscreen landscape viewer; keeps the screen awake.
- USB Video Class (UVC) detection and Android camera/USB permission flow.
- Integrates `io.github.mikimn:droiduvc:0.2.1` for native UVC streaming.
- Enumerates the capture card's renderable MJPEG/YUYV stream modes.
- Requests a selected mode and displays the mode actually negotiated by the library.
- Cycles through the modes the connected device actually reports; remembers the last selected resolution and FPS.
- Uses an OpenGL ES 2 external-texture pipeline: UVC frames arrive through a SurfaceTexture and are rendered on the GLSurfaceView GL thread.
- Preserves the input aspect ratio with letterboxing and applies an adjustable five-sample sharpening filter (toggle in the preview controls).
- Reports measured GPU-rendered preview update cadence separately from the Fold display refresh rate.
- Keeps the GL-owned input Surface separate from USB camera teardown so the preview surface can be reused when the Activity resumes.
- GitHub Actions builds and uploads a debug APK on pushes to `ps5-viewer` and manual dispatch.

## Not yet verified

- No physical capture card has been connected to this build in the development environment.
- 1080p120, 1440p60 and 4K30 are not guaranteed; only modes enumerated by the attached device are offered.
- The displayed preview cadence is not a hardware capture timestamp or proof of true source FPS.
- The sharpening filter is a lightweight spatial filter, not AI upscaling, DLSS, denoising, or detail reconstruction. It can exaggerate compression noise and should be compared on real content.
- No Fold 8 measurements exist yet for end-to-end latency, sustained FPS, heat, or power use.
- GPU shader compilation and live rendering still require device testing; a successful APK build alone does not prove runtime compatibility.

## Build

The GitHub Actions workflow uses JDK 17 and Gradle 8.13. The debug APK is uploaded as the `ps5-viewer-debug-apk` workflow artifact.

Debug application ID: `com.originalstudio.ps5viewer.debug`.
