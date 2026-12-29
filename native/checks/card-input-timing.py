"""Verify phone or tablet flower-card replays, one app launch per log.

Run a single device and build at a time. Use TATATA_MENU_SEQUENCE=1,
TATATA_MENU_LOG=1 and TATATA_PAGE_SEQUENCE=1. Pass early-input logs separately.
"""
import argparse
from pathlib import Path
from statistics import median
import sys


def session(lines, field):
    # iPad may send willShow before FocusState changes. Accept either focus
    # flag, but require a visible frame and the matching didShow timestamp.
    events = [row for row in lines if row[0] in ("KeyboardRequested", "KeyboardShown")]
    if [row[0] for row in events] != ["KeyboardRequested", "KeyboardShown"]:
        raise ValueError(f"{field} lacks one ordered keyboard request and display pair")
    request, shown = events
    frames = [row for row in lines[:lines.index(request)] if row[0] == "CardKeyboardWillShow"]
    if not frames or int(frames[-1][-1]) <= 0:
        raise ValueError(f"{field} has no visible keyboard frame")
    start, end = int(request[-1]), int(shown[-1])
    if not 0 <= start <= end:
        raise ValueError(f"{field} has inconsistent keyboard times")
    return start, end


def check(path, *, during_turn=False, editor_only=False, stages=False):
    lines = [line.split() for line in path.read_text(errors="replace").splitlines() if line.strip()]

    def once(*prefix):
        hits = [i for i, row in enumerate(lines) if row[:len(prefix)] == list(prefix)]
        if len(hits) != 1:
            raise ValueError(f"expected one {' '.join(prefix)} marker, found {len(hits)}")
        return hits[0]

    if any(row[0] == "OpeningKeyboard" and int(row[-1]) > 0 for row in lines):
        raise ValueError("the opening mark presented a software keyboard")
    if sum(row[0] == "CardInputReady" for row in lines) > 1:
        raise ValueError("input preparation ran more than once")
    if editor_only or stages:
        # A first tap or an expired deadline can suppress part or all of
        # the warm-up. Check the boundaries independently of its duration.
        visit = once("PageSample", "cardVisit")
        window = once("CardInputWindow")
        turn = once("CardIntroTurn")
        note = once("CardNoteFocus")
        if not visit < window < turn < note:
            raise ValueError("invalid editor, turn or focus order")
        if any(row[0] in ("DetailWritingBegin", "DetailWritingMS", "LaunchWritingSupport")
               for row in lines):
            raise ValueError("Writing Tools were queried outside the editor")
        markers = ("CardWritingBegin", "CardWritingMS", "CardInputStage",
                   "CardInputParts", "CardInputReady")
        observed = [i for i, row in enumerate(lines) if row[0] in markers]
        labels = [lines[i][0] for i in observed]
        if labels not in ([], list(markers[:2]), list(markers[2:]), list(markers)):
            raise ValueError("duplicate or incomplete input preparation")
        if any(not window < i < turn for i in observed):
            raise ValueError("input preparation outside the initial editor window")
        if any(row[0] == "CardInputStage" and row[1] != "editor" for row in lines):
            raise ValueError("input preparation ran outside the editor")
        if any(row[0] == "CardKeyboardWillShow" and int(row[-1]) > 0
               for row in lines[:note]):
            raise ValueError("keyboard visible before the first focus request")
        if stages:
            # 191 records the start and end of layout, before the await.
            # A skip after layout must never be followed by a connection.
            start = float(lines[window][1])
            names = ("CardInputLayout", "CardInputConnect", "CardInputSkip")
            steps = [i for i, row in enumerate(lines) if row[0] in names]
            order = [lines[i][0] for i in steps]
            if any(not window < i < turn for i in steps):
                raise ValueError("input stages outside the editor")
            versions = [int(row[2]) for row in lines if row[0] == "TatataAboutVersion"]
            if versions and versions[0] >= 194:
                if ("CardInputConnect" in order or any(
                    row[0] in ("CardInputReady", "CardInputStage", "CardInputParts", "CardEmptyField")
                    for row in lines
                )):
                    raise ValueError("iPad must wait for actual input before connecting")
                if order == ["CardInputLayout", "CardInputSkip"]:
                    began, ended = map(float, lines[steps[0]][1:])
                    skip = lines[steps[1]]
                    if (len(skip) != 3 or skip[1] != "userFocus"
                            or not start <= began <= ended <= float(skip[2]) <= float(lines[turn][1])):
                        raise ValueError("invalid tablet layout-only preparation")
                elif order == ["CardInputSkip"]:
                    skip = lines[steps[0]]
                    if (len(skip) != 3 or skip[1] not in ("window", "measured")
                            or not start <= float(skip[2]) <= float(lines[turn][1])):
                        raise ValueError("invalid tablet preparation skip")
                else:
                    raise ValueError("expected layout only or an idle check skip")
                if versions[0] >= 235:
                    controls = once("CardControlsBegin")
                    shown = float(lines[controls][1])
                    if not window < controls < turn or not start <= shown <= float(lines[turn][1]):
                        raise ValueError("invalid tablet controls timeline")
                if versions[0] >= 236 and (labels or any(
                    row[0] in ("CardIntroArmed", "CardIntroAdopted") for row in lines
                )):
                    armed = once("CardIntroArmed")
                    adopted = once("CardIntroAdopted")
                    if not (controls < armed < turn < adopted < note
                            and len(lines[armed]) == 3 and len(lines[adopted]) == 4):
                        raise ValueError("invalid tablet turn sequence")
                    queued, target = map(float, lines[armed][1:])
                    resumed, reused, position = map(float, lines[adopted][1:])
                    if not (shown <= queued < target - 0.089 and target == reused
                            and float(lines[turn][1]) <= resumed <= float(lines[note][1])
                            and 0 <= position <= 1):
                        raise ValueError("lost or invalid tablet turn deadline")
                    if labels and not (armed < observed[0] and
                                       queued <= float(lines[observed[0]][1]) < target - 0.049):
                        raise ValueError("writing check without a queued turn")
                    if versions[0] >= 237 and labels:
                        query = float(lines[observed[0]][1])
                        reserve = 0.224 if versions[0] >= 238 else 0.149
                        if query - queued < 0.074 or target - query < reserve:
                            raise ValueError("writing check too close to queued turn")
                    if during_turn and not 0 <= float(lines[note][1]) - target < 0.86:
                        raise ValueError("focus outside the scheduled turn")
                if versions[0] >= 195:
                    skipped = [i for i, row in enumerate(lines) if row[0] == "CardSupportSkipped"]
                    if skipped:
                        if (len(skipped) != 1 or labels or "CardInputLayout" not in order
                                or not steps[-1] < skipped[0] < turn):
                            raise ValueError("invalid writing check skip")
                    if labels:
                        if ("CardInputLayout" not in order or labels != list(markers[:2])
                                or not steps[-1] < observed[0] < observed[1] < turn):
                            raise ValueError("writing check requires completed, idle layout")
                        began = float(lines[observed[0]][1])
                        finished = lines[observed[1]]
                        if versions[0] >= 235:
                            if not controls < observed[0] or began - shown < 0.279:
                                raise ValueError("writing check during the controls fade")
                            if versions[0] >= 238:
                                earliest, latest = 0.354, 0.486
                            else:
                                earliest, latest = (0.484, 0.561) if versions[0] >= 237 else (0.607, 0.651)
                        else:
                            earliest, latest = 0.175, 0.236
                        if (len(finished) != 3 or not earliest <= began - start <= latest
                                or began - ended < 0.023 or began < float(skip[2])
                                or not began <= float(finished[1]) <= float(lines[turn][1])
                                or abs((float(finished[1]) - began) * 1000 - int(finished[2])) > 0.51):
                            raise ValueError("writing check outside the idle interval")
            if versions and versions[0] >= 193:
                if versions[0] < 195 and any(row[0] in ("CardWritingBegin", "CardWritingMS") for row in lines):
                    raise ValueError("unexpected proactive Writing Tools query")
                empty = [i for i, row in enumerate(lines) if row[0] == "CardEmptyField"]
                if "CardInputConnect" in order:
                    if (len(empty) != 1 or lines[empty[0]][1:] != ["false"]
                            or not once("CardInputConnect") < empty[0] < once("CardInputStage")):
                        raise ValueError("missing or nonempty input preparation field")
                elif empty:
                    raise ValueError("unexpected input field after skip")
            if order in (["CardInputSkip"], ["CardInputLayout", "CardInputSkip"]):
                if "CardInputReady" in labels or len(lines[steps[-1]]) < 3:
                    raise ValueError("invalid input skip")
            elif order == ["CardInputLayout", "CardInputConnect"]:
                layout, connection = steps
                ready = once("CardInputStage")
                if not layout < connection < ready:
                    raise ValueError("input stages out of order")
                began, ended = map(float, lines[layout][1:])
                attached = float(lines[connection][1])
                finished = float(lines[ready][2])
                if not start <= began <= ended <= attached <= finished < float(lines[turn][1]):
                    raise ValueError("invalid input timestamps")
                if attached - ended < 0.019 or attached - start > 0.581:
                    raise ValueError("missing layout break or late keyboard preparation")
                # Build 192 keeps the empty session out of the card controls'
                # first layout. Older replays remain comparable.
                if versions and versions[0] >= 192 and attached - start < 0.457:
                    raise ValueError("input connected before the controls settled")
                if "CardWritingMS" in labels:
                    query = once("CardWritingBegin")
                    elapsed = float(lines[query][1]) - start
                    if not query < once("CardWritingMS") < layout or not 0 <= elapsed <= 0.231:
                        raise ValueError("writing query outside the first preparation window")
            else:
                raise ValueError("expected one complete input preparation or an explicit skip")
    if during_turn:
        start = once("CardIntroTurn")
        turn = once("TabletPaperTurn")
        note_focus = once("CardNoteFocus")
        elapsed = float(lines[note_focus][1]) - float(lines[start][1])
        if not (start < turn < note_focus and lines[turn][1:] == ["0.0", "1.0", "2"]
                and 0 <= elapsed < 0.86):
            raise ValueError("note focus did not interrupt the initial iPad paper turn")
        if any(row[0] == "CardKeyboardWillShow" and int(row[-1]) > 0
               for row in lines[:note_focus]):
            raise ValueError("the keyboard appeared before note focus")
    card = once("PageSample", "card")
    focus = once("PageSample", "keyboard")
    rapid = once("PageRapid", "true", "true", "true")
    resign = once("PageSample", "resign")
    recipient = once("PageRecipient", "true", "true", "true")
    complete = once("PageComplete", "true", "true")
    restored = once("TatataSequence", "restored")
    if not card < focus < rapid < resign < recipient < complete < restored:
        raise ValueError("unexpected card replay order")
    if any(row[0] in ("KeyboardRequested", "KeyboardShown")
           for section in (lines[:card], lines[focus:resign], lines[recipient:]) for row in section):
        raise ValueError("keyboard event outside the two focus intervals")
    # A local preparation must not have presented an extra software
    # keyboard. The replay starts real focus after the last flip/language.
    last = max(i for i in range(card, focus) if lines[i][0] == "PageSample")
    if any(row[0] == "CardKeyboardWillShow" and int(row[-1]) > 0 for row in lines[:last]):
        raise ValueError("the keyboard appeared before real focus")
    note = session(lines[last:focus], "note")
    name = session(lines[resign:recipient], "recipient")
    sample = lines[focus]
    gaps = [int(value) for value in sample[-1].split(",")]
    if len(gaps) != int(sample[2]) or min(gaps) < 0 or note[1] > int(sample[3]) + 1:
        raise ValueError("invalid focus samples")
    return (*note, max(gaps), *name)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--during-turn", action="store_true",
                        help="Require note focus during the initial iPad paper turn (build 187+)")
    parser.add_argument("--editor-only", action="store_true",
                        help="Check that iPad preparation stays inside the editor before the turn (190+)")
    parser.add_argument("--stages", action="store_true",
                        help="Also check iPad layout, connection and skipped sessions (191+)")
    parser.add_argument("logs", nargs="+", type=Path)
    args = parser.parse_args()
    paths = args.logs
    if len(set(path.resolve() for path in paths)) != len(paths):
        parser.error("Pass each app launch only once")
    values = []
    for path in paths:
        try:
            values.append(check(path, during_turn=args.during_turn, editor_only=args.editor_only,
                                stages=args.stages))
        except (ValueError, OSError, IndexError) as error:
            print(f"{path.name} – {error}", file=sys.stderr)
    if len(values) != len(paths):
        return 1
    print("Log\tNote will show\tNote shown\tFocus max gap\tRecipient will show\tRecipient shown (ms)")
    for path, row in zip(paths, values):
        print(path.name, *row, sep="\t")
    print("Median", *map(median, zip(*values)), sep="\t")
    return 0


if __name__ == "__main__":
    sys.exit(main())
