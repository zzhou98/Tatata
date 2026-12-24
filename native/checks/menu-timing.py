"""Summarise console logs from TATATA_MENU_LOG=1 and TATATA_MENU_SEQUENCE=1.

Run python3 native/checks/menu-timing.py round1.log round2.log > results.md.
Run python3 native/checks/menu-timing.py --route route.log for the separate photo sequence.
Process only Tatata timing lines. No device metadata is copied to the report.
"""
from collections import Counter, defaultdict
from pathlib import Path
from statistics import mean, median
import math
import sys

LABELS = {
    'open': '打开菜单', 'close': '关闭菜单', 'exhibition': '展览模式',
    'parallax': '卡片视差', 'gradient': '叶色渐变', 'cards': '应用到卡片',
    'detail': '应用到详情页', 'linked': '联动调节', 'seal': '意大利制造',
    'awake': '保持屏幕常亮', 'fullscreen': '全屏',
}
MOVING = ('exhibition', 'parallax', 'gradient', 'cards')


def gaps(times):
    return [b-a for a, b in zip(times, times[1:])]


def collect(paths):
    data = defaultdict(lambda: defaultdict(list))
    for path in paths:
        lines = Path(path).read_text(errors='replace').splitlines()
        if sum(line.strip() == 'TatataSequence restored' for line in lines) != 1:
            raise ValueError(f'{path} requires one complete run with settings restored')
        expected = Counter({'open': 3, 'close': 3})
        for key in LABELS.keys() - {'open', 'close'}:
            expected.update([key+'.on', key+'.off'])
        counts = defaultdict(Counter)
        for line in lines:
            cols = line.split()
            if cols[:1] == ['TatataDetached']:
                _, event, result, number = cols
                if result != 'complete' or int(number) < 0:
                    raise ValueError(f'{path} incomplete layer trace')
                counts['detached'][event] += 1
                data[event.split('.')[0]]['detached'].append(int(number))
                continue
            if cols[:1] == ['TatataScreen']:
                _, event, result, *values = cols
                if result != 'complete' or len(values) < 3 or not event.startswith('fullscreen.'):
                    raise ValueError(f'{path} incomplete screen trace')
                counts['screen'][event] += 1
                frames = [tuple(map(float, s.split(':'))) for s in values]
                t, y, height, safe = zip(*frames)
                series = data['fullscreen']
                series['inset'].append(max(safe)-min(safe))
                for name, axis in [('title', y), ('cards', height)]:
                    delta = axis[-1] - axis[0]
                    if abs(delta) < 0.1:
                        continue
                    motion = [i for i, d in enumerate(gaps(axis), 1) if abs(d) > 0.005]
                    series[name+'Start'].append(t[motion[0]])
                    series[name+'Intervals'].extend(gaps([t[i] for i in motion]))
                    series[name+'Step'].append(max(map(abs, gaps(axis))))
                    series[name+'Reverse'].append(sum(abs(d) for d in gaps(axis) if d*delta < 0))
                continue
            if len(cols) < 3 or cols[0] not in ('TatataMenu', 'TatataArrival', 'TatataRow'):
                continue
            kind, event, result, *values = cols
            if result != 'complete' or len(values) < 3:
                raise ValueError(f'{path} has incomplete {event} {kind}')
            counts[kind][event] += 1
            key = event.split('.')[0]
            series = data[key]
            points = [tuple(map(float, s.split(':'))) for s in values]
            times = [p[0] for p in points[1:]]  # skip the event reference
            if kind == 'TatataArrival':
                series['first'].append(times[0])
                series['arrival'].extend(gaps(times))
            elif kind == 'TatataMenu':
                series['clock'].extend(gaps(times))
                ys = [p[1] for p in points]
                series['drift'].append(max(ys)-min(ys))
            elif key in MOVING or key in ('open', 'close'):
                distance = points[-1][1] - points[0][1]
                if abs(distance) < 5:
                    raise ValueError(f'{event} did not move as expected')
                steps = [(b[0], b[1]-a[1]) for a, b in zip(points, points[1:])
                         if abs(b[1]-a[1]) > 0.015]
                series['motion'].extend(gaps([t for t, _ in steps]))
                series['step'].append(abs(steps[0][1]))
                series['reverse'].append(sum(abs(d) for _, d in steps if d*distance < 0))
        if counts['detached'] and counts['detached'] != expected:
            raise ValueError(f'{path} expected 24 layer checks')
        if counts['screen'] and counts['screen'] != Counter({'fullscreen.on': 1, 'fullscreen.off': 1}):
            raise ValueError(f'{path} expected two fullscreen traces')
        for kind in ('TatataMenu', 'TatataArrival', 'TatataRow'):
            if counts[kind] != expected:
                raise ValueError(f'{path} {kind} differs from the 24-action sequence: {counts[kind]}')
    return data


def table(data):
    print('| 操作 | 次数 | 首次回调中位 ms | 首次回调最长 ms | 时钟 Hz | 条目位置变化 次/秒 | 最大起步位移 pt | 回调间隔 P95 ms | 最长回调间隔 ms |')
    print('|---|---:|---:|---:|---:|---:|---:|---:|---:|')
    for key, label in LABELS.items():
        d = data[key]
        first = d['first']
        intervals = sorted(d['arrival'])
        p95 = intervals[math.ceil(0.95 * len(intervals))-1]
        motion = f"{1000/mean(d['motion']):.1f}" if d['motion'] else '—'
        step = f"{max(d['step']):.2f}" if d['step'] else '—'
        print(f'| {label} | {len(first)} | {median(first):.2f} | {max(first):.2f} | '
              f"{1000/mean(d['clock']):.1f} | {motion} | {step} | {p95:.2f} | {max(intervals):.2f} |")
    print()
    drift = max(max(s['drift']) for s in data.values())
    reverse = max(max(data[k]['reverse']) for k in MOVING)
    print(f'共 {sum(len(s["first"]) for s in data.values())} 次操作。菜单顶边最大偏移 {drift:.2f} pt，'
          f'四种展开项在单次操作中最大的累计反向位移为 {reverse:.2f} pt。')
    detached = [n for s in data.values() for n in s.get('detached', [])]
    if detached:
        print(f'完成 {len(detached)} 次图层连接检查，发现 {sum(detached)} 个脱离窗口的采样点。')
        if any(detached):
            print('表中保留了原始读数，脱离窗口时的坐标无法用于判断画面位置。')


    screen = data['fullscreen']
    if screen['inset']:
        print(f'\n全屏切换期间，窗口顶部安全区的最大变化为 {max(screen["inset"]):.2f} pt。')
        print('\n| 展示图层 | 有位移的次数 | 位置更新 次/秒 | 首次位移时间中位数 ms | 最大单步 pt | 最大累计反向位移 pt |')
        print('|---|---:|---:|---:|---:|---:|')
        for name, label in [('title', '标题顶边'), ('cards', '卡片区域高度')]:
            starts = screen[name+'Start']
            if starts:
                times = screen[name+'Intervals']
                speed = f'{1000/mean(times):.1f}' if times else '—'
                print(f'| {label} | {len(starts)} | {speed} | {median(starts):.2f} | '
                      f"{max(screen[name+'Step']):.3f} | {max(screen[name+'Reverse']):.3f} |")
            else:
                print(f'| {label} | 0 | — | — | — | — |')


def photo_table(path):
    lines = Path(path).read_text(errors='replace').splitlines()
    routes = [line for line in lines if line.startswith('TatataScreenRoute ')]
    if lines.count('TatataSequence restored') != 1 or routes != [
            f'TatataScreenRoute {i} home flight' for i in range(1, 4)]:
        raise ValueError('Three completed photo round trips and restored settings required')
    traces = [line.split() for line in lines if line.startswith('TatataPhoto ')]
    if [cols[1] for cols in traces] != ['enter', 'return'] * 3:
        raise ValueError('Expected three pairs of photo traces')
    print('| 轮次 | 方向 | 采样点 | 首次回调 ms | 后续间隔 P95 ms | 最长间隔 ms | 照片位置变化 次/秒 |')
    print('|---:|---|---:|---:|---:|---:|---:|')
    for i, (_, direction, result, *values) in enumerate(traces):
        if result != 'complete' or len(values) < 3:
            raise ValueError('Incomplete flight')
        samples = [tuple(map(float, s.split(':'))) for s in values]
        t, y, w = zip(*samples)
        intervals = sorted(gaps(t))
        if intervals[0] <= 0 or not all(math.isfinite(x) for row in samples for x in row):
            raise ValueError('Invalid photo timestamps or coordinates')
        moving = [t[j] for j in range(1, len(t))
                  if abs(y[j]-y[j-1]) > 0.005 or abs(w[j]-w[j-1]) > 0.005]
        if len(moving) < 2:
            raise ValueError('No photo motion detected')
        name = '进入' if direction == 'enter' else '返回'
        p95 = intervals[math.ceil(0.95 * len(intervals))-1]
        print(f'| {i//2+1} | {name} | {len(t)} | {t[0]:.2f} | {p95:.2f} | '
              f'{intervals[-1]:.2f} | {1000/mean(gaps(moving)):.1f} |')


if __name__ == '__main__':
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    if sys.argv[1] == '--route':
        if len(sys.argv) != 3:
            raise SystemExit(__doc__)
        photo_table(sys.argv[2])
    else:
        table(collect(sys.argv[1:]))
