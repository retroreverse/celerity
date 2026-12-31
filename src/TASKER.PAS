{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit TASKER;

{Multitasker detection and yielding. The DESQview interrupt routines follow
 Joel Bergen's DESQview support unit. TimeSlice follows Illusion's MTASK.}

interface

uses Crt, Dos, ApPort, GenTypes;

const
  TaskerInit0602 : array[0..7] of Byte = ($80,$FE,$17,$00,$00,$00,$00,$00);
  Ticks : LongInt = 0;
  TaskerInit0610 : array[0..5] of Byte = ($00,$00,$00,$00,$05,$00);
  LastSlice : LongInt = 0;
  DvPauseRegs : Registers = (AX:$1000; BX:0; CX:0; DX:0; BP:0; SI:0; DI:0; DS:0; ES:0; Flags:0);
  DvBeginRegs : Registers = (AX:$DE1C; BX:0; CX:0; DX:0; BP:0; SI:0; DI:0; DS:0; ES:0; Flags:0);
  DvEndRegs : Registers = (AX:$101C; BX:0; CX:0; DX:0; BP:0; SI:0; DI:0; DS:0; ES:0; Flags:0);
  WinPauseRegs : Registers = (AX:$1680; BX:0; CX:0; DX:0; BP:0; SI:0; DI:0; DS:0; ES:0; Flags:0);
  WinBeginRegs : Registers = (AX:$1681; BX:0; CX:0; DX:0; BP:0; SI:0; DI:0; DS:0; ES:0; Flags:0);
  WinEndRegs : Registers = (AX:$1682; BX:0; CX:0; DX:0; BP:0; SI:0; DI:0; DS:0; ES:0; Flags:0);

var
  systype : Byte;  { Systype in TASKER }
  OSVersion : Word;  { Os version in TASKER }
  OSName : String;  { Os name in TASKER }
  MultiTasking : Boolean;  { Multi tasking flag }
  InDosOfs, InDosSeg : Word;  { In DOS ofs and in DOS seg }
  InDos : ^Byte absolute InDosOfs;  { Pointer to in DOS storage }
  TaskYield, BeginCritical, EndCritical : procedure;  { Task yield, begin critical and end critical }

procedure TimeSlice;
procedure NullProc;
procedure Dv_Pause;
procedure Dv_Begin_Critical;
function Dv_There : Boolean;
procedure Dv_End_Critical;
procedure WinPause;
procedure WinBeginCritical;
function DetectNT : Boolean;
function DetectWindows : Boolean;
procedure WinEndCritical;
procedure DetectDos;
procedure GetInDos;
procedure DosIdle;

implementation

{ Leave the caller state unchanged in this empty hook. }
procedure NullProc;
begin
end;

{ Update LastSlice during Dv_Pause. }
procedure Dv_Pause;
begin
  if Ticks - LastSlice >= YieldInterval then begin
    Intr($15, DvPauseRegs);
    LastSlice := Ticks;
  end;
end;

{ Enter a DESQview critical section. }
procedure Dv_Begin_Critical;
begin
  Intr($15, DvBeginRegs);
end;

{ Leave the DESQview critical section. }
procedure Dv_End_Critical;
begin
  Intr($15, DvEndRegs);
end;

{ Update systype and OSVersion during Dv_There. }
function Dv_There : Boolean;
var
  Reg : Registers;  { Reg for Dv_There }
begin
  Reg.AX := $2B01;
  Reg.CX := $4445;
  Reg.DX := $5351;
  Intr($21, Reg);
  if Reg.AL <> $FF then begin
    systype := 1;
    OSVersion := Reg.BX;
    MultiTasking := True;
    TaskYield := Dv_Pause;
    BeginCritical := Dv_Begin_Critical;
    EndCritical := Dv_End_Critical;
    Str(Reg.BH + Reg.BL / 100:0:2, OSName);
    OSName := 'DESQview ' + OSName;
    Dv_There := True;
    Reg.ES := $B800;
    Reg.DI := 0;
    Reg.AH := $FE;
    Intr($10, Reg);
  end else
    Dv_There := False;
end;

{ Update LastSlice during WinPause. }
procedure WinPause;
begin
  if Ticks - LastSlice >= YieldInterval then begin
    Intr($2F, WinPauseRegs);
    LastSlice := Ticks;
  end;
end;

{ Enter a Windows critical section. }
procedure WinBeginCritical;
begin
  Intr($2F, WinBeginRegs);
end;

{ Leave the Windows critical section. }
procedure WinEndCritical;
begin
  Intr($2F, WinEndRegs);
end;

{ Update systype and OSVersion during DetectNT. }
function DetectNT : Boolean;
var
  Reg : Registers;  { Reg for DetectNT }
begin
  if GetEnv('OS') = 'Windows_NT' then begin
    systype := 4;
    OSVersion := Reg.AL;
    MultiTasking := True;
    TaskYield := WinPause;
    BeginCritical := WinBeginCritical;
    EndCritical := WinEndCritical;
    OSVersion := 2;
    Str(Reg.AL + Reg.AH / 100:0:2, OSName);
    OSName := 'Windows NT ' + OSName;
    DetectNT := True;
  end;
end;

{ Update systype and OSVersion during DetectWindows. }
function DetectWindows : Boolean;
var
  Reg : Registers;  { Reg for DetectWindows }
begin
  Reg.AX := $1600;
  Intr($2F, Reg);
  if Reg.AL in [0..1, $80, $FF] then
    DetectWindows := False
  else begin
    systype := 3;
    OSVersion := Reg.AL;
    MultiTasking := True;
    TaskYield := WinPause;
    BeginCritical := WinBeginCritical;
    EndCritical := WinEndCritical;
    Str(Reg.AL + Reg.AH / 100:0:2, OSName);
    OSName := 'Windows ' + OSName;
    DetectWindows := True;
  end;
end;

{ Yield processor time to other tasks. }
procedure DosIdle;
begin
  asm
    int 28h
  end;
end;

{ Update MultiTasking and systype during DetectDos. }
procedure DetectDos;
var
  Reg : Registers;  { Reg for DetectDos }
begin
  MultiTasking := False;
  Reg.AX := $3001;
  Intr($21, Reg);
  if (Reg.AL = 10) or (Reg.AL = 20) then begin
    systype := 4;
    if Reg.AL = 10 then begin
      OSVersion := 1;
      OSName := 'OS/2 1.x';
    end else begin
      OSVersion := 2;
      OSName := 'OS/2 2.x';
    end;
    TaskYield := WinPause;
    BeginCritical := NullProc;
    EndCritical := NullProc;
  end else begin
    OSVersion := Reg.AX;
    Str(Reg.AL + Reg.AH / 100:0:2, OSName);
    OSName := 'DOS ' + OSName;
    BeginCritical := NullProc;
    EndCritical := NullProc;
    if Reg.AL = 5 then begin
      systype := 2;
      TaskYield := WinPause;
    end else begin
      systype := 0;
      TaskYield := DosIdle;
    end;
  end;
end;

{ Update InDosSeg and InDosOfs during GetInDos. }
procedure GetInDos;
var
  Reg : Registers;  { Reg for GetInDos }
begin
  Reg.AH := $34;
  Intr($21, Reg);
  InDosSeg := Reg.ES;
  InDosOfs := Reg.BX;
end;

{ Yield processor time to other tasks. }
procedure timeslice;
begin
  case systype of
    1:begin              { DV       - int $15 }
        asm
          mov  ax, 1000h
          int  15h
        end;
      end;
    2,3,4:
      begin              { WIN,OS/2 - int $2F }
        asm
          mov  ax, 1680h
          int  2fh
        end;
      end;
  end;
end;

begin
  GetInDos;
  if not (Dv_There or DetectWindows or DetectNT) then
    DetectDos;
  DirectVideo := systype in [0, 2];
end.
