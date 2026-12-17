# PS5 Viewer

Android USB capture viewer for Samsung Galaxy Z Fold 8.

## Initial milestone

- Landscape immersive interface and keep-screen-awake behaviour.
- USB Video Class device detection, attach/detach reporting and Android USB permission request.
- Remembers preferred modes: 1080p120, 1080p60, 1440p60 and 4K30.
- Shows Fold display refresh rate.
- GitHub Actions debug APK build on pushes to `ps5-viewer` and manual dispatch.

**Not implemented yet:** UVC stream opening and live HDMI preview. The mode selector is only a preference; no mode is claimed to work until the capture card's actual formats and frame intervals are enumerated and measured. GPU upscaling/sharpening is a later milestone, after the preview pipeline is stable.

## Build

JDK 17 and Gradle 8.13: `gradle :app:assembleDebug`.

Debug package: `com.originalstudio.ps5viewer.debug`.
