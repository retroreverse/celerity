#!/usr/bin/env python3
"""Rename a unit id across the Celerity registries (and src/ + matched.txt).

  python3 scripts/rename_unit.py OLD NEW [--kind rtl] [--dry-run]
  python3 scripts/rename_unit.py --batch FILE        # lines: OLD NEW [kind]

Updates re/units.toml (id, source, kind), re/symbols.toml (unit field and any
`<old>_` name prefix), re/dseg.toml (unit field), src/<OLD>.PAS -> src/<NEW>.PAS
(with the `unit OLD;` header and `uses` references in every other src file), and
matched.txt.  RTL units lose their `source`.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, "<workspace>/profiles/turbo-pascal/tools")
import tpmap  # noqa: E402


def rename(pairs: list[tuple[str, str, str | None]], dry: bool = False) -> None:
    units = tpmap.load_units(str(ROOT / "re/units.toml"))
    syms = tpmap.load_symbols(str(ROOT / "re/symbols.toml"))
    dseg = tpmap.load_dseg(str(ROOT / "re/dseg.toml"))
    ids = {u.id for u in units}
    for old, new, kind in pairs:
        old, new = old.upper(), new.upper()
        if len(new) > 8:
            raise SystemExit(f"{new}: not a DOS 8.3 name")
        if old not in ids:
            raise SystemExit(f"unknown unit {old}")
        if new in ids and new != old:
            raise SystemExit(f"unit {new} already exists")
        ids.discard(old)
        ids.add(new)
        for u in units:
            if u.id == old:
                u.id = new
                if kind:
                    u.kind = kind
                u.source = "" if u.kind == "rtl" else f"{new}.PAS"
        pre_old = old.lower() + "_"
        for s in syms:
            if s.unit == old:
                s.unit = new
                if s.name.lower().startswith(pre_old):
                    s.name = new.lower() + "_" + s.name[len(pre_old):]
                    if s.signature:
                        s.signature = re.sub(rf"\b{re.escape(old.lower())}_", new.lower() + "_",
                                             s.signature, flags=re.I)
            if s.nested_in and s.nested_in.lower().startswith(pre_old):
                s.nested_in = new.lower() + "_" + s.nested_in[len(pre_old):]
        for g in dseg:
            if g.unit.upper() == old:
                g.unit = new
        src = ROOT / "src"
        for p in src.glob("*.PAS"):
            t = p.read_text(encoding="latin-1")
            t2 = re.sub(rf"\b{old}\b", new, t, flags=re.I)
            t2 = re.sub(rf"\b{re.escape(pre_old)}", new.lower() + "_", t2, flags=re.I)
            if t2 != t and not dry:
                p.write_text(t2, encoding="latin-1")
        sp = src / f"{old}.PAS"
        if sp.exists() and not dry:
            sp.rename(src / f"{new}.PAS")
        mt = ROOT / "matched.txt"
        lines = mt.read_text().split()
        if old in lines and not dry:
            mt.write_text("".join((new if x == old else x) + "\n" for x in lines))
        print(f"{old} -> {new}{' (' + kind + ')' if kind else ''}")
    if not dry:
        tpmap.save_units(str(ROOT / "re/units.toml"), units)
        tpmap.save_symbols(str(ROOT / "re/symbols.toml"), syms)
        tpmap.save_dseg(str(ROOT / "re/dseg.toml"), dseg)


def main() -> None:
    a = sys.argv[1:]
    dry = "--dry-run" in a
    a = [x for x in a if x != "--dry-run"]
    if a and a[0] == "--batch":
        pairs = []
        for ln in Path(a[1]).read_text().splitlines():
            ln = ln.split("#", 1)[0].split()
            if ln:
                pairs.append((ln[0], ln[1], ln[2] if len(ln) > 2 else None))
        rename(pairs, dry)
        return
    kind = None
    if "--kind" in a:
        i = a.index("--kind")
        kind = a[i + 1]
        del a[i:i + 2]
    rename([(a[0], a[1], kind)], dry)


if __name__ == "__main__":
    main()
