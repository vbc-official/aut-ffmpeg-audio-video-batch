#!/usr/bin/env bash
set -euo pipefail

SKILL_ID="235"
SKILL_SLUG="aut-ffmpeg-audio-video-batch"
REPO_URL="https://github.com/vbc-official/aut-ffmpeg-audio-video-batch.git"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

show_help() {
  cat <<EOF
Usage: bash scripts/quickstart.sh [--info | --inputs | --checklist | --template FILE | --validate FILE | --install DIR]
Skill: [${SKILL_ID}] ${SKILL_SLUG}
EOF
}

show_info() {
  printf 'Skill ID: %s\n' "${SKILL_ID}"
  printf 'Slug:     %s\n' "${SKILL_SLUG}"
  printf 'Repo:     %s\n' "${REPO_URL}"
}

show_inputs() {
  printf 'Required inputs for %s:\n' "${SKILL_SLUG}"
  printf '  - %s: %s\n' "Source Media & Format" "Input directory/extensions, expected codecs, and whether files may have variable frame rate (VFR) or missing audio tracks."
  printf '  - %s: %s\n' "Target Delivery Spec" "Container (`mp4`, `webm`, `mkv`), video codec (`libx264`, `libx265`), CRF/bitrate target, max resolution, and audio codec (`aac`)."
  printf '  - %s: %s\n' "Filter & Subtitle Requirements" "Trim timestamps, scaling/cropping rules, loudness target (LUFS), and SRT/ASS subtitle burn-in styling."
  printf '  - %s: %s\n' "Hardware & Concurrency" "CPU thread budget or hardware encoder (`h264_nvenc`, `h264_videotoolbox`) and max parallel jobs."
}

show_checklist() {
  printf 'Verification checklist for %s:\n' "${SKILL_SLUG}"
  printf '%s\n' "1. [ ] Batch script with `ffprobe` pre-flight, `-nostdin`, and `--dry-run` command preview."
  printf '%s\n' "2. [ ] Web-compatible encoding (`yuv420p`, even dimensions, `+faststart`)."
  printf '%s\n' "3. [ ] Atomic temp-file output naming so failed encodes never leave corrupt `.mp4` files."
  printf '%s\n' "4. [ ] Post-encode `ffprobe` verification confirming duration and stream integrity."
}

MODE="${1:---info}"
case "${MODE}" in
  --help|-h) show_help ;;
  --info) show_info ;;
  --inputs) show_inputs ;;
  --checklist) show_checklist ;;
  --template)
    OUT_FILE="${2:-input-template.json}"
    if command -v python >/dev/null 2>&1; then python "${SCRIPT_DIR}/run_skill.py" --template "${OUT_FILE}"; else node "${SCRIPT_DIR}/validate_skill.js" --template "${OUT_FILE}"; fi
    ;;
  --validate)
    IN_FILE="${2:?Missing input JSON file path}"
    if command -v python >/dev/null 2>&1; then python "${SCRIPT_DIR}/run_skill.py" --validate "${IN_FILE}"; else node "${SCRIPT_DIR}/validate_skill.js" --validate "${IN_FILE}"; fi
    ;;
  --install)
    TARGET_DIR="${2:-.agents/skills/${SKILL_SLUG}}"
    git clone "${REPO_URL}" "${TARGET_DIR}"
    ;;
  *)
    show_help
    exit 1
    ;;
esac
