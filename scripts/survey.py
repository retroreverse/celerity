#!/usr/bin/env python3
"""Per-unit survey: size, routines, init, strings, and which units call into it."""
import re, struct, sys, tomllib, collections
from pathlib import Path
ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, "<workspace>/profiles/turbo-pascal/tools")
import tpimage, tpmap
cfg = tomllib.load(open(ROOT / "exhume.toml", "rb"))
exe = (ROOT / cfg["binary"]["exe"]).read_bytes(); ovr = (ROOT / cfg["binary"]["ovr"]).read_bytes()
mz = tpimage.MZImage.parse(exe); ovls, _ = tpimage.parse_fbov(exe, ovr); obi = {o.index: o for o in ovls}
units = tpmap.load_units(str(ROOT / "re/units.toml")); syms = tpmap.load_symbols(str(ROOT / "re/symbols.toml"))
seg2u = {u.segment: u.id for u in units}
nsym = collections.Counter(s.unit for s in syms)
code = {}; rel = {}
for u in units:
    if u.kind == "overlay":
        o = obi[u.overlay_index]; code[u.id] = o.code; rel[u.id] = set(o.fixups)
    else:
        b = u.segment * 16; code[u.id] = mz.image[b:b + u.size]
        rel[u.id] = {r - b for r in mz.relocs if b <= r < b + u.size}
callers = collections.defaultdict(set); callees = collections.defaultdict(set)
for u in units:
    c = code[u.id]
    for i in range(len(c) - 4):
        if c[i] == 0x9A and (i + 3) in rel[u.id]:
            seg = struct.unpack_from("<H", c, i + 3)[0]
            if seg in seg2u and seg2u[seg] != u.id:
                callers[seg2u[seg]].add(u.id); callees[u.id].add(seg2u[seg])
only = sys.argv[1:]
for u in sorted(units, key=lambda u: len(code[u.id])):
    if only and u.id not in only: continue
    if u.kind == "rtl": continue
    strs = [m.group(1).decode("latin-1") for m in re.finditer(rb"[\x01-\xff]([\x20-\x7e]{4,})", code[u.id])]
    print(f"{u.id:8s} {u.kind[:3]} {len(code[u.id]):6d}B r={nsym[u.id]:3d} "
          f"callers={','.join(sorted(callers[u.id]))[:60]} | calls={','.join(sorted(callees[u.id] - {'SYSTEM'}))[:70]}")
    if strs: print("        ", "; ".join(strs)[:300])
