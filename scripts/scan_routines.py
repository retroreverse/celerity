#!/usr/bin/env python3
"""Discover routine entry points in every Celerity unit and refresh re/symbols.toml.

The bootstrap registry only knew overlay stub entries and unit init sections.  The matcher
needs one interface-declared symbol per top-level routine (private routines are otherwise
folded into the preceding symbol's span), so this scans the code for:

  * far calls   `9A off seg` whose seg word is relocated and names a resident/program unit
                 (or an overlay stub segment -> stub entry -> code offset)
  * local far   `0E E8 rel16`  (push cs; call near) - the $F+ intra-unit call shape
  * code ptrs   `B8 off BA seg`  (mov ax,ofs; mov dx,seg) with a relocated seg word
  * overlay stub entries and the init chain (overlay init = the stub the init chain calls)

Nested routines (`55 E8` / push bp; call near) are deliberately NOT added: they cannot be
declared in an interface and are matched inside their parent's pre-entry region.

Existing symbol names / levels / signatures are preserved.  New routines get
`<unit>_fn_XXXX` names.  Overlay init entries are renamed `<unit>_init` with is_init = true.

Usage: python3 scripts/scan_routines.py [--write]
"""
from __future__ import annotations

import struct
import sys
import tomllib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, "<workspace>/profiles/turbo-pascal/tools")
import tpimage  # noqa: E402
import tpmap    # noqa: E402


def main() -> None:
    write = "--write" in sys.argv
    cfg = tomllib.load(open(ROOT / "exhume.toml", "rb"))
    exe = (ROOT / cfg["binary"]["exe"]).read_bytes()
    ovr = (ROOT / cfg["binary"]["ovr"]).read_bytes()
    mz = tpimage.MZImage.parse(exe)
    ovls, errs = tpimage.parse_fbov(exe, ovr)
    assert not errs, errs
    ovl_by_idx = {o.index: o for o in ovls}
    units = tpmap.load_units(str(ROOT / "re" / "units.toml"))
    symbols = tpmap.load_symbols(str(ROOT / "re" / "symbols.toml"))

    by_seg = {u.segment: u for u in units if u.kind != "overlay"}
    ovl_unit_by_stubseg = {u.segment: u for u in units if u.kind == "overlay"}
    relocs = set(mz.relocs)

    # code + absolute-reloc predicate per unit
    code: dict[str, bytes] = {}
    is_reloc: dict[str, set[int]] = {}
    for u in units:
        if u.kind == "overlay":
            o = ovl_by_idx[u.overlay_index]
            code[u.id] = o.code
            is_reloc[u.id] = set(o.fixups)
        else:
            base = u.segment * 16
            code[u.id] = mz.image[base:base + u.size]
            is_reloc[u.id] = {r - base for r in relocs if base <= r < base + u.size}

    entries: dict[str, set[int]] = {u.id: set() for u in units}
    nested: dict[str, set[int]] = {u.id: set() for u in units}
    stub_map: dict[str, dict[int, int]] = {}
    for u in units:
        if u.kind == "overlay":
            o = ovl_by_idx[u.overlay_index]
            stub_map[u.id] = {e.stub_offset: e.code_offset for e in o.entries}
            entries[u.id].update(e.code_offset for e in o.entries)

    def add_far(seg: int, off: int) -> None:
        if seg in by_seg:
            tu = by_seg[seg]
            if off < tu.size:
                entries[tu.id].add(off)
        elif seg in ovl_unit_by_stubseg:
            tu = ovl_unit_by_stubseg[seg]
            if off in stub_map[tu.id]:
                entries[tu.id].add(stub_map[tu.id][off])

    for u in units:
        c = code[u.id]
        rl = is_reloc[u.id]
        n = len(c)
        for i in range(n - 4):
            b = c[i]
            if b == 0x9A and (i + 3) in rl:
                off, seg = struct.unpack_from("<HH", c, i + 1)
                add_far(seg, off)
            elif b == 0x0E and c[i + 1] == 0xE8 and i + 4 <= n:
                rel = struct.unpack_from("<h", c, i + 2)[0]
                tgt = (i + 4 + rel) & 0xFFFF
                if tgt < n:
                    # static-link push right before `push cs` => nested routine call
                    if (i >= 1 and c[i - 1] == 0x55) or (i >= 3 and c[i - 3] == 0xFF and c[i - 2] == 0x76 and c[i - 1] == 0x04):
                        nested[u.id].add(tgt)
                    else:
                        entries[u.id].add(tgt)
            elif b == 0x55 and c[i + 1] == 0xE8 and i + 4 <= n:
                rel = struct.unpack_from("<h", c, i + 2)[0]
                tgt = (i + 4 + rel) & 0xFFFF
                if tgt < n:
                    nested[u.id].add(tgt)
            elif b == 0xB8 and i + 6 <= n and c[i + 3] == 0xBA and (i + 4) in rl:
                off = struct.unpack_from("<H", c, i + 1)[0]
                seg = struct.unpack_from("<H", c, i + 4)[0]
                add_far(seg, off)

    # init chain
    init_by_seg = {ic.segment: ic.offset for ic in tpimage.init_chain(mz)}

    existing = {(s.unit, s.offset): s for s in symbols}
    mt = ROOT / "matched.txt"
    frozen = set(mt.read_text().split()) if mt.exists() else set()
    out: list[tpmap.SymbolEntry] = []
    added = renamed = dropped = 0
    for u in units:
        if u.kind == "rtl" or u.id in frozen:
            # RTL and already-matched units keep their hand-curated symbol set
            out.extend(s for s in symbols if s.unit == u.id)
            continue
        offs = set(entries[u.id])
        init_off = None
        if u.kind == "overlay":
            if u.segment in init_by_seg:
                init_off = stub_map[u.id].get(init_by_seg[u.segment])
        else:
            init_off = u.init_offset
        if init_off is not None:
            offs.add(init_off)
        stub_offs = set(stub_map.get(u.id, {}).values())
        offs -= (nested[u.id] - stub_offs)
        keep = {s.offset for s in symbols if s.unit == u.id and not s.nested_in
                and not (s.offset in nested[u.id] and s.offset not in stub_offs
                         and s.level != "L2" and "_fn_" in s.name.lower())}
        dropped += len({s.offset for s in symbols if s.unit == u.id and not s.nested_in} - keep)
        offs |= keep
        stub_rev = {v: k for k, v in stub_map.get(u.id, {}).items()}
        for off in sorted(offs):
            s = existing.get((u.id, off))
            if s is None:
                s = tpmap.SymbolEntry(unit=u.id, name=f"{u.id.lower()}_fn_{off:04X}", offset=off, size=0,
                                      signature=f"procedure {u.id.lower()}_fn_{off:04X};")
                added += 1
            if u.kind == "overlay":
                s.stub_offset = stub_rev.get(off)
            if off == init_off and not s.is_init:
                s.is_init = True
                if s.name.lower().startswith(f"{u.id.lower()}_fn_"):
                    s.name = f"{u.id.lower()}_init"
                    s.signature = ""
                renamed += 1
            out.append(s)
        out.extend(s for s in symbols if s.unit == u.id and s.nested_in)

    # recompute sizes: each routine runs to the next routine entry (pools fold into the earlier one)
    by_unit: dict[str, list[tpmap.SymbolEntry]] = {}
    for s in out:
        if not s.nested_in:
            by_unit.setdefault(s.unit, []).append(s)
    for uid, lst in by_unit.items():
        lst.sort(key=lambda s: s.offset)
        if uid not in code or any(u.kind == "rtl" for u in units if u.id == uid):
            continue
        for k, s in enumerate(lst):
            if s.level == "L2":
                continue
            s.size = 0  # inferred to next symbol by the matcher

    print(f"routines: {sum(len(v) for v in by_unit.values())} (added {added}, init-marked {renamed}, nested dropped {dropped})")
    if write:
        tpmap.save_symbols(str(ROOT / "re" / "symbols.toml"), out)
        print("wrote re/symbols.toml")


if __name__ == "__main__":
    main()
