# ffmpeg helpers — OBS MKV -> share-friendly MP4
# https://ffmpeg.org
#
# ffc converts the newest recording in $OBS_DIR/<yyyy-MM> (default ~/Movies/OBS) to
# an H.264 MP4 that plays anywhere (Discord, browsers, phones):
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
# Parts are named part01.mp4, part02.mp4, ... in <stem>_split/ by default.
#
# Flags: --name N  --output DIR  --list  --fuzzy  --audio  --max-size MB
#        --parts N  --segment SECONDS  --crf N  --snap  --force

# --- shared internals -------------------------------------------------------

_obs_root() {
  print -r -- "${OBS_DIR:-$HOME/Movies/OBS}"
}

# Newest recording of the current month, or an fzf pick with --fuzzy.
# Sets _obs_files, _obs_dir, _obs_selected and _obs_error.
_obs_find_recording() {
  local fuzzy="$1"
  local root month_dir
  local -a files

  _obs_files=()
  _obs_dir=""
  _obs_selected=""
  _obs_error=""

  root=$(_obs_root)
  if [[ ! -d "$root" ]]; then
    _obs_error="OBS root not found: $root"
    return 1
  fi

  month_dir="$root/$(date +%Y-%m)"
  _obs_dir="$month_dir"
  if [[ ! -d "$month_dir" ]]; then
    _obs_error="Month directory not found: $month_dir"
    return 1
  fi

  files=("$month_dir"/*.mkv(N.om))
  if (( ${#files[@]} == 0 )); then
    _obs_error="No .mkv files found in $month_dir"
    return 1
  fi

  _obs_files=("${files[@]}")

  if (( fuzzy )); then
    if (( ! $+commands[fzf] )); then
      _obs_error="fzf is required for --fuzzy"
      return 1
    fi
    local -a names
    names=("${files[@]:t}")
    local pick
    pick=$(printf '%s\n' "${names[@]}" | fzf)
    [[ -n "$pick" ]] || return 0
    local i
    for (( i = 1; i <= ${#files[@]}; i++ )); do
      if [[ "${files[i]:t}" == "$pick" ]]; then
        _obs_selected="${files[i]}"
        break
      fi
    done
  else
    _obs_selected="${files[1]}"
  fi

  return 0
}

_obs_require_bins() {
  local bin
  for bin in ffmpeg ffprobe jq; do
    if (( ! $+commands[$bin] )); then
      echo "$bin is not available" >&2
      return 1
    fi
  done
  return 0
}

_obs_probe() {
  local file="$1"
  local entries='stream=codec_type,width,height,r_frame_rate,color_range,color_transfer,color_primaries:format=duration'
  _obs_probe_json=$(ffprobe -v error -show_entries "$entries" -of json "$file" 2>/dev/null) || return 1
  [[ -n "$_obs_probe_json" ]] || return 1
  return 0
}

_obs_fps() {
  local rate="$1"
  if [[ "$rate" =~ '^([0-9]+)/([0-9]+)$' ]] && (( match[2] > 0 )); then
    awk -v n="${match[1]}" -v d="${match[2]}" 'BEGIN { printf "%.6f", n / d }'
  else
    printf '0\n'
  fi
}

# Only pay for the tonemap round-trip when the source needs it.
# Sets _obs_filter and _obs_color_mode.
_obs_filter_chain() {
  local video="$1"
  local transfer primaries range width
  local -a filters

  transfer=$(jq -r '.color_transfer // "unknown"' <<< "$video")
  primaries=$(jq -r '.color_primaries // "unknown"' <<< "$video")
  range=$(jq -r '.color_range // "unknown"' <<< "$video")
  width=$(jq -r '.width // 0' <<< "$video")

  filters=()

  if [[ "$transfer" == "smpte2084" || "$transfer" == "arib-std67" ]]; then
    filters+=(
      'zscale=t=linear:npl=100'
      'format=gbrpf32le'
      'zscale=p=bt709'
      'tonemap=tonemap=hable:desat=0'
      'zscale=t=bt709:m=bt709:r=tv'
    )
    _obs_color_mode="HDR ($transfer) -> SDR BT.709, tonemap=hable"
  elif [[ "$primaries" == "bt2020" || "$range" == "pc" ]]; then
    # zscale needs explicit input properties: an untagged SDR file (common for OBS)
    # otherwise fails with "no path between colorspaces".
    local in_primaries="$primaries"
    local in_transfer="$transfer"
    local in_range="tv"
    [[ -n "$in_primaries" && "$in_primaries" != "unknown" ]] || in_primaries="bt709"
    [[ -n "$in_transfer" && "$in_transfer" != "unknown" ]] || in_transfer="bt709"
    [[ "$range" == "pc" ]] && in_range="pc"
    filters+=("zscale=pin=${in_primaries}:tin=${in_transfer}:rin=${in_range}:p=bt709:t=bt709:m=bt709:r=tv")
    _obs_color_mode="SDR -> BT.709 (range/gamut normalised)"
  else
    _obs_color_mode="SDR BT.709 (passthrough)"
  fi

  if (( width > 1920 )); then
    filters+=("scale='min(1920,iw)':-2")
  fi
  filters+=('format=yuv420p')

  _obs_filter=$(IFS=,; print -r -- "${filters[*]}")
}

# Budget in decimal MB, minus 2% for container/framing overhead.
# Sets _obs_total_kbps and _obs_video_kbps.
_obs_bitrate() {
  local duration="$1"
  local max_size_mb="$2"
  local audio_kbps="$3"
  local calc
  calc=$(awk -v d="$duration" -v m="$max_size_mb" -v a="$audio_kbps" 'BEGIN {
    total = int((m * 8000) / d)
    video = int((total - a) * 0.98)
    if (video < 0) video = 0
    printf "%d %d", total, video
  }')
  _obs_total_kbps="${calc%% *}"
  _obs_video_kbps="${calc##* }"
}

# x264 arguments: pass video_kbps > 0 for two-pass bitrate, or crf for quality mode.
# Sets _obs_vargs, _obs_use_bitrate, _obs_gop and _obs_fps.
_obs_video_args() {
  local video="$1"
  local video_kbps="$2"
  local crf="$3"
  local rate width fps gop max_rate buf_size effective_width use_level
  local -a av

  rate=$(jq -r '.r_frame_rate // "0/0"' <<< "$video")
  width=$(jq -r '.width // 0' <<< "$video")
  fps=$(_obs_fps "$rate")

  gop=$(awk -v f="$fps" 'BEGIN {
    if (f > 0) {
      g = int(f * 2 + 0.5)
      if (g < 48) g = 48
      print g
    } else {
      print 120
    }
  }')

  effective_width=$width
  (( effective_width > 1920 )) && effective_width=1920
  use_level=0
  if (( effective_width <= 1920 )) && awk -v f="$fps" 'BEGIN { exit !(f <= 0 || f <= 60) }'; then
    use_level=1
  fi

  av=(-c:v libx264 -profile:v high -pix_fmt yuv420p -preset slow -g "$gop")
  (( use_level )) && av+=(-level 4.2)

  _obs_use_bitrate=0
  if (( video_kbps > 0 )); then
    _obs_use_bitrate=1
    max_rate=$(awk -v k="$video_kbps" 'BEGIN { printf "%d", k * 1.5 }')
    buf_size=$(awk -v k="$video_kbps" 'BEGIN { printf "%d", k * 2 }')
    av+=(-b:v "${video_kbps}k" -maxrate "${max_rate}k" -bufsize "${buf_size}k")
  else
    av+=(-crf "$crf")
  fi

  _obs_vargs=("${av[@]}")
  _obs_gop="$gop"
  _obs_fps="$fps"
}

# Midpoints of speech pauses, used by ffsplit --snap to avoid cuts mid-sentence.
_obs_silence_midpoints() {
  local file="$1"
  local text
  text=$(ffmpeg -hide_banner -nostats -i "$file" -af 'silencedetect=n=-30dB:d=1.0' -vn -f null - 2>&1) || return 0
  [[ -n "$text" ]] || return 0

  printf '%s\n' "$text" | awk '
    /silence_start:/ {
      line = $0
      sub(/^.*silence_start:[[:space:]]*/, "", line)
      s = line + 0
      have = 1
      next
    }
    /silence_end:/ {
      if (have) {
        line = $0
        sub(/^.*silence_end:[[:space:]]*/, "", line)
        e = line + 0
        if (e > s) printf "%.6f\n", (s + e) / 2
        have = 0
      }
    }
  '
}

_obs_list_files() {
  local -a files
  files=("$@")
  if (( $+commands[eza] )); then
    eza -a --color=always --long --git -- "${files[@]}"
  else
    ls -lh "${files[@]}"
  fi
}

# --- ffc --------------------------------------------------------------------

ffc() {
  setopt localoptions typesetsilent
  local name="" output=""
  local list=0 fuzzy=0 keep_audio=0
  local max_size_mb=10 crf=""

  while (( $# )); do
    case "$1" in
      --name)
        shift
        if [[ -z "$1" ]]; then echo "--name requires a value" >&2; return 1; fi
        name="$1"
        ;;
      --output)
        shift
        if [[ -z "$1" ]]; then echo "--output requires a value" >&2; return 1; fi
        output="$1"
        ;;
      --list) list=1 ;;
      --fuzzy) fuzzy=1 ;;
      --audio) keep_audio=1 ;;
      --max-size)
        shift
        if [[ -z "$1" ]]; then echo "--max-size requires a value in MB" >&2; return 1; fi
        if [[ ! "$1" =~ '^[0-9]*\.?[0-9]+$' ]]; then
          echo "--max-size must be a number (MB)" >&2; return 1
        fi
        if ! awk -v m="$1" 'BEGIN { exit !(m > 0) }'; then
          echo "--max-size must be greater than 0" >&2; return 1
        fi
        max_size_mb="$1"
        ;;
      --crf)
        shift
        if [[ -z "$1" ]]; then echo "--crf requires a value" >&2; return 1; fi
        if [[ ! "$1" =~ '^[0-9]+$' ]]; then
          echo "--crf must be an integer" >&2; return 1
        fi
        if (( $1 < 0 || $1 > 51 )); then
          echo "--crf must be between 0 and 51" >&2; return 1
        fi
        crf="$1"
        ;;
      -h|--help)
        cat <<'EOF'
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
EOF
        return 0
        ;;
      *)
        echo "Unknown flag: $1" >&2
        return 1
        ;;
    esac
    shift
  done

  _obs_find_recording "$fuzzy"
  if [[ -n "$_obs_error" ]]; then
    echo "$_obs_error" >&2
    return 1
  fi

  local month_dir="$_obs_dir"
  if (( list )); then
    _obs_list_files "${_obs_files[@]}"
    return $?
  fi

  local input="$_obs_selected"
  [[ -n "$input" ]] || return 0

  _obs_require_bins || return 1

  local input_name="${input:t}"
  local input_stem="${input_name:r}"
  local output_stem="${name:-$input_stem}"

  local output_path
  if [[ -n "$output" ]]; then
    local output_is_dir=0
    if [[ "$output" == */ || -d "$output" ]]; then
      output_is_dir=1
    fi
    if (( output_is_dir )); then
      output_path="$output/$output_stem.mp4"
    else
      output_path="$output"
    fi
  else
    output_path="$month_dir/$output_stem.mp4"
  fi

  local output_parent="${output_path:h}"
  if [[ -n "$output_parent" && ! -d "$output_parent" ]]; then
    mkdir -p -- "$output_parent" || return 1
  fi

  # Probe once: colour metadata decides the filter chain, duration decides the budget.
  if ! _obs_probe "$input"; then
    echo "ffprobe failed on $input_name" >&2
    return 1
  fi

  local video
  video=$(jq -c '[.streams[] | select(.codec_type == "video")][0] // empty' <<< "$_obs_probe_json")
  if [[ -z "$video" || "$video" == "null" ]]; then
    echo "No video stream found in $input_name" >&2
    return 1
  fi

  local has_audio
  has_audio=$(jq -r 'any(.streams[]?; .codec_type == "audio")' <<< "$_obs_probe_json")
  [[ "$has_audio" == "true" ]] && has_audio=1 || has_audio=0

  local duration width height
  duration=$(jq -r '.format.duration // 0' <<< "$_obs_probe_json")
  width=$(jq -r '.width // 0' <<< "$video")
  height=$(jq -r '.height // 0' <<< "$video")

  local fps="$(_obs_fps "$(jq -r '.r_frame_rate // "0/0"' <<< "$video")")"

  _obs_filter_chain "$video"
  local vf="$_obs_filter"
  local color_mode="$_obs_color_mode"

  local audio_kbps=0
  (( keep_audio && has_audio )) && audio_kbps=160

  local use_bitrate=0
  [[ -z "$crf" ]] && use_bitrate=1
  local video_kbps=0

  if (( use_bitrate )); then
    if ! awk -v d="$duration" 'BEGIN { exit !(d > 0) }'; then
      echo "Could not read duration from $input_name; use --crf instead of --max-size" >&2
      return 1
    fi
    _obs_bitrate "$duration" "$max_size_mb" "$audio_kbps"
    local total_kbps="$_obs_total_kbps"
    video_kbps="$_obs_video_kbps"
    if (( video_kbps > 8000 )); then
      crf=20
      use_bitrate=0
      echo "Budget allows ${total_kbps}k — capped at 8000k, using --crf 20 instead" >&2
    elif (( video_kbps < 150 )); then
      local duration_round
      duration_round=$(awk -v d="$duration" 'BEGIN { printf "%.0f", d }')
      echo "A $max_size_mb MB target leaves only ${video_kbps}k for ${duration_round}s of video; raise --max-size or use --crf" >&2
      return 1
    fi
  fi

  if (( use_bitrate )); then
    _obs_video_args "$video" "$video_kbps" "$crf"
  else
    _obs_video_args "$video" 0 "$crf"
  fi

  local -a common color_args audio_args
  common=(-hide_banner -y -i "$input" -map 0:v:0 -vf "$vf" "${_obs_vargs[@]}")
  color_args=(-colorspace bt709 -color_primaries bt709 -color_trc bt709 -color_range tv)
  if (( keep_audio && has_audio )); then
    audio_args=(-map 0:a:0 -c:a aac -b:a 160k -ac 2)
  else
    audio_args=()
  fi

  local log_dir
  log_dir=$(mktemp -d "${TMPDIR:-/tmp}/ffc-pass.XXXXXX") || return 1
  local log_base="$log_dir/pass"
  local start_time=$SECONDS

  {
    if (( _obs_use_bitrate )); then
      ffmpeg "${common[@]}" -an -pass 1 -passlogfile "$log_base" -f null /dev/null || {
        echo "ffmpeg pass 1 failed" >&2
        return 1
      }
      ffmpeg "${common[@]}" "${audio_args[@]}" "${color_args[@]}" -pass 2 -passlogfile "$log_base" -movflags +faststart "$output_path" || {
        echo "ffmpeg failed" >&2
        return 1
      }
    else
      ffmpeg "${common[@]}" "${audio_args[@]}" "${color_args[@]}" -movflags +faststart "$output_path" || {
        echo "ffmpeg failed" >&2
        return 1
      }
    fi
  } always {
    rm -rf -- "$log_dir"
  }

  if [[ ! -f "$output_path" ]]; then
    echo "Output not found: $output_path" >&2
    return 1
  fi

  local bytes size_mb output_name="${output_path:t}" fps_round rate_label audio_label
  bytes=$(stat -f %z "$output_path")
  size_mb=$(awk -v b="$bytes" 'BEGIN { printf "%.2f", b / 1000000 }')
  fps_round=$(awk -v f="$fps" 'BEGIN { printf "%.0f", f }')
  if (( _obs_use_bitrate )); then
    rate_label="${video_kbps}k two-pass"
  else
    rate_label="crf $crf"
  fi
  if (( keep_audio && has_audio )); then
    audio_label="aac 160k stereo"
  else
    audio_label="stripped"
  fi

  echo ""
  echo "$input_name -> $output_name"
  echo "  colour : $color_mode"
  echo "  video  : h264 high, yuv420p, ${width}x${height} @ ${fps_round} fps, $rate_label"
  echo "  audio  : $audio_label"
  echo "  size   : $size_mb MB (limit $max_size_mb MB), faststart on, $(( SECONDS - start_time ))s"
}

# --- ffsplit ----------------------------------------------------------------

ffsplit() {
  setopt localoptions typesetsilent
  local name="" output=""
  local list=0 fuzzy=0 keep_audio=0 snap=0 force=0
  local max_size_mb=10 segment=20.0 parts="" crf=""

  while (( $# )); do
    case "$1" in
      --name)
        shift
        if [[ -z "$1" ]]; then echo "--name requires a value" >&2; return 1; fi
        name="$1"
        ;;
      --output)
        shift
        if [[ -z "$1" ]]; then echo "--output requires a value" >&2; return 1; fi
        output="$1"
        ;;
      --list) list=1 ;;
      --fuzzy) fuzzy=1 ;;
      --audio) keep_audio=1 ;;
      --snap) snap=1 ;;
      --force) force=1 ;;
      --max-size)
        shift
        if [[ -z "$1" ]]; then echo "--max-size requires a value in MB" >&2; return 1; fi
        if [[ ! "$1" =~ '^[0-9]*\.?[0-9]+$' ]]; then
          echo "--max-size must be a number (MB)" >&2; return 1
        fi
        if ! awk -v m="$1" 'BEGIN { exit !(m > 0) }'; then
          echo "--max-size must be greater than 0" >&2; return 1
        fi
        max_size_mb="$1"
        ;;
      --parts)
        shift
        if [[ -z "$1" ]]; then echo "--parts requires a value" >&2; return 1; fi
        if [[ ! "$1" =~ '^[0-9]+$' ]] || (( $1 < 1 )); then
          echo "--parts must be a positive integer" >&2; return 1
        fi
        parts="$1"
        ;;
      --segment)
        shift
        if [[ -z "$1" ]]; then echo "--segment requires a value in seconds" >&2; return 1; fi
        if [[ ! "$1" =~ '^[0-9]*\.?[0-9]+$' ]] || ! awk -v s="$1" 'BEGIN { exit !(s > 0) }'; then
          echo "--segment must be a positive number of seconds" >&2; return 1
        fi
        segment="$1"
        ;;
      --crf)
        shift
        if [[ -z "$1" ]]; then echo "--crf requires a value" >&2; return 1; fi
        if [[ ! "$1" =~ '^[0-9]+$' ]]; then
          echo "--crf must be an integer" >&2; return 1
        fi
        if (( $1 < 0 || $1 > 51 )); then
          echo "--crf must be between 0 and 51" >&2; return 1
        fi
        crf="$1"
        ;;
      -h|--help)
        cat <<'EOF'
ffsplit - cut the newest OBS MKV into share-sized MP4 parts

Usage:
  ffsplit [options]

Options:
  --name N          Output folder stem (default: source name)
  --output DIR      Output directory (default: <month>/<stem>_split)
  --list            List this month's recordings and exit
  --fuzzy           Pick a recording with fzf instead of the newest
  --audio           Keep audio as AAC 128k stereo (stripped by default)
  --max-size MB     Target size per part in MB (default: 10)
  --parts N         Number of parts (default: ceil(duration / --segment))
  --segment SECONDS Seconds per part when --parts is omitted (default: 20)
  --crf N           Quality mode (0-51) instead of a size target
  --snap            Move cut points onto nearby speech pauses
  --force           Overwrite existing part files
  -h, --help        Show this help
EOF
        return 0
        ;;
      *)
        echo "Unknown flag: $1" >&2
        return 1
        ;;
    esac
    shift
  done

  _obs_find_recording "$fuzzy"
  if [[ -n "$_obs_error" ]]; then
    echo "$_obs_error" >&2
    return 1
  fi

  local month_dir="$_obs_dir"
  if (( list )); then
    _obs_list_files "${_obs_files[@]}"
    return $?
  fi

  local input="$_obs_selected"
  [[ -n "$input" ]] || return 0

  _obs_require_bins || return 1

  if ! _obs_probe "$input"; then
    echo "ffprobe failed on ${input:t}" >&2
    return 1
  fi

  local video
  video=$(jq -c '[.streams[] | select(.codec_type == "video")][0] // empty' <<< "$_obs_probe_json")
  if [[ -z "$video" || "$video" == "null" ]]; then
    echo "No video stream found in ${input:t}" >&2
    return 1
  fi

  local has_audio
  has_audio=$(jq -r 'any(.streams[]?; .codec_type == "audio")' <<< "$_obs_probe_json")
  [[ "$has_audio" == "true" ]] && has_audio=1 || has_audio=0

  local duration width height
  duration=$(jq -r '.format.duration // 0' <<< "$_obs_probe_json")
  if ! awk -v d="$duration" 'BEGIN { exit !(d > 0) }'; then
    echo "Could not read duration from ${input:t}; cannot split" >&2
    return 1
  fi
  width=$(jq -r '.width // 0' <<< "$video")
  height=$(jq -r '.height // 0' <<< "$video")

  local fps="$(_obs_fps "$(jq -r '.r_frame_rate // "0/0"' <<< "$video")")"

  local part_count
  if [[ -n "$parts" ]]; then
    part_count=$parts
  else
    part_count=$(awk -v d="$duration" -v s="$segment" 'BEGIN {
      x = d / s
      i = int(x)
      if (x > i) i++
      printf "%d", i
    }')
  fi
  (( part_count < 1 )) && part_count=1
  if (( part_count > 999 )); then
    echo "$part_count parts is too many; raise --segment" >&2
    return 1
  fi

  # Even boundaries, optionally nudged onto nearby speech pauses.
  local -a bounds
  local k
  for (( k = 1; k <= part_count + 1; k++ )); do
    bounds[k]=$(awk -v d="$duration" -v k="$k" -v n="$part_count" 'BEGIN { printf "%.6f", d * (k - 1) / n }')
  done

  _obs_filter_chain "$video"
  local vf="$_obs_filter"
  local color_mode="$_obs_color_mode"

  # Resolution the filter chain will actually produce, for the summary.
  local out_width out_height
  if (( width > 1920 )); then
    out_width=1920
    out_height=$(awk -v h="$height" -v w="$width" 'BEGIN {
      v = (h * 1920 / w) / 2
      printf "%d", int(v) * 2
    }')
  else
    out_width=$width
    out_height=$height
  fi

  if (( snap && has_audio && part_count > 1 )); then
    local midpoints_output
    midpoints_output=$(_obs_silence_midpoints "$input")
    local -a midpoints
    if [[ -n "$midpoints_output" ]]; then
      midpoints=("${(@f)midpoints_output}")
    else
      midpoints=()
    fi
    local tolerance snapped=0
    tolerance=$(awk -v d="$duration" -v n="$part_count" 'BEGIN {
      t = (d / n) * 0.15
      if (t > 2.0) t = 2.0
      printf "%.6f", t
    }')
    local mp nearest nearest_dist d
    for (( k = 2; k <= part_count; k++ )); do
      nearest=""
      nearest_dist=1e18
      for mp in "${midpoints[@]}"; do
        [[ -n "$mp" ]] || continue
        d=$(( mp > bounds[k] ? mp - bounds[k] : bounds[k] - mp ))
        if (( d < nearest_dist )); then
          nearest_dist="$d"
          nearest="$mp"
        fi
      done
      if [[ -n "$nearest" ]] && (( nearest_dist <= tolerance )) \
        && (( nearest > bounds[$((k - 1))] + 1.0 && nearest < bounds[$((k + 1))] - 1.0 )); then
        bounds[k]="$nearest"
        (( snapped++ ))
      fi
    done
    if (( snapped > 0 )); then
      echo "snapped $snapped of $(( part_count - 1 )) cut(s) to speech pauses"
    fi
  fi
  bounds[$((part_count + 1))]="$duration"

  local input_stem="${${input:t}:r}"
  local base_name="${name:-$input_stem}"

  local output_dir
  if [[ -n "$output" ]]; then
    output_dir="$output"
  else
    output_dir="$month_dir/${base_name}_split"
  fi
  mkdir -p -- "$output_dir" || return 1

  local digits=${#part_count}
  (( digits < 2 )) && digits=2

  # Decimal MB, matching how --max-size is expressed and how share sites count it.
  local max_bytes
  max_bytes=$(awk -v m="$max_size_mb" 'BEGIN { printf "%.0f", int(m * 1000000) }')

  local audio_kbps=0
  (( keep_audio && has_audio )) && audio_kbps=128

  local -a color_args audio_args
  color_args=(-colorspace bt709 -color_primaries bt709 -color_trc bt709 -color_range tv)
  if (( audio_kbps > 0 )); then
    audio_args=(-map 0:a:0 -c:a aac -b:a "${audio_kbps}k" -ac 2)
  else
    audio_args=(-an)
  fi

  local -a result_names result_bytes result_starts result_durations result_rates
  local results=0
  local start_time=$SECONDS

  local part part_name part_path start next part_dur
  for (( k = 1; k <= part_count; k++ )); do
    start="${bounds[k]}"
    next="${bounds[$((k + 1))]}"
    part_dur=$(awk -v a="$start" -v b="$next" 'BEGIN { printf "%.6f", b - a }')
    if ! awk -v d="$part_dur" 'BEGIN { exit !(d > 0.05) }'; then
      continue
    fi

    part_name=$(printf "part%0${digits}d.mp4" "$k")
    part_path="$output_dir/$part_name"

    if [[ -f "$part_path" ]] && (( ! force )); then
      echo "Skipping $part_name (exists; use --force to overwrite)" >&2
      continue
    fi

    local start_label
    start_label=$(awk -v s="$start" 'BEGIN {
      mm = int(s / 60)
      ss = s - mm * 60
      printf "%02d:%05.2f", mm, ss
    }')
    echo ""
    echo "[$k/$part_count] $part_name  ${start_label} + $(awk -v d="$part_dur" 'BEGIN { printf "%.2f", d }')s"

    # Two-pass lands within a few percent; aim under the cap and tighten on retry.
    local target_mb attempt=0
    target_mb=$(awk -v m="$max_size_mb" 'BEGIN { printf "%.6f", m * 0.93 }')
    local use_bitrate video_kbps=0 rate_label

    while true; do
      (( attempt++ ))
      if [[ -z "$crf" ]]; then
        use_bitrate=1
        _obs_bitrate "$part_dur" "$target_mb" "$audio_kbps"
        video_kbps="$_obs_video_kbps"
        if (( video_kbps < 150 )); then
          local part_dur_round
          part_dur_round=$(awk -v d="$part_dur" 'BEGIN { printf "%.1f", d }')
          echo "A $max_size_mb MB cap leaves only ${video_kbps}k for part $k (${part_dur_round}s); raise --max-size or use fewer parts" >&2
          return 1
        fi
        _obs_video_args "$video" "$video_kbps" "$crf"
      else
        use_bitrate=0
        _obs_video_args "$video" 0 "$crf"
      fi

      local -a common
      common=(
        -hide_banner -y
        -ss "$(awk -v s="$start" 'BEGIN { printf "%.3f", s }')"
        -i "$input"
        -t "$(awk -v d="$part_dur" 'BEGIN { printf "%.3f", d }')"
        -map 0:v:0
        -vf "$vf"
        "${_obs_vargs[@]}"
      )

      local log_dir
      log_dir=$(mktemp -d "${TMPDIR:-/tmp}/ffsplit-pass.XXXXXX") || return 1
      local log_base="$log_dir/pass"

      {
        if (( _obs_use_bitrate )); then
          ffmpeg "${common[@]}" -an -pass 1 -passlogfile "$log_base" -f null /dev/null || {
            echo "ffmpeg pass 1 failed on $part_name" >&2
            return 1
          }
          ffmpeg "${common[@]}" "${audio_args[@]}" "${color_args[@]}" -pass 2 -passlogfile "$log_base" -movflags +faststart "$part_path" || {
            echo "ffmpeg failed on $part_name" >&2
            return 1
          }
        else
          ffmpeg "${common[@]}" "${audio_args[@]}" "${color_args[@]}" -movflags +faststart "$part_path" || {
            echo "ffmpeg failed on $part_name" >&2
            return 1
          }
        fi
      } always {
        rm -rf -- "$log_dir"
      }

      if [[ ! -f "$part_path" ]]; then
        echo "Output not found: $part_path" >&2
        return 1
      fi

      local bytes size_mb
      bytes=$(stat -f %z "$part_path")
      size_mb=$(awk -v b="$bytes" 'BEGIN { printf "%.2f", b / 1000000 }')

      if (( ! use_bitrate || bytes < max_bytes )); then
        if (( use_bitrate )); then
          rate_label="${video_kbps}k"
        else
          rate_label="crf $crf"
        fi
        break
      fi
      if (( attempt >= 3 )); then
        echo "$part_name is $size_mb MB after 3 attempts; giving up" >&2
        if (( use_bitrate )); then
          rate_label="${video_kbps}k"
        else
          rate_label="crf $crf"
        fi
        break
      fi
      echo "$part_name came out $size_mb MB; retrying at a tighter budget" >&2
      target_mb=$(awk -v t="$target_mb" 'BEGIN { printf "%.6f", t * 0.85 }')
    done

    local final_bytes
    final_bytes=$(stat -f %z "$part_path")
    (( results++ ))
    result_names+=("$part_name")
    result_bytes+=("$final_bytes")
    result_starts+=("$start")
    result_durations+=("$part_dur")
    result_rates+=("$rate_label")
  done

  if (( results == 0 )); then
    echo "No parts written" >&2
    return 0
  fi

  local over=0 total_bytes=0 i
  for (( i = 1; i <= results; i++ )); do
    (( result_bytes[i] >= max_bytes )) && (( over++ ))
    (( total_bytes += result_bytes[i] ))
  done
  local total_mb fps_round audio_label
  total_mb=$(awk -v b="$total_bytes" 'BEGIN { printf "%.1f", b / 1000000 }')
  fps_round=$(awk -v f="$fps" 'BEGIN { printf "%.0f", f }')
  if (( audio_kbps > 0 )); then
    audio_label="aac ${audio_kbps}k stereo"
  else
    audio_label="stripped"
  fi

  echo ""
  echo "${input:t} -> $output_dir"
  echo "  colour : $color_mode"
  echo "  video  : h264 high, yuv420p, ${out_width}x${out_height} @ ${fps_round} fps, level 4.2, faststart on"
  echo "  audio  : $audio_label"
  echo "  parts  : $results of $part_count, $total_mb MB total, limit $max_size_mb MB each"
  echo ""
  for (( i = 1; i <= results; i++ )); do
    local st label dur_mb
    st=$(awk -v s="${result_starts[i]}" 'BEGIN {
      ss = int(s)
      printf "%02d:%02d", int(ss / 60), ss % 60
    }')
    dur_mb=$(awk -v d="${result_durations[i]}" 'BEGIN { printf "%.1fs", d }')
    label=$(awk -v b="${result_bytes[i]}" 'BEGIN { printf "%.2f MB", b / 1000000 }')
    printf '  %-10s %7s %7s %9s %10s\n' "${result_names[i]}" "$st" "$dur_mb" "${result_rates[i]}" "$label"
  done
  echo ""

  if (( over > 0 )); then
    local -a over_names
    for (( i = 1; i <= results; i++ )); do
      (( result_bytes[i] >= max_bytes )) && over_names+=("${result_names[i]}")
    done
    echo "$over part(s) over $max_size_mb MB: ${(j:, :)over_names}" >&2
  else
    echo "  all parts under $max_size_mb MB, $(( SECONDS - start_time ))s total"
  fi
}
