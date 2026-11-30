#!/bin/sh
# Measures the map and the sheet under a finger on a real iPhone: the UI test MapGestureRun
# pans, pinches and drags the sheet at a steady pace while `xcrun xctrace` records the app, and
# scripts/hitches.py reads the hitches out of the recording, gesture by gesture.
#
#   scripts/trace-gestures.sh before                    build/traces/before.trace, Animation Hitches with the Time Profiler
#   scripts/trace-gestures.sh before-swiftui SwiftUI    the same gestures under the SwiftUI template
#   scripts/trace-gestures.sh probe                     no recording: the touch probe, a pan from every
#                                                       point of a grid and pinches on and off the markers
#   scripts/trace-gestures.sh hitches                   no recording: the same gestures under XCTest's own
#                                                       hitch metric, one kind of gesture at a time
#
# The iPhone is connected by cable and unlocked, with Developer Mode on and the app trusted
# (README.md, "On your own iPhone"). The build is the release one. The signing team comes from
# Local.xcconfig. The phone stands where it is: the gestures run on the real results there.
set -eu
cd "$(dirname "$0")/.."

NAME=${1:?a name for the recording, or "probe"}
TEMPLATE=${2:-Animation Hitches}
DEVICE=${DEVICE:-$(xcrun xctrace list devices 2>/dev/null | sed -n '/== Devices ==/,/== Simulators ==/p' | grep -E 'iPhone.*\([0-9]+\.[0-9.]+\) \(' | head -1 | sed -E 's/.*\(([0-9A-F-]+)\)$/\1/')}
[ -n "$DEVICE" ] || { echo "no iPhone is connected" >&2; exit 1; }
TEAM=$(sed -n 's/^DEVELOPMENT_TEAM *= *//p' Local.xcconfig 2>/dev/null || true)
[ -n "$TEAM" ] || { echo "Local.xcconfig has no DEVELOPMENT_TEAM (README.md, \"On your own iPhone\")" >&2; exit 1; }

OUT=build/traces
mkdir -p "$OUT"
run() {
  xcodebuild "$@" -project Auki.xcodeproj -scheme AukiUITests -configuration Release \
    -destination "id=$DEVICE" -derivedDataPath build/device -allowProvisioningUpdates DEVELOPMENT_TEAM="$TEAM"
}

run build-for-testing 2>&1 | grep -E "error:|BUILD (SUCCEEDED|FAILED)"

if [ "$NAME" = probe ]; then
  rm -rf "$OUT/probe.xcresult"
  TEST_RUNNER_AUKI_GESTURES=1 run test-without-building -only-testing:AukiUITests/MapGestureRun/testEveryTouchMovesTheMap \
    -resultBundlePath "$OUT/probe.xcresult" > "$OUT/probe.log" 2>&1 || true
  grep -E "^PROBE (pan|pinch|press|result|screen)|Test Case.*(passed|failed)" "$OUT/probe.log"
  exit 0
fi

if [ "$NAME" = hitches ]; then
  TEST_RUNNER_AUKI_GESTURES=1 run test-without-building -only-testing:AukiUITests/MapGestureRun/testHitchesOfPans \
    -only-testing:AukiUITests/MapGestureRun/testHitchesOfPinches -only-testing:AukiUITests/MapGestureRun/testHitchesOfSheetDrags \
    -only-testing:AukiUITests/MapGestureRun/testHitchesOfOpeningAPharmacy > "$OUT/hitches.log" 2>&1 || true
  grep -E "measured \[|Test Case.*(passed|failed)" "$OUT/hitches.log" | sed -E 's/.*(Test Case .-\[AukiUITests.MapGestureRun |measured )/\1/; s/, relative standard deviation.*//'
  exit 0
fi

rm -rf "$OUT/$NAME.trace"
TEST_RUNNER_AUKI_GESTURES=1 run test-without-building -only-testing:AukiUITests/MapGestureRun/testGesturesForATrace > "$OUT/$NAME.log" 2>&1 &
test=$!
# The test says when the results are on screen and standing still: the recorder attaches then.
until grep -q "GESTURES-READY" "$OUT/$NAME.log" 2> /dev/null; do
  kill -0 $test 2> /dev/null || { tail -20 "$OUT/$NAME.log"; echo "the test ended before its gestures" >&2; exit 1; }
  sleep 0.5
done
# Every process is recorded: on a device this xctrace finds the app neither by its name nor by
# its process id. The hitches are read for the app alone afterwards.
if [ "$TEMPLATE" = "Animation Hitches" ]; then
  xcrun xctrace record --template "$TEMPLATE" --instrument 'Time Profiler' --device "$DEVICE" --all-processes --time-limit 125s --no-prompt --output "$OUT/$NAME.trace" > "$OUT/$NAME.record.log" 2>&1 || true
else
  xcrun xctrace record --template "$TEMPLATE" --device "$DEVICE" --all-processes --time-limit 125s --no-prompt --output "$OUT/$NAME.trace" > "$OUT/$NAME.record.log" 2>&1 || true
fi
wait $test || true
tail -3 "$OUT/$NAME.record.log"
grep -E "^GESTURES|Test Case.*(passed|failed)" "$OUT/$NAME.log"
[ "$TEMPLATE" != "Animation Hitches" ] || python3 scripts/hitches.py "$OUT/$NAME.trace" "$OUT/$NAME.log"
