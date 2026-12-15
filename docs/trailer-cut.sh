#!/usr/bin/env bash
# Render The Last Stone and the README loops with FFmpeg, from the repo root.
# Usage: bash docs/trailer-cut.sh [original-video] [empty-output-directory]
# Release master d6ad283e1bee58e042ae38f1b75508c1cc1303027cbe1af910fa3b86d2792fbc
# Recheck the timings against Sources/NullmereTrailer if the master changes.
set -euo pipefail
film="${1:-build/trailer/nullmere-trailer.mp4}"
out="${2:-build/cut}"
mkdir -p "$out"
if [[ ! -f "$film" ]]; then
    echo "Missing trailer master. See docs/DEVELOPING.md#the-trailer." >&2
    exit 1
fi
ff=(ffmpeg -hide_banner -loglevel error -nostdin -n)

# Source times in seconds. Give each cut 150 ms of sound on either side
# so the incoming score starts just before the change of scene.
inputs=()
filters=""
pictures=""
i=0
shot() {
    local start="$1" duration="$2" fade="${3:-}" length
    length=$(LC_ALL=C awk -v seconds="$duration" 'BEGIN { printf "%.2f", seconds + 0.30 }')
    inputs+=(-ss "$start" -t "$length" -i "$film")
    filters+="[$i:v]trim=start=0.15:duration=$duration,setpts=PTS-STARTPTS$fade[v$i];"
    filters+="[$i:a]asetpts=PTS-STARTPTS[a$i];"
    pictures+="[v$i]"
    if ((i > 0)); then
        filters+="[mix$((i-1))][a$i]acrossfade=d=0.30[mix$i];"
    else
        filters+="[a0]anull[mix0];"
    fi
    i=$((i+1))
}

shot   4.85 5.50 ',fade=in:d=0.55'       # still water to the shore
shot  34.10 2.50                         # the town
shot  19.60 3.25                         # the crowning
shot  47.10 3.25                         # march
shot  64.10 2.00                         # the gate
shot  75.85 2.25                         # riders
shot  86.60 7.75 ',fade=out:st=7:d=0.75' # battle into eclipse
shot 111.35 7.50 ',fade=in:d=0.45'       # title and natural fade

filters+="${pictures}concat=n=$i:v=1:a=0,eq=gamma=1.10:saturation=1.07[v];"
filters+="[mix$((i-1))]atrim=start=0.15:duration=34,asetpts=PTS-STARTPTS,afade=in:d=0.35,afade=out:st=33:d=1[a]"
"${ff[@]}" "${inputs[@]}" -filter_complex "$filters" -map '[v]' -map '[a]' \
    -c:v libx264 -preset medium -crf 19 -pix_fmt yuv420p -colorspace bt709 \
    -color_primaries bt709 -color_trc bt709 -c:a aac -b:a 192k -movflags +faststart \
    -map_metadata -1 -metadata title='Nullmere Online — The Last Stone' \
    "$out/nullmere-the-last-stone.mp4"

# Hold the first title frame, show the eclipse, then return to the title.
# The last frame leads into the first on the original timeline.
palette="eq=gamma=1.12:saturation=1.09,split[colors][frames];[colors]palettegen=max_colors=96[p];[frames][p]paletteuse=dither=none:diff_mode=rectangle"
banner="fps=8,crop=1920:900:0:110,scale=800:-2:flags=lanczos,setsar=1,format=yuv444p,hqdn3d=2:1:5:4"
"${ff[@]}" -ss 113.5 -t 3 -i "$film" -ss 90 -t 4 -i "$film" -ss 111 -t 2.5 -i "$film" \
    -filter_complex "[0:v]$banner[a];[1:v]$banner[b];[2:v]$banner[c];
    [a][b]xfade=duration=0.75:offset=2.25[ab];
    [ab][c]xfade=duration=0.75:offset=5.5,select='eq(n,0)+gte(t,2.25)',$palette" \
    -fps_mode vfr -loop 0 "$out/nullmere.gif"

# Dissolve the last half-second over the opening to close each loop.
loop() {
    "${ff[@]}" -ss "$1" -t 3 -i "$film" -filter_complex \
        "[0:v]fps=12,crop=1920:900:0:110,scale=392:-2:flags=lanczos,format=yuv444p,split[s][e];
        [s]trim=start=0.5,setpts=PTS-STARTPTS[mid];[e]trim=end=0.5[begin];
        [mid][begin]xfade=duration=0.5:offset=2,$palette" \
        -fps_mode vfr -loop 0 "$out/$2.gif"
}
loop 34 town
loop 76.5 battle
