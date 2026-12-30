# Celerity v2.04r — symbol and global naming provenance

The rename covers every generic function name (`*_fn_XXXX`, `ovlXX_fn_XXXX`, `resXX_fn_XXXX`)
and every generic global (`g_XXXX`, `dsXXXX`, `DSXXXX`). It changes names only. No
declaration, type, or statement order changed, so the code and DGROUP layout stay the same.

## Counts

| | Before | After |
|---|---:|---:|
| Generic routine names in `re/symbols.toml` | 955 | 0 |
| Generic globals in `re/dseg.toml` | 77 | 0 |
| Generic var names declared only in source (absolute/unit-local) | 16 | 0 |
| Generic tokens in `src/*.PAS`, `src/*.INC`, `re/probes/*.PAS` | many | 0 |

### Routines (955)

| Source of name | Count | Notes |
|---|---:|---|
| Celerity TD tables (CTSETUP/CELTOSCN) | 2 | `rempipe` (`_rem_pipe`), `checkkey` (`_checkkey`). The tables cover Borland C utilities, so few names apply to the Pascal BBS. |
| Celerity utility sources (CELSRC: TPSTRING etc.) | 1 | `trim` |
| TCS 1.50 | 203 | SUBS1/SUBS2/GENSUBS I/O core, `getstr` and its nested helpers, MAINMENU, USEREDIT specs, EMAIL, all of LINEEDIT (nested order matches TCS `LINEEDIT.PAS`), and 57 ANSIEDIT nested routines (TCS `ANSIEDIT.PAS` order: `curx`…`processkey`, entry point `ansireedit`) |
| Forum-PC 2.1 / 2.50 | 47 | VOTING, FILEXFER/FILEAREA file section (`numuds`, `assignud`, `getfilenum`, `listfiles`, `makearea`…), GETLOGIN (`getunum`, `getloginproc`, `getsystempassword`), CONFIGUR (`configure`, `getattrib`, `colorval`, `badcolor`, `emulation`…), menus (`votingbooth`, `mainsysopcommands`, `doorsmenu`, `emailmenu`, `newfiles`) |
| 777 | 15 | `copyfile`, `inblacklist`, `validusername`, matrix logon (`matrixnewuser/chat/feedback/logoff/check`, `system1..3`), `changepassword`, `showmacros`, `getmacros`, `newscanall` |
| PiPELiNE | 10 | `longvalu`, `direxist`, `MakeDorInfo`, NUV (`RemoveFromNuv`, `AutoDelete`, `AlreadyVoted`, `ListAccounts`, `NUVComment`, `VoteOn`), `InBatch` |
| LSD | 5 | `lowcase`, `capitalize`, `killfiles`, `commastr`, `longtomsbin` |
| Vision/2 | 2 | `setflag`, `check_ACS` |
| Async Professional (APUART) | 37 | APro `uXxx` UART driver names (`uInitPort`, `uSetLine`, `uHWFlowSet`…) plus the ApUart setup routines |
| Borland TP 7.0 RTL (OBJECTS) | 15 | Found by disassembling OBJECTS segment 13F4: `TObject.Init/Done`, `TStream.Init/Put`, `TDosStream.Init/Done/GetPos/GetSize/Seek/Truncate`, `TBufStream.Flush`, `TCollection.AtInsert/AtPut/ForEach/FreeAll`. Each was identified by its return size (`ret N`), the field offsets it touches, and its calls into SYSTEM. |
| Author-style, inferred from code/strings | 618 | Short TP-era names taken from each routine's language strings (`LANGUAGE.LNG`), file names and behaviour, e.g. `ShowMsgHeader`, `NumMsgs`, `ReadIndex`, `DupeScan`, `ScanVirus`, `EditXferStats`, `NumAreas` (its own error text says `reading area in NumAreas`). This count includes names that were already in the source and only had to be copied into `symbols.toml`: 15 GETLOGIN nested routines (`ShowWelcome`…`SetupNode`, `Ratio`, `ShowShell1/2`, `ListEntry`) and 6 ANSIEDIT routines with no TCS equivalent (`DrawEditorTitle`, `LoadText`, `WrapFollowingLine`, `CenterLine`, `QuoteMessage`, `ChangeStatus`). |

Every name has a TP-era style: lower-case TCS/Forum-style verbs where a donor supplied the name,
and short CamelCase otherwise.

### Globals (77 in dseg + 16 source-only)

| Source | Count |
|---|---:|
| TCS 1.50 SUBS1 `var` block | 6 — `xpressed`, `dontstop`, `nochain`, `lastprompt`, `chatreason`, and `UserBreak` (TCS `break`, renamed because TP7 `System.Break` is used as a statement in FILELIST/WAITCALL) |
| Author-style inferred | 87 — e.g. `Stealth` (/STEALTH), `DebugText` (shows message IDs), `NewDay`, `InstantLogon`, `CurArea`, `UseSound`, `Tampered`, `AnsiDetect`/`AvtDetect`/`RipDetect`/`NaplpsDetect`. INIT's 9 unreferenced padding Booleans are named `InitSpare1..9`. |

## Edits beyond the token rename

- `MAINCORE.disconnect`: the parameter `Disconnect` was renamed to `DropCarrier`, because it now has the same name as its procedure.
- `MAINCORE.menu`: the parameter `Menu` was renamed to `MName` (TCS `mname`). Inside the body, `menu:=` now assigns the function result, as it did when the function was called `res01_fn_633C`.
- ANSIEDIT nested routines that already had descriptive names in the source were renamed to the TCS ANSIEDIT names (only inside `ANSIEDIT.PAS`), so the source and `symbols.toml` now agree.
- `re/symbols.toml`: `name`, `nested_in` and `signature` were all updated, including 4 stale `apuart_fn_1E23..1E59` signatures that now read `CommInt1..4`.
- `re/probes/DTSTUB.PAS`: a comment reference was updated to `SUBS1.TextClose`.

- MAINCORE stand-ins for globals owned elsewhere: the matcher resolved the old `dsXXXX` names to their
  DS address by name. Their new names (`BackDoor` 2C21, `PageCount` 5CB9, `ScrollLine` 4ED4,
  `PageSlack` 16A2, `PageOffset` 16A0, `SplitEcho` 5AD0, `DateMode` 5CEC, `ChatFlag` 5AE1,
  `Tampered` 5DA2, `NoNodes` B69A) therefore got `[[global]]` entries in `re/dseg.toml`
  (unit MAINCORE). This follows the existing MAINCORE entries such as `SplitPending` at 0x5AD5.
  The other six source-only vars are `absolute` aliases and resolve through their targets.
- Clashes across units that only the compiler or gate caught, each fixed with a different name:
  USERXFER `DeleteUser` became `RemoveUser` (USERRET already exports `DeleteUser(UNum)`). ds5AD5 became
  `SplitPending` rather than `SplitChat` (CHATSTUF exports the `SplitChat` procedure).
  MAINCORE uses both FILEXIST and GENSUBS, so its six former GENSUBS calls are written
  `GENSUBS.exist`.

## Collision review

A per-file check flagged every identifier that two different old names would map to after the
rename. It found four:
- `disconnect` and `menu`: fixed by renaming the parameters, as described above.
- `close` in SUBS1: no change needed. SUBS1 calls the system routine as `system.close`, which is qualified (as in TCS).
- `now` in WAITCALL: no change needed. The local `Now` sits in the nested `WaitTicks`, which never calls `now`.

`upload`/`download` also exist as an AreaRec field, but no `with` block encloses a call to them.

## Encoding

`.PAS` files keep CP437 bytes (read and written as latin-1) and CRLF line endings.
EMPTY03/EMPTY08/EMPTY10 and the `*_init` markers are unchanged.

## Gate

Clean run (`rm -rf build/tp` then `gate.py check --all --fail-test`) after the final edit:

```
FAIL-TEST: mutated CELERITY.InitComPort+0 -> detected (DIFF)
gate: 98 unit(s), 1216/1216 routines, 654682/654682 bytes (100.0%) in 345.42s — PASS
```
