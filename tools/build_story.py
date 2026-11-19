#!/usr/bin/env python3
"""Compile data_src/story_*.txt (Story DSL) into config/story.json."""
import glob, json, os, re, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RE_DIALOGUE = re.compile(r"^([a-z_]+)(?:\((\w+)\))?:\s*(.+)$")
RE_LABEL = re.compile(r"^:([A-Z0-9_]+)$")
def parse_effect(cmd):
    p = cmd.split()
    k = p[0]
    if k == "goto": return ["goto", p[1]]
    if k == "bond": return ["bond", p[1], int(p[2])]
    if k == "stat": return ["stat", p[1], p[2], int(p[3])]
    if k == "team": return ["team", int(p[1])]
    if k == "scout": return ["scout", int(p[1])]
    if k == "fatigue": return ["fatigue", p[1], int(p[2])]
    if k == "flag": return ["flag", p[1]]
    raise ValueError(cmd)
def parse_cond(c):
    c = c.strip()
    m = re.match(r"^bond ([a-z]+)>=(\d+)$", c)
    if m: return ["bond", m.group(1), int(m.group(2))]
    m = re.match(r"^team>=(\d+)$", c)
    if m: return ["team", int(m.group(1))]
    m = re.match(r"^stat ([a-z]+) ([A-Z]+)>=(\d+)$", c)
    if m: return ["stat", m.group(1), m.group(2), int(m.group(3))]
    m = re.match(r"^(!?)flag ([a-z0-9_]+)$", c)
    if m: return ["flag", m.group(2), m.group(1) == "!"]
    raise ValueError(c)
def compile_file(path, events):
    cur = None
    for raw in open(path, encoding="utf-8").read().split("\n"):
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("@event"):
            cur = {"ops": [], "labels": {}}
            events[line.split()[1]] = cur
            continue
        ops = cur["ops"]
        m = RE_LABEL.match(line)
        if m:
            cur["labels"][m.group(1)] = len(ops); continue
        if line == "choice":
            ops.append(["choice", []]); continue
        if line.startswith(">"):
            label, eff = line[1:].strip().split("=>", 1)
            fx, goto = [], ""
            for e in eff.split(";"):
                e = e.strip()
                if not e: continue
                pe = parse_effect(e)
                if pe[0] == "goto": goto = pe[1]
                else: fx.append(pe)
            ops[-1][1].append({"text": label.strip(), "fx": fx, "goto": goto}); continue
        m = RE_DIALOGUE.match(line)
        if m and (m.group(1) in ("narr","you","tsubasa","hinata","kotone","rei","maya","aoi","chihaya","akari","suzu","sumire","principal","announcer","all","unknown","title")):
            who, ex, text = m.group(1), m.group(2) or "", m.group(3).strip()
            if who == "title": ops.append(["title", text])
            else: ops.append(["say", who, ex, text])
            continue
        p = line.split(); k = p[0]
        if k == "bg": ops.append(["bg", p[1]])
        elif k == "cg": ops.append(["cg", p[1]])
        elif k in ("cgoff", "hideall", "shake", "flash", "end"): ops.append([k])
        elif k == "show": ops.append(["show", p[1], p[2], p[3] if len(p) > 3 else "center"])
        elif k == "expr": ops.append(["expr", p[1], p[2]])
        elif k == "hide": ops.append(["hide", p[1]])
        elif k == "wait": ops.append(["wait", float(p[1])])
        elif k == "goto": ops.append(["goto", p[1]])
        elif k == "if":
            m2 = re.match(r"^if (.+) goto ([A-Z0-9_]+)$", line)
            ops.append(["if", parse_cond(m2.group(1)), m2.group(2)])
        elif k in ("bond", "stat", "team", "scout", "fatigue", "flag"): ops.append(["fx", parse_effect(line)])
        else: raise ValueError(line)
def main():
    events = {}
    for p in sorted(glob.glob(os.path.join(ROOT, "data_src", "story_*.txt"))):
        compile_file(p, events)
    out = os.path.join(ROOT, "config", "story.json")
    with open(out, "w", encoding="utf-8") as f:
        json.dump({"version": 1, "events": events}, f, ensure_ascii=False, separators=(",", ":"))
    n = sum(len(e["ops"]) for e in events.values())
    print(f"{len(events)} events, {n} ops, {os.path.getsize(out)//1024} KB -> {out}")
if __name__ == "__main__":
    main()
