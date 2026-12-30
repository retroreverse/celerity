#!/usr/bin/env python3
"""Annotated 16-bit Intel disassembler for Celerity v2.04r units (CELERITY.EXE + CELERITY.OVR).

Adapted from oblivion2-decomp/scripts/disasm.py; reads paths and DGROUP from exhume.toml.

Usage:
  python3 scripts/disasm.py <UNIT>                  # disassemble whole unit
  python3 scripts/disasm.py <UNIT> <routine_name>   # disassemble one routine
  python3 scripts/disasm.py <UNIT> 0x001B 0x00D0    # disassemble offset range
"""
from __future__ import annotations

import json
import os
import re
import struct
import subprocess
import sys
import tempfile
from pathlib import Path

_cfg_env = os.environ.get("EXHUME_CONFIG")
ROOT = Path(_cfg_env).resolve().parent if _cfg_env else Path(__file__).resolve().parent.parent
DEDOS = Path("<workspace>")
sys.path.insert(0, str(DEDOS / "profiles" / "turbo-pascal" / "tools"))
import tpimage  # noqa: E402
import tpmap    # noqa: E402

DGROUP = 0


def load_context():
    import tomllib
    cfg = tomllib.load(open(ROOT / "exhume.toml", "rb"))
    global DGROUP
    DGROUP = cfg["binary"]["dgroup_para"]
    exe_bytes = (ROOT / cfg["binary"]["exe"]).read_bytes()
    ovr_bytes = (ROOT / cfg["binary"]["ovr"]).read_bytes()
    mz = tpimage.MZImage.parse(exe_bytes)
    ovls, errs = tpimage.parse_fbov(exe_bytes, ovr_bytes)
    assert not errs, errs
    units = tpmap.load_units(str(ROOT / "re" / "units.toml"))
    symbols = tpmap.load_symbols(str(ROOT / "re" / "symbols.toml"))
    dseg = tpmap.load_dseg(str(ROOT / "re" / "dseg.toml"))
    rtl_path = ROOT / "re" / "rtl_symbols.json"
    rtl_map = json.loads(rtl_path.read_text()) if rtl_path.exists() else {}

    unit_by_id = {u.id.upper(): u for u in units}
    unit_by_seg = {u.segment: u for u in units}
    ovl_by_idx = {o.index: o for o in ovls}

    # Map (unit_id, offset) -> symbol name
    sym_lookup: dict[tuple[str, int], str] = {}
    for s in symbols:
        sym_lookup[(s.unit.upper(), s.offset)] = s.name
    for uid, m in rtl_map.items():
        for off_hex, nm in m.items():
            sym_lookup[(uid.upper(), int(off_hex, 16))] = nm

    # Also map overlay stub offsets -> overlay routine names
    ovl_stub_lookup: dict[tuple[int, int], str] = {}
    for u in units:
        if u.kind == "overlay" and u.overlay_index is not None:
            ovl = ovl_by_idx[u.overlay_index]
            for e in ovl.entries:
                nm = sym_lookup.get((u.id.upper(), e.code_offset), f"{u.id.lower()}_fn_{e.code_offset:04X}")
                ovl_stub_lookup[(u.segment, e.stub_offset)] = f"{u.id}.{nm}"

    dseg_by_off = {d.offset: d.name for d in dseg}
    dgroup_para = DGROUP
    dgroup_bytes = mz.image[dgroup_para * 16 :]
    return mz, ovl_by_idx, units, symbols, unit_by_id, unit_by_seg, sym_lookup, ovl_stub_lookup, dseg_by_off, dgroup_bytes


def decode_pool(blob: bytes, base_off: int) -> list[str]:
    """Pretty-print a pre-entry literal pool as Pascal strings + raw hex."""
    lines: list[str] = []
    i = 0
    n = len(blob)
    while i < n:
        ln = blob[i]
        if 1 <= ln <= 128 and i + 1 + ln <= n:
            chunk = blob[i + 1 : i + 1 + ln]
            if all(32 <= b < 127 or b in (7, 8, 9, 10, 12, 13, 27) for b in chunk):
                s = "".join(chr(b) if 32 <= b < 127 else f"#{b}" for b in chunk)
                lines.append(f"  ; POOL +{base_off + i:04X} (len {ln}): '{s}'")
                i += 1 + ln
                continue
        # Otherwise dump up to 16 bytes
        end = min(n, i + 16)
        hx = " ".join(f"{b:02x}" for b in blob[i:end])
        lines.append(f"  ; POOL +{base_off + i:04X}: db {hx}")
        i = end
    return lines


def disasm_range(
    unit: tpmap.UnitEntry,
    code: bytes,
    relocs: set[int],
    start: int,
    end: int,
    ctx,
) -> str:
    mz, ovl_by_idx, units, symbols, unit_by_id, unit_by_seg, sym_lookup, ovl_stub_lookup, dseg_by_off, dgroup_bytes = ctx
    chunk = code[start:end]
    with tempfile.NamedTemporaryFile(suffix=".bin") as tf:
        tf.write(chunk)
        tf.flush()
        p = subprocess.run(
            ["objdump", "-D", "-b", "binary", "-m", "i8086", "-M", "intel",
             f"--adjust-vma={start:#x}", tf.name],
            capture_output=True, text=True, check=True,
        )

    out_lines: list[str] = []
    line_re = re.compile(r"^\s*([0-9a-f]+):\s+((?:[0-9a-f]{2}\s)+)\s*(.*)$", re.I)
    far_re = re.compile(r"\bcall\s+0x([0-9a-f]+):0x([0-9a-f]+)", re.I)
    ds_re = re.compile(r"(?:ds:|BYTE PTR |WORD PTR |DWORD PTR |\[)0x([0-9a-f]{3,4})\]", re.I)
    imm_cs_re = re.compile(r"\bpush\s+0x([0-9a-f]+)", re.I)

    for raw_line in p.stdout.splitlines():
        m = line_re.match(raw_line)
        if not m:
            continue
        addr = int(m.group(1), 16)
        ins_bytes_hex = m.group(2).strip()
        ins_text = m.group(3).strip()
        notes: list[str] = []

        # Annotate CALL FAR
        fm = far_re.search(ins_text)
        if fm:
            seg = int(fm.group(1), 16)
            off = int(fm.group(2), 16)
            if (seg, off) in ovl_stub_lookup:
                notes.append(f"CALL {ovl_stub_lookup[(seg, off)]}")
            elif seg in unit_by_seg:
                tu = unit_by_seg[seg]
                nm = sym_lookup.get((tu.id.upper(), off), f"{tu.id.lower()}_fn_{off:04X}")
                notes.append(f"CALL {tu.id}.{nm}")
            else:
                notes.append(f"CALL {seg:04X}:{off:04X}")

        # Annotate relocated segment push (often string/const in CS or DGROUP)
        ins_len = len(ins_bytes_hex.split())
        for r_off in range(addr, addr + ins_len):
            if r_off in relocs:
                seg_val = struct.unpack_from("<H", code, r_off)[0]
                if seg_val == DGROUP:
                    notes.append("RELOC=DGROUP")
                elif seg_val == unit.segment:
                    notes.append(f"RELOC=CS({unit.id})")
                elif seg_val in unit_by_seg:
                    notes.append(f"RELOC={unit_by_seg[seg_val].id}")
                else:
                    notes.append(f"RELOC={seg_val:04X}")

        # Annotate DGROUP offset references
        for dm in re.finditer(r"(?:ds:|\[)0x([0-9a-f]{3,4})\b", ins_text, re.I):
            doff = int(dm.group(1), 16)
            if doff in dseg_by_off:
                notes.append(f"DS:{doff:04X}={dseg_by_off[doff]}")
            else:
                notes.append(f"DS:{doff:04X}")

        # If `push imm` right after `push cs` or `RELOC=CS`, check if imm points to a Pascal string in code
        pm = imm_cs_re.match(ins_text)
        if pm:
            val = int(pm.group(1), 16)
            if 0 <= val < len(code):
                ln = code[val]
                if 1 <= ln <= 64 and val + 1 + ln <= len(code):
                    sbytes = code[val + 1 : val + 1 + ln]
                    if all(32 <= b < 127 for b in sbytes):
                        notes.append(f"CS_STR?='{sbytes.decode('ascii')}'")

        suffix = f"   ; {', '.join(notes)}" if notes else ""
        out_lines.append(f"  {addr:04X}: {ins_bytes_hex:<22s} {ins_text}{suffix}")
    return "\n".join(out_lines)


def main() -> None:
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(1)
    ctx = load_context()
    mz, ovl_by_idx, units, symbols, unit_by_id, unit_by_seg, sym_lookup, ovl_stub_lookup, dseg_by_off, dgroup_bytes = ctx

    uid = sys.argv[1].upper()
    if uid not in unit_by_id:
        print(f"Unknown unit: {uid}")
        sys.exit(1)
    unit = unit_by_id[uid]

    if unit.kind == "overlay":
        ovl = ovl_by_idx[unit.overlay_index]
        code = ovl.code
        relocs = set(ovl.fixups)
    else:
        code = mz.image[unit.segment * 16 : unit.segment * 16 + unit.size]
        relocs = {r - unit.segment * 16 for r in mz.relocs if unit.segment * 16 <= r < unit.segment * 16 + unit.size}

    u_syms = sorted([s for s in symbols if s.unit.upper() == uid and not s.nested_in], key=lambda s: s.offset)

    # Explicit hex range mode
    if len(sys.argv) == 4 and sys.argv[2].startswith("0x"):
        s_off = int(sys.argv[2], 16)
        e_off = int(sys.argv[3], 16)
        print(f"=== {uid} ({unit.kind}, seg {unit.segment:04X}, size {len(code):#x}) [{s_off:04X}..{e_off:04X}] ===")
        print(disasm_range(unit, code, relocs, s_off, e_off, ctx))
        return

    filter_name = sys.argv[2].upper() if len(sys.argv) >= 3 else None

    print(f"=== UNIT {uid} ({unit.kind}, seg={unit.segment:04X}, size={len(code)} / {len(code):#x} bytes, routines={len(u_syms)}) ===")
    for idx, sym in enumerate(u_syms):
        end_off = sym.offset + sym.size if sym.size > 0 else (
            u_syms[idx + 1].offset if idx + 1 < len(u_syms) else len(code)
        )
        print(f"  [{idx:2d}] {sym.name:<24s} off={sym.offset:04X}..{end_off:04X} (span={end_off - sym.offset:4d} B) {'[INIT]' if sym.is_init else ''} [{sym.level}]")

    print()
    prev_end = 0
    for idx, sym in enumerate(u_syms):
        end_off = sym.offset + sym.size if sym.size > 0 else (
            u_syms[idx + 1].offset if idx + 1 < len(u_syms) else len(code)
        )
        # Trim trailing zero padding at end of segment
        if idx == len(u_syms) - 1:
            while end_off > sym.offset and code[end_off - 1] == 0:
                end_off -= 1
        if filter_name is None or sym.name.upper() == filter_name:
            if sym.offset > prev_end:
                print(f"--- Pre-entry pool for {sym.name} [{prev_end:04X}..{sym.offset:04X}] ({sym.offset - prev_end} B) ---")
                for pl in decode_pool(code[prev_end:sym.offset], prev_end):
                    print(pl)
            print(f"--- {sym.name} @ {sym.offset:04X}..{end_off:04X} ({end_off - sym.offset} B) {'[INIT]' if sym.is_init else ''} ---")
            print(disasm_range(unit, code, relocs, sym.offset, end_off, ctx))
            print()
        prev_end = end_off


if __name__ == "__main__":
    main()
