#!/usr/bin/env python3
"""Goes through a recording of the Simulator's screen frame by frame: is a stutter in it?

    scripts/tour-frames.py build/tour/raw.mp4 13.85 38.81      the recording as it came, the tour's start and length
    scripts/tour-frames.py docs/main-flow.gif                  a finished video or GIF, all of it

`simctl io recordVideo` writes a frame when the screen changes, stamped with the real time, so
a recording as it came has no fixed rate: a still screen is one frame, and a movement on the
simulated 120 Hz screen comes at 60 to 110 frames a second. Each frame is compared with the one
before (the mean change of its brightness, 0 to 255). A movement here is a large one, a sheet
or a whole view on its way: frames that change by 0.3 or more, no further than 0.15 s apart.

For a recording as it came, each movement gets its frames a second, how many sixtieths of a
second passed without a frame (dropped), and its longest gap. For a finished file, which has a
fixed rate, it gets the frames that repeat the one before (a hold), and the longest hold.
A gap of 60 to 80 ms where a movement begins is the app's own: it is there in every take.
Needs ffmpeg.
"""
import re
import subprocess
import sys

LARGE = 0.3   # the mean change of a frame that is part of a large movement
SAME = 0.05   # under this a frame of a finished file repeats the one before
APART = 0.15  # frames of one movement are no further apart than this, in seconds
NUMBER = r"([0-9.eE+-]+)"


def frames(path):
    """(seconds, change from the frame before) of every frame but the first, timestamps as they are."""
    out = subprocess.run(
        ["ffmpeg", "-loglevel", "fatal", "-i", path, "-fps_mode", "passthrough", "-vf",
         "format=gray,tblend=all_mode=difference,signalstats,metadata=print:key=lavfi.signalstats.YAVG:file=-", "-f", "null", "/dev/null"],
        capture_output=True, text=True, check=True).stdout
    return [(float(t), float(v)) for t, v in re.findall(r"pts_time:" + NUMBER + r"\s+lavfi\.signalstats\.YAVG=" + NUMBER, out)]


def movements(fr):
    """Index ranges of the large movements."""
    runs = []
    for i, (t, change) in enumerate(fr):
        if change < LARGE:
            continue
        if runs and t - fr[runs[-1][1]][0] <= APART:
            runs[-1][1] = i
        else:
            runs.append([i, i])
    return [(a, b) for a, b in runs if fr[b][0] - fr[a][0] >= APART]


def main():
    path = sys.argv[1]
    fr = frames(path)
    cut = len(sys.argv) > 3
    if cut:  # a recording as it came: only the tour, on the tour's own clock
        start, length = float(sys.argv[2]), float(sys.argv[3])
        fr = [(t - start, c) for t, c in fr if start <= t <= start + length]
    gaps = [round(fr[i][0] - fr[i - 1][0], 4) for i in range(1, len(fr))]
    fixed = len(set(gaps)) == 1
    runs = movements(fr)
    total = bad = 0
    worst = 0.0
    if fixed:
        rate = 1 / gaps[0]
        print(f"{path}: {len(fr) + 1} frames, each {1000 * gaps[0]:.0f} ms ({rate:.4g} a second), {len(runs)} large movements")
        for a, b in runs:
            # a frame that changed by under SAME shows what the one before it showed
            n = b - a + 1
            same = sum(1 for i in range(a, b + 1) if fr[i][1] < SAME)
            hold = run = 0
            for i in range(a, b + 1):
                run = run + 1 if fr[i][1] < SAME else 0
                hold = max(hold, run)
            total += n; bad += same; worst = max(worst, (hold + 1) / rate)
            print(f"  {fr[a][0]:6.2f} to {fr[b][0]:6.2f} s: {n:3d} frames, {same} repeat the one before, longest hold {1000 * (hold + 1) / rate:.0f} ms")
        print(f"In the large movements: {total} frames, {bad} repeats, longest hold {1000 * worst:.0f} ms.")
    else:
        print(f"{path}: {len(fr)} frames in the tour, {len(runs)} large movements")
        for a, b in runs:
            g = [fr[i][0] - fr[i - 1][0] for i in range(a + 1, b + 1)]
            seconds = fr[b][0] - fr[a][0]
            dropped = sum(max(0, round(x * 60) - 1) for x in g)  # a gap of n sixtieths: n - 1 without a frame
            total += round(seconds * 60); bad += dropped; worst = max(worst, max(g))
            print(f"  {fr[a][0]:6.2f} to {fr[b][0]:6.2f} s: {(b - a) / seconds:5.1f} frames a second, {dropped} sixtieths without a frame, longest gap {1000 * max(g):.0f} ms")
        print(f"In the large movements: {total} sixtieths of a second, {bad} without a frame, longest gap {1000 * worst:.0f} ms.")


if __name__ == "__main__":
    main()
