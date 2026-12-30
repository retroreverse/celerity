# Celerity v2.04r: unit map, architecture and compiler switches

Target: `original/CELERITY.EXE` (127,376 B) + `original/CELERITY.OVR` (633,161 B), built with
Turbo Pascal 7.00 (Retail, Oct 30 1992). DGROUP paragraph `0x1A77`. The EXE is byte-identical to
`CEL204-1/CELERITY.EXE` in the `CELERITY__cel204r` distribution.

The December 9 checkpoint records **77 of 98 application units** in [matched.txt](../matched.txt),
including all 16 routines in FILEXFER and all 37 in SUBS1. WAITCALL has a targeted timed-event
check. The full WAITCALL overlay still needs reconstruction.
The clean gate passed 779 routines and 273,458 code bytes and detected the deliberately changed byte in its mutation test.

## 1. Compiler switches

Every Celerity-built unit (and every third-party unit we matched, except where the unit sets its own
switches) compiles byte-identically with:

```
{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}      TPC /B /GS /GP   (exhume.toml opts)
```

| Switch | Evidence in the binary |
|---|---|
| `$G+` | `enter N,0` / `leave` frames everywhere; `push imm` |
| `$F+` | every routine ends `retf`; local calls are `push cs; call near` |
| `$O+` | string literals passed as value params are first copied to a stack temp (`StrLoad` into `[bp-n]`), e.g. RES08 `Assign(F,'setup.dat')`. This holds even in **resident** units (RES08, INITOVR), so `$O+` was global, not just on overlaid units |
| `$S-` `$R-` `$I-` `$Q-` | no stack-check, range-check, IOResult-check or overflow calls anywhere |
| `$A+` | default. The APRO units override it with their own `{$...,A-}` header (APTIMER's CalibrateDelay frame has an odd-aligned word local that only `$A-` reproduces) |
| `$X+`, `$B-`, `$V-`, `$N-`, `$E-` | required for the matched units to compile/match (function results discarded, short-circuit `and`/`or`, string var params of any length, no 8087 code) |
| `$D-`, `$L-` | not observable in an EXE without TD info; chosen to match the PIPELINE donor's header line |

`exhume.toml`: `profile = turbo-pascal`, `home = tp700`, `opts = "/B /GS /GP"`, `globals_unit = "VARS"`,
`rtl_units = ["SYSTEM","CRT","DOS","OVERLAY","PRINTER"]`, `data_pad = 64`, `code_pad_procs = 1`.

## 2. Architecture

* **Main program** `CELERITY` (5.4 KB) + **18 resident units** + **85 FBOV overlays** in CELERITY.OVR.
* **Init order** (from the init chain): `SYSTEM, INITOVR, CRT, PRINTER, RES10, RES09, RES08, RES07`, then
  the overlays. As in Forum/TCS (`uses Initovr, Crt, Dos, Printer, Overlay, ...`), **INITOVR is first** so
  `OvrInit('CELERITY.OVR')` runs before any overlaid unit is touched. It also grows the overlay buffer to
  `OvrGetBuf + (MemAvail - 50000)` when `MemAvail > 56000`.
* Code-segment order and DS var-block order are the reverse of init order.
* Units with no init code: RES02, RES11, DOS, OVERLAY, OVL52, OVL53, OVL71, OVL77, OVL79, OVL83.
* **Third-party libraries linked in:**
  * **TechnoJock's Turbo Toolkit 5.01 (TTT5)**: FASTTTT5 (+ `.OBJ`), WINTTT5 (+ `.OBJ`), KEYTTT5,
    STRNTTT5, READTTT5, MENUTTT5, PULLTTT5, NESTTTT5, LISTTTT5, DIRTTT5. Several were **modified by
    Celerity** (see section 5).
  * **TurboPower Async Professional (APRO 2.x)**: APMISC, APTIMER, APPORT, APUART, plus the TurboPower
    `DPMI` unit, which contributes typed constants only: ColorSele/MonoSele/BiosDataSele/BiosSele at
    DS:06C1..06C7.
  * C.B. Falconer's **ERRMSGS** (copyright string in OVL11; runtime-error texts in OVL71). Not yet
    attributed to a specific unit.
* Data formats: the authentic `unit records` (RECORDS.PAS, v2.00) ships in the 2.04 distribution
  (`CEL204-6/UPEMAIL`). In 2.04, `setuptype` is **8074 bytes** (confirmed by the 2.04 `SETUP.DAT` and by
  RES08's `Reset` record size). Every v2.00 field sits at its v2.00 offset in that file, so the 2.04
  additions are a **681-byte tail**. Their names are unknown; it is modelled as `Ext204 : array[1..681] of byte`.

## 3. Unit map

`M` = WHOLE UNIT MATCHES and accepted (in `matched.txt`). `V` = reconstructed and verified outside the
matcher. Names in *italics* are placeholders (`OVLnn`/`RESnn` = authentic name not yet known).

| Unit (id) | Seg | Kind | Size | Identity / evidence | Status |
|---|---|---|---:|---|---|
| CELERITY | 0000 | program | 5424 | main program | |
| *RES00* | 0153 | resident | 1952 | EMS (`EMMXXXX0`) | |
| *RES01* | 02D4 | resident | 29280 | main BBS core (donor hits: TCS MAIN, Vision-2 MAINR2) | |
| *RES02* | 0A28 | resident | 18096 | mail/msg core (no init) | |
| *RES03* | 0EA6 | resident | 7936 | | |
| *RES04* | 10A8 | resident | 1632 | COM init wrapper ("Error initializing COM") | |
| **APPORT** | 1111 | resident | 336 | APRO: SetDTR/SetRTS/CheckDCD wrappers over port proc-vars on PortRec `[+51h]`; init `ErrorProc := NoErrorProc` | |
| **APUART** | 1129 | resident | 8304 | APRO UART driver: Pascal `Port[]` I/O on base+4/5/6 (MCR/LSR/MSR), same PortRec layout | |
| *RES07* | 1385 | resident | 80 | init: `BiosTicks := Ptr(0,$46C)` and flags | M |
| *RES08* | 138A | resident | 96 | `LoadSetup`: reads `setup.dat` into `Setup : SetupType` (DS:CAF2) | M |
| *RES09* | 1390 | resident | 16 | empty init (declaration-only unit) | M |
| *RES10*, *RES11* | 1391, 13F4 | resident | 1584, 2528 | | |
| PRINTER, DOS, CRT, OVERLAY, SYSTEM | 1492.. | rtl | | Borland RTL (`kind = "rtl"`) | |
| **INITOVR** | 1545 | resident | 272 | `OvrInit('CELERITY.OVR')` and buffer sizing | V (blocked by issue 9) |
| *OVL00* | 01CD | overlay | 15 | init sets two flags | M |
| **NESTTTT5** | 01D0 | overlay | 165 | TTT5 5.01, verbatim | M |
| **PULLTTT5** | 01D3 | overlay | 153 | TTT5 5.01, verbatim (see issue 6 workaround) | M |
| *OVL03*, *OVL08*, *OVL10* | | overlay | 5 each | empty init | M |
| *OVL04* | 01D9 | overlay | 96 | `FileFound` (FindFirst/DosError) | M |
| *OVL05* | 01DC | overlay | 29154 | wait-for-call (Forum/TCS WAITCALL-like) | |
| *OVL06* | 01E2 | overlay | 34280 | login (GETLOGIN-like) | |
| *OVL07* | 01E6 | overlay | 13251 | INIT-like | |
| *OVL11* | 01F4 | overlay | 2066 | CRASH.LOG writer; contains the ERRMSGS copyright string | |
| *OVL16*, *OVL17* | 020D, 021A | overlay | 10, 28 | inits; OVL17 calls `DMYtoDate(1,1,1970)` | M |
| *OVL19* | 0220 | overlay | 22400 | CONFIGUR-like | |
| *OVL31* | 0258 | overlay | 7941 | "Async Professional" string | |
| `OVL40` | `DROPFILE` | overlay | | External program and door drop-file handling | Inferred |
| `OVL12` | `MENUCMD` | overlay | | Menu command dispatch and global, conference, message, and transfer newscans. | Inferred |
| `OVL13` | `CONFEDIT` | overlay | | Creates and edits conference items, including message bases and transfer areas. | Inferred |
| `OVL25` | `FILEUTIL` | overlay | | Bulk file moves, deletion, offline cleanup, and transfer point reassignment. | Inferred |
| `OVL29` | `USERXFER` | overlay | | Edits per-user transfer counts, rates, ratios, and daily limits. | Inferred |
| `OVL32` | `USEREDIT` | overlay | | User administration, access flags, and user level editing. | Inferred |
| `OVL36` | `NEWUSER` | overlay | | New-user validation and questions, phone checks, and required information forms. | Inferred |
| `OVL38` | `EMAIL` | overlay | | Private mail, netmail addressing, return receipts, and message export. | Inferred |
| `OVL43` | `FILEAREA` | overlay | | Transfer-area records and editing, file listings, and upload validation. | Inferred |
| `OVL09` | `FILENET` | overlay | | FileNet host sessions and request processing | Inferred |
| `OVL18` | `QWKMAIL` | overlay | | CelMail QWK packet generation and posting | Inferred |
| `OVL24` | `FILELIST` | overlay | | Area through master file listings | Inferred |
| `OVL37` | `INFOSCR` | overlay | | Infoscript interpreter | Inferred |
| **DIRTTT5** | 02C2 | overlay | 16624 | TTT5 5.01, **heavily modified** (settings record extended, about 6.4 KB extra code) | 1/3 |
| *OVL54* | 0A01 | overlay | 90 | `Exist` (GetFAttr/DosError) | M |
| **LISTTTT5** | 0A16 | overlay | 232 | TTT5 5.01, verbatim | V (blocked by issue 10) |
| **READTTT5** | 0A19 | overlay | 3186 | TTT5 5.01, modified (section 5) | M |
| **MENUTTT5** | 0A1C | overlay | 7290 | TTT5 5.01, modified (section 5) | M |
| **STRNTTT5** | 0A1F | overlay | 733 | TTT5 5.01, verbatim | M |
| *OVL64* | 0A24 | overlay | 3324 | About box ("developed and written by Brendon Woirhaye and Dave Hicks") | |
| *OVL65*, *OVL76* | | overlay | | SUBS1-, WINDOWS-like | |
| **SUBS1** | 109B | overlay | 6981 | TCS SUBS1: DOS shell / swap (`CELSWAP.$$$`), `kau.Dat` node-state save/load (`FirstVariable`..`LastVariable`, Forum `readdataarea`/`writedataarea`) | M (37/37) |
| *OVL71* | 110E | overlay | 7453 | runtime/DOS error message texts (ERRMSGS-style), called from RES04 | |
| **APTIMER** | 1126 | overlay | 165 | APRO: CalibrateDelay and init | M |
| *OVL73* | 1330 | overlay | 1418 | multitasker detection (DESQview, Windows, OS/2) | |
| **APMISC** | 1343 | overlay | 680 | APRO 2.02: IsLeapYear, DaysInMonth, ValidDate, DMYtoDate, Get/FreeMemCheck, CheckRange | V (7/8; issues 8, 9) |
| *OVL79* | 1355 | overlay | 180 | INT 10h CursorOff/CursorOn/GetScreenMode | M |
| **WINTTT5** | 1358 | overlay | 4273 | TTT5 5.01 + `.OBJ`, modified SlideRestoreScreen | M |
| **KEYTTT5** | 1360 | overlay | 971 | TTT5 5.01, verbatim | M |
| **FASTTTT5** | 1364 | overlay | 1838 | TTT5 5.01 + `.OBJ`, verbatim | M |
| **FILEXFER** | 0202 | overlay | 8854 | File transfers: download, batch download, upload, file request mail to the sysop, and ZIP extraction. Callees live in the unsourced FILEAREA, FILEUTIL, CONFIGUR, PROTOCOL and EMAIL overlays, so their stubs carry only the signatures this unit needs | M (16/16) |
| others | | | | not yet examined (see `docs/LINEAGE_MAP.md`) | |

## 4. Matched units (`matched.txt`)

```
OVL03 STRNTTT5 FASTTTT5 KEYTTT5 WINTTT5 READTTT5 MENUTTT5 OVL08 OVL10 RES09 OVL00
OVL16 OVL17 RES08 OVL54 OVL04 NESTTTT5 PULLTTT5 RES07 OVL79 APTIMER
```

The exact `match.py UNIT -v` output for every unit is in `build/match_results.txt`. All 21 were
re-run together after the last source change.

### Near misses (correct source, matcher cannot confirm)

| Unit | match.py | Why it is still believed correct |
|---|---|---|
| APMISC | 7/8, 656/680 B | An independent link that references only the 4 routines Celerity calls from outside reproduces the original overlay: same 680 B, identical fixups, HeapFunc stub `0x39`. The only differing bytes are relocated segment words and DS displacements |
| LISTTTT5 | 1/2, 9/200 B | Independent link: same 232 B, identical fixups, identical 32-byte set pool; differences only at DS displacements and far-call segment words |
| INITOVR | 0/1 | The only diffs are two `mov di,offset Output` immediates (DS:ECB6), see issue 9 |
| DIRTTT5 | 1/3 | Genuine Celerity modifications still to reconstruct |

The near-miss output is in `build/match_nearmiss.txt`.

## 5. Celerity's changes to TTT5 5.01

* **WINTTT5**: `SlideRestoreScreen(Page, Speed: byte)` replaced by a wipe-down/wipe-up animation
  using nested `WipeDown` and `WipeUp`.
* **READTTT5**: `Default_Settings` sets `Insert := true`. `Read_Line` accepts `Y` in `[1..50]`
  (50-line screens) instead of `[1..25]`.
* **MENUTTT5**: hot-key menus. Adds `AddPrefix = 5`, where `~` in a topic marks its hot-key letter:
  * new `TildePos`/`HotKey` near functions;
  * `Write_Text` strips the `~` and highlights the letter;
  * `Process_Keystrokes` selects a topic by its `~` letter.
* **DIRTTT5**: extended `DTTT` settings record and about 6.4 KB of extra code (not yet reconstructed).

## 6. Exhume issues hit

1. **Negative-delta global indexing.** `Screen[Page]` (base `Screen-4`) resolves to whichever public
   precedes it, including MATCHDRV's `__keep`. Worked around with a `__keep` alias in `re/dseg.toml`.
2. **Trailing-zero trim.** When a segment's last routine ends in a `00` byte (`retf 8` = `ca 08 00`),
   its length is cut short. Fix: an explicit `size` on that symbol (FASTTTT5.PlainWrite,
   WINTTT5.MoveToScreen, OVL79.GetScreenMode).
3. The profile disassembler prints `db` for many opcodes without iced_x86. Lengths are right, so
   `scripts/disasm.py` uses objdump instead.
4. RTL far calls are only checked by unit unless the target symbol is named. Generic names on RTL
   units break this, so RTL symbols were given Borland names and internal helpers dropped.
5. `tptc probe` is not meaningful against a smart-linked SYSTEM. Compare per routine instead.
6. **Private routines can't carry symbols.** They fold into the next routine's pre-entry pool, which
   is compared as raw bytes, DS addresses included. PULLTTT5 matches only with a (byte-neutral)
   interface declaration of `Default_Settings`, commented in the source.
7. Typed constants and private implementation variables need explicit `re/dseg.toml` entries
   (`scripts/learn_globals.py` automates this).
8. **MATCHDRV changes overlay stub numbering.** `__keep := @Unit.Proc` for every public creates
   stubs the original never had, so a procedure pointer taken inside the unit (APMISC
   `HeapError := @HeapFunc`) gets a different stub offset (0x48 vs 0x39).
9. **DS addresses used as immediates are not resolved by name.** `mov di,offset Output` (INITOVR) and
   `mov ax,Ofs(Crc32Table)` (APMISC) come out as plain constants, because Pass A and Pass B don't
   move RTL or typed-constant data.
10. **Stub/code offset collision.** Overlay MAP publics are code offsets, but tpmatch passes them
    through `stub_a.get(p.off, p.off)`. A routine whose code offset equals a stub offset (LISTTTT5's
    `Default_Settings` at 0x0020, behind a 32-byte set pool) is remapped to the init.
11. Exhume copies only `.PAS/.INC/.OBJ` from `src/`, so APRO's `{$I APMISC.PA0}`/`.PA1` were inlined
    into `src/APMISC.PAS`.

## 7. Files and tools

* `src/`: unit sources, latin-1 / CP437 preserved. Third-party sources carry the Celerity switch
  line prepended. Donors:
  * TTT5: the 777 BBS copy (5.01);
  * APMISC: Tornado's `INSTALL/APMISC.PAS` 2.02 with `APDEFINE.INC` 2.03;
  * APTIMER and DPMI: System75's APRO 1.12, with System75's local edits reverted and the 2.x `$A-`
    header;
  * RECORDS: the 2.04 distribution, plus the `Ext204` tail.
* `re/units.toml`, `re/symbols.toml`, `re/dseg.toml`: unit, routine and global registries.
* `scripts/`:
  * `disasm.py`, `scan_routines.py` (skips nested procs and frozen matched units), `rename_unit.py`;
  * `survey.py`, `donor_match.py` (expands `{$I}` includes, retries on Error 3/143), `symedit.py`;
  * `learn_globals.py`, `candiff.py`.

## 8. Recovered overlay routines

### FILEXFER

All 16 routines and 8,854 bytes match. Ten of the routines replaced stubs in the latest pass.

| Offset | Role |
| --- | --- |
| `0000h` | Download a file |
| `04E9h` | Upload a file |
| `08C0h` | Prompt for a download |
| `0EDDh` | Download a batch |
| `1179h` | Extract a file from an archive |
| `1709h` | Browse files |
| `18FBh` | List files |
| `1AEAh` | View a file |
| `1D24h` | Send a file request to the sysop |
| `204Dh` | Start the transfer menu |

Call signatures in FILEAREA, FILEUTIL, CONFIGUR, PROTOCOL, EMAIL, and MAINCORE support the match. Some callees in those units still have stub bodies. The new `g_*` globals carry address-based names, and stack padding reproduces the compiler’s original frame layout.

### SUBS1 node state

`ReadDataArea` at `0F55h` and `WriteDataArea` at `0FCCh` follow the Forum-PC
2.1 node-state routines. Celerity uses `Setup.Node_Dir+'kau.Dat'` and
reads or writes the bytes between `FirstVariable` (`DS:4ED2h`) and
`LastVariable` (`DS:C855h`). Both routine bodies and the complete 37-routine
SUBS1 overlay match. [Forum-PC donor](../../../donors/bbs-lineage/source/FORUM/forum21s-a961b279/SUBS1.PAS#L574)

### WAITCALL timed-event routine

Overlay 5’s `DoTimedEvent` starts at `21FFh` and spans 263 bytes. The parent
at `2FF5h` calls it when the countdown for `Setup.EventTime` reaches zero.
At `307Eh` the caller loads `[bp+6]` into `di`, then pushes `di` and `cs`
before the call at `3083h`. `retf 2` at `2303h` removes the parent-frame
argument. The routine does not read a parent variable.

The Forum-PC 2.1 and 777 donors also print `Executing timed event: `, write
`Door.bat`, and call Borland `Halt(3)`. Celerity creates `Door.bat` under
`Setup.Node_Dir`, writes `Setup.EventBatch`, then appends `cd` with the node
directory’s trailing separator removed and `main.bat`. It calls
`SetOffHook(False)` before exiting. The Forum-PC donor also supplies the names
of `SUBS1.IsOpen` and `SUBS1.TextClose`, which match 26 and 47 routine bytes.

**Verified probe.** `re/probes/DOTIMED.PAS` compiles with Turbo Pascal 7 and
`DTSTUB.PAS` supplies the two placeholder callees. `scripts/verify_timed_event.py`
compares the 46-byte pre-entry pool at `21D1h..21FEh` and the 263-byte routine.
The pool and 149 code bytes are identical. The comparison masks 114 bytes
occupied by far-call operands, `mov di,imm16` address loads, and `mov al,[moffs]`
loads. `WAITCALL.PAS` still needs the enclosing routine and its nested procedures
before the unit matcher can verify the integrated code.

```pascal
procedure DoTimedEvent;      { nested in the wait-for-call routine, far }
var tf: Text;                { bp-100h; string temps at bp-200h / bp-300h }
begin
  ClrScr;
  Writeln(Usr, 'Executing timed event: ', Setup.EventBatch);   { Usr = DS:4ED8, EventBatch = DS:D9FB }
  Writeln(Usr);
  Assign(tf, Setup.Node_Dir + 'Door.bat');                     { Node_Dir = DS:D370, String[127] }
  Rewrite(tf);
  Writeln(tf, Setup.EventBatch);
  Writeln(tf, 'cd ' + Copy(Setup.Node_Dir, 1, Length(Setup.Node_Dir) - 1));
  Writeln(tf, 'main.bat');
  TextClose(tf);         { SUBS1: close a text file }
  SetOffHook(False);         { MODEMCMD }
  Halt(3);
end;
```

Compared with the donors there is no `Window(1,1,80,25)`, no `TimedEventDate := DateStr(Now)` and
no `EnsureClosed`; `Door.bat` is created under `Setup.Node_Dir`, and `SetOffHook(False)` replaces
the donors' cleanup. Remaining work is the enclosing wait-for-call routine and its other nested routines, which
the unit matcher needs in source form (the nested routine at `2FF5h` is the caller).

[Forum-PC 2.1 donor](../../../donors/bbs-lineage/source/FORUM/forum21s-a961b279/WAITCALL.PAS#L210) · [777 donor](../../../donors/bbs-lineage/source/777/777-e51efc88/WAITCALL.PAS#L472)


* APPORT/APUART need the exact APRO 2.x sources. Tornado's 2.03 copies are locally modified, and
  System75 ships 1.12.
* DIRTTT5's extensions; the 681-byte `setuptype` tail (find the field reads in RES01, OVL19, ...).
* ERRMSGS attribution (OVL11 vs OVL71); the Forum/TCS-derived overlays (OVL05/06/07/19/32/36/40/65/76).
* Real names for the placeholder globals in VARS/OVL00/OVL04/OVL16/OVL17/INITOVR.
