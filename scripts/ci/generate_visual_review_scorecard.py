#!/usr/bin/env python3
"""Generate a capture signal scorecard and a visual-review brief.

Automated scores are image-signal proxies, not art direction or reference similarity.
A human/multimodal reviewer must inspect frames for semantic visual qualities.
"""
from __future__ import annotations
import argparse
import json
from pathlib import Path

def clamp(value: float, low: float, high: float) -> float:
    return max(low, min(high, value))

def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("video_qa", type=Path)
    parser.add_argument("probe", type=Path)
    parser.add_argument("--json", type=Path, required=True)
    parser.add_argument("--markdown", type=Path, required=True)
    args = parser.parse_args()
    qa=json.loads(args.video_qa.read_text(encoding="utf-8"))
    probe=json.loads(args.probe.read_text(encoding="utf-8"))
    stream=probe["streams"][0]
    width,height=int(stream["width"]),int(stream["height"])
    numerator,denominator=map(int,stream["r_frame_rate"].split("/"))
    fps=numerator/max(1,denominator)
    duration=float(probe["format"]["duration"])
    contrast_min=float(qa.get("frame_contrast_min",0.0))
    visible_ratio=float(qa.get("frames_with_visible_contrast",0))/max(1,int(qa.get("sampled_frames",0)))
    changed=int(qa.get("changing_frame_pairs",0))
    needed=max(1,int(qa.get("required_changing_frame_pairs",1)))
    max_delta=float(qa.get("maximum_mean_frame_delta",0.0))
    contrast_score=clamp(contrast_min/8.0*25.0,0.0,25.0)
    visibility_score=clamp(visible_ratio/0.95*25.0,0.0,25.0)
    motion_score=clamp(changed/needed*12.5,0.0,25.0)
    format_score=25.0 if width>=1280 and height>=720 and fps>=29.0 and 9<=duration<=11 else 15.0
    total=round(contrast_score+visibility_score+motion_score+format_score,1)
    report={
      "capture":{"width":width,"height":height,"fps":round(fps,3),"duration_seconds":round(duration,3)},
      "automated_proxy_scores":{"contrast":round(contrast_score,1),"visible_frame_ratio":round(visibility_score,1),"motion_activity":round(motion_score,1),"technical_format":round(format_score,1),"total":total,"maximum":100,"warning":"Proxy score only: not a semantic art-direction score."},
      "measured_evidence":{"minimum_sampled_frame_contrast":contrast_min,"visible_contrast_frame_ratio":round(visible_ratio,4),"changing_frame_pairs":changed,"required_changing_frame_pairs":needed,"maximum_mean_frame_delta":max_delta,"black_frame_check":qa.get("result","UNKNOWN")},
      "reference_targets":{
        "combat_invincible_vs_inspired":["Original hero silhouette/readability","Purposeful poses and animation arcs","Expressive face/material separation","Comic-book shapes, controlled palette and ink treatment","Impact VFX with readable anticipation/contact/aftermath"],
        "open_world_spider_man_2_inspired":["Layered skyline and street landmarks sell city scale","Architectural variation and environment detail density","Camera communicates speed, direction and momentum","Hero and motion remain readable at traversal speed","Cinematic framing, lighting and colour"]
      },
      "visual_review":{"status":"PENDING_MULTIMODAL_FRAME_REVIEW","reviewed_frames":[],"combat_reference_score_0_to_5":None,"world_reference_score_0_to_5":None,"strengths":[],"shortcomings":[],"highest_priority_changes":[],"before_after_comparison":None,"note":"Inspect MP4 and filmstrip. CI signal metrics cannot score art direction or reference similarity."}
    }
    args.json.parent.mkdir(parents=True,exist_ok=True)
    args.json.write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")
    lines=[
      "# Gameplay Visual Review — Automatic Capture","",
      f"- Capture: {width}x{height}, {fps:.2f} FPS, {duration:.2f} seconds",
      f"- Automated image-signal proxy: **{total}/100**",
      "- **Not an art-direction score.** Multimodal frame review is pending.","",
      "## Evidence signals",
      f"- Contrast proxy: {contrast_score:.1f}/25 (min sampled contrast {contrast_min:.3f})",
      f"- Visible-frame ratio proxy: {visibility_score:.1f}/25 ({visible_ratio:.1%})",
      f"- Motion proxy: {motion_score:.1f}/25 ({changed} changing pairs; max mean delta {max_delta:.3f})",
      f"- Format proxy: {format_score:.1f}/25","",
      "## Visual reference review rubric — score 0–5 after inspection","",
      "### Character/combat: Invincible VS-inspired (original IP only)",
      "- Hero silhouette and proportions readable at gameplay distance",
      "- Face, body shape, pose and emotion",
      "- Comic shading, bold palette, shape/ink language and material separation",
      "- Anticipation, contact, follow-through and recovery",
      "- Impact VFX support hit direction/scale without obscuring action","",
      "### Open world/traversal: Spider-Man 2-inspired",
      "- Skyline, landmarks, street detail and vertical depth",
      "- Architectural/environment variety and believable detail density",
      "- Camera communicates speed, direction and momentum",
      "- Hero/movement readable at high speed",
      "- Composition, lighting, colour and HUD clutter","",
      "## Reviewer must",
      "Inspect MP4/filmstrip; cite frame/time evidence; score both 0–5; compare prior capture; list three biggest gaps and concrete repo changes. Do not score categories not shown.",
      "",
      "Status: **PENDING_MULTIMODAL_FRAME_REVIEW**"
    ]
    args.markdown.parent.mkdir(parents=True,exist_ok=True)
    args.markdown.write_text("\n".join(lines)+"\n",encoding="utf-8")
    print(f"VISUAL_REVIEW_SCORECARD_CREATED={total}/100|FRAME_REVIEW=PENDING")
    return 0
if __name__=="__main__":
    raise SystemExit(main())
