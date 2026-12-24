"""Check an iPhone handoff log, with optional reference rounds for exhibition.

Use TATATA_MENU_SEQUENCE=1, TATATA_MENU_LOG=1 and TATATA_HANDOFF_SEQUENCE=1
for the first log. Other arguments are standard 24-action logs.
"""
from pathlib import Path
from statistics import median
import sys


def load(path):
    lines = Path(path).read_text(errors="replace").splitlines()
    if lines.count("TatataSequence restored") != 1:
        raise ValueError(f"{path} lacks the settings restoration marker")
    return [line.split() for line in lines if line.startswith("Tatata")]


def handoffs(trace):
    runs = [r for r in trace if r[0] == "TatataHandoff"]
    if [r[1] for r in runs] != ["1", "2", "3"]:
        raise ValueError("Missing or repeated gesture sequence")
    for run in runs:
        if not (0 <= float(run[2]) < 0.01 and run[3:] == ["true", "true", "home"]):
            raise ValueError("Discontinuous drag or incomplete photo reversal")
    clipped = [r for r in trace if r[0] == "TatataClippedReturn"]
    if clipped:
        record, = clipped
        if int(record[1]) < 3 or not (0 <= float(record[2]) < 1) or record[3] != "true":
            raise ValueError("Clipped return is incomplete or its layers have separated")
    restarts = [r for r in trace if r[0] == "TatataMotionRestart"]
    if restarts:
        restart, = restarts
        if restart[1:3] != ["true", "true"] or int(restart[3]) <= 0:
            raise ValueError("Motion failed to stop, recenter or restart")
    samples, = [int(r[1]) for r in trace if r[0] == "TatataMotionSamples"]
    if samples <= 0:
        raise ValueError("No motion sensor callbacks")
    return max(float(r[2]) for r in runs), samples


def switches(traces, event="exhibition.off"):
    first, moved, intervals = [], [], []
    for trace in traces:
        arrivals, rows = [[r[3:] for r in trace if r[:3] == [kind, event, "complete"]]
                          for kind in ("TatataArrival", "TatataRow")]
        if not arrivals or len(arrivals) != len(rows):
            raise ValueError("Missing switch motion")
        for a, raw in zip(arrivals, rows, strict=True):
            pts = [tuple(map(float, s.split(":"))) for s in raw]
            if len(a) != len(pts) or len(pts) < 3:
                raise ValueError("Missing row samples")
            t = list(map(float, a))
            first.append(t[1])
            moved.append(next(t[i] for i, (_, y) in enumerate(pts) if abs(y-pts[0][1]) > 0.015))
            intervals.extend(y-x for x, y in zip(t[1:], t[2:]))
    return len(first), median(first), median(moved), max(intervals)


if __name__ == "__main__":
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    handoff, *standard = map(load, sys.argv[1:])
    print("Maximum recapture delta (pt), sensor callbacks", handoffs(handoff))
    print("Count, first callback, first observed row motion and longest subsequent gap (ms)")
    print("Delayed close", switches([handoff]))
    if standard:
        print("Quick close", switches(standard))
