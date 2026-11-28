#!/bin/sh
# Records the README's video of the main flow: the Simulator's screen while the UI test
# MainFlowTour goes through the app at a reading pace, cut to the moments the tour marks,
# made small for GitHub, and as a GIF that the README can show where it stands (GitHub's file
# view doesn't play a video).
#
#   scripts/record-tour.sh                  docs/main-flow.mp4 and docs/main-flow.gif, on "iPhone 17"
#   DEVICE="iPhone 18 Pro" scripts/record-tour.sh
#
# The app is the real one, in Kamppi at the real time of day, against the live data host and
# Apple: what the video shows depends on the hour. Needs ffmpeg (brew install ffmpeg).
set -eu
cd "$(dirname "$0")/.."

DEVICE=${DEVICE:-iPhone 17}
VIDEO=docs/main-flow.mp4
MOVING=docs/main-flow.gif
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
now() { python3 -c 'import time; print(time.time())'; }

xcrun simctl boot "$DEVICE" 2>/dev/null || true
xcrun simctl bootstatus "$DEVICE" -b > /dev/null
xcrun simctl privacy "$DEVICE" grant location io.github.tilapit.auki
xcrun simctl location "$DEVICE" set 60.1689,24.9316
xcrun simctl ui "$DEVICE" appearance light

xcodebuild build-for-testing -project Auki.xcodeproj -scheme AukiUITests -destination "platform=iOS Simulator,name=$DEVICE" -quiet

xcrun simctl io "$DEVICE" recordVideo --codec h264 --force "$work/raw.mp4" 2> "$work/record.log" &
recorder=$!
until grep -q "Recording started" "$work/record.log" 2> /dev/null; do sleep 0.1; done
started=$(now)

TEST_RUNNER_AUKI_TOUR=1 xcodebuild test-without-building -project Auki.xcodeproj -scheme AukiUITests \
  -destination "platform=iOS Simulator,name=$DEVICE" -only-testing:AukiUITests/MainFlowTour/testTheMainFlowAtAReadingPace \
  > "$work/test.log" 2>&1 || { tail -30 "$work/test.log"; kill -INT $recorder; exit 1; }
kill -INT $recorder
wait $recorder || true

from=$(grep -o "TOUR-START [0-9.]*" "$work/test.log" | head -1 | cut -d' ' -f2)
to=$(grep -o "TOUR-END [0-9.]*" "$work/test.log" | head -1 | cut -d' ' -f2)
offset=$(python3 -c "print(round($from - $started, 2))")
length=$(python3 -c "print(round($to - $from, 2))")
echo "The tour: $length s, from $offset s into the recording."

mkdir -p docs
# The recorder writes a frame only when the screen changes, with the real time on it: a screen
# that stands still is one frame. So the gaps are filled to 30 frames a second and the last
# frame is held, before the cut; a cut on the frames as they are would drop a still screen.
# 590 px wide, the phone's screen at half its points; no sound; starts playing before it has all loaded.
ffmpeg -loglevel error -y -i "$work/raw.mp4" \
  -vf "fps=30,tpad=stop_mode=clone:stop_duration=10,trim=start=$offset:duration=$length,setpts=PTS-STARTPTS,scale=590:-2" \
  -c:v libx264 -preset slow -crf 26 -pix_fmt yuv420p -an -movflags +faststart "$VIDEO"
# 300 px wide at ten frames a second, in the full 256 colours: with fewer, the amber of "closes soon" turns green.
ffmpeg -loglevel error -y -i "$VIDEO" \
  -vf "fps=10,scale=300:-2:flags=lanczos,split[a][b];[a]palettegen=max_colors=256:stats_mode=full[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle" \
  "$MOVING"
ls -l "$VIDEO" "$MOVING"
