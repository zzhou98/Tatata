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


def check(path, *, during_turn=False, editor_only=False):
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
    if editor_only:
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
            raise ValueError("input preparation overlapped browsing or the turn")
        if any(row[0] == "CardInputStage" and row[1] != "editor" for row in lines):
            raise ValueError("input preparation ran outside the editor")
        if any(row[0] == "CardKeyboardWillShow" and int(row[-1]) > 0
               for row in lines[:note]):
            raise ValueError("keyboard visible before the first focus request")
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
    parser.add_argument("logs", nargs="+", type=Path)
    args = parser.parse_args()
    paths = args.logs
    if len(set(path.resolve() for path in paths)) != len(paths):
        parser.error("Pass each app launch only once")
    values = []
    for path in paths:
        try:
            values.append(check(path, during_turn=args.during_turn, editor_only=args.editor_only))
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
