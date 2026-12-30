#!/usr/bin/env python3
"""Compile re/probes/DOTIMED.PAS with the project TP7 toolchain and compare it with
WAITCALL.DoTimedEvent in CELERITY.OVR (overlay 5, pre-entry pool 21D1h + routine 21FFh..2305h).

Bytes that depend on where the stand-in globals / far-call targets land are masked (far
call segment:offset operands and DS displacements); everything else - opcodes, frame
offsets, immediates, string constants - must be identical.

  PYTHONPATH=/tmp/dedos-iced python3 scripts/verify_timed_event.py
"""
from __future__ import annotations

import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
EXHUME = ROOT.parents[1] if ROOT.parent.name == "reconstructions" else ROOT.parent / "dedos"
sys.path.insert(0, str(EXHUME / "profiles/turbo-pascal/tools"))
sys.path.insert(0, str(EXHUME / "tools"))
import config  # noqa: E402
import tpimage  # noqa: E402
import tptc     # noqa: E402
import tpx86    # noqa: E402

POOL, ENTRY, END = 0x21D1, 0x21FF, 0x2306
ENTER = bytes.fromhex("c8000300")


def mask(code: bytes, start: int, end: int) -> tuple[bytes, set[int]]:
    """Zero far-call operands, `mov di,imm16` (DS/CS address loads) and moffs16 loads."""
    out = bytearray(code[start:end])
    masked = set()
    p = start
    while p < end:
        i = tpx86.decode_one(code, p)
        if not 0 < i.length <= end - p:
            raise ValueError(f"Instruction crosses the routine boundary at {p:#x}")
        spans = []
        if i.far_span:
            spans += [(i.far_span[0], 2), (i.far_span[1], 2)]
        if code[p] == 0xBF:
            spans.append((1, 2))
        if code[p] in (0xA0, 0xA1) and i.disp_span:
            spans.append(i.disp_span)
        for pos, n in spans:
            for k in range(pos, pos + n):
                out[p - start + k] = 0
                masked.add(p - start + k)
        p += i.length
    return bytes(out), masked


def main() -> int:
    cfg = config.load(str(ROOT / "exhume.toml"))
    settings = tptc.Settings.from_config(cfg)
    exe = Path(settings.exe_path).read_bytes()
    ovr = Path(settings.ovr_path).read_bytes()
    ovls, errors = tpimage.parse_fbov(exe, ovr)
    if errors or len(ovls) <= 5 or len(ovls[5].code) < END:
        print("Invalid original WAITCALL overlay", *errors)
        return 2
    o_bytes = ovls[5].code[POOL:END]

    tc = tptc.Toolchain(settings)
    probes = ROOT / "re/probes"
    with tempfile.TemporaryDirectory(prefix="dotimed-") as tmp:
        res = tc.compile(
            str(Path(tmp) / "out"), str(probes / "DOTIMED.PAS"),
            extra_files={"DTSTUB.PAS": str(probes / "DTSTUB.PAS")},
        )
        if not res.ok:
            print(res.log)
            return 2
        img = tpimage.MZImage.parse(Path(res.exe_path).read_bytes()).image
    at = img.find(ENTER)
    if at < 0 or img.find(ENTER, at + 1) >= 0:
        print("entry pattern not unique in candidate")
        return 2
    c_bytes = img[at - (ENTRY - POOL):at + (END - ENTRY)]
    print(f"original {len(o_bytes):#x} bytes, candidate {len(c_bytes):#x} bytes")
    if len(c_bytes) != len(o_bytes):
        return 1
    cm, candidate_mask = mask(c_bytes, ENTRY - POOL, END - POOL)
    om, original_mask = mask(o_bytes, ENTRY - POOL, END - POOL)
    if candidate_mask != original_mask:
        print("Candidate and original address operand positions differ")
        return 1
    pool_ok = c_bytes[:ENTRY - POOL] == o_bytes[:ENTRY - POOL]
    bad = [i for i in range(ENTRY - POOL, len(o_bytes)) if cm[i - (ENTRY - POOL)] != om[i - (ENTRY - POOL)]]
    print(f"pool {ENTRY - POOL} bytes identical: {pool_ok}")
    print(f"code {END - ENTRY} bytes, {len(original_mask)} masked, {len(bad)} mismatches")
    for i in bad[:20]:
        print(f"  +{i - (ENTRY - POOL):#04x} orig={o_bytes[i]:02x} cand={c_bytes[i]:02x}")
    return 0 if pool_ok and not bad else 1


if __name__ == "__main__":
    raise SystemExit(main())
