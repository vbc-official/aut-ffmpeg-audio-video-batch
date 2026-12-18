<#
.SYNOPSIS
PowerShell runner for standalone skill repository aut-ffmpeg-audio-video-batch.
#>
[CmdletBinding()]
param(
    [ValidateSet('Info', 'Checklist', 'Template', 'Validate', 'InstallLocal', 'Playbook')]
    [string]$Mode = 'Info',
    [string]$Path = '',
    [string]$TargetDir = '.agents/skills/aut-ffmpeg-audio-video-batch'
)

$ErrorActionPreference = 'Stop'
$SkillId = '235'
$SkillSlug = 'aut-ffmpeg-audio-video-batch'
$RepoUrl = 'https://github.com/vbc-official/aut-ffmpeg-audio-video-batch.git'

$RequiredInputs = @(
    @{ Field = 'Source Media & Format'; Detail = 'Input directory/extensions, expected codecs, and whether files may have variable frame rate (VFR) or missing audio tracks.' },
    @{ Field = 'Target Delivery Spec'; Detail = 'Container (`mp4`, `webm`, `mkv`), video codec (`libx264`, `libx265`), CRF/bitrate target, max resolution, and audio codec (`aac`).' },
    @{ Field = 'Filter & Subtitle Requirements'; Detail = 'Trim timestamps, scaling/cropping rules, loudness target (LUFS), and SRT/ASS subtitle burn-in styling.' },
    @{ Field = 'Hardware & Concurrency'; Detail = 'CPU thread budget or hardware encoder (`h264_nvenc`, `h264_videotoolbox`) and max parallel jobs.' }
)
$Checklist = @(
    'Batch script with `ffprobe` pre-flight, `-nostdin`, and `--dry-run` command preview.',
    'Web-compatible encoding (`yuv420p`, even dimensions, `+faststart`).',
    'Atomic temp-file output naming so failed encodes never leave corrupt `.mp4` files.',
    'Post-encode `ffprobe` verification confirming duration and stream integrity.'
)

$WorkflowSteps = @(
    @{ Step = 'Probe Source Streams with ffprobe'; Actions = @('Run `ffprobe -v error -print_format json -show_format -show_streams` on each input file.', 'Detect video dimensions, rotation metadata, audio stream presence, and duration before assembling the FFmpeg command.') },
    @{ Step = 'Construct Deterministic Filtergraph'; Actions = @('Use `-vf` with even-dimension rounding (`scale=''min(1920,iw)'':-2`) and `-pix_fmt yuv420p` for universal browser/QuickTime playback.', 'For subtitle burn-in, escape Windows/colon paths properly in `subtitles=''...''` or copy the `.srt` into the temp working directory.') },
    @{ Step = 'Configure Encoding, Faststart, and Loudness'; Actions = @('Set `-c:v libx264 -preset medium -crf 22` (or hardware equivalent) and `-movflags +faststart` for instant web streaming.', 'Apply `-af loudnorm=I=-16:TP=-1.5:LRA=11` when normalizing podcast/webinar audio.') },
    @{ Step = 'Execute Safely in Batch Loop'; Actions = @('Pass `-nostdin -y` and write to `output/<name>.tmp.mp4`, renaming to `output/<name>.mp4` only after FFmpeg exits `0`.', 'Log exact FFmpeg command, elapsed time, and input vs. output file sizes.') },
    @{ Step = 'Verify Output Playability'; Actions = @('Run `ffprobe` on generated outputs to confirm expected resolution, `yuv420p`, audio sync, and non-zero duration.', 'Spot-check a frame grab (`-ss 00:00:05 -vframes 1`) when burning in subtitles or watermarks.') }
)
$Rules = @(
    'H.264/yuv420p rule: width and height MUST both be divisible by 2; use `-2` in `scale=1280:-2` to auto-round.',
    'Fast seek vs. accurate cut: place `-ss` before `-i` for fast keyframe seek, or combine `-ss` before `-i` with re-encoding for frame-accurate cuts.',
    'Batch stdin rule: always include `-nostdin` inside `while read` or `find` loops so FFmpeg does not consume filenames from stdin.',
    'Web MP4 baseline: `-c:v libx264 -pix_fmt yuv420p -c:a aac -b:a 128k -movflags +faststart`.'
)

switch ($Mode) {
    'Info' {
        [PSCustomObject]@{
            Id = $SkillId
            Slug = $SkillSlug
            Title = 'Automated FFmpeg Video Transcoding, Clipping, and Subtitle Burn-In'
            Category = 'Workflow Automation & Scripting'
            RequiredInputs = $RequiredInputs.Count
            ChecklistItems = $Checklist.Count
            CloneCommand = "git clone $RepoUrl $TargetDir"
        } | Format-List
    }
    'Checklist' {
        for ($i = 0; $i -lt $Checklist.Count; $i++) {
            Write-Output ("{0}. [ ] {1}" -f ($i + 1), $Checklist[$i])
        }
    }
    'Playbook' {
        Write-Output "Playbook for $SkillSlug ($SkillId)"
        for ($i = 0; $i -lt $WorkflowSteps.Count; $i++) {
            Write-Output ("{0}. {1}" -f ($i + 1), $WorkflowSteps[$i].Step)
            foreach ($act in $WorkflowSteps[$i].Actions) { Write-Output "   - $act" }
        }
        Write-Output "Rules:"
        foreach ($r in $Rules) { Write-Output "  * $r" }
    }
    'Template' {
        $outPath = if ($Path) { $Path } else { "$SkillSlug-input.json" }
        $tpl = [ordered]@{}
        foreach ($item in $RequiredInputs) { $tpl[$item.Field] = '' }
        $tpl | ConvertTo-Json -Depth 4 | Set-Content -Path $outPath -Encoding UTF8
        Write-Output "Created template at $outPath"
    }
    'Validate' {
        if (-not $Path -or -not (Test-Path $Path)) { throw "Provide an existing JSON file via -Path." }
        $payload = Get-Content -Path $Path -Raw -Encoding UTF8 | ConvertFrom-Json
        $missing = @()
        $present = @()
        foreach ($item in $RequiredInputs) {
            $f = $item.Field
            $val = $payload.$f
            if ($null -eq $val -or [string]::IsNullOrWhiteSpace([string]$val)) { $missing += $f } else { $present += $f }
        }
        [PSCustomObject]@{ Skill = $SkillSlug; Ready = ($missing.Count -eq 0); Present = $present; Missing = $missing } | ConvertTo-Json -Depth 4
        if ($missing.Count -gt 0) { exit 2 }
    }
    'InstallLocal' {
        git clone $RepoUrl $TargetDir
    }
}
