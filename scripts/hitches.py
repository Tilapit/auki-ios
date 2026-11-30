#!/usr/bin/env python3
"""Reads the hitches of the app out of a recording made by scripts/trace-gestures.sh, gesture by gesture.

    scripts/hitches.py build/traces/before.trace build/traces/before.log

A hitch is a frame that reached the screen later than it was due; its duration is how much
later. On a 60 Hz screen a frame is 16.67 ms, so "a hitch longer than one frame" is one over that.
The test's log says when each gesture began (GESTURE <name> <epoch seconds>); a hitch belongs to
the gesture it began in, which lasts until the next one begins.
"""
import datetime
import re
import subprocess
import sys
import xml.etree.ElementTree as ET

FRAME_MS = 1000 / 60


def export(trace, xpath):
    return subprocess.run(["xcrun", "xctrace", "export", "--input", trace, "--xpath", xpath], capture_output=True, text=True).stdout


def rows(xml):
    """The rows of an exported table, with the references to earlier cells resolved."""
    root = ET.fromstring(xml)
    seen = {}
    for row in root.iter("row"):
        cells = []
        for cell in row:
            if "ref" in cell.attrib:
                cell = seen[cell.attrib["ref"]]
            else:
                for part in cell.iter():
                    if "id" in part.attrib:
                        seen[part.attrib["id"]] = part
            cells.append(cell)
        yield cells


def main():
    trace, log = sys.argv[1], sys.argv[2]
    toc = subprocess.run(["xcrun", "xctrace", "export", "--input", trace, "--toc"], capture_output=True, text=True).stdout
    started = datetime.datetime.fromisoformat(re.search(r"<start-date>([^<]+)</start-date>", toc).group(1)).timestamp()
    length = float(re.search(r"<duration>([^<]+)</duration>", toc).group(1))

    marks = []
    for line in open(log, errors="replace"):
        found = re.match(r"GESTURE (.+?)(?: \d+)? (\d+\.\d+)$", line.strip())
        if found:
            marks.append((float(found.group(2)) - started, found.group(1)))
        found = re.match(r"GESTURES-END (\d+\.\d+)", line.strip())
        if found:
            marks.append((float(found.group(1)) - started, None))
    marks.sort()

    # One hitch per frame the app had a part in, however many processes it is listed for.
    hitches = {}
    for cells in rows(export(trace, "/trace-toc/run[@number=\"1\"]/data/table[@schema=\"hitches\"]")):
        start, duration, process, swap, issue = cells[0], cells[1], cells[2], cells[4], cells[7]
        if not (process.attrib.get("fmt") or "").startswith("Auki "):
            continue
        hitches[swap.text] = (int(start.text) / 1e9, int(duration.text) / 1e6, issue.text or "")

    kinds = {}
    for (begins, name), (ends, _) in zip(marks, marks[1:]):
        if name is None or begins < 0 or ends > length:
            continue
        kind = kinds.setdefault(name, {"seconds": 0.0, "gestures": 0, "hitches": []})
        kind["seconds"] += ends - begins
        kind["gestures"] += 1
        kind["hitches"] += [h for h in hitches.values() if begins <= h[0] < ends]

    print(f"{trace}: {length:.0f} s recorded, {len(hitches)} hitches of the app in all")
    print(f"{'gesture':<16}{'times':>6}{'hitches':>9}{'over a frame':>14}{'longest':>10}{'hitch ms per s':>16}")
    for name, kind in kinds.items():
        durations = [h[1] for h in kind["hitches"]]
        over = [d for d in durations if d > FRAME_MS + 0.5]
        longest = f"{max(durations):.0f} ms" if durations else "none"
        print(f"{name:<16}{kind['gestures']:>6}{len(durations):>9}{len(over):>14}{longest:>10}{sum(durations) / kind['seconds']:>16.1f}")
    everything = [h for kind in kinds.values() for h in kind["hitches"]]
    issues = {}
    for _, duration, issue in everything:
        issues[issue] = issues.get(issue, 0) + 1
    for issue, count in sorted(issues.items(), key=lambda item: -item[1]):
        print(f"  {count} × {issue}")
    missing = [name for (begins, name), (ends, _) in zip(marks, marks[1:]) if name and ends > length]
    if missing:
        print(f"  not in the recording, which ended first: {', '.join(missing)}")


if __name__ == "__main__":
    main()
