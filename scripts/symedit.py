#!/usr/bin/env python3
"""Small symbols.toml editor.
  symedit.py UNIT drop OFF [OFF...]          remove symbols at offsets (hex)
  symedit.py UNIT name OFF NAME [OFF NAME..] rename symbols at offsets
  symedit.py UNIT add OFF NAME               add a top-level symbol
  symedit.py UNIT list
"""
import sys
from pathlib import Path
ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, "<workspace>/profiles/turbo-pascal/tools")
import tpmap
p = str(ROOT / "re/symbols.toml")
syms = tpmap.load_symbols(p)
unit, cmd, *rest = sys.argv[1:]
unit = unit.upper()
if cmd == "list":
    for s in sorted((s for s in syms if s.unit == unit), key=lambda s: s.offset):
        print(f"{s.offset:04X} {s.name} {s.level}{' init' if s.is_init else ''}{' nested_in=' + s.nested_in if s.nested_in else ''}")
    sys.exit()
if cmd == "drop":
    offs = {int(x, 16) for x in rest}
    syms = [s for s in syms if not (s.unit == unit and s.offset in offs and not s.nested_in)]
elif cmd == "name":
    m = {int(rest[i], 16): rest[i + 1] for i in range(0, len(rest), 2)}
    for s in syms:
        if s.unit == unit and s.offset in m and not s.nested_in:
            s.name = m[s.offset]; s.signature = ""
elif cmd == "add":
    off = int(rest[0], 16)
    syms.append(tpmap.SymbolEntry(unit=unit, name=rest[1], offset=off, size=0))
    syms.sort(key=lambda s: (s.unit, s.offset))
tpmap.save_symbols(p, syms)
