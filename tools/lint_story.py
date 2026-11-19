#!/usr/bin/env python3
"""Story DSL linter for ハルソラ・スパイク. Usage: lint_story.py FILE [FILE...]"""
import re
import sys

SPEAKERS = {"narr", "you", "tsubasa", "hinata", "kotone", "rei", "maya", "aoi", "chihaya", "akari", "suzu",
            "sumire", "principal", "announcer", "all", "unknown"}
CHARS = {"tsubasa", "hinata", "kotone", "rei", "maya", "aoi", "chihaya", "akari", "suzu", "sumire"}
EXPRS = {"normal", "smile", "worried", "determined"}
BGS = {"school_gate", "classroom", "clubroom", "gym_day", "gym_evening", "rooftop", "riverbank", "arena", "camp",
       "festival", "shrine", "office", "black"}
CGS = {"cg_huddle", "cg_fireworks", "cg_victory", "cg_defeat", "cg_graduation"}
STATS = {"ATK", "REC", "SRV", "BLK", "SET", "MEN"}
POS = {"left", "center", "right"}
AUTO_FLAGS = {"ih_pref_won", "ih_nat_entered", "ih_champion", "haru_pref_won", "haru_nat_entered", "haru_final",
              "haru_champion"}

LINE_DIALOGUE = re.compile(r"^([a-z_]+)(?:\((\w+)\))?:\s*(.+)$")
RE_LABEL = re.compile(r"^:([A-Z0-9_]+)$")
RE_COND = [
    re.compile(r"^bond ([a-z]+)>=(\d+)$"),
    re.compile(r"^team>=(\d+)$"),
    re.compile(r"^stat ([a-z]+) ([A-Z]+)>=(\d+)$"),
    re.compile(r"^!?flag ([a-z0-9_]+)$"),
]


class Linter:
    def __init__(self, path):
        self.path = path
        self.errors = []
        self.warns = []

    def err(self, n, msg):
        self.errors.append(f"{self.path}:{n}: ERROR {msg}")

    def warn(self, n, msg):
        self.warns.append(f"{self.path}:{n}: warn {msg}")

    def check_effect(self, n, cmd, labels_used):
        cmd = cmd.strip()
        if not cmd:
            return
        p = cmd.split()
        k = p[0]
        if k == "goto":
            if len(p) != 2:
                self.err(n, f"goto syntax: {cmd}")
            else:
                labels_used.append((n, p[1]))
        elif k == "bond":
            if len(p) != 3 or p[1] not in CHARS or not re.fullmatch(r"[+-]\d+", p[2]):
                self.err(n, f"bond syntax: {cmd}")
            elif int(p[2]) > 10:
                self.warn(n, f"large bond gain: {cmd}")
        elif k == "stat":
            if len(p) != 4 or p[1] not in CHARS or p[2] not in STATS or not re.fullmatch(r"[+-]\d+", p[3]):
                self.err(n, f"stat syntax: {cmd}")
            elif abs(int(p[3])) > 6:
                self.warn(n, f"large stat change: {cmd}")
        elif k == "team":
            if len(p) != 2 or not re.fullmatch(r"[+-]\d+", p[1]):
                self.err(n, f"team syntax: {cmd}")
        elif k == "scout":
            if len(p) != 2 or not re.fullmatch(r"[+-]\d+", p[1]):
                self.err(n, f"scout syntax: {cmd}")
        elif k == "fatigue":
            if len(p) != 3 or p[1] not in CHARS or not re.fullmatch(r"[+-]\d+", p[2]):
                self.err(n, f"fatigue syntax: {cmd}")
        elif k == "flag":
            if len(p) != 2 or not re.fullmatch(r"[a-z0-9_]+", p[1]):
                self.err(n, f"flag syntax: {cmd}")
        else:
            self.err(n, f"unknown effect command: {cmd}")

    def lint(self):
        with open(self.path, encoding="utf-8") as f:
            lines = f.read().split("\n")
        events = {}
        cur = None
        labels = {}
        used = []
        shown = set()
        for i, raw in enumerate(lines, 1):
            line = raw.strip()
            if not line or line.startswith("#"):
                continue
            if line.startswith("@event"):
                if cur is not None:
                    self.finish(cur, labels, used)
                parts = line.split()
                if len(parts) != 2 or not re.fullmatch(r"[a-z0-9_]+", parts[1]):
                    self.err(i, f"bad @event line: {line}")
                    cur = "?"
                else:
                    cur = parts[1]
                    if cur in events:
                        self.err(i, f"duplicate event id {cur}")
                    events[cur] = i
                labels, used, shown = {}, [], set()
                continue
            if cur is None:
                self.err(i, "content before first @event")
                continue
            if re.search(r"[\U0001F000-\U0001FFFF\u2600-\u27BF]", line):
                self.err(i, "emoji not allowed")
            m = RE_LABEL.match(line)
            if m:
                if m.group(1) in labels:
                    self.err(i, f"duplicate label {m.group(1)}")
                labels[m.group(1)] = i
                continue
            if line == "choice":
                continue
            if line.startswith(">"):
                body = line[1:].strip()
                if "=>" not in body:
                    self.err(i, "choice needs '=>'")
                    continue
                label, eff = body.split("=>", 1)
                if not label.strip():
                    self.err(i, "empty choice text")
                if len(label.strip()) > 40:
                    self.warn(i, f"long choice text ({len(label.strip())} chars)")
                for e in eff.split(";"):
                    self.check_effect(i, e, used)
                continue
            m = LINE_DIALOGUE.match(line)
            if m and (m.group(1) in SPEAKERS or m.group(1) == "title"):
                who, ex, text = m.group(1), m.group(2), m.group(3)
                if who == "title":
                    continue
                if ex and ex not in EXPRS:
                    self.err(i, f"bad expression {ex}")
                if ex and who not in CHARS:
                    self.err(i, f"expression on non-character speaker {who}")
                if who in ("sumire",) and ex and ex not in ("normal", "determined"):
                    self.err(i, "sumire only has normal/determined")
                if "=>" in text or "|" in text:
                    self.err(i, "text contains reserved token")
                if len(text) > 60:
                    self.warn(i, f"long line ({len(text)} chars)")
                continue
            p = line.split()
            k = p[0]
            if k == "bg":
                if len(p) != 2 or p[1] not in BGS:
                    self.err(i, f"bad bg: {line}")
            elif k == "cg":
                if len(p) != 2 or p[1] not in CGS:
                    self.err(i, f"bad cg: {line}")
            elif k == "cgoff" or k == "hideall" or k == "shake" or k == "flash" or k == "end":
                if len(p) != 1:
                    self.err(i, f"{k} takes no arguments")
            elif k == "show":
                if len(p) not in (3, 4) or p[1] not in CHARS or p[2] not in EXPRS or (len(p) == 4 and p[3] not in POS):
                    self.err(i, f"bad show: {line}")
                else:
                    shown.add(p[1])
                    if len(shown) > 3:
                        self.warn(i, "more than 3 characters shown in this event (ok if some hidden)")
            elif k == "expr":
                if len(p) != 3 or p[1] not in CHARS or p[2] not in EXPRS:
                    self.err(i, f"bad expr: {line}")
            elif k == "hide":
                if len(p) != 2 or p[1] not in CHARS:
                    self.err(i, f"bad hide: {line}")
                else:
                    shown.discard(p[1])
            elif k == "wait":
                if len(p) != 2 or not re.fullmatch(r"\d+(\.\d+)?", p[1]):
                    self.err(i, f"bad wait: {line}")
            elif k == "goto":
                self.check_effect(i, line, used)
            elif k == "if":
                m2 = re.match(r"^if (.+) goto ([A-Z0-9_]+)$", line)
                if not m2:
                    self.err(i, f"bad if: {line}")
                else:
                    cond = m2.group(1).strip()
                    if not any(r.match(cond) for r in RE_COND):
                        self.err(i, f"bad condition: {cond}")
                    used.append((i, m2.group(2)))
            elif k in ("bond", "stat", "team", "scout", "fatigue", "flag"):
                self.check_effect(i, line, used)
            else:
                self.err(i, f"unrecognized line: {line[:50]}")
        if cur is not None:
            self.finish(cur, labels, used)
        if not events:
            self.err(0, "no events found")
        return events

    def finish(self, ev, labels, used):
        for n, lab in used:
            if lab not in labels:
                self.err(n, f"[{ev}] goto/if target label '{lab}' not found")


def main():
    total_err = 0
    for path in sys.argv[1:]:
        lt = Linter(path)
        events = lt.lint()
        for w in lt.warns:
            print(w)
        for e in lt.errors:
            print(e)
        print(f"{path}: {len(events)} events, {len(lt.errors)} errors, {len(lt.warns)} warnings")
        total_err += len(lt.errors)
    sys.exit(1 if total_err else 0)


if __name__ == "__main__":
    main()
