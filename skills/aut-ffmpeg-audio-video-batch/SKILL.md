---
name: aut-ffmpeg-audio-video-batch
description: >-
  Use when: Transcoding folders of camera, screen-recording, or webinar videos into web-optimized MP4/WebM deliverables. Builds deterministic FFmpeg batch pipelines for H.264/H.265/VP9 transcoding, lossless clipping, audio loudness normalization, and ASS/SRT subtitle burn-in with ffprobe pre-checks. Produces: Batch script with `ffprobe` pre-flight, `-nostdin`, and `--dry-run` command preview. | Kích hoạt khi cần: Tự động hóa chuyển mã, cắt ghép video và chèn phụ đề bằng FFmpeg - Xây dựng pipeline FFmpeg xử lý hàng loạt để chuyển mã H.264/H.265/VP9, cắt ghép không suy hao, chuẩn hóa âm lượng và đốt phụ đề ASS/SRT kèm bước kiểm tra trước bằng ffprobe..
---

# Automated FFmpeg Video Transcoding, Clipping, and Subtitle Burn-In (Tự động hóa chuyển mã, cắt ghép video và chèn phụ đề bằng FFmpeg)

> **Language Rule / Quy tắc ngôn ngữ:** Respond in the user's language (English or Vietnamese) or bilingually when requested.
> **Category / Danh mục:** Workflow Automation & Scripting | **Repository:** `vbc-official/aut-ffmpeg-audio-video-batch`
> **VI Summary:** Xây dựng pipeline FFmpeg xử lý hàng loạt để chuyển mã H.264/H.265/VP9, cắt ghép không suy hao, chuẩn hóa âm lượng và đốt phụ đề ASS/SRT kèm bước kiểm tra trước bằng ffprobe.

## 1. When to Use / Khi nào kích hoạt
- Transcoding folders of camera, screen-recording, or webinar videos into web-optimized MP4/WebM deliverables.
- Normalizing audio loudness (`loudnorm` to -14 LUFS or -16 LUFS) across multi-speaker recordings or podcasts.
- Trimming dead air, concatenating intros/outros, or burning in styled SRT/ASS subtitles for social media.
- Extracting audio tracks, thumbnails, or contact sheets in automated media ingestion pipelines.

## 2. Core Principles & Standards / Nguyên tắc & Tiêu chuẩn
- Always inspect streams first with `ffprobe -v error -show_streams -of json` so filters adapt to actual resolution, FPS, and audio presence.
- Never overwrite source media; write to a separate output directory using atomic temp filenames (`*.tmp.mp4`) and rename on exit `0`.
- Pass `-nostdin` in batch loops so FFmpeg never hangs waiting for interactive `[y/N]` or keyboard input.
- Preserve aspect ratio with `scale=w:h:force_original_aspect_ratio=decrease` and pad/round to even dimensions (`trunc(iw/2)*2`) for `yuv420p`.

## 3. Required Inputs / Dữ liệu đầu vào
| Input Field | Requirement & Format |
| :--- | :--- |
| **Source Media & Format** | Input directory/extensions, expected codecs, and whether files may have variable frame rate (VFR) or missing audio tracks. |
| **Target Delivery Spec** | Container (`mp4`, `webm`, `mkv`), video codec (`libx264`, `libx265`), CRF/bitrate target, max resolution, and audio codec (`aac`). |
| **Filter & Subtitle Requirements** | Trim timestamps, scaling/cropping rules, loudness target (LUFS), and SRT/ASS subtitle burn-in styling. |
| **Hardware & Concurrency** | CPU thread budget or hardware encoder (`h264_nvenc`, `h264_videotoolbox`) and max parallel jobs. |

## 4. Step-by-Step Workflow / Quy trình thực hiện
### Step 1: Probe Source Streams with ffprobe
  - Run `ffprobe -v error -print_format json -show_format -show_streams` on each input file.
  - Detect video dimensions, rotation metadata, audio stream presence, and duration before assembling the FFmpeg command.

### Step 2: Construct Deterministic Filtergraph
  - Use `-vf` with even-dimension rounding (`scale='min(1920,iw)':-2`) and `-pix_fmt yuv420p` for universal browser/QuickTime playback.
  - For subtitle burn-in, escape Windows/colon paths properly in `subtitles='...'` or copy the `.srt` into the temp working directory.

### Step 3: Configure Encoding, Faststart, and Loudness
  - Set `-c:v libx264 -preset medium -crf 22` (or hardware equivalent) and `-movflags +faststart` for instant web streaming.
  - Apply `-af loudnorm=I=-16:TP=-1.5:LRA=11` when normalizing podcast/webinar audio.

### Step 4: Execute Safely in Batch Loop
  - Pass `-nostdin -y` and write to `output/<name>.tmp.mp4`, renaming to `output/<name>.mp4` only after FFmpeg exits `0`.
  - Log exact FFmpeg command, elapsed time, and input vs. output file sizes.

### Step 5: Verify Output Playability
  - Run `ffprobe` on generated outputs to confirm expected resolution, `yuv420p`, audio sync, and non-zero duration.
  - Spot-check a frame grab (`-ss 00:00:05 -vframes 1`) when burning in subtitles or watermarks.

## 5. Rules, Formulas & Guardrails / Quy tắc kiểm soát
- H.264/yuv420p rule: width and height MUST both be divisible by 2; use `-2` in `scale=1280:-2` to auto-round.
- Fast seek vs. accurate cut: place `-ss` before `-i` for fast keyframe seek, or combine `-ss` before `-i` with re-encoding for frame-accurate cuts.
- Batch stdin rule: always include `-nostdin` inside `while read` or `find` loops so FFmpeg does not consume filenames from stdin.
- Web MP4 baseline: `-c:v libx264 -pix_fmt yuv420p -c:a aac -b:a 128k -movflags +faststart`.

## 6. Common Pitfalls & Verification Checklist / Lỗi thường gặp & Checklist nghiệm thu
### Common Pitfalls to Avoid
- [!] Omitting `-nostdin` in a `while read` bash loop, causing FFmpeg to swallow bytes from the file list and corrupt subsequent iterations.
- [!] Passing unescaped Windows drive colons (`C:\...`) to the `subtitles=` filter, causing filtergraph parse errors.
- [!] Using `-c copy` when trimming arbitrary timestamps, resulting in frozen frames or A/V desync before the next keyframe.

### Verification Checklist
- [ ] Batch script with `ffprobe` pre-flight, `-nostdin`, and `--dry-run` command preview.
- [ ] Web-compatible encoding (`yuv420p`, even dimensions, `+faststart`).
- [ ] Atomic temp-file output naming so failed encodes never leave corrupt `.mp4` files.
- [ ] Post-encode `ffprobe` verification confirming duration and stream integrity.
