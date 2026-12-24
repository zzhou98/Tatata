"""Audit signed-device route logs without exporting any device identifiers.

Run python3 native/checks/flight-timing.py route*.log for one version.
Each log uses TATATA_MENU_SEQUENCE=1 TATATA_MENU_LOG=1 TATATA_SCREEN_SEQUENCE=1.
Versions before 1.7.27 have no request-to-motion timestamps.
"""
from pathlib import Path
from statistics import median
import math
import sys


def read_route(path):
    lines = Path(path).read_text(errors="replace").splitlines()
    def rows(label):
        return [s.split()[1:] for s in lines if s.startswith(label + " ")]

    if lines.count("TatataSequence restored") != 1 or rows("TatataScreenRoute") != [
            [str(i), "home", "flight"] for i in range(1, 4)]:
        raise ValueError(f"{path} requires three round trips with restored preferences")
    photos, marks = rows("TatataPhoto"), rows("TatataPhotoStart")
    directions = ["enter", "return"] * 3
    if [r[0] for r in photos] != directions or (marks and [r[0] for r in marks] != directions):
        raise ValueError("Missing or repeated flight")
    result = []
    for i, (direction, status, *samples) in enumerate(photos):
        frames = [tuple(map(float, s.split(":"))) for s in samples]
        if (status != "complete" or len(frames) < 3 or
            any(len(f) != 3 or not all(map(math.isfinite, f)) for f in frames)):
            raise ValueError("Incomplete photo trace")
        times, _, widths = zip(*frames)
        if times[0] <= 0 or any(a >= b for a, b in zip(times, times[1:])):
            raise ValueError("Nonmonotonic timestamps")
        if abs(widths[-1] - widths[0]) < 0.005 and abs(frames[0][1] - frames[-1][1]) < 0.005:
            raise ValueError("Stationary photo")
        entry = [direction, times[0]]
        if marks:
            ready, submitted, moved = map(float, marks[i][1:])
            if not (0 <= ready <= submitted <= moved and math.isfinite(moved)):
                raise ValueError("Out-of-order setup, submission or motion")
            if not any(abs(ready + t - moved) <= 0.001 for t in times):
                raise ValueError("Movement timestamp does not correspond to a captured sample")
            entry.extend([ready, submitted, moved])
        result.append(entry)
    return result


def summarize(paths):
    flights = [f for path in paths for f in read_route(path)]
    if not flights or len({len(f) for f in flights}) != 1:
        raise ValueError("Provide logs from one version")
    labels = ["照片首次回调", "请求到开始采样", "请求到提交动画", "请求到首次位移"]
    print("| 方向 | 指标 | 次数 | 中位数 ms | 最大值 ms |")
    print("|---|---|---:|---:|---:|")
    for direction, title in [("enter", "进入"), ("return", "返回")]:
        group = [f[1:] for f in flights if f[0] == direction]
        for label, series in zip(labels, zip(*group)):
            print(f"| {title} | {label} | {len(series)} | {median(series):.2f} | {max(series):.2f} |")


if __name__ == "__main__":
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    summarize(sys.argv[1:])
