#!/usr/bin/env python3
"""Capture a real Unreal game window and validate synchronized telemetry."""

from __future__ import annotations

import argparse
import csv
import hashlib
import json
import os
import shutil
import signal
import subprocess
import sys
import time
from pathlib import Path


REQUIRED_COLUMNS = {
    "monotonic_seconds", "frame_counter", "delta_seconds",
    "hero_valid", "hero_x", "hero_y", "hero_z",
    "velocity_x", "velocity_y", "velocity_z",
    "camera_valid", "camera_x", "camera_y", "camera_z",
    "camera_pitch", "camera_yaw", "camera_roll",
    "flight_state", "combat_state", "hero_speed_mps", "dive_energy", "boost_meter",
}
VALID_FLIGHT_STATES = {"Hover", "Cruise", "Dive", "Slingshot", "Boost", "WallSkim"}


def require_tool(name: str) -> str:
    path = shutil.which(name)
    if not path:
        raise RuntimeError(f"Required executable not found on capture host: {name}")
    return path


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def parse_resolution(value: str) -> tuple[int, int]:
    try:
        width_text, height_text = value.lower().split("x", 1)
        width, height = int(width_text), int(height_text)
    except (ValueError, TypeError):
        raise argparse.ArgumentTypeError("Resolution must look like 1920x1080")
    if width < 320 or height < 240:
        raise argparse.ArgumentTypeError("Resolution must be at least 320x240")
    return width, height


def validate_telemetry(path: Path) -> tuple[int, float, float]:
    if not path.is_file() or path.stat().st_size == 0:
        raise RuntimeError("Game did not produce telemetry.csv; capture is not reviewable")
    with path.open("r", newline="", encoding="utf-8-sig") as stream:
        reader = csv.DictReader(stream)
        columns = set(reader.fieldnames or [])
        missing = REQUIRED_COLUMNS - columns
        if missing:
            raise RuntimeError("Telemetry is missing required columns: " + ", ".join(sorted(missing)))
        count = 0
        hero_samples = 0
        camera_samples = 0
        first = last = None
        previous = float("-inf")
        previous_frame = -1
        for row in reader:
            try:
                timestamp = float(row["monotonic_seconds"])
                frame_counter = int(row["frame_counter"])
                delta_seconds = float(row["delta_seconds"])
            except (TypeError, ValueError, KeyError):
                raise RuntimeError(f"Invalid telemetry values at data row {count + 2}")
            if timestamp < previous:
                raise RuntimeError(f"Telemetry timestamps moved backwards at data row {count + 2}")
            if frame_counter <= previous_frame or delta_seconds <= 0:
                raise RuntimeError(f"Frame counter or delta time is invalid at data row {count + 2}")
            if row["camera_valid"].strip().lower() == "true":
                camera_samples += 1
            if row["hero_valid"].strip().lower() == "true":
                hero_samples += 1
                if row["flight_state"] not in VALID_FLIGHT_STATES:
                    raise RuntimeError(f"Invalid flight state at data row {count + 2}: {row['flight_state']}")
                try:
                    speed = float(row["hero_speed_mps"])
                    dive = float(row["dive_energy"])
                    boost = float(row["boost_meter"])
                except (TypeError, ValueError):
                    raise RuntimeError(f"Invalid hero flight values at data row {count + 2}")
                if speed < 0 or not 0.0 <= dive <= 1.0 or not 0.0 <= boost <= 1.0:
                    raise RuntimeError(f"Hero flight values are outside valid ranges at data row {count + 2}")
            previous = timestamp
            previous_frame = frame_counter
            first = timestamp if first is None else first
            last = timestamp
            count += 1
    if count < 2 or first is None or last is None or last <= first:
        raise RuntimeError("Telemetry must contain at least two time-ordered frame samples")
    if hero_samples == 0:
        raise RuntimeError("Capture telemetry never observed the tagged hero pawn")
    if camera_samples == 0:
        raise RuntimeError("Capture telemetry never observed a valid player camera")
    return count, first, last


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--executable", required=True, type=Path, help="Packaged Unreal game executable")
    parser.add_argument("--output", required=True, type=Path, help="New/empty capture output directory")
    parser.add_argument("--duration", type=float, default=12.0, help="Capture duration in seconds")
    parser.add_argument("--resolution", type=parse_resolution, default=(1920, 1080))
    parser.add_argument("--fps", type=int, default=60)
    parser.add_argument("--startup-timeout", type=float, default=180.0, help="Seconds allowed for Unreal to initialize and start telemetry")
    parser.add_argument("--display", default=os.environ.get("DISPLAY", ""), help="X11 display, e.g. :99")
    parser.add_argument("--game-arg", action="append", default=[], help="Extra game argument; repeat as needed")
    args = parser.parse_args()

    game = args.executable.expanduser().resolve()
    output = args.output.expanduser().resolve()
    width, height = args.resolution
    if not game.is_file():
        parser.error(f"Game executable does not exist: {game}")
    if args.duration <= 0 or args.fps <= 0:
        parser.error("Duration and FPS must be positive")
    if not args.display:
        parser.error("No X11 DISPLAY found. Start the game and FFmpeg on the same Xvfb/X11 display.")
    output.mkdir(parents=True, exist_ok=True)
    if any(output.iterdir()):
        parser.error(f"Output directory must be empty: {output}")

    ffmpeg = require_tool("ffmpeg")
    ffprobe = require_tool("ffprobe")
    telemetry = output / "telemetry.csv"
    runtime_log = output / "runtime.log"
    launcher_log = output / "launcher.log"
    video = output / "gameplay.mp4"
    filmstrip = output / "filmstrip.png"
    events = output / "events.jsonl"

    display_input = args.display
    if not display_input.endswith((".0", ".1", ".2", ".3", ".4", ".5", ".6", ".7", ".8", ".9")):
        display_input += ".0"
    display_input += "+0,0"

    ffmpeg_command = [
        ffmpeg, "-hide_banner", "-y",
        "-f", "x11grab", "-draw_mouse", "0",
        "-framerate", str(args.fps), "-video_size", f"{width}x{height}",
        "-i", display_input, "-an", "-c:v", "libx264",
        "-preset", "veryfast", "-pix_fmt", "yuv420p",
        "-r", str(args.fps), "-fps_mode", "cfr", str(video),
    ]
    game_command = [
        str(game), "-game", "-log", f"-abslog={runtime_log}",
        "-invincible-capture",
        f"-invincible-capture-seconds={args.duration:g}",
        f"-invincible-telemetry={telemetry}",
        *args.game_arg,
    ]
    game_process = None
    capture = None
    ffmpeg_log = None
    early_exit = False
    startup_timeout = False
    capture_timeout = False
    capture_started_monotonic = None
    try:
        with launcher_log.open("a", encoding="utf-8") as log_stream:
            game_process = subprocess.Popen(game_command, stdout=log_stream, stderr=subprocess.STDOUT)
            startup_deadline = time.monotonic() + args.startup_timeout
            while time.monotonic() < startup_deadline:
                if game_process.poll() is not None:
                    early_exit = True
                    break
                if runtime_log.is_file() and "Telemetry capture started:" in runtime_log.read_text(encoding="utf-8", errors="replace"):
                    break
                time.sleep(0.2)
            else:
                startup_timeout = True

            if not early_exit and not startup_timeout:
                capture_started_monotonic = time.monotonic()
                ffmpeg_log = (output / "ffmpeg.log").open("w", encoding="utf-8")
                capture = subprocess.Popen(ffmpeg_command, stdout=ffmpeg_log, stderr=subprocess.STDOUT)
                capture_deadline = time.monotonic() + args.duration + 30.0
                while time.monotonic() < capture_deadline:
                    if telemetry.is_file() and telemetry.stat().st_size > 0:
                        break
                    if game_process.poll() is not None:
                        early_exit = True
                        break
                    time.sleep(0.2)
                else:
                    capture_timeout = True

            if game_process.poll() is None:
                game_process.terminate()
                try:
                    game_process.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    game_process.kill()
                    game_process.wait(timeout=5)
    finally:
        if game_process is not None and game_process.poll() is None:
            game_process.kill()
            game_process.wait()
        if capture is not None and capture.poll() is None:
            capture.send_signal(signal.SIGINT)
        if capture is not None:
            try:
                capture.wait(timeout=30)
            except subprocess.TimeoutExpired:
                capture.kill()
                capture.wait()
        if ffmpeg_log is not None:
            ffmpeg_log.close()

    if early_exit:
        raise RuntimeError("Unreal exited before telemetry was saved; inspect runtime.log and launcher.log")
    if startup_timeout:
        raise RuntimeError("Unreal did not start telemetry before --startup-timeout; inspect runtime.log")
    if capture_timeout:
        raise RuntimeError("Telemetry was not saved before the capture timeout; inspect runtime.log")
    if capture is None or capture_started_monotonic is None:
        raise RuntimeError("FFmpeg did not start after the game telemetry recorder became ready")
    if capture.returncode not in (0, 255):
        raise RuntimeError(f"FFmpeg capture failed with exit code {capture.returncode}; inspect ffmpeg.log")
    if not video.is_file() or video.stat().st_size == 0:
        raise RuntimeError("FFmpeg produced no gameplay.mp4")

    telemetry_rows, telemetry_start, telemetry_end = validate_telemetry(telemetry)
    if telemetry_end - telemetry_start < args.duration * 0.8:
        raise RuntimeError("Telemetry does not cover at least 80% of the requested capture duration")
    probe = subprocess.run(
        [ffprobe, "-v", "error", "-show_entries",
         "format=duration:stream=width,height,avg_frame_rate",
         "-of", "json", str(video)],
        check=True, capture_output=True, text=True,
    )
    probe_data = json.loads(probe.stdout)
    stream = next((item for item in probe_data.get("streams", []) if item.get("width")), {})
    duration = float(probe_data.get("format", {}).get("duration", 0))
    if duration <= 0 or not stream:
        raise RuntimeError("ffprobe could not validate the captured video stream")

    subprocess.run(
        [ffmpeg, "-hide_banner", "-y", "-i", str(video),
         "-vf", f"fps=12/{duration:.6f},scale=480:-1,tile=4x3",
         "-frames:v", "1", str(filmstrip)],
        check=True, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True,
    )
    if not events.exists():
        events.write_text("", encoding="utf-8")
    files = [video, filmstrip, telemetry, events, runtime_log, launcher_log, output / "ffmpeg.log"]
    metadata = {
        "capture_valid": True,
        "game_executable": str(game),
        "duration_requested_seconds": args.duration,
        "duration_video_seconds": duration,
        "resolution": {"width": stream["width"], "height": stream["height"]},
        "requested_capture_fps": args.fps,
        "video_average_frame_rate": stream.get("avg_frame_rate", "unknown"),
        "telemetry_rows": telemetry_rows,
        "telemetry_monotonic_start": telemetry_start,
        "telemetry_monotonic_end": telemetry_end,
        "telemetry_span_seconds": telemetry_end - telemetry_start,
        "telemetry_coverage_fraction": min(1.0, (telemetry_end - telemetry_start) / args.duration),
        "capture_started_monotonic": capture_started_monotonic,
        "capture_ended_monotonic": time.monotonic(),
        "capture_host_display": args.display,
        "artifacts_sha256": {path.name: sha256(path) for path in files if path.is_file()},
        "notes": [
            "MP4 is captured from the actual X11 game display.",
            "Telemetry is accepted only from the running game and must use monotonic_seconds, frame_counter and delta_seconds.",
            "An empty events.jsonl means no gameplay event adapter has emitted events yet; it is not evidence that no events occurred.",
            "This runner does not build Unreal. It requires a separately built executable and a host with FFmpeg, ffprobe and X11/Xvfb.",
        ],
    }
    (output / "capture-metadata.json").write_text(json.dumps(metadata, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"status": "CAPTURE_PACKAGE_CREATED", "output": str(output), "metadata": str(output / "capture-metadata.json")}, indent=2))
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (OSError, RuntimeError, subprocess.SubprocessError, json.JSONDecodeError) as error:
        print(f"capture failed: {error}", file=sys.stderr)
        raise SystemExit(2)
