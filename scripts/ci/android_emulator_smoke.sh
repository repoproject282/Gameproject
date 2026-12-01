#!/usr/bin/env bash
set -euo pipefail

WORKSPACE="${GITHUB_WORKSPACE:-$(pwd)}"
APK_DIRECTORY="$WORKSPACE/emulator-apk"
EVIDENCE_DIRECTORY="$WORKSPACE/emulator-test"
mkdir -p "$EVIDENCE_DIRECTORY"
LOG_PATH="$EVIDENCE_DIRECTORY/smoke.log"
RESULT_PATH="$EVIDENCE_DIRECTORY/result.txt"
printf 'EMULATOR_LAUNCH=NOT_STARTED\n' > "$RESULT_PATH"
exec > >(tee -a "$LOG_PATH") 2>&1

finish() {
  local status=$?
  trap - EXIT
  if [[ "$status" -eq 0 ]]; then
    printf 'EMULATOR_LAUNCH=PASS\n' | tee -a "$RESULT_PATH"
  else
    printf 'EMULATOR_LAUNCH=FAIL|EXIT=%s\n' "$status" | tee -a "$RESULT_PATH"
  fi
  exit "$status"
}
trap finish EXIT

echo "Workspace: $WORKSPACE"
echo "APK directory: $APK_DIRECTORY"
echo "Evidence directory: $EVIDENCE_DIRECTORY"

apk_path="$(find "$APK_DIRECTORY" -type f -iname '*.apk' -print -quit)"
if [[ -z "$apk_path" ]]; then
  echo "APK handoff failed: no x86_64 APK found."
  find "$WORKSPACE" -maxdepth 5 -type f -iname '*.apk' -print || true
  exit 1
fi

printf 'APK_PATH=%s\n' "$apk_path" | tee "$EVIDENCE_DIRECTORY/apk-path.txt"
sha256sum "$apk_path" | tee "$EVIDENCE_DIRECTORY/apk-sha256.txt"
adb devices -l | tee "$EVIDENCE_DIRECTORY/adb-devices.txt"
adb wait-for-device

boot_state=""
for attempt in {1..60}; do
  boot_state="$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')"
  if [[ "$boot_state" == "1" ]]; then
    break
  fi
  sleep 2
done
if [[ "$boot_state" != "1" ]]; then
  echo "Android emulator did not report sys.boot_completed=1."
  exit 1
fi

echo "Installing APK: $apk_path"
adb install -r "$apk_path" | tee "$EVIDENCE_DIRECTORY/install.txt"
adb logcat -c
adb shell monkey -p com.originalstudio.superherogame -c android.intent.category.LAUNCHER 1 | tee "$EVIDENCE_DIRECTORY/launch.txt"

# The game intentionally removes its temporary blue startup overlay after the
# non-black scene contract succeeds. Test rendered gameplay, not that transient overlay.
python3 -m pip install --quiet --break-system-packages pillow
sleep 15
pid="$(adb shell pidof com.originalstudio.superherogame | tr -d '\r')"
if [[ -z "$pid" ]]; then
  echo "Game process is not alive after startup."
  adb logcat -d -v time > "$EVIDENCE_DIRECTORY/logcat.txt"
  exit 1
fi
printf '%s\n' "$pid" | tee "$EVIDENCE_DIRECTORY/app-pid.txt"
adb shell screencap -p /sdcard/invincible-first-frame.png
adb pull /sdcard/invincible-first-frame.png "$EVIDENCE_DIRECTORY/first-frame.png"
python3 - "$EVIDENCE_DIRECTORY/first-frame.png" <<'PY'
import sys
from PIL import Image, ImageStat

image = Image.open(sys.argv[1]).convert("RGB")
pixels = list(image.getdata())
non_black = sum(1 for red, green, blue in pixels if max(red, green, blue) > 24)
ratio = non_black / max(1, len(pixels))
contrast = ImageStat.Stat(image.convert("L")).stddev[0]
print(f"FIRST_GAME_FRAME_NONBLACK_RATIO={ratio:.4f}")
print(f"FIRST_GAME_FRAME_LUMA_STDDEV={contrast:.3f}")
assert ratio > 0.02, "Gameplay frame is black/near-black."
assert contrast > 5.0, "Gameplay frame has insufficient visible image detail."
PY

sleep 10
pid_after="$(adb shell pidof com.originalstudio.superherogame | tr -d '\r')"
if [[ -z "$pid_after" ]]; then
  echo "Game process exited during the runtime hold."
  exit 1
fi
printf '%s\n' "$pid_after" | tee "$EVIDENCE_DIRECTORY/app-pid-after-hold.txt"
adb logcat -d -v time > "$EVIDENCE_DIRECTORY/logcat.txt"
if grep -E "FATAL EXCEPTION|Fatal signal|ANR in com\.originalstudio\.superherogame" "$EVIDENCE_DIRECTORY/logcat.txt"; then
  echo "Android runtime crash/ANR detected."
  exit 1
fi

adb shell screencap -p /sdcard/invincible-runtime-frame.png
adb pull /sdcard/invincible-runtime-frame.png "$EVIDENCE_DIRECTORY/runtime-frame.png"
python3 - "$EVIDENCE_DIRECTORY/runtime-frame.png" <<'PY'
import sys
from PIL import Image, ImageStat

image = Image.open(sys.argv[1]).convert("RGB")
pixels = list(image.getdata())
non_black = sum(1 for red, green, blue in pixels if max(red, green, blue) > 24)
ratio = non_black / max(1, len(pixels))
contrast = ImageStat.Stat(image.convert("L")).stddev[0]
print(f"RUNTIME_FRAME_NONBLACK_RATIO={ratio:.4f}")
print(f"RUNTIME_FRAME_LUMA_STDDEV={contrast:.3f}")
assert ratio > 0.02, "Runtime frame is black/near-black."
assert contrast > 5.0, "Runtime frame has insufficient visible image detail."
PY

adb shell dumpsys meminfo com.originalstudio.superherogame > "$EVIDENCE_DIRECTORY/memory.txt"
adb shell dumpsys gfxinfo com.originalstudio.superherogame framestats > "$EVIDENCE_DIRECTORY/frame-stats.txt"
adb shell dumpsys activity activities > "$EVIDENCE_DIRECTORY/activity-state.txt"
adb shell getprop ro.build.version.release > "$EVIDENCE_DIRECTORY/android-version.txt"
echo "APK_ARCH=x86_64-emulator-test-only" | tee -a "$RESULT_PATH"
echo "DEVICE=Android_API_35_Pixel_2_emulator" | tee -a "$RESULT_PATH"
