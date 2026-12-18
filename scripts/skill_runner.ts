import fs from "node:fs";
import path from "node:path";

export interface SkillInputSpec {
  field: string;
  detail: string;
}

export interface WorkflowStepSpec {
  stepTitle: string;
  actions: string[];
}

export interface SkillSpecification {
  id: string;
  slug: string;
  title: string;
  description: string;
  category: string;
  language: string;
  inputsRequired: SkillInputSpec[];
  workflowSteps: WorkflowStepSpec[];
  rules: string[];
  pitfalls: string[];
  checklist: string[];
}

export interface ValidationSummary {
  slug: string;
  ready: boolean;
  readinessPercent: number;
  presentFields: string[];
  missingFields: string[];
}

export const SKILL_SPEC: SkillSpecification = {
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
};

export function createInputTemplate(): Record<string, string> {
  const template: Record<string, string> = {};
  for (const item of SKILL_SPEC.inputsRequired) {
    template[item.field] = "";
  }
  return template;
}

export function validateSkillInput(payload: Record<string, unknown>): ValidationSummary {
  const presentFields: string[] = [];
  const missingFields: string[] = [];
  for (const item of SKILL_SPEC.inputsRequired) {
    const raw = payload[item.field];
    const hasValue = raw !== undefined && raw !== null && String(raw).trim().length > 0;
    if (hasValue) presentFields.push(item.field);
    else missingFields.push(item.field);
  }
  const total = SKILL_SPEC.inputsRequired.length;
  const readinessPercent = total > 0 ? Math.round((presentFields.length / total) * 1000) / 10 : 100;
  return { slug: SKILL_SPEC.slug, ready: missingFields.length === 0, readinessPercent, presentFields, missingFields };
}

function runCli(): void {
  const args = process.argv.slice(2);
  if (args.includes("--checklist")) {
    console.log(SKILL_SPEC.checklist.map((item, idx) => `${idx + 1}. [ ] ${item}`).join("\n"));
    return;
  }
  const tplIdx = args.indexOf("--template");
  if (tplIdx !== -1 && args[tplIdx + 1]) {
    const outPath = path.resolve(args[tplIdx + 1]);
    fs.writeFileSync(outPath, JSON.stringify(createInputTemplate(), null, 2) + "\n", "utf8");
    console.log("Wrote template:", outPath);
    return;
  }
  const valIdx = args.indexOf("--validate");
  if (valIdx !== -1 && args[valIdx + 1]) {
    const parsed = JSON.parse(fs.readFileSync(path.resolve(args[valIdx + 1]), "utf8")) as Record<string, unknown>;
    const result = validateSkillInput(parsed);
    console.log(JSON.stringify(result, null, 2));
    if (!result.ready) process.exitCode = 2;
    return;
  }
  console.log(JSON.stringify({
    id: SKILL_SPEC.id,
    slug: SKILL_SPEC.slug,
    title: SKILL_SPEC.title,
    category: SKILL_SPEC.category,
    inputs: SKILL_SPEC.inputsRequired.map((x) => x.field),
  }, null, 2));
}

if (process.argv[1] && process.argv[1].endsWith("skill_runner.ts")) {
  runCli();
}
