#!/usr/bin/env python3
"""Compile a donor Pascal unit with TP7 and pair its routines with a Celerity unit's routines.

  python3 scripts/donor_match.py TARGET_UNIT DONOR.PAS [--dep DEP.PAS ...] [--dir DONOR_DIR]
                                 [--prefix '{$...}'] [--rename]

Every interface routine of DONOR.PAS is referenced from a throw-away driver (so the smart
linker keeps them all), the program is compiled with the project toolchain, and each target
routine is compared with each donor routine by *instruction shape* (opcode/ModRM bytes with
immediates, displacements and branch/call operands masked).  Prints the best donor match per
target routine; with --rename, writes the donor names into re/symbols.toml.

Deps are copied next to the donor (any unit the donor `uses`); --dir copies every .PAS/.OBJ/.INC
from a donor directory.  --prefix is prepended to the donor (default: Celerity's switch line).
"""
from __future__ import annotations

import argparse
import os
import re
import shutil
import sys
import tempfile
import tomllib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TP = "<workspace>/profiles/turbo-pascal/tools"
sys.path.insert(0, TP)
sys.path.insert(0, "<workspace>/tools")
import tpimage  # noqa: E402
import tpmap    # noqa: E402
import tptc     # noqa: E402
import tpx86    # noqa: E402

CEL_PREFIX = "{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}\n"


def shape(code: bytes, start: int, end: int) -> list[bytes]:
    out = []
    p = start
    while p < end:
        i = tpx86.decode_one(code, p)
        if i.length <= 0:
            break
        b = bytearray(code[p:p + i.length])
        for sp in (i.disp_span, i.imm_span, i.branch_span):
            if sp:
                for k in range(sp[0], min(sp[0] + sp[1], len(b))):
                    b[k] = 0
        if i.far_span:
            for base in i.far_span:
                for k in range(base, min(base + 2, len(b))):
                    b[k] = 0
        out.append(bytes(b))
        p += i.length
    return out


def interface_routines(text: str) -> list[str]:
    text = re.sub(r"\{.*?\}|\(\*.*?\*\)", "", text, flags=re.S)
    m = re.search(r"\binterface\b(.*?)\bimplementation\b", text, re.I | re.S)
    if not m:
        return []
    body = m.group(1)
    return re.findall(r"^\s*(?:function|procedure)\s+([A-Za-z_][A-Za-z0-9_]*)", body, re.I | re.M)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("target")
    ap.add_argument("donor")
    ap.add_argument("--dep", action="append", default=[])
    ap.add_argument("--dir")
    ap.add_argument("--prefix", default=CEL_PREFIX)
    ap.add_argument("--rename", action="store_true")
    a = ap.parse_args()

    import config
    cfg = config.load(str(ROOT / "exhume.toml"))
    s = tptc.Settings.from_config(cfg)
    tc = tptc.Toolchain(s)

    donor = Path(a.donor)
    dname = donor.stem.upper()
    tmp = Path(tempfile.mkdtemp(prefix="celdonor-"))
    try:
        extra: dict[str, str] = {}
        if a.dir:
            for f in Path(a.dir).iterdir():
                if f.is_file() and f.suffix.upper() not in (".EXE", ".COM", ".TPU", ".ZIP") and len(f.stem) <= 8 and len(f.suffix) <= 4:
                    t = tmp / f.name.upper()
                    if f.suffix.upper() == ".PAS":
                        t.write_text(a.prefix + f.read_text(encoding="latin-1"), encoding="latin-1")
                    else:
                        shutil.copy(f, t)
                    extra[f.name.upper()] = str(t)
        for d in a.dep:
            f = Path(d)
            t = tmp / f.name.upper()
            if f.suffix.upper() == ".PAS":
                t.write_text(a.prefix + f.read_text(encoding="latin-1"), encoding="latin-1")
            else:
                shutil.copy(f, t)
            extra[f.name.upper()] = str(t)
        dtext = donor.read_text(encoding="latin-1")
        (tmp / f"{dname}.PAS").write_text(a.prefix + dtext, encoding="latin-1")
        extra[f"{dname}.PAS"] = str(tmp / f"{dname}.PAS")
        def _expand(t: str, depth: int = 0) -> str:
            def rep(m):
                f = donor.parent / m.group(1)
                cands = [f] + [x for x in donor.parent.iterdir() if x.name.upper() == m.group(1).upper()]
                for c in cands:
                    if c.is_file() and depth < 4:
                        return _expand(c.read_text(encoding="latin-1"), depth + 1)
                return m.group(0)
            return re.sub(r"\{\$I\s+([A-Za-z0-9_.]+)\s*\}", rep, t)
        names = interface_routines(_expand(dtext))
        for _attempt in range(40):
            drv = ["program DDRV;", f"uses {dname};", "var p: Pointer;", "begin"]
            drv += [f"  p := @{dname}.{n};" for n in names]
            drv += ["end."]
            (tmp / "DDRV.PAS").write_text("\n".join(drv) + "\n")
            res = tc.compile(str(tmp / "out"), str(tmp / "DDRV.PAS"), extra_files=extra)
            if res.ok:
                break
            m = re.search(r"DDRV\.PAS\((\d+)\): Error (?:3|143):", res.log)
            if not m:
                print(res.log)
                raise SystemExit(1)
            bad = names[int(m.group(1)) - 5]
            names.remove(bad)
        else:
            print(res.log)
            raise SystemExit(1)
        mf = tpmap.MapFile.parse(open(res.map_path, encoding="latin-1").read())
        mzc = tpimage.MZImage.parse(open(res.exe_path, "rb").read())
        seg = mf.segment_by_name(dname, "CODE")
        dcode = mzc.image[seg.start:seg.start + seg.length]
        pubs = sorted(((p.off, p.symbol) for p in mf.publics_in_segment(seg.para)))
        dshapes = {}
        for k, (off, nm) in enumerate(pubs):
            end = pubs[k + 1][0] if k + 1 < len(pubs) else len(dcode)
            dshapes[nm] = shape(dcode, off, end)

        # target
        raw_cfg = tomllib.load(open(ROOT / "exhume.toml", "rb"))
        exe = (ROOT / raw_cfg["binary"]["exe"]).read_bytes()
        ovr = (ROOT / raw_cfg["binary"]["ovr"]).read_bytes()
        mz = tpimage.MZImage.parse(exe)
        ovls, _ = tpimage.parse_fbov(exe, ovr)
        units = {u.id: u for u in tpmap.load_units(str(ROOT / "re/units.toml"))}
        u = units[a.target.upper()]
        if u.kind == "overlay":
            tcode = next(o for o in ovls if o.index == u.overlay_index).code
        else:
            tcode = mz.image[u.segment * 16:u.segment * 16 + u.size]
        syms = tpmap.load_symbols(str(ROOT / "re/symbols.toml"))
        usyms = sorted((x for x in syms if x.unit == u.id and not x.nested_in), key=lambda x: x.offset)
        tlen = len(tcode.rstrip(b"\0"))
        print(f"donor {dname}: {len(dcode):#x} bytes, {len(pubs)} publics; target {u.id}: {tlen:#x} bytes")
        dlist = [nm for _, nm in pubs]
        tshapes = []
        for k, x in enumerate(usyms):
            end = usyms[k + 1].offset if k + 1 < len(usyms) else tlen
            tshapes.append(shape(tcode, x.offset, end))

        def score(ts, ds):
            n = min(len(ts), len(ds))
            return next((i for i in range(n) if ts[i] != ds[i]), n)

        # monotonic alignment: TP emits routines in source order and the smart linker only drops
        # routines, so target routines map to an increasing subsequence of donor routines.
        T, Dn = len(usyms), len(dlist)
        sc = [[score(tshapes[i], dshapes[dlist[j]]) for j in range(Dn)] for i in range(T)]
        best = [[0] * (Dn + 1) for _ in range(T + 1)]
        choice = [[None] * (Dn + 1) for _ in range(T + 1)]
        for i in range(T - 1, -1, -1):
            for j in range(Dn, -1, -1):
                opts = [(best[i + 1][j], ("skip_t", j))]
                if j < Dn:
                    opts.append((best[i][j + 1], ("skip_d", j + 1)))
                    if sc[i][j] >= 2:
                        opts.append((best[i + 1][j + 1] + sc[i][j], ("pair", j)))
                best[i][j], choice[i][j] = max(opts, key=lambda o: o[0])
        i = j = 0
        pairing = {}
        while i < T and choice[i][j] is not None:
            kind, jj = choice[i][j]
            if kind == "pair":
                pairing[i] = dlist[jj]
                i, j = i + 1, jj + 1
            elif kind == "skip_t":
                i += 1
            else:
                j = jj
        for k, x in enumerate(usyms):
            ts = tshapes[k]
            nm = pairing.get(k)
            if nm is None:
                print(f"  {x.offset:04X} {x.name:22s} -> (no donor routine: private/nested or variant code)")
                continue
            ds = dshapes[nm]
            pre = score(ts, ds)
            tag = "EXACT" if pre == len(ts) == len(ds) else f"prefix {pre}/{len(ts)} (donor {len(ds)})"
            print(f"  {x.offset:04X} {x.name:22s} -> {nm:24s} {tag}")
            if a.rename and not x.is_init and nm != "@" and pre >= min(len(ts), 6):
                x.name = nm
                x.signature = ""
        if a.rename:
            tpmap.save_symbols(str(ROOT / "re/symbols.toml"), syms)
            print("renamed in re/symbols.toml")
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


if __name__ == "__main__":
    main()
