#!/usr/bin/env python3
"""Check that a rendered gameplay capture contains visible, changing image content."""

from __future__ import annotations

import argparse
import json
import math
import statistics
import subprocess
import sys
from pathlib import Path


WIDTH = 160
HEIGHT = 90
PIXELS = WIDTH * HEIGHT
SAMPLE_FPS = 4
SEEK_SECONDS = 0.5


def fail(message: str) -> int:
    print(f"CAPTURE_VIDEO_QA=FAIL|{message}", file=sys.stderr)
    return 1



def create_annotated_filmstrip(video: Path) -> tuple[Path | None, str]:
    """Extract evenly spaced frames from the already annotated capture video."""
    probe_command = [
        "ffprobe",
        "-v",
        "error",
        "-show_entries",
        "format=duration",
        "-of",
        "default=noprint_wrappers=1:nokey=1",
        str(video),
    ]
    try:
        probe = subprocess.run(
            probe_command,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            check=False,
        )
    except FileNotFoundError:
        return None, "ffprobe was not found on PATH"
    if probe.returncode != 0:
        detail = probe.stderr[-800:]
        return None, f"ffprobe could not read capture duration: {detail}"
    try:
        duration = float(probe.stdout.strip())
    except ValueError:
        return None, f"invalid capture duration: {probe.stdout!r}"
    if not math.isfinite(duration) or duration <= 0.0:
        return None, f"capture duration is not positive and finite: {duration}"

    columns = 4
    rows = 3
    frame_count = columns * rows
    frame_width = 320
    frame_height = 180
    sample_rate = frame_count / duration
    output = video.with_name(f"{video.stem}-filmstrip.png")
    video_filter = (
        f"fps={sample_rate:.10f},"
        f"scale={frame_width}:{frame_height}:force_original_aspect_ratio=decrease,"
        f"pad={frame_width}:{frame_height}:(ow-iw)/2:(oh-ih)/2:color=black,"
        f"tile={columns}x{rows}:nb_frames={frame_count}:padding=12:margin=12:color=0x101820"
    )
    command = [
        "ffmpeg",
        "-y",
        "-nostdin",
        "-hide_banner",
        "-loglevel",
        "error",
        "-i",
        str(video),
        "-vf",
        video_filter,
        "-frames:v",
        "1",
        str(output),
    ]
    try:
        rendered = subprocess.run(
            command,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            check=False,
        )
    except FileNotFoundError:
        return None, "ffmpeg was not found on PATH while generating filmstrip"
    if rendered.returncode != 0 or not output.is_file() or output.stat().st_size == 0:
        detail = rendered.stderr.decode("utf-8", errors="replace")[-800:]
        return None, f"filmstrip generation failed: {detail}"
    return output, ""


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("video", type=Path)
    parser.add_argument("--report", type=Path)
    parser.add_argument("--filmstrip-only", action="store_true",
                        help="Generate an annotated filmstrip without long-clip quality thresholds.")
    args = parser.parse_args()

    if not args.video.is_file() or args.video.stat().st_size == 0:
        return fail(f"video missing or empty: {args.video}")

    if args.filmstrip_only:
        filmstrip_path, filmstrip_error = create_annotated_filmstrip(args.video)
        if filmstrip_path is None:
            return fail(filmstrip_error)
        report = {
            "result": "FILMSTRIP_ONLY",
            "quality_validation": "SKIPPED_SHORT_DIAGNOSTIC_CLIP",
            "filmstrip": {
                "path": filmstrip_path.name,
                "columns": 4,
                "rows": 3,
                "sampled_frames": 12,
                "source": "annotated_capture_video",
            },
        }
        if args.report:
            args.report.parent.mkdir(parents=True, exist_ok=True)
            args.report.write_text(json.dumps(report, indent=2) + "\\n", encoding="utf-8")
        print("CAPTURE_FILMSTRIP=PASS|"
              f"PATH={filmstrip_path.name}|FRAMES=12|GRID=4x3|SOURCE=ANNOTATED_VIDEO")
        print("CAPTURE_VIDEO_QA=SKIPPED_SHORT_DIAGNOSTIC_CLIP|FILMSTRIP_ONLY=PASS")
        print(json.dumps(report, indent=2))
        return 0

    command = [
        "ffmpeg",
        "-nostdin",
        "-hide_banner",
        "-loglevel",
        "error",
        "-ss",
        str(SEEK_SECONDS),
        "-i",
        str(args.video),
        "-vf",
        f"fps={SAMPLE_FPS},scale={WIDTH}:{HEIGHT}:flags=area,format=gray",
        "-f",
        "rawvideo",
        "-pix_fmt",
        "gray",
        "pipe:1",
    ]
    try:
        decoded = subprocess.run(
            command,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            check=False,
        )
    except FileNotFoundError:
        return fail("ffmpeg was not found on PATH")

    if decoded.returncode != 0:
        detail = decoded.stderr.decode("utf-8", errors="replace")[-1200:]
        return fail(f"ffmpeg decode failed: {detail}")

    raw = decoded.stdout
    if len(raw) % PIXELS:
        return fail(f"decoded byte count {len(raw)} is not frame aligned")

    frame_count = len(raw) // PIXELS
    if frame_count < 10:
        return fail(f"only {frame_count} sampled frames; expected at least 10 (2.5 seconds at 4 FPS)")

    frames = [raw[index : index + PIXELS] for index in range(0, len(raw), PIXELS)]
    luminance = [statistics.fmean(frame) for frame in frames]
    contrast = [statistics.pstdev(frame) for frame in frames]

    black_frames = [index for index, mean in enumerate(luminance) if mean <= 8.0]
    if black_frames:
        return fail(
            f"{len(black_frames)} sampled near-black frames (indices {black_frames[:8]})"
        )

    detailed_frames = sum(spread >= 2.0 for spread in contrast)
    if detailed_frames < math.ceil(frame_count * 0.80):
        return fail(
            f"only {detailed_frames}/{frame_count} frames have visible image contrast"
        )

    motion_deltas = [
        sum(abs(left - right) for left, right in zip(previous, current)) / PIXELS
        for previous, current in zip(frames, frames[1:])
    ]
    changed_pairs = sum(delta >= 0.15 for delta in motion_deltas)
    required_pairs = max(2, math.ceil(len(motion_deltas) * 0.05))
    maximum_delta = max(motion_deltas, default=0.0)
    if changed_pairs < required_pairs or maximum_delta < 0.50:
        return fail(
            "capture appears frozen: "
            f"{changed_pairs} changing frame pairs, max mean delta {maximum_delta:.3f}"
        )

    filmstrip_path, filmstrip_error = create_annotated_filmstrip(args.video)
    if filmstrip_path is None:
        return fail(filmstrip_error)
    print(
        "CAPTURE_FILMSTRIP=PASS|"
        f"PATH={filmstrip_path.name}|FRAMES=12|GRID=4x3|SOURCE=ANNOTATED_VIDEO"
    )

    report = {
        "result": "PASS",
        "sample_fps": SAMPLE_FPS,
        "sample_size": [WIDTH, HEIGHT],
        "seek_seconds": SEEK_SECONDS,
        "filmstrip": {
            "path": filmstrip_path.name,
            "columns": 4,
            "rows": 3,
            "sampled_frames": 12,
            "source": "annotated_capture_video",
        },
        "sampled_frames": frame_count,
        "mean_luminance_min": round(min(luminance), 3),
        "mean_luminance_max": round(max(luminance), 3),
        "mean_luminance_average": round(statistics.fmean(luminance), 3),
        "frame_contrast_min": round(min(contrast), 3),
        "frames_with_visible_contrast": detailed_frames,
        "changing_frame_pairs": changed_pairs,
        "required_changing_pairs": required_pairs,
        "maximum_mean_frame_delta": round(maximum_delta, 3),
        "thresholds": {
            "near_black_mean_luminance_lte": 8.0,
            "visible_contrast_stddev_gte": 2.0,
            "visible_contrast_frame_ratio_gte": 0.80,
            "changing_pair_mean_delta_gte": 0.15,
            "maximum_mean_frame_delta_gte": 0.50,
        },
    }

    if args.report:
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")

    print("CAPTURE_VIDEO_QA=PASS")
    print(json.dumps(report, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
