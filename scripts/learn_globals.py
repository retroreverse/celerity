#!/usr/bin/env python3
"""Run match.py UNIT -v and record every `DGROUP global unresolved` pairing in re/dseg.toml.

  python3 scripts/learn_globals.py UNIT [--owner UNIT] [--dry-run]

For a diff `orig DS:4E66 vs cand SnowProne+0x0`, the global SnowProne is recorded at
DS:4E66 - 0x0.  Sizes come from the candidate Pass A .MAP (distance to the next public).
Conflicts (same name at a different offset, or offset already named) are reported, not written.
"""
from __future__ import annotations

import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, "<workspace>/profiles/turbo-pascal/tools")
import tpmap  # noqa: E402

RX = re.compile(r"DGROUP global unresolved at \+[0-9A-F]+: orig DS:([0-9A-F]{4}) vs cand ([A-Za-z_][\w.]*)\+0x([0-9a-f]+)")
RX3 = re.compile(r"fixed memory displacement mismatch at \+[0-9A-F]+: orig=0x([0-9a-f]{4}) vs cand=0x([0-9a-f]{4})")
RX2 = re.compile(r"DGROUP global mismatch at \+[0-9A-F]+: orig DS:([0-9A-F]{4}) vs cand ([A-Za-z_][\w.]*)\+0x([0-9a-f]+)")


def main() -> None:
    unit = sys.argv[1].upper()
    owner = unit
    if "--owner" in sys.argv:
        owner = sys.argv[sys.argv.index("--owner") + 1].upper()
    dry = "--dry-run" in sys.argv
    env = dict(os.environ, EXHUME_CONFIG=str(ROOT / "exhume.toml"))
    out = subprocess.run([sys.executable, "<workspace>/tools/match.py", unit, "-v"],
                         capture_output=True, text=True, env=env).stdout
    found: dict[str, int] = {}
    for m in RX.finditer(out):
        off = int(m.group(1), 16) - int(m.group(3), 16)
        nm = m.group(2).split(".")[-1]
        if nm in found and found[nm] != off:
            print(f"conflict: {nm} at {found[nm]:04X} and {off:04X}")
        found.setdefault(nm, off)
    mp0 = next((p for p in (ROOT / "build/tp/match" / unit / "pass_a").glob("*.MAP")), None)
    if mp0:
        mf0 = tpmap.MapFile.parse(mp0.read_text(encoding="latin-1"))
        for m in RX3.finditer(out):
            o, c = int(m.group(1), 16), int(m.group(2), 16)
            pub, delta = mf0.resolve_data(c)
            if pub is not None:
                nm = pub.name.split(".")[-1]
                if nm in found and found[nm] != o - delta:
                    print(f"conflict: {nm} at {found[nm]:04X} and {o - delta:04X}")
                found.setdefault(nm, o - delta)
    for nm in [k for k in found if k.startswith("__")]:
        del found[nm]
    for m in RX2.finditer(out):
        print("MISMATCH (existing entry disagrees):", m.group(0))
    # sizes from Pass A map
    sizes: dict[str, int] = {}
    mp = next((p for p in (ROOT / "build/tp/match" / unit / "pass_a").glob("*.MAP")), None)
    if mp:
        mf = tpmap.MapFile.parse(mp.read_text(encoding="latin-1"))
        dseg = mf.data_segment()
        pubs = sorted((p for p in mf.publics if dseg and p.seg == dseg.para), key=lambda p: p.off) if dseg else []
        for k, p in enumerate(pubs):
            if k + 1 < len(pubs):
                sizes[p.name] = pubs[k + 1].off - p.off
    dpath = str(ROOT / "re/dseg.toml")
    entries = tpmap.load_dseg(dpath)
    by_name = {g.name.upper(): g for g in entries}
    by_off = {g.offset: g for g in entries}
    added = 0
    for nm, off in sorted(found.items(), key=lambda kv: kv[1]):
        if nm.upper() in by_name:
            if by_name[nm.upper()].offset != off:
                print(f"skip {nm}: already at {by_name[nm.upper()].offset:04X}, diff says {off:04X}")
            continue
        if off in by_off:
            print(f"skip {nm} @ {off:04X}: offset already named {by_off[off].name}")
            continue
        sz = sizes.get(nm, 0)
        g = tpmap.DSegEntry(offset=off, name=nm, pascal_type="", size=sz, unit=owner)
        entries.append(g)
        by_name[nm.upper()] = g
        by_off[off] = g
        added += 1
        print(f"  {off:04X} {nm} (size {sz})")
    entries.sort(key=lambda g: g.offset)
    if not dry:
        tpmap.save_dseg(dpath, entries)
    print(f"{added} globals {'would be ' if dry else ''}added")


if __name__ == "__main__":
    main()
