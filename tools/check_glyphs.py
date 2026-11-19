#!/usr/bin/env python3
"""ゲーム内で使う文字が、同梱の日本語フォントに含まれているか検査する。"""
import glob
import json
import re
import sys

from fontTools.ttLib import TTFont

font = TTFont("assets/fonts/NotoSansJP-VF.subset.woff2")
cmap = set(font.getBestCmap().keys())
latin = TTFont("assets/template/fonts/Figtree-VF.subset.woff2")
cmap |= set(latin.getBestCmap().keys())

texts = []
story = json.load(open("config/story.json", encoding="utf-8"))
texts.append(json.dumps(story, ensure_ascii=False))
for path in glob.glob("scripts/**/*.gd", recursive=True) + glob.glob("autoload/*.gd"):
    src = open(path, encoding="utf-8").read()
    # コメント行は除外
    src = "\n".join(l for l in src.split("\n") if not l.strip().startswith("#"))
    texts.append(src)
for path in glob.glob("localization/*.json"):
    texts.append(open(path, encoding="utf-8").read())

used = {}
for t in texts:
    for ch in t:
        if ord(ch) > 0x7F:
            used[ch] = used.get(ch, 0) + 1
missing = {c: n for c, n in used.items() if ord(c) not in cmap and not c.isspace()}
if missing:
    print("MISSING GLYPHS:", len(missing))
    for c, n in sorted(missing.items(), key=lambda x: -x[1]):
        print(repr(c), hex(ord(c)), n)
    sys.exit(1)
print("OK: all", len(used), "non-ASCII characters are covered")
