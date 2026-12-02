#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "\${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
GODOT_BIN="\${GODOT_BIN:-godot}"
ANDROID_HOME="\${ANDROID_HOME:-\${ANDROID_SDK_ROOT:-$HOME/Android/Sdk}}"
ANDROID_SDK_ROOT="$ANDROID_HOME"
export ANDROID_HOME ANDROID_SDK_ROOT

command -v "$GODOT_BIN" >/dev/null 2>&1 || { echo "Godot 4.7.2 is required; set GODOT_BIN." >&2; exit 2; }
version="$("$GODOT_BIN" --headless --version)"
case "$version" in 4.7.2.stable*) ;; *) echo "Expected Godot 4.7.2 Stable, found $version" >&2; exit 2 ;; esac
command -v java >/dev/null 2>&1 || { echo "Java JDK 17 is required." >&2; exit 2; }
java_version="$(java -version 2>&1 | head -n 1)"
echo "$java_version" | grep -Eq '"17([.]|")' || { echo "Expected Java 17, found $java_version" >&2; exit 2; }

SDKMANAGER=""
for candidate in "$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" "$ANDROID_HOME/cmdline-tools/bin/sdkmanager"; do
  if [[ -x "$candidate" ]]; then SDKMANAGER="$candidate"; break; fi
done
[[ -n "$SDKMANAGER" ]] || SDKMANAGER="$(command -v sdkmanager || true)"
[[ -n "$SDKMANAGER" ]] || { echo "Android SDK command-line tools (sdkmanager) not found; set ANDROID_HOME." >&2; exit 2; }
yes | "$SDKMANAGER" --licenses >/dev/null || true
"$SDKMANAGER" --install "platform-tools" "platforms;android-35" "build-tools;35.0.1" "cmdline-tools;latest" "ndk;28.1.13356709"

TEMPLATE_DIR="$HOME/.local/share/godot/export_templates/4.7.2.stable"
if [[ ! -f "$TEMPLATE_DIR/version.txt" ]]; then
  command -v curl >/dev/null 2>&1 && command -v unzip >/dev/null 2>&1 || { echo "curl and unzip are required for export templates." >&2; exit 2; }
  temp_dir="$(mktemp -d)"
  trap 'rm -rf "$temp_dir"' EXIT
  curl --fail --location --retry 3 "https://github.com/godotengine/godot-builds/releases/download/4.7.2-stable/Godot_v4.7.2-stable_export_templates.tpz" -o "$temp_dir/templates.tpz"
  mkdir -p "$temp_dir/unpacked" "$TEMPLATE_DIR"
  unzip -q "$temp_dir/templates.tpz" -d "$temp_dir/unpacked"
  template_source="$(find "$temp_dir/unpacked" -type f -name version.txt -print -quit | xargs -r dirname)"
  [[ -n "$template_source" ]] || { echo "Godot export template archive is invalid." >&2; exit 2; }
  cp -a "$template_source/." "$TEMPLATE_DIR/"
  rm -rf "$temp_dir"
  trap - EXIT
fi
[[ "$(tr -d '\r\n' < "$TEMPLATE_DIR/version.txt")" == "4.7.2.stable" ]] || { echo "Godot export template version mismatch." >&2; exit 2; }

mkdir -p "$HOME/.config/godot"
JAVA_HOME_RESOLVED="\${JAVA_HOME:-$(dirname "$(dirname "$(readlink -f "$(command -v java)")")")}"
cat > "$HOME/.config/godot/editor_settings-4.tres" <<EOF
[gd_resource type="EditorSettings" format=3]
[resource]
export/android/android_sdk_path = "$ANDROID_HOME"
export/android/java_sdk_path = "$JAVA_HOME_RESOLVED"
EOF

BUILD_DIR="$ROOT/build/android"
APK="$BUILD_DIR/Invincible-android-arm64-debug.apk"
mkdir -p "$BUILD_DIR"
if [[ -z "\${GODOT_ANDROID_KEYSTORE_DEBUG_PATH:-}" ]]; then
  command -v keytool >/dev/null 2>&1 || { echo "keytool is required to create a debug keystore." >&2; exit 2; }
  KEYSTORE="$BUILD_DIR/android-debug.keystore"
  if [[ ! -f "$KEYSTORE" ]]; then
    keytool -genkeypair -v -storetype JKS -keystore "$KEYSTORE" -storepass android -alias androiddebugkey -keypass android -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Android Debug,O=Android,C=US"
  fi
  export GODOT_ANDROID_KEYSTORE_DEBUG_PATH="$KEYSTORE"
  export GODOT_ANDROID_KEYSTORE_DEBUG_USER="androiddebugkey"
  export GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD="android"
fi

"$GODOT_BIN" --headless --path "$ROOT" --import
"$GODOT_BIN" --headless --path "$ROOT" --export-debug "Android ARM64" "$APK"
[[ -s "$APK" ]] || { echo "Android export did not produce an APK." >&2; exit 1; }
unzip -Z1 "$APK" | grep -q '^lib/arm64-v8a/' || { echo "APK has no ARM64 native libraries." >&2; exit 1; }

# Reject incomplete Git LFS checkouts before making the source snapshot.
if git -C "$ROOT" lfs version >/dev/null 2>&1; then
  while IFS= read -r lfs_path; do
    [[ -f "$ROOT/$lfs_path" ]] || { echo "Missing Git LFS asset: $lfs_path" >&2; exit 1; }
    if head -c 64 "$ROOT/$lfs_path" | grep -q 'version https://git-lfs.github.com/spec/v1'; then
      echo "Git LFS pointer not downloaded: $lfs_path" >&2; exit 1
    fi
  done < <(git -C "$ROOT" lfs ls-files -n)
fi

BUNDLE="$BUILD_DIR/Invincible-Android-ARM64-Debug-Bundle"
rm -rf "$BUNDLE"
mkdir -p "$BUNDLE/APK" "$BUNDLE/Source" "$BUNDLE/Tools"
cp "$APK" "$BUNDLE/APK/"
cp "$ROOT/export_presets.cfg" "$BUNDLE/Tools/"
cp "$ROOT/project.godot" "$BUNDLE/Tools/"
cp "$ROOT/tools/rebuild_android_debug.sh" "$BUNDLE/Tools/"
SOURCE_SHA="\${GITHUB_SHA:-$(git -C "$ROOT" rev-parse HEAD 2>/dev/null || echo unknown)}"
SOURCE_BRANCH="\${GITHUB_REF_NAME:-$(git -C "$ROOT" branch --show-current 2>/dev/null || echo source-snapshot)}"
tar -czf "$BUNDLE/Source/Invincible-source-$SOURCE_SHA.tar.gz" \
  --exclude='./.git' --exclude='./.godot' --exclude='./.android' --exclude='./.gradle' \
  --exclude='./build' --exclude='./BACKUP RECOVERY .zip' --exclude='*.apk' --exclude='*.aab' \
  --exclude='*.keystore' --exclude='*.jks' -C "$ROOT" .

cat > "$BUNDLE/BUILD-INSTRUCTIONS.md" <<'DOC'
# Invincible — Android ARM64 debug rebuild bundle

This bundle contains the exact game source snapshot used for the included APK, the Godot project/export configuration, and the rebuild script.

## Bundle contents
- APK/ — installable Android ARM64 debug APK.
- Source/ — complete source snapshot, including checked-out Git LFS assets.
- Tools/rebuild_android_debug.sh — repeatable build/export script.
- Tools/project.godot and Tools/export_presets.cfg — key project and Android export configuration.
- BUILD-INFO.txt — source revision and toolchain versions.
- SHA256SUMS — integrity checks for every bundle file except this checksum list.

## Required external tools
These are not copied into the bundle because they are large, platform-specific toolchains:
- Godot 4.7.2 Stable editor/command-line executable.
- Matching Godot 4.7.2 Stable Android export templates (the script downloads them if absent).
- Java JDK 17.
- Android SDK command-line tools, platform-tools, Android platform 35, build-tools 35.0.1 and NDK 28.1.13356709.
- Bash, curl, tar, unzip and sha256sum (Linux, macOS or WSL2).

## Rebuild
1. Extract the source archive from Source/.
2. Install the external tools above.
3. Open a terminal in the extracted source root.
4. Set GODOT_BIN to the Godot 4.7.2 executable if it is not named godot.
5. Set ANDROID_HOME to your Android SDK folder.
6. Run: bash tools/rebuild_android_debug.sh

The script imports the project, installs the pinned Android SDK packages, downloads matching Godot export templates if needed, creates a local debug keystore if one is not supplied, exports the Android ARM64 debug APK, and verifies its ARM64 library payload.

## Signing note
The included APK is a debug build. A locally rebuilt APK is signed with a locally generated Android debug key unless standard Godot debug-keystore environment variables are supplied. It will not have the same signing identity as a separately generated debug APK, so Android may require uninstalling the previous copy before installing the rebuilt one. Never use a debug key for public release distribution.

## Reproducibility note
The source revision and build environment are recorded in BUILD-INFO.txt. Android SDK/Godot downloads may change availability over time; the required version numbers are pinned here. A matching toolchain should produce a functionally equivalent debug APK, but byte-for-byte identical APK output is not guaranteed.
DOC

cat > "$BUNDLE/BUILD-INFO.txt" <<EOF
Project: Invincible
Build type: Android debug
Package ID: com.originalstudio.superherogame
Target ABI: arm64-v8a
Godot: $version
Java: $java_version
Android platform: android-35
Android build tools: 35.0.1
Android NDK: 28.1.13356709
Source branch: $SOURCE_BRANCH
Source commit: $SOURCE_SHA
Build timestamp UTC: $(date -u +%Y-%m-%dT%H:%M:%SZ)
Export preset: Android ARM64
APK: APK/Invincible-android-arm64-debug.apk
Source archive: Source/Invincible-source-$SOURCE_SHA.tar.gz
EOF
(
  cd "$BUNDLE"
  find . -type f ! -name SHA256SUMS -print0 | sort -z | xargs -0 sha256sum > SHA256SUMS
)
echo "ANDROID_DEBUG_REBUILD_BUNDLE=$BUNDLE"
