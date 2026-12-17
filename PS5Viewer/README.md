# PS5 Viewer

Android USB HDMI-capture viewer, initially targeting the Samsung Galaxy Z Fold 8.

## Implemented in source

- Native Android fullscreen landscape viewer; keeps the screen awake.
- USB Video Class (UVC) detection and Android camera/USB permission flow.
- Integrates `io.github.mikimn:droiduvc:0.2.1` for native UVC streaming.
- Enumerates the capture card's renderable MJPEG/YUYV stream modes.
- Requests a selected mode and displays the mode actually negotiated by the library.
- Cycles through the modes the connected device actually reports; remembers the last selected resolution and FPS.
- Counts TextureView preview updates and reports the observed preview-update rate separately from the Fold display refresh rate.
- GitHub Actions builds and uploads a debug APK on pushes to `ps5-viewer` and manual dispatch.

## Not yet verified

- No physical capture card has been connected to this build in the development environment.
- 1080p120, 1440p60 and 4K30 are not guaranteed; only modes enumerated by the attached device are offered.
- TextureView update rate is not a substitute for a hardware capture timestamp or proof of true source FPS.
- GPU upscaling/sharpening, denoising and neural enhancement are not implemented yet.
- Fold 8 latency, sustained FPS, heat and power use have not been measured.

## Build

The GitHub Actions workflow uses JDK 17 and Gradle 8.13. The debug APK is uploaded as the `ps5-viewer-debug-apk` workflow artifact.

Debug application ID: `com.originalstudio.ps5viewer.debug`.
