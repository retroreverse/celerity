# Celerity v2.04r (1996-05-10) — Lineage Donor Map

## Donor Source Corpus
- **777**: `<bbs-lineage>/srcx2/777__777.zip` — top directives: `{$S-,R-,V-,D-}` (11), `{$I-}` (3), `{$V-}` (2), `{$F+}` (2), `{$I+}` (2)
- **faq**: `<bbs-lineage>/srcx2/FAQ__faq-s.zip` — top directives: `{$R-,S+,I+,D+,F-,V-,B-,N-,L-}` (1), `{$R-,S-,F-,O-,I-,B-}` (1), `{$I+,N-,V-,B-,S-,R-,D-,L-}` (1), `{$R-,S-,I-,D-,F+,V-,B-,L+}` (1), `{$R-,S-,I-,D-,F+,V-,B-,N-,L+}` (1)
- **cyanide**: `<bbs-lineage>/srcx2/CYANIDE__cyanide.zip` — top directives: `{$I-}` (3), `{$I+}` (3), `{$R-,S-,I-,D-,V-,B-}` (2), `{$O+}` (2), `{$R-,S-,F-,O-,I-,B-}` (1)
- **tcs**: `<bbs-lineage>/srcx2/TCS__tcs150.zip` — top directives: `{$R-,S-,I-,D-,V-,B-}` (2), `{$R-,S-,I-,D+,V-,B-}` (1), `{$F+}` (1)
- **vis2orig**: `<bbs-archive>/vis2orig` — top directives: `{$R-,S-,I-,D-,F-,V-,B-,N-,L+,O+}` (24), `{$I-}` (10), `{$S-,R-,V-}` (6), `{$D-}` (6), `{$R-,S-,I-,D-,F+,V-,B-,N-,L+,O+}` (5)
- **pipeline**: `<bbs-lineage>/srcx2/PIPELINE__pipe05bs.zip` — top directives: `{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+,Y-}` (1), `{$O-}` (1)

## Resident & Main Program Units (2/18 with donor hits)

| Unit | Size | Strs | Suggested | Top Donor Units (hits / score) |
|------|-----:|-----:|-----------|--------------------------------|
| `CELERITY` | 5,424 | 33 | `—` | — |
| `RES00` | 1,952 | 0 | `—` | — |
| `RES01` | 29,280 | 59 | `—` | `vis2orig:MAINR2.PAS` (1 / 8.63), `pipeline:PIPELINE__pipe05bs/MAINR2.PAS` (1 / 8.63), `tcs:TCS__tcs150/MAIN.PAS` (1 / 7.52) |
| `RES02` | 18,096 | 93 | `—` | `vis2orig:V2MAIL.PAS` (1 / 6.28), `pipeline:PIPELINE__pipe05bs/PIPETOSS.PAS` (1 / 6.28) |
| `RES03` | 7,936 | 1 | `—` | — |
| `RES04` | 1,632 | 3 | `—` | — |
| `RES05` | 336 | 0 | `—` | — |
| `RES06` | 8,304 | 0 | `—` | — |
| `RES07` | 80 | 0 | `—` | — |
| `RES08` | 96 | 1 | `—` | — |
| `RES09` | 16 | 0 | `—` | — |
| `RES10` | 1,584 | 0 | `—` | — |
| `RES11` | 2,528 | 0 | `—` | — |
| `RES12` | 64 | 0 | `—` | — |
| `RES13` | 1,232 | 0 | `—` | — |
| `RES14` | 1,568 | 0 | `—` | — |
| `RES15` | 272 | 3 | `—` | — |
| `RES16` | 1,376 | 0 | `—` | — |

## FBOV Overlay Units (34/85 with donor hits)

| Unit | Size | Strs | Suggested | Top Donor Units (hits / score) |
|------|-----:|-----:|-----------|--------------------------------|
| `OVL00` | 15 | 0 | `—` | — |
| `OVL01` | 165 | 0 | `—` | — |
| `OVL02` | 153 | 0 | `—` | — |
| `OVL03` | 5 | 0 | `—` | — |
| `OVL04` | 96 | 0 | `—` | — |
| `OVL05` | 29,154 | 121 | `WAITCALL` | `777:777__777/WAITCALL.PAS` (6 / 53.19), `faq:FAQ__faq-s/WAITCALL.PAS` (5 / 49.85), `cyanide:CYANIDE__cyanide/WAITCALL.PAS` (3 / 24.79) |
| `OVL06` | 34,280 | 122 | `GETLOGIN` | `faq:FAQ__faq-s/GETLOGIN.PAS` (10 / 91.72), `777:777__777/GETLOGIN.PAS` (9 / 85.75), `777:777__777/GL.PAS` (7 / 53.34) |
| `OVL07` | 13,251 | 127 | `INIT` | `cyanide:CYANIDE__cyanide/INIT.PAS` (10 / 105.75), `777:777__777/INIT.PAS` (9 / 101.86), `tcs:TCS__tcs150/INIT.PAS` (9 / 101.86) |
| `OVL08` | 5 | 0 | `—` | — |
| `OVL09` | 12,313 | 44 | `—` | `777:777__777/CHRIS.PAS` (2 / 16.12), `777:777__777/CIBC.PAS` (2 / 16.12), `vis2orig:NETSTUFF.PAS` (1 / 7.49) |
| `OVL10` | 5 | 0 | `—` | — |
| `OVL11` | 2,066 | 4 | `—` | — |
| `OVL12` | 31,983 | 95 | `—` | `faq:FAQ__faq-s/MAIN.PAS` (2 / 21.32), `777:777__777/FILEBAK.PAS` (2 / 17.03), `777:777__777/FILEXFER.PAS` (2 / 17.03) |
| `OVL13` | 14,140 | 28 | `—` | `777:777__777/CHATSTUF.PAS` (1 / 11.53), `faq:FAQ__faq-s/CHATSTUF.PAS` (1 / 11.53), `cyanide:CYANIDE__cyanide/PULLCHAT.PAS` (1 / 11.53) |
| `OVL14` | 8,854 | 10 | `—` | — |
| `OVL15` | 2,588 | 2 | `—` | `777:777__777/SPACE.PAS` (1 / 3.97), `vis2orig:FILE3.PAS` (1 / 3.97), `vis2orig:FILEXFER.PAS` (1 / 3.97) |
| `OVL16` | 10 | 0 | `—` | — |
| `OVL17` | 28 | 0 | `—` | — |
| `OVL18` | 9,987 | 29 | `—` | `vis2orig:INIT.PAS` (1 / 4.49), `vis2orig:NODESTUF.PAS` (1 / 4.49), `pipeline:PIPELINE__pipe05bs/INIT.PAS` (1 / 4.49) |
| `OVL19` | 22,400 | 165 | `CONFIGUR` | `faq:FAQ__faq-s/CONFIGUR.PAS` (10 / 76.19), `777:777__777/CONFIGUR.PAS` (9 / 68.67), `cyanide:CYANIDE__cyanide/CONFIGUR.PAS` (9 / 68.67) |
| `OVL20` | 6,387 | 7 | `—` | `faq:FAQ__faq-s/MAIN.PAS` (1 / 13.37) |
| `OVL21` | 2,026 | 9 | `—` | — |
| `OVL22` | 10,525 | 2 | `—` | `777:777__777/BULLETIN.PAS` (1 / 4.53), `777:777__777/SPACE.PAS` (1 / 4.53), `faq:FAQ__faq-s/MSG.PAS` (1 / 4.53) |
| `OVL23` | 5,216 | 1 | `—` | — |
| `OVL24` | 10,390 | 15 | `—` | — |
| `OVL25` | 18,571 | 6 | `—` | — |
| `OVL26` | 975 | 0 | `—` | — |
| `OVL27` | 9,658 | 11 | `—` | `777:777__777/SPACE.PAS` (1 / 3.97), `vis2orig:FILE3.PAS` (1 / 3.97), `vis2orig:FILEXFER.PAS` (1 / 3.97) |
| `OVL28` | 4,263 | 1 | `—` | — |
| `OVL29` | 17,538 | 4 | `—` | `vis2orig:DOORS.PAS` (1 / 6.28), `pipeline:PIPELINE__pipe05bs/DOORS.PAS` (1 / 6.28) |
| `OVL30` | 6,433 | 8 | `—` | `faq:FAQ__faq-s/NUV.PAS` (1 / 11.23), `vis2orig:CONFIG.PAS` (1 / 11.23), `pipeline:PIPELINE__pipe05bs/CONFIG.PAS` (1 / 11.23) |
| `OVL31` | 7,941 | 10 | `—` | `777:777__777/MAINMENU.PAS` (1 / 5.05), `faq:FAQ__faq-s/MAINMENU.PAS` (1 / 5.05), `cyanide:CYANIDE__cyanide/MAINMENU.PAS` (1 / 5.05) |
| `OVL32` | 15,116 | 90 | `OVERRET1` | `777:777__777/OVERRET1.PAS` (14 / 158.81), `cyanide:CYANIDE__cyanide/OVERRET1.PAS` (14 / 158.81), `tcs:TCS__tcs150/OVERRET1.PAS` (14 / 158.81) |
| `OVL33` | 3,726 | 6 | `—` | — |
| `OVL34` | 3,752 | 6 | `—` | — |
| `OVL35` | 7,567 | 14 | `—` | — |
| `OVL36` | 12,242 | 16 | `GETLOGIN` | `777:777__777/GETLOGIN.PAS` (6 / 38.68), `777:777__777/GL.PAS` (6 / 38.68), `faq:FAQ__faq-s/GETLOGIN.PAS` (6 / 38.68) |
| `OVL37` | 14,787 | 31 | `—` | `cyanide:CYANIDE__cyanide/INIT.PAS` (1 / 8.63), `tcs:TCS__tcs150/INIT.PAS` (1 / 8.63), `777:777__777/VOTING.PAS` (1 / 6.68) |
| `OVL38` | 12,575 | 12 | `—` | `777:777__777/MAINMENU.PAS` (1 / 4.67), `777:777__777/MAINR1.PAS` (1 / 4.67), `777:777__777/MAINR2.PAS` (1 / 4.67) |
| `OVL39` | 2,582 | 7 | `—` | — |
| `OVL40` | 3,191 | 8 | `DOORS` | `vis2orig:DOORS.PAS` (3 / 20.91), `pipeline:PIPELINE__pipe05bs/DOORS.PAS` (3 / 19.24) |
| `OVL41` | 3,424 | 3 | `—` | — |
| `OVL42` | 27,388 | 25 | `—` | `vis2orig:DECRYPT.PAS` (1 / 7.21), `vis2orig:NEWMAIN.PAS` (1 / 7.21), `pipeline:PIPELINE__pipe05bs/GETLOGIN.PAS` (1 / 7.21) |
| `OVL43` | 19,298 | 14 | `—` | — |
| `OVL44` | 9,941 | 19 | `—` | `faq:FAQ__faq-s/PROTOCOL.PAS` (2 / 13.16), `777:777__777/PROTOCOL.PAS` (1 / 8.63), `777:777__777/BULLETIN.PAS` (1 / 4.53) |
| `OVL45` | 4,437 | 2 | `—` | — |
| `OVL46` | 1,099 | 1 | `—` | — |
| `OVL47` | 6,060 | 1 | `—` | `777:777__777/LINEEDIT.PAS` (1 / 8.83), `faq:FAQ__faq-s/LINEEDIT.PAS` (1 / 8.83), `cyanide:CYANIDE__cyanide/LINEEDIT.PAS` (1 / 8.83) |
| `OVL48` | 2,548 | 1 | `—` | — |
| `OVL49` | 16,624 | 27 | `DIRTTT5` | `777:777__777/DIRTTT5.PAS` (26 / 386.74), `vis2orig:CONFIG.PAS` (1 / 5.77), `vis2orig:PROTEDIT.PAS` (1 / 5.77) |
| `OVL50` | 12,686 | 4 | `—` | — |
| `OVL51` | 13,682 | 12 | `—` | `777:777__777/BULLETIN.PAS` (1 / 4.53), `777:777__777/SPACE.PAS` (1 / 4.53), `faq:FAQ__faq-s/MSG.PAS` (1 / 4.53) |
| `OVL52` | 823 | 1 | `—` | — |
| `OVL53` | 1,257 | 1 | `—` | — |
| `OVL54` | 90 | 0 | `—` | — |
| `OVL55` | 4,354 | 6 | `—` | — |
| `OVL56` | 5,776 | 2 | `—` | — |
| `OVL57` | 2,998 | 0 | `—` | — |
| `OVL58` | 3,255 | 0 | `—` | — |
| `OVL59` | 2,814 | 7 | `—` | — |
| `OVL60` | 232 | 0 | `—` | — |
| `OVL61` | 3,186 | 2 | `—` | — |
| `OVL62` | 7,290 | 1 | `—` | `777:777__777/MENUTTT5.PAS` (1 / 21.72) |
| `OVL63` | 733 | 0 | `—` | — |
| `OVL64` | 3,324 | 21 | `—` | — |
| `OVL65` | 4,679 | 20 | `SUBS1` | `777:777__777/SUBS1.PAS` (3 / 42.37), `faq:FAQ__faq-s/SUBS1.PAS` (3 / 42.37), `cyanide:CYANIDE__cyanide/SUBS1.PAS` (3 / 42.37) |
| `OVL66` | 2,670 | 1 | `—` | — |
| `OVL67` | 715 | 1 | `—` | — |
| `OVL68` | 9,967 | 196 | `—` | `faq:FAQ__faq-s/SETUP.PAS` (1 / 13.96), `vis2orig:CONFIG.PAS` (1 / 13.96), `vis2orig:GETLOGIN.PAS` (1 / 13.96) |
| `OVL69` | 2,096 | 5 | `—` | — |
| `OVL70` | 6,981 | 18 | `—` | `777:777__777/SUBS3.PAS` (1 / 4.49), `faq:FAQ__faq-s/SUBS3.PAS` (1 / 4.49), `cyanide:CYANIDE__cyanide/SUBS3.PAS` (1 / 4.49) |
| `OVL71` | 7,453 | 111 | `—` | `777:777__777/GFILES.PAS` (1 / 9.08), `faq:FAQ__faq-s/GFILES.PAS` (1 / 9.08), `cyanide:CYANIDE__cyanide/GFILES.PAS` (1 / 9.08) |
| `OVL72` | 165 | 0 | `—` | — |
| `OVL73` | 1,418 | 6 | `—` | — |
| `OVL74` | 1,121 | 0 | `—` | — |
| `OVL75` | 680 | 0 | `—` | — |
| `OVL76` | 2,529 | 17 | `WINDOWS` | `faq:FAQ__faq-s/WINDOWS.PAS` (5 / 27.33), `cyanide:CYANIDE__cyanide/WINDOWS.PAS` (5 / 27.33), `vis2orig:WINDOWS.PAS` (3 / 14.84) |
| `OVL77` | 1,998 | 6 | `—` | `777:777__777/BULLETIN.PAS` (1 / 4.53), `777:777__777/SPACE.PAS` (1 / 4.53), `faq:FAQ__faq-s/MSG.PAS` (1 / 4.53) |
| `OVL78` | 619 | 0 | `—` | — |
| `OVL79` | 180 | 0 | `—` | — |
| `OVL80` | 4,273 | 14 | `WINTTT5` | `777:777__777/WINTTT5.PAS` (14 / 316.25), `vis2orig:WINTTT5.PAS` (14 / 316.25), `777:777__777/NESTTTT5.PAS` (1 / 16.47) |
| `OVL81` | 971 | 0 | `—` | — |
| `OVL82` | 1,838 | 0 | `—` | — |
| `OVL83` | 4,350 | 1 | `—` | — |
| `OVL84` | 14,802 | 24 | `—` | `777:777__777/GENERAL.PAS` (1 / 14.94), `777:777__777/GENSUBS.PAS` (1 / 14.94), `faq:FAQ__faq-s/GENERAL.PAS` (1 / 14.94) |

## Top Routine Anchors (for Direct Drop-In & Diff)

### `OVL05` (overlay, 29,154 B) → suggested `WAITCALL`
- `777:777__777/WAITCALL.PAS:L472-488` **`dotimedevent`** (2 hits) — `Executing timed event:`; `Door.bat`
- `faq:FAQ__faq-s/WAITCALL.PAS:L670-687` **`dotimedevent`** (2 hits) — `Executing timed event:`; `Door.bat`
- `cyanide:CYANIDE__cyanide/WAITCALL.PAS:L511-527` **`dotimedevent`** (2 hits) — `Executing timed event:`; `Door.bat`
- `tcs:TCS__tcs150/MAITCALL.PAS:L327-342` **`dotimedevent`** (2 hits) — `Executing timed event:`; `Door.bat`
- `tcs:TCS__tcs150/WAITCALL.PAS:L323-338` **`dotimedevent`** (2 hits) — `Executing timed event:`; `Door.bat`
- `777:777__777/WAITCALL.PAS:L661-945` **`connectcode`** (2 hits) — `Carrier On`; `Exiting`

### `OVL06` (overlay, 34,280 B) → suggested `GETLOGIN`
- `777:777__777/GETLOGIN.PAS:L553-619` **`matrixhelp`** (4 hits) — `Directory of  C:\BBS`; `Volume in drive C is`
- `faq:FAQ__faq-s/GETLOGIN.PAS:L672-799` **`matrixhelp`** (3 hits) — `Directory of  C:\BBS`; `Apply for Access`
- `faq:FAQ__faq-s/GETLOGIN.PAS:L1710-1862` **`waitfor`** (3 hits) — `Terminal: ANSI`; `New Net Buddy!`
- `faq:FAQ__faq-s/GETLOGIN.PAS:L1114-1391` **`pop_box`** (3 hits) — `New Net Buddy!`; `COMMAND.COM`
- `777:777__777/GL.PAS:L495-561` **`matrixhelp`** (2 hits) — `Apply for Access`; `Leave Feedback`
- `tcs:TCS__tcs150/GETLOGIN.PAS:L354-378` **`matrixhelp`** (2 hits) — `Apply for Access`; `Leave Feedback`

### `OVL07` (overlay, 13,251 B) → suggested `INIT`
- `777:777__777/INIT.PAS:L70-96` **`isinteger`** (4 hits) — `Time per day has non-positive entrie`; `Co-Sysop Level`
- `cyanide:CYANIDE__cyanide/INIT.PAS:L59-83` **`isinteger`** (4 hits) — `Time per day has non-positive entrie`; `Co-Sysop Level`
- `tcs:TCS__tcs150/INIT.PAS:L54-80` **`isinteger`** (4 hits) — `Time per day has non-positive entrie`; `Co-Sysop Level`
- `faq:FAQ__faq-s/INIT.PAS:L67-112` **`dothat`** (3 hits) — `Time per day has non-positive entrie`; `Co-Sysop Level`
- `vis2orig:INIT.PAS:L179-219` **`isword`** (2 hits) — `Time per day has non-positive entrie`; `Co-Sysop Level`

### `OVL09` (overlay, 12,313 B) → suggested `OVL09`
- `777:777__777/CHRIS.PAS:L150-179` **`Dialit`** (2 hits) — `NO DIALTONE`; `NO CARRIER`

### `OVL12` (overlay, 31,983 B) → suggested `OVL12`
- `faq:FAQ__faq-s/MAIN.PAS:L82-209` **`mainmenuproc`** (2 hits) — `Electronic Mail`; `Sysop Commands`

### `OVL19` (overlay, 22,400 B) → suggested `CONFIGUR`
- `vis2orig:CONFIGUR.PAS:L230-241` **`getdisplaylen`** (2 hits) — `Enter new display length:`; `Invalid!`
- `pipeline:PIPELINE__pipe05bs/CONFIGUR.PAS:L230-241` **`getdisplaylen`** (2 hits) — `Enter new display length:`; `Invalid!`
- `777:777__777/CONFIGUR.PAS:L121-153` **`getacolor`** (4 hits) — `Background`; `Foreground`

### `OVL32` (overlay, 15,116 B) → suggested `OVERRET1`
- `777:777__777/OVERRET1.PAS:L684-717` **`getreal`** (7 hits) — `Highest #days since last call`; `Lowest #days since last call`
- `faq:FAQ__faq-s/OVERRET1.PAS:L810-843` **`getreal`** (7 hits) — `Highest #days since last call`; `Lowest #days since last call`
- `cyanide:CYANIDE__cyanide/OVERRET1.PAS:L655-688` **`getreal`** (7 hits) — `Highest #days since last call`; `Lowest #days since last call`
- `tcs:TCS__tcs150/OVERRET1.PAS:L662-695` **`getreal`** (7 hits) — `Highest #days since last call`; `Lowest #days since last call`
- `vis2orig:OVERRET1.PAS:L1330-1365` **`getreal`** (7 hits) — `Highest #days since last call`; `Lowest #days since last call`
- `777:777__777/OVERRET1.PAS:L765-792` **`writevalreal`** (3 hits) — `User Specification Sets`; `Post/Call Ratio`

### `OVL36` (overlay, 12,242 B) → suggested `GETLOGIN`
- `777:777__777/GETLOGIN.PAS:L711-762` **`matrixnewuser`** (3 hits) — `Feedback.BBS`; `Newuser.Bye`
- `777:777__777/GL.PAS:L650-701` **`matrixnewuser`** (3 hits) — `Feedback.BBS`; `Newuser.Bye`
- `faq:FAQ__faq-s/GETLOGIN.PAS:L890-944` **`matrixnewuser`** (3 hits) — `Feedback.BBS`; `Newuser.Bye`
- `cyanide:CYANIDE__cyanide/GETLOGIN.PAS:L698-749` **`matrixnewuser`** (3 hits) — `Feedback.BBS`; `Newuser.Bye`
- `tcs:TCS__tcs150/GETLOGIN.PAS:L440-484` **`matrixnewuser`** (3 hits) — `Feedback.BBS`; `Newuser.Bye`
- `777:777__777/GL.PAS:L279-482` **`validusername`** (3 hits) — `Private.BBS`; `New User`

### `OVL40` (overlay, 3,191 B) → suggested `DOORS`
- `pipeline:PIPELINE__pipe05bs/DOORS.PAS:L105-161` **`MakeDoorSys`** (3 hits) — `12/31/99`; `DOOR.SYS`
- `vis2orig:DOORS.PAS:L107-151` **`write_door_sys`** (2 hits) — `12/31/99`; `DOOR.SYS`

### `OVL49` (overlay, 16,624 B) → suggested `DIRTTT5`
- `777:777__777/DIRTTT5.PAS:L937-1034` **`ShowHelpScreen`** (15 hits) — `sort in ascending or descending Orde`; `sort alphabetically by file Extensio`
- `777:777__777/DIRTTT5.PAS:L1078-1121` **`PromptForFilename`** (2 hits) — `No files  - enter filename`; `Enter filename (or Esc)`
- `777:777__777/DIRTTT5.PAS:L610-663` **`FillInfo`** (5 hits) — `Matching files:`; `Total bytes:`
- `777:777__777/DIRTTT5.PAS:L162-233` **`Display_Directory`** (3 hits) — `Sorting files`; `Reading files`

### `OVL65` (overlay, 4,679 B) → suggested `SUBS1`
- `777:777__777/SUBS1.PAS:L208-248` **`error`** (2 hits) — `Someone was logging in on`; `was On-Line on`
- `faq:FAQ__faq-s/SUBS1.PAS:L444-484` **`error`** (2 hits) — `Someone was logging in on`; `was On-Line on`
- `cyanide:CYANIDE__cyanide/SUBS1.PAS:L206-247` **`error`** (2 hits) — `Someone was logging in on`; `was On-Line on`
- `tcs:TCS__tcs150/SUBS1.PAS:L165-205` **`error`** (2 hits) — `Someone was logging in on`; `was On-Line on`

### `OVL76` (overlay, 2,529 B) → suggested `WINDOWS`
- `faq:FAQ__faq-s/WINDOWS.PAS:L161-219` **`flash`** (5 hits) — `Sysop Next`; `TimeLock`
- `cyanide:CYANIDE__cyanide/WINDOWS.PAS:L161-212` **`flash`** (5 hits) — `Sysop Next`; `TimeLock`
- `vis2orig:WINDOWS.PAS:L197-332` **`Yes`** (3 hits) — `TimeLock`; `OutLock`
- `pipeline:PIPELINE__pipe05bs/WINDOWS.PAS:L70-233` **`Yes`** (3 hits) — `TimeLock`; `OutLock`
- `tcs:TCS__tcs150/WINDOWS.PAS:L161-212` **`flash`** (2 hits) — `OutLock`; `InLock`

### `OVL80` (overlay, 4,273 B) → suggested `WINTTT5`
- `777:777__777/WINTTT5.PAS:L127-161` **`WinTTT_Error`** (14 hits) — `Can only save 25 screen lines - chec`; `Visible screen must be active for Me`
- `vis2orig:WINTTT5.PAS:L131-165` **`WinTTT_Error`** (14 hits) — `Can only save 25 screen lines - chec`; `Visible screen must be active for Me`
