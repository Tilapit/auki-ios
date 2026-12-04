#!/bin/sh
# Records the README's video of the main flow: the Simulator's screen while the UI test
# MainFlowTour goes through the app at a reading pace, cut to the moments the tour marks,
# made small for GitHub, and as a GIF that the README can show where it stands (GitHub's file
# view doesn't play a video).
#
#   scripts/record-tour.sh                  docs/main-flow.mp4 and docs/main-flow.gif, on "iPhone 17"
#   DEVICE="iPhone 18 Pro" scripts/record-tour.sh
#   KEEP=build/tour scripts/record-tour.sh  keeps the recording as it came there (raw.mp4), with the test's log
#   FROM=build/tour scripts/record-tour.sh  records nothing: makes the two files again from what was kept
#
# The app is the real one, in Kamppi at the real time of day, against the live data host and
# Apple: what the video shows depends on the hour. Needs ffmpeg (brew install ffmpeg).
# Record with nothing else at work on the Mac, and a while after the simulator was started.
# On a simulator that has never had the app, the first run stops at the location question,
# which the test then answers with a no: restart that simulator and run this again.
set -eu
cd "$(dirname "$0")/.."

DEVICE=${DEVICE:-iPhone 17}
VIDEO=docs/main-flow.mp4
MOVING=docs/main-flow.gif
if [ -n "${FROM:-}" ]; then
  work=$FROM
else
  if [ -n "${KEEP:-}" ]; then mkdir -p "$KEEP"; work=$KEEP; else work=$(mktemp -d); trap 'rm -rf "$work"' EXIT; fi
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
  now > "$work/started"

  TEST_RUNNER_AUKI_TOUR=1 xcodebuild test-without-building -project Auki.xcodeproj -scheme AukiUITests \
    -destination "platform=iOS Simulator,name=$DEVICE" -only-testing:AukiUITests/MainFlowTour/testTheMainFlowAtAReadingPace \
    > "$work/test.log" 2>&1 || { tail -30 "$work/test.log"; kill -INT $recorder; exit 1; }
  kill -INT $recorder
  wait $recorder || true
fi

started=$(cat "$work/started")
from=$(grep -o "TOUR-START [0-9.]*" "$work/test.log" | head -1 | cut -d' ' -f2)
to=$(grep -o "TOUR-END [0-9.]*" "$work/test.log" | head -1 | cut -d' ' -f2)
offset=$(python3 -c "print(round($from - $started, 2))")
length=$(python3 -c "print(round($to - $from, 2))")
echo "The tour: $length s, from $offset s into the recording."

# Is the recording whole? Frame by frame through the tour: a movement with sixtieths of a
# second that have no frame of their own was dropped on the way, and is better recorded again.
scripts/tour-frames.py "$work/raw.mp4" "$offset" "$length"

mkdir -p docs
# The recorder writes a frame only when the screen changes, with the real time on it: a screen
# that stands still is one frame, and a moving one comes at 60 to 110 frames a second, unevenly.
# So the frames are laid on a fixed rate and the last one is held, before the cut; a cut on the
# frames as they are would drop a still screen. Each file is made from the recording itself.
#
# The video: 30 frames a second, 590 px wide (the phone's screen at half its points), no sound,
# starts playing before it has all loaded. Not 60: the recorder's times are uneven enough that
# at 60 every tenth frame of a movement would repeat the one before.
ffmpeg -loglevel error -y -i "$work/raw.mp4" \
  -vf "fps=30,tpad=stop_mode=clone:stop_duration=10,trim=start=$offset:duration=$length,setpts=PTS-STARTPTS,scale=590:-2" \
  -c:v libx264 -preset slow -crf 26 -pix_fmt yuv420p -an -movflags +faststart "$VIDEO"
# The GIF: 20 frames a second, 300 px wide. A GIF counts a frame's time in hundredths of a
# second, and a browser shows it on the screen's own refreshes: 5 hundredths is three refreshes
# of a 60 Hz screen and six of a 120 Hz one, every frame as long as the next. 15 a second would
# be 6.67 hundredths, written as 6, 7, 7; 25 would be 2.4 refreshes, shown as 2, 2, 3. At ten a
# second, as it was, a sheet's half second on its way was five pictures.
# One palette for the whole of it, read from every frame first (palettegen), in the full
# 256 colours: with fewer, the amber of "closes soon" turns green.
ffmpeg -loglevel error -y -i "$work/raw.mp4" \
  -vf "fps=20,tpad=stop_mode=clone:stop_duration=10,trim=start=$offset:duration=$length,setpts=PTS-STARTPTS,scale=300:-2:flags=lanczos,split[a][b];[a]palettegen=max_colors=256:stats_mode=full[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle" \
  "$MOVING"
# What came out, frame by frame: a GIF frame that repeats the one before is a hold of 100 ms.
scripts/tour-frames.py "$MOVING" | tail -1
ls -l "$VIDEO" "$MOVING"
