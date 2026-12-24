# ffmpeg helpers — OBS MKV -> share-friendly MP4
# https://ffmpeg.org
#
# ffc converts the newest recording in W:\Media\OBS\<yyyy-MM> to an H.264 MP4
# that plays anywhere (Discord, browsers, phones):
#
#   - HDR (PQ/HLG, BT.2020) is tone-mapped to SDR BT.709 via zscale + tonemap
#   - always 8-bit yuv420p / High profile — never Hi10P, which Discord can't decode
#   - two-pass encode sized to fit --max-size (default 10 MB, Discord free tier)
#   - +faststart, so the moov atom sits at the front for streaming previews
#   - audio is always stripped unless --audio is passed
#   - sources wider than 1920 are scaled down to 1920
#
# Flags: --name N  --output P  --list  --fuzzy  --audio  --max-size MB  --crf N  --help
#
# ffsplit is the multi-part variant: it cuts the same recording into N parts and
# encodes every part with the settings above, each sized to fit under --max-size
# (decimal MB, the way share sites count it).
# Parts are named part01.mp4, part02.mp4, ... in <stem>_split\ by default.
#
# Flags: --name N  --output DIR  --list  --fuzzy  --audio  --max-size MB
#        --parts N  --segment SECONDS  --crf N  --snap  --force

# --- shared internals -------------------------------------------------------

# Newest recording of the current month, or an fzf pick with -Fuzzy.
# Returns Files/Dir plus an Error string when the OBS tree is missing.
function Get-ObsRecording {
  param([switch]$Fuzzy)

  $root = 'W:\Media\OBS'
  if (-not (Test-Path $root)) {
    return [pscustomobject]@{ Files = @(); Dir = $null; Selected = $null; Error = "OBS root not found: $root" }
  }

  $dir = Join-Path $root (Get-Date -Format 'yyyy-MM')
  if (-not (Test-Path $dir)) {
    return [pscustomobject]@{ Files = @(); Dir = $dir; Selected = $null; Error = "Month directory not found: $dir" }
  }

  $files = @(Get-ChildItem "$dir\*.mkv" | Sort-Object LastWriteTime -Descending)
  if ($files.Count -eq 0) {
    return [pscustomobject]@{ Files = @(); Dir = $dir; Selected = $null; Error = "No .mkv files found in $dir" }
  }

  $selected = $null
  if ($Fuzzy) {
    if (-not (Get-Command fzf -ErrorAction SilentlyContinue)) {
      return [pscustomobject]@{ Files = $files; Dir = $dir; Selected = $null; Error = 'fzf is required for --fuzzy' }
    }
    $pick = $files.Name | fzf
    if ($pick) { $selected = $files | Where-Object { $_.Name -eq $pick } | Select-Object -First 1 }
  } else {
    $selected = $files | Select-Object -First 1
  }

  [pscustomobject]@{ Files = $files; Dir = $dir; Selected = $selected; Error = $null }
}

# Probe the fields the encode decisions depend on. $null when ffprobe fails.
function Get-ObsProbe {
  param([Parameter(Mandatory)][string]$Path)

  $entries = 'stream=codec_type,width,height,r_frame_rate,color_range,color_transfer,color_primaries:format=duration'
  $json = (& ffprobe -v error -show_entries $entries -of json $Path 2>$null) -join "`n"
  if ($LASTEXITCODE -ne 0 -or -not $json) { return $null }
  $json | ConvertFrom-Json
}

function Get-ObsFps {
  param($VideoStream)

  if ($VideoStream.r_frame_rate -match '^(\d+)/(\d+)$' -and [int]$matches[2] -gt 0) {
    $fps = [int]$matches[1] / $matches[2]
    return $fps
  }
  0.0
}

# Only pay for the tonemap round-trip when the source needs it.
function Get-ObsFilterChain {
  param($VideoStream)

  $isHdr = $VideoStream.color_transfer -in @('smpte2084', 'arib-std67')
  $isWideGamut = $VideoStream.color_primaries -eq 'bt2020'
  $isFullRange = $VideoStream.color_range -eq 'pc'

  $filters = @()
  if ($isHdr) {
    $filters += 'zscale=t=linear:npl=100', 'format=gbrpf32le', 'zscale=p=bt709'
    $filters += 'tonemap=tonemap=hable:desat=0'
    $filters += 'zscale=t=bt709:m=bt709:r=tv'
    $colorMode = "HDR ($($VideoStream.color_transfer)) -> SDR BT.709, tonemap=hable"
  } elseif ($isWideGamut -or $isFullRange) {
    # zscale needs explicit input properties: an untagged SDR file (common for OBS)
    # otherwise fails with "no path between colorspaces".
    $inPrimaries = if ($VideoStream.color_primaries -and $VideoStream.color_primaries -ne 'unknown') { $VideoStream.color_primaries } else { 'bt709' }
    $inTransfer = if ($VideoStream.color_transfer -and $VideoStream.color_transfer -ne 'unknown') { $VideoStream.color_transfer } else { 'bt709' }
    $inRange = if ($isFullRange) { 'pc' } else { 'tv' }
    $filters += "zscale=pin=$inPrimaries`:tin=$inTransfer`:rin=$inRange`:p=bt709:t=bt709:m=bt709:r=tv"
    $colorMode = 'SDR -> BT.709 (range/gamut normalised)'
  } else {
    $colorMode = 'SDR BT.709 (passthrough)'
  }
  if ($VideoStream.width -gt 1920) { $filters += "scale='min(1920,iw)':-2" }
  $filters += 'format=yuv420p'

  [pscustomobject]@{ Filter = ($filters -join ','); ColorMode = $colorMode }
}

# Budget in decimal MB, minus 2% for container/framing overhead.
function Get-ObsBitrate {
  param(
    [Parameter(Mandatory)][double]$Duration,
    [Parameter(Mandatory)][double]$MaxSizeMB,
    [int]$AudioKbps = 0
  )

  $totalKbps = [math]::Floor(($MaxSizeMB * 8000) / $Duration)
  $videoKbps = [math]::Floor(($totalKbps - $AudioKbps) * 0.98)
  [pscustomobject]@{ TotalKbps = $totalKbps; VideoKbps = $videoKbps }
}

# x264 arguments: pass -VideoKbps > 0 for two-pass bitrate, or -Crf for quality mode.
function Get-ObsVideoArgs {
  param(
    [Parameter(Mandatory)] $VideoStream,
    [int]$VideoKbps = 0,
    [int]$Crf = 20
  )

  $fps = Get-ObsFps $VideoStream

  $gop = if ($fps -gt 0) { [int][math]::Round($fps * 2) } else { 120 }
  if ($gop -lt 48) { $gop = 48 }

  # Level 4.2 only covers 1080p60 — omit it for anything wider/faster and let x264 choose.
  $effectiveWidth = [math]::Min([int]$VideoStream.width, 1920)
  $useLevel = ($effectiveWidth -le 1920 -and ($fps -le 0 -or $fps -le 60))

  $av = @('-c:v', 'libx264', '-profile:v', 'high', '-pix_fmt', 'yuv420p', '-preset', 'slow', '-g', "$gop")
  if ($useLevel) { $av += @('-level', '4.2') }

  $useBitrate = $VideoKbps -gt 0
  if ($useBitrate) {
    $maxRate = [int]($VideoKbps * 1.5)
    $bufSize = [int]($VideoKbps * 2)
    $av += @('-b:v', "${VideoKbps}k", '-maxrate', "${maxRate}k", '-bufsize', "${bufSize}k")
  } else {
    $av += @('-crf', "$Crf")
  }

  [pscustomobject]@{ Args = $av; UseBitrate = $useBitrate; Gop = $gop; Fps = $fps }
}

# Midpoints of speech pauses, used by ffsplit --snap to avoid cuts mid-sentence.
function Get-ObsSilenceMidpoints {
  param([Parameter(Mandatory)][string]$Path)

  $text = (& ffmpeg -hide_banner -nostats -i $Path -af 'silencedetect=n=-30dB:d=1.0' -vn -f null NUL 2>&1) -join "`n"
  if ($LASTEXITCODE -ne 0 -or -not $text) { return @() }

  $rx = [regex]'silence_start:\s*(?<s>[\d.]+)[\s\S]*?silence_end:\s*(?<e>[\d.]+)'
  $midpoints = @()
  foreach ($m in $rx.Matches($text)) {
    $s = [double]$m.Groups['s'].Value
    $e = [double]$m.Groups['e'].Value
    if ($e -gt $s) { $midpoints += (($s + $e) / 2) }
  }
  $midpoints
}

# --- ffc --------------------------------------------------------------------

function ffc {
  if ($args -contains '--help' -or $args -contains '-h') {
    Write-Host @'
ffc - convert the newest OBS MKV to a share-friendly MP4

Usage:
  ffc [options]

Options:
  --name N         Output filename stem (default: source name)
  --output P       Output file or directory (default: alongside source)
  --list           List this month's recordings and exit
  --fuzzy          Pick a recording with fzf instead of the newest
  --audio          Keep audio as AAC 160k stereo (stripped by default)
  --max-size MB    Target output size in MB (default: 10)
  --crf N          Quality mode (0-51) instead of a size target
  -h, --help       Show this help
'@
    return
  }

  $DefaultMaxSizeMB = 10

  $Name = $null
  $Output = $null
  $List = $false
  $Fuzzy = $false
  $KeepAudio = $false
  $MaxSizeMB = [double]$DefaultMaxSizeMB
  $Crf = $null

  for ($i = 0; $i -lt $args.Count; $i++) {
    switch ($args[$i]) {
      '--name' {
        $i++
        if ($i -ge $args.Count) { Write-Error "--name requires a value"; return }
        $Name = $args[$i]
      }
      '--output' {
        $i++
        if ($i -ge $args.Count) { Write-Error "--output requires a value"; return }
        $Output = $args[$i]
      }
      '--list' { $List = $true }
      '--fuzzy' { $Fuzzy = $true }
      '--audio' { $KeepAudio = $true }
      '--max-size' {
        $i++
        if ($i -ge $args.Count) { Write-Error "--max-size requires a value in MB"; return }
        if (-not [double]::TryParse($args[$i], [ref]$MaxSizeMB)) {
          Write-Error "--max-size must be a number (MB)"
          return
        }
        if ($MaxSizeMB -le 0) { Write-Error "--max-size must be greater than 0"; return }
      }
      '--crf' {
        $i++
        if ($i -ge $args.Count) { Write-Error "--crf requires a value"; return }
        $crfValue = 0
        if (-not [int]::TryParse($args[$i], [ref]$crfValue)) {
          Write-Error "--crf must be an integer"
          return
        }
        if ($crfValue -lt 0 -or $crfValue -gt 51) { Write-Error "--crf must be between 0 and 51"; return }
        $Crf = $crfValue
      }
      default { Write-Error "Unknown flag: $($args[$i])"; return }
    }
  }

  $sel = Get-ObsRecording -Fuzzy:$Fuzzy
  if ($sel.Error) { Write-Error $sel.Error; return }
  $mkvFiles = $sel.Files
  $monthDir = $sel.Dir

  if ($List) {
    eza -a --color=always --long --git -- $mkvFiles.FullName
    return
  }

  if (-not $sel.Selected) { return }
  $inputFile = $sel.Selected

  foreach ($bin in 'ffmpeg', 'ffprobe') {
    if (-not (Get-Command $bin -ErrorAction SilentlyContinue)) {
      Write-Error "$bin is not available"
      return
    }
  }

  $inputStem = [System.IO.Path]::GetFileNameWithoutExtension($inputFile.Name)
  $outputStem = if ($Name) { $Name } else { $inputStem }

  if ($Output) {
    $lastChar = $Output[-1]
    $outputIsDir = $lastChar -eq '\' -or $lastChar -eq '/' -or (Test-Path -LiteralPath $Output -PathType Container)
    $outputPath = if ($outputIsDir) { Join-Path $Output "$outputStem.mp4" } else { $Output }
  } else {
    $outputPath = Join-Path $monthDir "$outputStem.mp4"
  }

  $outputParent = Split-Path $outputPath -Parent
  if ($outputParent -and -not (Test-Path $outputParent)) {
    New-Item -ItemType Directory -Path $outputParent -Force | Out-Null
  }

  # Probe once: colour metadata decides the filter chain, duration decides the budget.
  $probe = Get-ObsProbe -Path $inputFile.FullName
  if (-not $probe) {
    Write-Error "ffprobe failed on $($inputFile.Name)"
    return
  }

  $videoStream = @($probe.streams | Where-Object { $_.codec_type -eq 'video' }) | Select-Object -First 1
  if (-not $videoStream) {
    Write-Error "No video stream found in $($inputFile.Name)"
    return
  }
  $hasAudio = @($probe.streams | Where-Object { $_.codec_type -eq 'audio' }).Count -gt 0

  $duration = 0.0
  if ($probe.format -and $probe.format.duration) { $duration = [double]$probe.format.duration }

  $fps = Get-ObsFps $videoStream

  $chain = Get-ObsFilterChain $videoStream
  $vf = $chain.Filter
  $colorMode = $chain.ColorMode

  $audioKbps = if ($KeepAudio -and $hasAudio) { 160 } else { 0 }

  $useBitrate = $null -eq $Crf
  $videoKbps = 0
  if ($useBitrate) {
    if ($duration -le 0) {
      Write-Error "Could not read duration from $($inputFile.Name); use --crf instead of --max-size"
      return
    }
    $budget = Get-ObsBitrate -Duration $duration -MaxSizeMB $MaxSizeMB -AudioKbps $audioKbps
    $totalKbps = $budget.TotalKbps
    $videoKbps = $budget.VideoKbps
    if ($videoKbps -gt 8000) {
      $Crf = 20
      $useBitrate = $false
      Write-Warning "Budget allows ${totalKbps}k — capped at 8000k, using --crf 20 instead"
    } elseif ($videoKbps -lt 150) {
      Write-Error "A $MaxSizeMB MB target leaves only ${videoKbps}k for $([math]::Round($duration))s of video; raise --max-size or use --crf"
      return
    }
  }

  $vargs = if ($useBitrate) {
    Get-ObsVideoArgs -VideoStream $videoStream -VideoKbps $videoKbps
  } else {
    Get-ObsVideoArgs -VideoStream $videoStream -Crf $Crf
  }

  $common = @(
    '-hide_banner', '-y', '-i', $inputFile.FullName,
    '-map', '0:v:0',
    '-vf', $vf
  ) + $vargs.Args

  $colorArgs = @('-colorspace', 'bt709', '-color_primaries', 'bt709', '-color_trc', 'bt709', '-color_range', 'tv')
  $audioArgs = @()
  if ($KeepAudio -and $hasAudio) {
    $audioArgs = @('-map', '0:a:0', '-c:a', 'aac', '-b:a', '160k', '-ac', '2')
  }

  $logBase = Join-Path $env:TEMP "ffc-pass-$([guid]::NewGuid().ToString('N'))"
  $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()

  try {
    if ($vargs.UseBitrate) {
      $pass1 = $common + @('-an', '-pass', '1', '-passlogfile', $logBase, '-f', 'null', 'NUL')
      & ffmpeg @pass1
      if ($LASTEXITCODE -ne 0) { Write-Error "ffmpeg pass 1 failed"; return }

      $pass2 = $common + $audioArgs + $colorArgs + @(
        '-pass', '2', '-passlogfile', $logBase, '-movflags', '+faststart', $outputPath
      )
      & ffmpeg @pass2
    } else {
      $pass1 = $common + $audioArgs + $colorArgs + @('-movflags', '+faststart', $outputPath)
      & ffmpeg @pass1
    }
    if ($LASTEXITCODE -ne 0) { Write-Error "ffmpeg failed"; return }
  } finally {
    $stopwatch.Stop()
    Remove-Item "$logBase*" -Force -ErrorAction SilentlyContinue
  }

  $outFile = Get-Item -LiteralPath $outputPath -ErrorAction SilentlyContinue
  if (-not $outFile) {
    Write-Error "Output not found: $outputPath"
    return
  }

  $sizeMB = [math]::Round($outFile.Length / 1MB, 2)
  $audioLabel = if ($KeepAudio -and $hasAudio) { 'aac 160k stereo' } else { 'stripped' }
  $rateLabel = if ($vargs.UseBitrate) { "${videoKbps}k two-pass" } else { "crf $Crf" }

  Write-Host ""
  Write-Host "$($inputFile.Name) -> $($outFile.Name)"
  Write-Host "  colour : $colorMode"
  Write-Host "  video  : h264 high, yuv420p, $($videoStream.width)x$($videoStream.height) @ $([math]::Round($fps)) fps, $rateLabel"
  Write-Host "  audio  : $audioLabel"
  Write-Host "  size   : $sizeMB MB (limit $MaxSizeMB MB), faststart on, $([math]::Round($stopwatch.Elapsed.TotalSeconds))s"
}

# --- ffsplit ----------------------------------------------------------------

function ffsplit {
  $DefaultMaxSizeMB = 10
  $DefaultSegment = 20.0

  $Name = $null
  $Output = $null
  $List = $false
  $Fuzzy = $false
  $KeepAudio = $false
  $MaxSizeMB = [double]$DefaultMaxSizeMB
  $Parts = $null
  $Segment = [double]$DefaultSegment
  $Crf = $null
  $Snap = $false
  $Force = $false

  for ($i = 0; $i -lt $args.Count; $i++) {
    switch ($args[$i]) {
      '--name' {
        $i++
        if ($i -ge $args.Count) { Write-Error "--name requires a value"; return }
        $Name = $args[$i]
      }
      '--output' {
        $i++
        if ($i -ge $args.Count) { Write-Error "--output requires a value"; return }
        $Output = $args[$i]
      }
      '--list' { $List = $true }
      '--fuzzy' { $Fuzzy = $true }
      '--audio' { $KeepAudio = $true }
      '--snap' { $Snap = $true }
      '--force' { $Force = $true }
      '--max-size' {
        $i++
        if ($i -ge $args.Count) { Write-Error "--max-size requires a value in MB"; return }
        if (-not [double]::TryParse($args[$i], [ref]$MaxSizeMB)) {
          Write-Error "--max-size must be a number (MB)"
          return
        }
        if ($MaxSizeMB -le 0) { Write-Error "--max-size must be greater than 0"; return }
      }
      '--parts' {
        $i++
        if ($i -ge $args.Count) { Write-Error "--parts requires a value"; return }
        $partsValue = 0
        if (-not [int]::TryParse($args[$i], [ref]$partsValue) -or $partsValue -lt 1) {
          Write-Error "--parts must be a positive integer"
          return
        }
        $Parts = $partsValue
      }
      '--segment' {
        $i++
        if ($i -ge $args.Count) { Write-Error "--segment requires a value in seconds"; return }
        $segValue = 0.0
        if (-not [double]::TryParse($args[$i], [ref]$segValue) -or $segValue -le 0) {
          Write-Error "--segment must be a positive number of seconds"
          return
        }
        $Segment = $segValue
      }
      '--crf' {
        $i++
        if ($i -ge $args.Count) { Write-Error "--crf requires a value"; return }
        $crfValue = 0
        if (-not [int]::TryParse($args[$i], [ref]$crfValue)) {
          Write-Error "--crf must be an integer"
          return
        }
        if ($crfValue -lt 0 -or $crfValue -gt 51) { Write-Error "--crf must be between 0 and 51"; return }
        $Crf = $crfValue
      }
      default { Write-Error "Unknown flag: $($args[$i])"; return }
    }
  }

  $sel = Get-ObsRecording -Fuzzy:$Fuzzy
  if ($sel.Error) { Write-Error $sel.Error; return }
  $mkvFiles = $sel.Files
  $monthDir = $sel.Dir

  if ($List) {
    eza -a --color=always --long --git -- $mkvFiles.FullName
    return
  }

  if (-not $sel.Selected) { return }
  $inputFile = $sel.Selected

  foreach ($bin in 'ffmpeg', 'ffprobe') {
    if (-not (Get-Command $bin -ErrorAction SilentlyContinue)) {
      Write-Error "$bin is not available"
      return
    }
  }

  $probe = Get-ObsProbe -Path $inputFile.FullName
  if (-not $probe) {
    Write-Error "ffprobe failed on $($inputFile.Name)"
    return
  }

  $videoStream = @($probe.streams | Where-Object { $_.codec_type -eq 'video' }) | Select-Object -First 1
  if (-not $videoStream) {
    Write-Error "No video stream found in $($inputFile.Name)"
    return
  }
  $hasAudio = @($probe.streams | Where-Object { $_.codec_type -eq 'audio' }).Count -gt 0

  $duration = 0.0
  if ($probe.format -and $probe.format.duration) { $duration = [double]$probe.format.duration }
  if ($duration -le 0) {
    Write-Error "Could not read duration from $($inputFile.Name); cannot split"
    return
  }

  $fps = Get-ObsFps $videoStream

  $partCount = if ($null -ne $Parts) { $Parts } else { [int][math]::Ceiling($duration / $Segment) }
  if ($partCount -lt 1) { $partCount = 1 }
  if ($partCount -gt 999) {
    Write-Error "$partCount parts is too many; raise --segment"
    return
  }

  # Even boundaries, optionally nudged onto nearby speech pauses.
  $bounds = [System.Collections.Generic.List[double]]::new()
  for ($k = 0; $k -le $partCount; $k++) { $bounds.Add(($duration * $k) / $partCount) }

  $chain = Get-ObsFilterChain $videoStream
  $vf = $chain.Filter

  # Resolution the filter chain will actually produce, for the summary.
  if ($videoStream.width -gt 1920) {
    $outWidth = 1920
    $outHeight = [int][math]::Floor(([double]$videoStream.height * 1920 / $videoStream.width) / 2) * 2
  } else {
    $outWidth = [int]$videoStream.width
    $outHeight = [int]$videoStream.height
  }

  if ($Snap -and $hasAudio -and $partCount -gt 1) {
    $midpoints = Get-ObsSilenceMidpoints -Path $inputFile.FullName
    $tolerance = [math]::Min(2.0, ($duration / $partCount) * 0.15)
    $snapped = 0
    for ($k = 1; $k -lt $partCount; $k++) {
      $nearest = $null
      $nearestDist = [double]::MaxValue
      foreach ($mp in $midpoints) {
        $d = [math]::Abs($mp - $bounds[$k])
        if ($d -lt $nearestDist) { $nearestDist = $d; $nearest = $mp }
      }
      if ($null -ne $nearest -and $nearestDist -le $tolerance -and
          $nearest -gt $bounds[$k - 1] + 1.0 -and $nearest -lt $bounds[$k + 1] - 1.0) {
        $bounds[$k] = $nearest
        $snapped++
      }
    }
    if ($snapped -gt 0) { Write-Host "snapped $snapped of $($partCount - 1) cut(s) to speech pauses" }
  }
  $bounds[$partCount] = $duration

  $stem = [System.IO.Path]::GetFileNameWithoutExtension($inputFile.Name)
  $baseName = if ($Name) { $Name } else { $stem }

  if ($Output) {
    $outputDir = $Output
  } else {
    $outputDir = Join-Path $monthDir "${baseName}_split"
  }
  if (-not (Test-Path -LiteralPath $outputDir)) {
    New-Item -ItemType Directory -Path $outputDir -Force | Out-Null
  }

  $digits = [math]::Max(2, "$partCount".Length)
  # Decimal MB, matching how --max-size is expressed and how share sites count it.
  $maxBytes = [math]::Floor($MaxSizeMB * 1e6)
  $audioKbps = if ($KeepAudio -and $hasAudio) { 128 } else { 0 }
  $colorArgs = @('-colorspace', 'bt709', '-color_primaries', 'bt709', '-color_trc', 'bt709', '-color_range', 'tv')
  $audioArgs = if ($audioKbps -gt 0) { @('-map', '0:a:0', '-c:a', 'aac', '-b:a', "${audioKbps}k", '-ac', '2') } else { @('-an') }

  $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
  $results = [System.Collections.Generic.List[object]]::new()

  for ($k = 0; $k -lt $partCount; $k++) {
    $start = $bounds[$k]
    $partDur = $bounds[$k + 1] - $start
    if ($partDur -le 0.05) { continue }

    $partName = "part{0:D$digits}.mp4" -f ($k + 1)
    $partPath = Join-Path $outputDir $partName

    if ((Test-Path -LiteralPath $partPath) -and -not $Force) {
      Write-Warning "Skipping $partName (exists; use --force to overwrite)"
      continue
    }

    Write-Host ""
    Write-Host ("[{0}/{1}] {2}  {3:mm\:ss\.ff} + {4:N2}s" -f ($k + 1), $partCount, $partName,
      [TimeSpan]::FromSeconds($start), $partDur)

    # Two-pass lands within a few percent; aim under the cap and tighten on retry.
    $targetMB = $MaxSizeMB * 0.93
    $attempt = 0
    while ($true) {
      $attempt++
      $useBitrate = $null -eq $Crf
      $videoKbps = 0
      if ($useBitrate) {
        $budget = Get-ObsBitrate -Duration $partDur -MaxSizeMB $targetMB -AudioKbps $audioKbps
        $videoKbps = $budget.VideoKbps
        if ($videoKbps -lt 150) {
          Write-Error ("A {0} MB cap leaves only {1}k for part {2} ({3:N1}s); raise --max-size or use fewer parts" -f $MaxSizeMB, $videoKbps, ($k + 1), $partDur)
          return
        }
        $vargs = Get-ObsVideoArgs -VideoStream $videoStream -VideoKbps $videoKbps
      } else {
        $vargs = Get-ObsVideoArgs -VideoStream $videoStream -Crf $Crf
      }

      $common = @(
        '-hide_banner', '-y',
        '-ss', ('{0:F3}' -f $start),
        '-i', $inputFile.FullName,
        '-t', ('{0:F3}' -f $partDur),
        '-map', '0:v:0',
        '-vf', $vf
      ) + $vargs.Args

      $passLog = Join-Path $env:TEMP "ffsplit-pass-$([guid]::NewGuid().ToString('N'))"
      try {
        if ($vargs.UseBitrate) {
          $pass1 = $common + @('-an', '-pass', '1', '-passlogfile', $passLog, '-f', 'null', 'NUL')
          & ffmpeg @pass1
          if ($LASTEXITCODE -ne 0) { Write-Error "ffmpeg pass 1 failed on $partName"; return }

          $pass2 = $common + $audioArgs + $colorArgs + @(
            '-pass', '2', '-passlogfile', $passLog, '-movflags', '+faststart', $partPath
          )
          & ffmpeg @pass2
        } else {
          $pass2 = $common + $audioArgs + $colorArgs + @('-movflags', '+faststart', $partPath)
          & ffmpeg @pass2
        }
        if ($LASTEXITCODE -ne 0) { Write-Error "ffmpeg failed on $partName"; return }
      } finally {
        Remove-Item "$passLog*" -Force -ErrorAction SilentlyContinue
      }

      $outFile = Get-Item -LiteralPath $partPath -ErrorAction SilentlyContinue
      if (-not $outFile) { Write-Error "Output not found: $partPath"; return }

      if (-not $useBitrate -or $outFile.Length -lt $maxBytes) { break }
      if ($attempt -ge 3) {
        Write-Warning "$partName is $([math]::Round($outFile.Length / 1e6, 2)) MB after 3 attempts; giving up"
        break
      }
      Write-Warning "$partName came out $([math]::Round($outFile.Length / 1e6, 2)) MB; retrying at a tighter budget"
      $targetMB = $targetMB * 0.85
    }

    $outFile = Get-Item -LiteralPath $partPath
    $results.Add([pscustomobject]@{
        Name = $outFile.Name
        Bytes = $outFile.Length
        Start = $start
        Duration = $partDur
        Rate = if ($null -eq $Crf) { "${videoKbps}k" } else { "crf $Crf" }
      })
  }

  $stopwatch.Stop()
  if ($results.Count -eq 0) { Write-Warning "No parts written"; return }

  $over = @($results | Where-Object { $_.Bytes -ge $maxBytes })
  $totalMB = [math]::Round((($results | Measure-Object Bytes -Sum).Sum) / 1e6, 1)

  Write-Host ""
  Write-Host "$($inputFile.Name) -> $outputDir"
  Write-Host "  colour : $($chain.ColorMode)"
  Write-Host "  video  : h264 high, yuv420p, ${outWidth}x${outHeight} @ $([math]::Round($fps)) fps, level 4.2, faststart on"
  Write-Host "  audio  : $(if ($audioKbps -gt 0) { "aac ${audioKbps}k stereo" } else { 'stripped' })"
  Write-Host "  parts  : $($results.Count) of $partCount, $totalMB MB total, limit $MaxSizeMB MB each"
  Write-Host ""
  foreach ($r in $results) {
    Write-Host ("  {0,-10} {1,7} {2,7} {3,9} {4,10}" -f $r.Name,
      ('{0:mm\:ss}' -f [TimeSpan]::FromSeconds($r.Start)),
      ('{0:N1}s' -f $r.Duration),
      $r.Rate,
      ('{0:N2} MB' -f ($r.Bytes / 1e6)))
  }
  Write-Host ""

  if ($over.Count -gt 0) {
    Write-Warning "$($over.Count) part(s) over $MaxSizeMB MB: $($over.Name -join ', ')"
  } else {
    Write-Host "  all parts under $MaxSizeMB MB, $([math]::Round($stopwatch.Elapsed.TotalSeconds))s total"
  }
}
