#!/usr/bin/env python3
"""Side-by-side disassembly of the original vs the last Pass A candidate for a routine.

  python3 scripts/candiff.py UNIT ROUTINE [--pre]     (run match.py UNIT first)

--pre also shows the pre-entry region (pool + nested routines) back to the previous symbol.
"""
from __future__ import annotations

import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, "<workspace>/profiles/turbo-pascal/tools")
import tomllib  # noqa: E402

import tpimage  # noqa: E402
import tpmap    # noqa: E402


def dis(code: bytes, start: int, end: int) -> list[str]:
    with tempfile.NamedTemporaryFile(suffix=".bin") as tf:
        tf.write(code[start:end])
        tf.flush()
        out = subprocess.run(["objdump", "-D", "-b", "binary", "-m", "i8086", "-M", "intel",
                              f"--adjust-vma={start:#x}", tf.name], capture_output=True, text=True).stdout
    lines = []
    for ln in out.splitlines():
        if ":\t" in ln and ln.strip()[0] in "0123456789abcdef":
            a, rest = ln.split(":\t", 1)
            parts = rest.split("\t")
            lines.append(f"{int(a, 16) - start:+05X} {parts[0].strip():<20s} {' '.join(parts[1:]).strip()}")
    return lines


def main() -> None:
    unit, name = sys.argv[1].upper(), sys.argv[2]
    pre = "--pre" in sys.argv
    cfg = tomllib.load(open(ROOT / "exhume.toml", "rb"))
    exe = (ROOT / cfg["binary"]["exe"]).read_bytes()
    ovr = (ROOT / cfg["binary"]["ovr"]).read_bytes()
    units = {u.id: u for u in tpmap.load_units(str(ROOT / "re/units.toml"))}
    syms = sorted((s for s in tpmap.load_symbols(str(ROOT / "re/symbols.toml")) if s.unit == unit and not s.nested_in),
                  key=lambda s: s.offset)
    u = units[unit]
    mz = tpimage.MZImage.parse(exe)
    if u.kind == "overlay":
        ocode = next(o for o in tpimage.parse_fbov(exe, ovr)[0] if o.index == u.overlay_index).code
    else:
        ocode = mz.image[u.segment * 16:u.segment * 16 + u.size]
    k = next(i for i, s in enumerate(syms) if s.name.upper() == name.upper())
    o_start = syms[k].offset
    o_end = syms[k + 1].offset if k + 1 < len(syms) else len(ocode.rstrip(b"\0"))
    o_pre = syms[k - 1].offset if (pre and k > 0) else o_start

    d = ROOT / "build/tp/match" / unit / "pass_a"
    stem = "MATCHDRV" if u.kind != "program" else unit
    cexe = (d / f"{stem}.EXE").read_bytes()
    mf = tpmap.MapFile.parse((d / f"{stem}.MAP").read_text(encoding="latin-1"))
    if u.kind == "overlay":
        covr = (d / f"{stem}.OVR").read_bytes()
        seg = mf.segment_by_name(unit, "CODE")
        ov = next(o for o in tpimage.parse_fbov(cexe, covr)[0] if o.stub_segment == seg.para)
        ccode = ov.code
        stub = {e.stub_offset: e.code_offset for e in ov.entries}
        pubs = {p.name.upper(): stub.get(p.off, p.off) for p in mf.publics_in_segment(seg.para)}
    else:
        cmz = tpimage.MZImage.parse(cexe)
        seg = mf.segment_by_name(unit, "CODE")
        ccode = cmz.image[seg.start:seg.start + seg.length]
        pubs = {p.name.upper(): p.off for p in mf.publics_in_segment(seg.para)}
    c_start = pubs[name.upper()]
    later = sorted(v for v in pubs.values() if v > c_start)
    c_end = later[0] if later else len(ccode.rstrip(b"\0"))
    earlier = sorted(v for v in pubs.values() if v < c_start)
    c_pre = earlier[-1] if (pre and earlier) else c_start

    print(f"orig {o_pre:04X}/{o_start:04X}..{o_end:04X}   cand {c_pre:04X}/{c_start:04X}..{c_end:04X}")
    a = dis(ocode, o_pre, o_end)
    b = dis(ccode, c_pre, c_end)
    import difflib
    import re
    def _n(x):
        x = re.sub(r"(ds:|\+)0x[0-9a-f]{2,}", r"\1N", x[27:])
        x = re.sub(r"call   0x[0-9a-f]+:0x[0-9a-f]+", "call   FAR", x)
        x = re.sub(r"^(call|j[a-z]+) +0x[0-9a-f]+$", r"\1 NEAR", x.strip())
        return re.sub(r"0x[0-9a-f]{3,}", "N", x)
    norm = (lambda xs: [_n(x) for x in xs]) if "--raw" not in sys.argv else (lambda xs: [x[5:] for x in xs])
    for ln in difflib.unified_diff(norm(a), norm(b), lineterm="", n=3):
        print(ln)


if __name__ == "__main__":
    main()
