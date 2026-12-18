#!/usr/bin/env python3
"""Python runner and input validator for aut-ffmpeg-audio-video-batch."""

import argparse
import json
import sys
from pathlib import Path
from typing import Any, Dict, List

SKILL_SPEC: Dict[str, Any] = json.loads(r"""{
  "id": "235",
  "slug": "aut-ffmpeg-audio-video-batch",
  "title": "Automated FFmpeg Video Transcoding, Clipping, and Subtitle Burn-In",
  "description": "Builds deterministic FFmpeg batch pipelines for H.264/H.265/VP9 transcoding, lossless clipping, audio loudness normalization, and ASS/SRT subtitle burn-in with ffprobe pre-checks.",
  "category": "Workflow Automation & Scripting",
  "language": "en",
  "nd30Compliant": false,
  "inputsRequired": [
    {
      "field": "Source Media & Format",
      "detail": "Input directory/extensions, expected codecs, and whether files may have variable frame rate (VFR) or missing audio tracks."
    },
    {
      "field": "Target Delivery Spec",
      "detail": "Container (`mp4`, `webm`, `mkv`), video codec (`libx264`, `libx265`), CRF/bitrate target, max resolution, and audio codec (`aac`)."
    },
    {
      "field": "Filter & Subtitle Requirements",
      "detail": "Trim timestamps, scaling/cropping rules, loudness target (LUFS), and SRT/ASS subtitle burn-in styling."
    },
    {
      "field": "Hardware & Concurrency",
      "detail": "CPU thread budget or hardware encoder (`h264_nvenc`, `h264_videotoolbox`) and max parallel jobs."
    }
  ],
  "workflowSteps": [
    {
      "stepTitle": "Probe Source Streams with ffprobe",
      "actions": [
        "Run `ffprobe -v error -print_format json -show_format -show_streams` on each input file.",
        "Detect video dimensions, rotation metadata, audio stream presence, and duration before assembling the FFmpeg command."
      ]
    },
    {
      "stepTitle": "Construct Deterministic Filtergraph",
      "actions": [
        "Use `-vf` with even-dimension rounding (`scale='min(1920,iw)':-2`) and `-pix_fmt yuv420p` for universal browser/QuickTime playback.",
        "For subtitle burn-in, escape Windows/colon paths properly in `subtitles='...'` or copy the `.srt` into the temp working directory."
      ]
    },
    {
      "stepTitle": "Configure Encoding, Faststart, and Loudness",
      "actions": [
        "Set `-c:v libx264 -preset medium -crf 22` (or hardware equivalent) and `-movflags +faststart` for instant web streaming.",
        "Apply `-af loudnorm=I=-16:TP=-1.5:LRA=11` when normalizing podcast/webinar audio."
      ]
    },
    {
      "stepTitle": "Execute Safely in Batch Loop",
      "actions": [
        "Pass `-nostdin -y` and write to `output/<name>.tmp.mp4`, renaming to `output/<name>.mp4` only after FFmpeg exits `0`.",
        "Log exact FFmpeg command, elapsed time, and input vs. output file sizes."
      ]
    },
    {
      "stepTitle": "Verify Output Playability",
      "actions": [
        "Run `ffprobe` on generated outputs to confirm expected resolution, `yuv420p`, audio sync, and non-zero duration.",
        "Spot-check a frame grab (`-ss 00:00:05 -vframes 1`) when burning in subtitles or watermarks."
      ]
    }
  ],
  "rules": [
    "H.264/yuv420p rule: width and height MUST both be divisible by 2; use `-2` in `scale=1280:-2` to auto-round.",
    "Fast seek vs. accurate cut: place `-ss` before `-i` for fast keyframe seek, or combine `-ss` before `-i` with re-encoding for frame-accurate cuts.",
    "Batch stdin rule: always include `-nostdin` inside `while read` or `find` loops so FFmpeg does not consume filenames from stdin.",
    "Web MP4 baseline: `-c:v libx264 -pix_fmt yuv420p -c:a aac -b:a 128k -movflags +faststart`."
  ],
  "pitfalls": [
    "Omitting `-nostdin` in a `while read` bash loop, causing FFmpeg to swallow bytes from the file list and corrupt subsequent iterations.",
    "Passing unescaped Windows drive colons (`C:\\...`) to the `subtitles=` filter, causing filtergraph parse errors.",
    "Using `-c copy` when trimming arbitrary timestamps, resulting in frozen frames or A/V desync before the next keyframe."
  ],
  "checklist": [
    "Batch script with `ffprobe` pre-flight, `-nostdin`, and `--dry-run` command preview.",
    "Web-compatible encoding (`yuv420p`, even dimensions, `+faststart`).",
    "Atomic temp-file output naming so failed encodes never leave corrupt `.mp4` files.",
    "Post-encode `ffprobe` verification confirming duration and stream integrity."
  ]
}""")


def build_template() -> Dict[str, str]:
    """Create starter JSON keyed by every required field."""
    return {item["field"]: "" for item in SKILL_SPEC["inputsRequired"]}


def validate_payload(payload: Dict[str, Any]) -> Dict[str, Any]:
    """Validate input JSON against required fields."""
    missing: List[str] = []
    present: List[str] = []
    for item in SKILL_SPEC["inputsRequired"]:
        field = item["field"]
        val = payload.get(field)
        if val is None or (isinstance(val, str) and not val.strip()):
            missing.append(field)
        else:
            present.append(field)
    total = len(SKILL_SPEC["inputsRequired"])
    score = round((len(present) / total) * 100, 1) if total else 100.0
    return {
        "skill": SKILL_SPEC["slug"],
        "ready": len(missing) == 0,
        "readinessPercent": score,
        "presentFields": present,
        "missingFields": missing,
    }


def render_runbook(payload: Dict[str, Any]) -> str:
    """Render structured Markdown runbook from supplied inputs."""
    lines = [
        f"# Runbook: [{SKILL_SPEC['id']}] {SKILL_SPEC['title']}",
        f"- Category: {SKILL_SPEC['category']}",
        "",
        "## Provided Inputs",
    ]
    for item in SKILL_SPEC["inputsRequired"]:
        field = item["field"]
        lines.append(f"- **{field}**: {payload.get(field, '<missing>')}")
    lines.append("")
    lines.append("## Workflow Steps")
    for idx, step in enumerate(SKILL_SPEC["workflowSteps"], start=1):
        lines.append(f"{idx}. **{step['stepTitle']}**")
        for act in step["actions"]:
            lines.append(f"   - {act}")
    lines.append("")
    lines.append("## Checklist")
    for chk in SKILL_SPEC["checklist"]:
        lines.append(f"- [ ] {chk}")
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description=f"Runner for {SKILL_SPEC['slug']}")
    parser.add_argument("--info", action="store_true")
    parser.add_argument("--checklist", action="store_true")
    parser.add_argument("--template", metavar="FILE")
    parser.add_argument("--validate", metavar="FILE")
    parser.add_argument("--runbook", metavar="FILE")
    args = parser.parse_args()

    if args.template:
        out_path = Path(args.template)
        out_path.write_text(json.dumps(build_template(), indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(f"Wrote starter input template to {out_path}")
        return 0
    if args.validate:
        data = json.loads(Path(args.validate).read_text(encoding="utf-8"))
        report = validate_payload(data)
        print(json.dumps(report, indent=2, ensure_ascii=False))
        return 0 if report["ready"] else 2
    if args.runbook:
        data = json.loads(Path(args.runbook).read_text(encoding="utf-8"))
        print(render_runbook(data))
        return 0
    if args.checklist:
        for idx, chk in enumerate(SKILL_SPEC["checklist"], start=1):
            print(f"{idx}. [ ] {chk}")
        return 0

    print(json.dumps({
        "id": SKILL_SPEC["id"],
        "slug": SKILL_SPEC["slug"],
        "title": SKILL_SPEC["title"],
        "category": SKILL_SPEC["category"],
        "requiredInputCount": len(SKILL_SPEC["inputsRequired"]),
        "workflowStepCount": len(SKILL_SPEC["workflowSteps"]),
    }, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
