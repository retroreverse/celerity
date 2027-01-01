# Celerity BBS v2.04r (1996-05-10)

## What This Is

Complete 16-bit MS-DOS Turbo Pascal source reconstruction of **Celerity BBS v2.04r** (1996-05-10; `CELERITY.EXE` + `CELERITY.OVR`, 98/98 units, 25/25 overlaid unit stub tables, 100% humanized). `CELERITY.OVR` (`633,161 B`) is 100% SHA-256 bit-identical (`cmp -s 0`), and `CELERITY.EXE` (`127,376 B`) matches 100% of live code, MZ header, all 3,125 relocations, all 6,448 initialized DATA bytes, and all 60,952 DGROUP bytes (only 125 bytes of uninitialized `TPC.EXE` linker-buffer residue remain inside the 7 empty 32-byte `OVRGAP01..07` dead stub slots).

## Repository Layout

- `src/` — Reconstructed Turbo Pascal 7.0 source files (`.PAS` / `.INC`).
- `BUILD.BAT` — Standalone MS-DOS / FreeDOS / DOSBox build script (outputs to `BUILD\`).
- `docs/` — Reconstruction documentation (`UNIT_MAP.md`, `LINEAGE_MAP.md`, `NAMING_PROVENANCE.md`, `RENAME_PROVENANCE.md`).
- `re/` — Reverse-engineering metadata (`units.toml`, `symbols.toml`, `dseg.toml`).
- `scripts/` — Verification helper scripts.
- `exhume.toml` & `matched.txt` — Automated verification configuration and matched unit list.

## Toolchain
- **Compiler:** Borland Turbo Pascal 7.0 (`TPC.EXE` + `TURBO.TPL` + `OBJECTS.TPU`)
- **Switches:** `/B /L` (`/L` uses disk link buffer to avoid real-mode 640 KB OOM)

## Building Under DOS
Ensure Turbo Pascal 7.0 (`TPC.EXE`, `TURBO.TPL`, and `OBJECTS.TPU`) is on your `PATH` (or set `TPC=C:\TP7\TPC.EXE` and `TPUNITS=C:\TP7\UNITS`), then run from this directory:

```dos
BUILD.BAT
```

Outputs are written to `BUILD\CELERITY.EXE` and `BUILD\CELERITY.OVR` (or pass a custom output directory: `BUILD.BAT OUT`).

## Verification Status
- **Per-unit code match:** **98/98** units matched (`matched.txt`), **0/104 unit link-order mismatches**, **25/25 overlaid interface stub tables exact**, `dgroup_para = 0x1A77` exact, `3,125/3,125` MZ relocations exact, **0 MZ header diffs** (`{$M 65520,30000,600000}`), **100% humanized** (0 hex-offset fields).
- **Initialized DGROUP (`DATA`) & BSS (`DGROUP`):** **6,448 / 6,448 initialized DATA bytes 100.00% byte-exact (`0` diffs)** and **0 DGROUP offset deltas** across the full 60,952-byte DGROUP (`0x0000..0xEE02`), including `APPORT`/`TASKER`/`APPORT2`, `TERMIO`/`BACKSCRL`, `MSGBASE`/`MAINCORE`, `GENSUBS`, `VARS`, `DRIVERS`, `INITOVR`, and `SYSTEM`.
- **Whole-binary verification (native `dosbox-staging` running `BUILD.BAT` with Borland TP 7.0):**
  - **`CELERITY.OVR` (`633,161 B`):** **100.00% byte-exact (`cmp -s` exit 0, `0` diffs)** — SHA-256 `3546c24ac6f0b58b97790f40e038ed3d305d64790424d8cf10fc7c1d93ac57a3`.
  - **`CELERITY.EXE` (`127,376 B`):** **99.90% byte-exact (`127,251 / 127,376 B`, `125` diffs)** — **0 diffs** across the MZ header, all 3,125 relocations, all resident code segments, all overlay stub tables, and all 6,448 initialized DATA bytes. The only 125 differing bytes are uninitialized `TPC.EXE` linker-buffer residue inside the 7 empty 32-byte smart-linked `{$O+}` placeholder slots (`OVRGAP01..07`: 30 + 13 + 13 + 13 + 13 + 13 + 30 bytes, all-zero in `original/CELERITY.EXE`).

| Binary | Original Size | Built Size | Diffs | SHA-256 (Original / Built) |
|---|---:|---:|---:|---|
| `CELERITY.OVR` | 633,161 B | 633,161 B | **0 (`cmp -s 0`)** | `3546c24ac6f0b58b97790f40e038ed3d305d64790424d8cf10fc7c1d93ac57a3` (identical) |
| `CELERITY.EXE` | 127,376 B | 127,376 B | **125** (`OVRGAP01..07` only; 0 code/data/hdr diffs) | orig `da781586fee6a494e5e6adf8bce1ce683983a78b8e03bf509286a52192db2705` / built `e6b0922e5b2038d518aaf2f0563e9d3bd3e2c0bf5a91228e2ea1e4d27dbf698c` |

## Documentation
- [docs/UNIT_MAP.md](docs/UNIT_MAP.md)

## Running the Rebuilt Binaries

The original DOS distribution archive (`CEL204R.ZIP`, 1,977,223 B) is attached to this repository's **GitHub Releases** so you have all default menus, data files, ANSI screens, and documentation needed to run the BBS. Extract `CEL204R.ZIP` into a DOS / DOSBox directory and replace `CELERITY.EXE` and `CELERITY.OVR` with the freshly compiled binaries from `BUILD\`.

## Lineage & Source Provenance

- **BBS Lineage:** Forum-PC lineage (`Forum-PC -> Celerity BBS`)
- **Surviving Original / Donor Source:** Partial surviving sibling/lineage source (`777`, `FAQ`, `Cyanide`, `TCS`, `ViSiON/2`, `Pipeline`) — no full official Celerity v2.04r source was released
- **Original vs. Reconstructed Coverage:** 36 / 103 units (**35.0%**) match surviving lineage donor source; the remaining 67 / 103 units (**65.0%**) were reconstructed directly from the v2.04r binary (see [`docs/LINEAGE_MAP.md`](docs/LINEAGE_MAP.md) for the full unit-by-unit breakdown).

## Preservation & Rights Disclaimer

I claim **no ownership, copyright, or rights of any kind** over this software or this reconstructed source code. All rights remain with the original author(s) and rights holder(s).

This full decompilation is shared solely for historical preservation, education, bug fixing, and keeping decades-old software running on modern systems where the original source code is no longer publicly available. With modern LLMs, anyone can already decompile legacy binaries like this on their own—by sharing the finished reconstruction, I hope to save others from repeating the exact same compute-heavy experiments, wasting time, money, and electricity, and driving up power and GPU prices for everyone else.

- **If you are the original rights holder and lost your source code:** You are completely free to take this reconstruction and make it your own.
- **If you are the original rights holder and do not want this code hosted here:** Please contact me and I will gladly remove the reconstructed source code right away. If removed, I will replace it with a deterministic decompiler and script pipeline so that anyone who already owns an original binary can regenerate the code locally without needing an LLM—avoiding the wasted power, money, time, and hardware/energy cost of repeating the work.
