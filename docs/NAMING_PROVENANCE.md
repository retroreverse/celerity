# Celerity v2.04r — Unit Naming Provenance

Tracks which unit names come from authentic source/libraries (`AUTHENTIC`), direct Forum/TCS/Vision-family lineage (`LINEAGE`), or descriptive 8.3 names inferred from verified code (`INFERRED`). All units have descriptive DOS 8.3 names. The offset-based names in the first column identify the original slots.

| Original Slot | Current 8.3 Name | Provenance | Evidence |
|---|---|---|---|
| `RES00` | **`EXECSWAP`** | `AUTHENTIC` | TurboPower ExecSwap 1.3 (copyright header, 11/11 matched) |
| `RES01` | **`MAINCORE`** | `INFERRED` | Main resident BBS core (TCS MAIN / Vision-2 MAINR2 lineage) |
| `RES02` | **`LANGTEXT`** | `INFERRED` | CelerityText language index & text display core |
| `RES03` | **`TERMIO`** | `INFERRED` | Resident terminal I/O & screen clearing |
| `RES04` | **`MODEM`** | `LINEAGE` | Forum/TCS MODEM.PAS adapted to APro port layer |
| `RES07` | **`BIOSINIT`** | `INFERRED` | BiosTicks := Ptr(0,$46C) + startup flags |
| `RES08` | **`CONFIGRT`** | `LINEAGE` | Forum/TCS CONFIGRT.PAS (LoadSetup reading setup.dat) |
| `RES09` | **`GENTYPES`** | `LINEAGE` | Empty init declaration-only types unit (Forum GENTYPES slot) |
| `RES10` | **`DRIVERS`** | `AUTHENTIC` | Borland Turbo Vision DRIVERS.PAS (11/11 matched) |
| `RES11` | **`OBJECTS`** | `AUTHENTIC` | Borland Turbo Vision OBJECTS.TPU (2,513 B + 28 relocs verified) |
| `OVL00` | **`FLAGINIT`** | `INFERRED` | 15-byte two-flag initializer |
| `OVL03` | **`EMPTY03`** | `INFERRED` | 5-byte empty-init unit (routines smart-linked away) |
| `OVL04` | **`FILEFND`** | `INFERRED` | FileFound (FindFirst/DosError helper) |
| `OVL05` | **`WAITCALL`** | `LINEAGE` | Forum/TCS WAITCALL.PAS (donor hits 6/53.19) |
| `OVL06` | **`GETLOGIN`** | `LINEAGE` | Forum/TCS GETLOGIN.PAS (donor hits 10/91.72) |
| `OVL07` | **`INIT`** | `LINEAGE` | Forum/TCS INIT.PAS (donor hits 10/105.75) |
| `OVL08` | **`EMPTY08`** | `INFERRED` | 5-byte empty-init unit |
| `OVL10` | **`EMPTY10`** | `INFERRED` | 5-byte empty-init unit |
| `OVL11` | **`ERRMSGS`** | `AUTHENTIC` | C.B. Falconer ERRMSGS 1.20 + CRASH.LOG exit hook |
| `OVL15` | **`TOP10`** | `LINEAGE` | Forum TOP10.PAS top-10 caller/poster/uploader lists |
| `OVL16` | **`INIT16`** | `INFERRED` | 10-byte startup init helper |
| `OVL17` | **`EPOCHINI`** | `INFERRED` | 28-byte init calling DMYtoDate(1,1,1970) |
| `OVL19` | **`CONFIGUR`** | `LINEAGE` | Forum/TCS CONFIGUR.PAS (donor hits 10/76.19) |
| `OVL20` | **`CONFMENU`** | `INFERRED` | Conference & area menus (MAIN/XFER/GFILE/PRIVATE.CNF) |
| `OVL21` | **`LANGSEL`** | `INFERRED` | Language & menu selector (LANGFILE.DAT) |
| `OVL22` | **`MSGREAD`** | `INFERRED` | Message base reading routines |
| `OVL23` | **`VOTING`** | `LINEAGE` | Forum/TCS VOTING.PAS (Voting Booth, BallotRec) |
| `OVL26` | **`DIRLIST`** | `INFERRED` | Directory listing (defaultdrive from Forum FILEXFER) |
| `OVL28` | **`NEWS`** | `INFERRED` | News bulletins (NewsRecord from Celerity RECORDS.PAS) |
| `OVL30` | **`NUV`** | `LINEAGE` | Forum/LSD NUV.PAS (New-User Voting + transfer accounting) |
| `OVL31` | **`MAINMENU`** | `LINEAGE` | Forum/TCS MAINMENU.PAS (main-menu utilities & auto-msg) |
| `OVL33` | **`DOORS`** | `LINEAGE` | Forum/TCS DOORS.PAS (door management, DoorRecord) |
| `OVL34` | **`ONELINER`** | `LINEAGE` | Vision-X/Vision-2 ONELINER.PAS (one-liners & graffiti) |
| `OVL35` | **`DIALDIR`** | `INFERRED` | Dialing directory & outgoing modem calls |
| `OVL39` | **`MSGIO`** | `INFERRED` | Message file I/O (TCS GENTYPES message record) |
| `OVL40` | **`DROPFILE`** | `INFERRED` | Door drop-file writers (DORINFO1.DEF, DOOR.SYS, CHAIN.TXT) |
| `OVL41` | **`ARTGAL`** | `INFERRED` | Art Gallery (ArtRecord from Celerity RECORDS.PAS) |
| `OVL42` | **`PROTOCOL`** | `LINEAGE` | Transfer protocol receive/send backend |
| `OVL45` | **`ARCLIST`** | `INFERRED` | DOS wildcard matching, archive listing & archive wrappers |
| `OVL46` | **`MODEMCMD`** | `INFERRED` | Modem command strings (sendmodemstr from TCS) |
| `OVL47` | **`LINEEDIT`** | `LINEAGE` | Forum/TCS/Vision-2 LINEEDIT.PAS |
| `OVL48` | **`STATMENU`** | `INFERRED` | System status & caller displays (Forum status menu) |
| `OVL50` | **`ANSIEDIT`** | `LINEAGE` | Full-screen message editor |
| `OVL51` | **`MSGBASE`** | `INFERRED` | Message-base index & text data access |
| `OVL52` | **`TVSTRM1`** | `INFERRED` | Turbo Vision Objects stream/collection helpers #1 |
| `OVL53` | **`TVSTRM2`** | `INFERRED` | Turbo Vision Objects stream/collection helpers #2 |
| `OVL54` | **`FILEXIST`** | `INFERRED` | Exist(FN: PathStr) (GetFAttr/DosError) |
| `OVL55` | **`CELMENU`** | `INFERRED` | CELMENU.INI menu sections, requirements & boxed display |
| `OVL56` | **`SCRCHAT`** | `INFERRED` | Scripted chat robot (CHATSCR.<n>) |
| `OVL57` | **`CHATSTUF`** | `LINEAGE` | Forum CHATSTUF.PAS single-window sysop chat |
| `OVL58` | **`FSCHAT`** | `INFERRED` | Full-screen split sysop chat (derived from CHATSTUF) |
| `OVL59` | **`UTILLAUN`** | `INFERRED` | Celerity external utility launcher (TTT5 window menu) |
| `OVL64` | **`ABOUT`** | `LINEAGE` | Forum/TCS ABOUT.PAS (About panel & user stats) |
| `OVL65` | **`CALLOG`** | `INFERRED` | Caller & activity logs (CallerLogRec, TCS SUBS1 lineage) |
| `OVL66` | **`USERRET`** | `LINEAGE` | TCS 1.50 USERRET.PAS adapted for Celerity UserRec |
| `OVL67` | **`MAILRET`** | `LINEAGE` | TCS MAILRET.PAS mail index routines (MsgIndexRec) |
| `OVL68` | **`SYSLOG`** | `INFERRED` | System-log descriptions (Records.LogRec) |
| `OVL69` | **`BACKSCRL`** | `INFERRED` | Disk-backed TCS backscroll buffer |
| `OVL70` | **`SUBS1`** | `LINEAGE` | TCS SUBS1.PAS file-close, hangup & DOS swap (CELSWAP.$$$) |
| `OVL71` | **`ERRTEXT`** | `INFERRED` | DOS, Pascal & APro error text lookup table (paired with ERRMSGS) |
| `OVL73` | **`TASKER`** | `LINEAGE` | Vision-X/Joel Bergen TASKER.PAS (DESQview/Windows/OS2 yield) |
| `OVL74` | **`APPORT2`** | `INFERRED` | APro 1.12 port housekeeping helpers |
| `OVL76` | **`WINDOWS`** | `LINEAGE` | TCS 1.50 WINDOWS.PAS |
| `OVL77` | **`SYSAVAIL`** | `INFERRED` | Sysop availability schedule cases (TCS SUBS1 lineage) |
| `OVL78` | **`TITLEPG`** | `LINEAGE` | Forum TITLEPG.PAS local CRT title page |
| `OVL79` | **`CURSOR`** | `INFERRED` | INT 10h CursorOff/CursorOn/GetScreenMode |
| `OVL83` | **`ACS`** | `LINEAGE` | Forum/Vision-2 ACS.PAS access expression parser |
| `OVL84` | **`GENSUBS`** | `LINEAGE` | Forum/TCS GENSUBS.PAS shared string/date/mail helpers |
| `OVL14` | **`FILEXFER`** | `LINEAGE` | File transfers (`File Request`, `xferstat`, `$010D`-byte `FileRec`, download/ratio/archive checks; ViSiON/2 `FILEXFER.PAS` counterpart) |
| `OVL27` | **`NODECHAT`** | `LINEAGE` | Multi-node chat (`Chatroom.`, `Chat.dat`, `_chat.nd`, direct chat/whispers/transcripts, 843 B mailbox record; ViSiON/2 `NODECHAT.PAS` counterpart) |
| `OVL44` | **`XFERUTIL`** | `INFERRED` | Transfer accounting, failed-file tracking, upload processing (`VerifyTransferAreas`, `fileinfo.dir`, `slowcmnt.BAT`, `$$upload.des`) |
| `OVL09` | **`FILENET`** | `INFERRED` | FileNet host sessions, call requests, and send/receive descriptor files. |
| `OVL18` | **`QWKMAIL`** | `INFERRED` | CelMail QWK packet generation and posting, with `CONTROL.DAT`, `MESSAGES.DAT`, and `WELCOME.OFF`. |
| `OVL24` | **`FILELIST`** | `INFERRED` | Area, section, conference, and master file listings, including hard-copy export. |
| `OVL37` | **`INFOSCR`** | `INFERRED` | Robert Enquist Infoscript interpreter with a stack of `.INF` files. |
| `OVL12` | **`MENUCMD`** | `INFERRED` | Menu command dispatch and global, conference, message, and transfer newscans. |
| `OVL13` | **`CONFEDIT`** | `INFERRED` | Creates and edits conference items, including message bases and transfer areas. |
| `OVL25` | **`FILEUTIL`** | `INFERRED` | Bulk file moves, deletion, offline cleanup, and transfer point reassignment. |
| `OVL29` | **`USERXFER`** | `INFERRED` | Edits per-user transfer counts, rates, ratios, and daily limits. |
| `OVL32` | **`USEREDIT`** | `INFERRED` | User administration, access flags, and user level editing. |
| `OVL36` | **`NEWUSER`** | `INFERRED` | New-user validation and questions, phone checks, and required information forms. |
| `OVL38` | **`EMAIL`** | `INFERRED` | Private mail, netmail addressing, return receipts, and message export. |
| `OVL43` | **`FILEAREA`** | `INFERRED` | Transfer-area records and editing, file listings, and upload validation. |
| Program entry | **`CELERITY`** | `AUTHENTIC` | Shipped executable name and program identity. |
| Resident startup | **`INITOVR`** | `LINEAGE` | Forum and TCS overlay manager initialization unit. |
| APro communications | **`APPORT`** | `AUTHENTIC` | TurboPower Async Professional port-control unit. |
| APro communications | **`APUART`** | `AUTHENTIC` | TurboPower Async Professional UART unit. |
| APro communications | **`APTIMER`** | `AUTHENTIC` | TurboPower Async Professional timer unit. |
| APro communications | **`APMISC`** | `AUTHENTIC` | TurboPower Async Professional miscellaneous helpers. |
| TechnoJock library | **`NESTTTT5`** | `AUTHENTIC` | Unit name from TechnoJock’s Turbo Toolkit 5.01 source. |
| TechnoJock library | **`PULLTTT5`** | `AUTHENTIC` | Unit name from TechnoJock’s Turbo Toolkit 5.01 source. |
| TechnoJock library | **`DIRTTT5`** | `AUTHENTIC` | Unit name from TechnoJock’s Turbo Toolkit 5.01 source. |
| TechnoJock library | **`LISTTTT5`** | `AUTHENTIC` | Unit name from TechnoJock’s Turbo Toolkit 5.01 source. |
| TechnoJock library | **`READTTT5`** | `AUTHENTIC` | Unit name from TechnoJock’s Turbo Toolkit 5.01 source. |
| TechnoJock library | **`MENUTTT5`** | `AUTHENTIC` | Unit name from TechnoJock’s Turbo Toolkit 5.01 source. |
| TechnoJock library | **`STRNTTT5`** | `AUTHENTIC` | Unit name from TechnoJock’s Turbo Toolkit 5.01 source. |
| TechnoJock library | **`WINTTT5`** | `AUTHENTIC` | Unit name from TechnoJock’s Turbo Toolkit 5.01 source. |
| TechnoJock library | **`KEYTTT5`** | `AUTHENTIC` | Unit name from TechnoJock’s Turbo Toolkit 5.01 source. |
| TechnoJock library | **`FASTTTT5`** | `AUTHENTIC` | Unit name from TechnoJock’s Turbo Toolkit 5.01 source. |

The inferred names for former slots OVL12, OVL13, OVL25, OVL29, OVL32, OVL36, OVL38, and OVL43 use evidence from the overlay bytes, their call sites, and the messages referenced in the Celerity 2.04r distribution’s `LANGUAGE.LNI` and `LANGUAGE.LNG`.
