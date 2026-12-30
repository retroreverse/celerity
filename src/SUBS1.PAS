{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit SUBS1;
{File-close and hangup helpers from TCS SUBS1.}

interface

uses Dos, Crt, Records, Vars, ApPort, ApPort2, MODEM, GENSUBS, GenTypes;

type Path80 = String[80];
     Path128 = String[128];

  ChatKey = record
  Code: Char;
  Extended: Boolean;
end;

procedure setscreen(Mode: Byte);
procedure tampermsg;
function issysop(Bit: LongInt): Boolean;

function timetill(Value: SStr): Integer;
function timetillevent: Integer;
procedure tab(Value: Path128; Width: Integer);

type
  SwapExecFunc = function(Path, Params: String): Word;
  SwapInitFunc = function(LastToSave: Pointer; SwapFileName: String): Boolean;
  SwapDoneProc = procedure;

var
  {The main program assigns these to ExecSwap, which must link last.}
  SwapExec: SwapExecFunc;
  SwapInit: SwapInitFunc;
  SwapDone: SwapDoneProc;

  {Bounds of the node-state block saved to and loaded from kau.Dat. As in
   Forum's readdataarea/writedataarea, the file holds every byte from
   FirstVariable up to LastVariable. Their owning units are not known;
   they sit at DS:4ED2 and DS:C855.}

function yes: Boolean;
function yesno(Value: Boolean): SStr;
procedure TextClose(var F: Text);
procedure close(var FF);

function hungupon: Boolean;

function keyhit: Boolean;
function bioskey: Char;

procedure bioschatkey(var Key: ChatKey);
procedure ensureclosed;
function IsOpen(var FF): Boolean;
function swapexecstatus(Path, Params: String): Word;
procedure swapexecute(Path, Params: String; Mode: Byte);
function wordreal(Value: Integer): Real;
procedure runcommand(RedirectOutput: Boolean; CommandLine: String; var ExitStatus: Word);
procedure execcomcom;
procedure clearbreak;
procedure WriteDataArea;
procedure ReadDataArea;
function timemins(Value: SStr): Integer;
function drivespace(Path: Path80): String;
procedure resettimeout;
procedure setnodestatus(Activity: Byte);
procedure initnodelist;
function drivefree(Path: Path80): LongInt;
function checksumexe(Mask: Byte): LongInt;
function checkkey(Mask: Byte): Boolean;
function daystoexpire: Integer;
procedure readsetup;
procedure slicedelay(Milliseconds: Word);
function makedir(Path: String): Boolean;

implementation

uses TASKER, MAINCORE, WINDOWS, TITLEPG, WinTTT5, FastTTT5;

procedure setscreen(Mode: Byte);
begin
  case Mode of
    0,1,2,3,7: TextMode(Mode);
    10: if Setup.AdjustDisplay and Setup.UseEGA then begin
          if CurrentUser.DisplayLen>25 then
            if Setup.Monochrome then TextMode($102) else TextMode($103)
          else
            if Setup.Monochrome then TextMode(2) else TextMode(3)
        end else
          if Setup.UseEGA and Setup.Monochrome then TextMode($102)
          else if Setup.UseEGA then TextMode($103)
          else if Setup.Monochrome then TextMode(7)
          else TextMode(3);
    11: if Setup.Monochrome then TextMode(7) else TextMode(3);
  else
    TextMode(Mode)
  end;
  InitWinds;
  DisplayLines:=Succ(Hi(WindMax));
  InitFastTTT;
  OutputLineCount:=1;
  case TerminalEmulation of
    5: SendAnsiChar(#12);
    4: begin
         SendChar(#27);
         SendChar('[');
         SendChar('2');
         SendChar('J')
       end;
    3: begin
         SendChar(#27);
         SendChar('[');
         SendChar('0');
         SendChar('J')
       end;
    2,1: begin
           SendChar(#27);
           SendChar('[');
           SendChar('2');
           SendChar('J')
         end;
    0: SendChar(#12)
  end;
  DirectVideo:=systype in [0,2]
end;

procedure tampermsg;
var
  Index: Word;
  MessageText: String;
begin
  MessageText:='!retsiger ot posys ruoy lleT  !detpurroc ytireleC ';
  for Index:=Length(MessageText) downto 1 do
    SendChar(MessageText[Index])
end;

function issysop(Bit: LongInt): Boolean;
begin
  issysop:=(SysopFlagsEnabled and flagset(Bit,CurrentUser.SysopFlags)) or TempSysop
end;

function timemins(Value: SStr): Integer;
var Hours, Minutes, Total: Integer;
    Suffix: Char;
begin
  Hours:=valu(Copy(Value,1,Pos(':',Value)-1));
  Value:=Copy(Value,Pos(':',Value)+1,Length(Value)-Pos(':',Value));
  Suffix:=UpCase(Value[Length(Value)-1]);
  Minutes:=valu(Copy(Value,1,2));
  if UpCase(Suffix)='P' then Hours:=Hours+12;
  Total:=Hours*60+Minutes;
  timemins:=Total
end;

function timetill(Value: SStr): Integer;
var Minutes: Integer;
begin
  if Value='' then Minutes:=1440
  else Minutes:=timemins(Value)-timer;
  if Minutes<0 then Minutes:=Minutes+1440;
  repeat
    if Minutes>1440 then Minutes:=Minutes-1440
  until Minutes<1441;
  timetill:=Minutes
end;

function timetillevent: Integer;
var Unused: Boolean;
    Minutes: Integer;
begin
  Unused:=False;
  Minutes:=250;
  if timetill(Setup.EventTime)<TimeLeft then
    Minutes:=timetill(Setup.EventTime);
  if timetill(Setup.BackTime)<TimeLeft then
    Minutes:=timetill(Setup.BackTime);
  timetillevent:=Minutes
end;

procedure tab(Value: Path128; Width: Integer);
var I: Integer;
begin
  Write(Value);
  for I:=Length(Value) to Width-1 do
    if PadWithDots then Write('.') else Write(' ');
  PadWithDots:=False
end;

function yes: Boolean;
begin
  if Length(LastInput)=0 then yes:=False
  else yes:=UpCase(LastInput[1])='Y'
end;

function yesno(Value: Boolean): SStr;
begin
  if Value then yesno:='Yes'
  else yesno:='No'
end;

function IsOpen(var FF): Boolean;
var F: Dos.FileRec absolute FF;
begin
  IsOpen:=F.Handle<>0
end;

procedure TextClose (var f:text);
var n:integer;
    fi:TextRec absolute f;
begin
  if IsOpen(f)
    then system.close (f);
  fi.handle:=0;
  n:=ioresult
end;

procedure close (var ff);
var f:file absolute ff;
    fi:Dos.FileRec absolute ff;
    n:integer;
begin
  if IsOpen(f)
    then system.close (f);
  fi.handle:=0;
  n:=ioresult;
end;

function hungupon: Boolean;
begin
  hungupon:=ForceHangup or (Online and not Carrier)
end;

function keyhit: Boolean;
var Reg: Registers;
begin
  Reg.AH:=1;
  Intr($16,Reg);
  keyhit:=(Reg.Flags and $40)=0
end;

function bioskey: Char;
var Reg: Registers;
begin
  Reg.AH:=0;
  Intr($16,Reg);
  if Reg.AL=0 then bioskey:=Chr(Reg.AH+$80)
  else bioskey:=Chr(Reg.AL)
end;

procedure bioschatkey(var Key: ChatKey);
var Reg: Registers;
begin
  Key.Extended:=False;
  Reg.AH:=0;
  Intr($16,Reg);
  if Reg.AL=0 then begin
    Key.Code:=Chr(Reg.AH);
    Key.Extended:=True
  end else Key.Code:=Chr(Reg.AL)
end;

procedure ensureclosed;
begin
end;

function swapexecstatus(Path, Params: String): Word;
var
  ExecStatus: Word;
  Unused: String;
begin
  if Pos('.BAT',UpString(Path))>0 then begin
    Params:=' /c '+Path+Params;
    Path:=GetEnv('COMSPEC')
  end;
  if Setup.UseCom<>0 then DeactivatePort(P,True);
  if not SwapInit(HeapPtr,Setup.Node_Dir+'CELSWAP.$$$') then begin
    SwapVectors;
    Exec(Path,Params);
    swapexecstatus:=DosError;
    SwapVectors
  end else begin
    SwapVectors;
    ExecStatus:=SwapExec(Path,Params);
    ExecStatus:=DosExitCode;
    SwapDone;
    SwapVectors;
    swapexecstatus:=ExecStatus
  end;
  if Setup.UseCom<>0 then ActivatePort(P,True);
  if Setup.UART16550 then EnableFIFO(True)
end;

procedure swapexecute(Path, Params: String; Mode: Byte);
var
  ExecStatus: Word;
begin
  if Pos('.BAT',UpString(Path))>0 then begin
    Params:=' /c '+Path+Params;
    Path:=GetEnv('COMSPEC')
  end;
  if Setup.UseCom<>0 then DeactivatePort(P,True);
  if not SwapInit(HeapPtr,Setup.Node_Dir+'CELSWAP.$$$') then begin
    SwapVectors;
    Exec(Path,Params);
    ExecStatus:=DosError;
    SwapVectors
  end else begin
    SwapVectors;
    ExecStatus:=SwapExec(Path,Params);
    ExecStatus:=DosExitCode;
    SwapDone;
    SwapVectors
  end;
  if Setup.UseCom<>0 then ActivatePort(P,True);
  if Setup.UART16550 then EnableFIFO(True)
end;

procedure runcommand(RedirectOutput: Boolean; CommandLine: String; var ExitStatus: Word);
var
  Batch: Text;
  Unused: array[1..260] of Byte;
  Index: Integer;
  UnusedByte: Byte;
begin
  changedir(Setup.Node_Dir);
  if CommandLine<>'' then begin
    repeat
      Index:=Pos('%1',UpString(CommandLine));
      if Index>0 then
        CommandLine:=Copy(CommandLine,1,Index-1)+StrInt(Setup.UseCom)
                    +Copy(CommandLine,Index+2,Length(CommandLine)-Index)
    until Index=0;
    repeat
      Index:=Pos('%2',UpString(CommandLine));
      if Index>0 then
        CommandLine:=Copy(CommandLine,1,Index-1)+strlong(Setup.LockedDTERate)
                    +Copy(CommandLine,Index+2,Length(CommandLine)-Index)
    until Index=0;
    repeat
      Index:=Pos('%3',UpString(CommandLine));
      if Index>0 then
        CommandLine:=Copy(CommandLine,1,Index-1)+strlong(CurrentUser.UserID)
                    +Copy(CommandLine,Index+2,Length(CommandLine)-Index)
    until Index=0;
    repeat
      Index:=Pos('%4',UpString(CommandLine));
      if Index>0 then
        CommandLine:=Copy(CommandLine,1,Index-1)+StrInt(Setup.BBSNode)
                    +Copy(CommandLine,Index+2,Length(CommandLine)-Index)
    until Index=0;
    repeat
      Index:=Pos('%5',UpString(CommandLine));
      if Index>0 then
        CommandLine:=Copy(CommandLine,1,Index-1)+'"'+CurrentUser.Handle+'"'
                    +Copy(CommandLine,Index+2,Length(CommandLine)-Index)
    until Index=0
  end;
  if RedirectOutput then begin
    Assign(Batch,'tempshel.bat');
    Rewrite(Batch);
    Writeln(Batch,CommandLine);
    TextClose(Batch);
    close(Batch);
    CommandLine:='tempshel.bat'
  end;
  if CommandLine<>'' then CommandLine:='/e:512 /c '+CommandLine;
  if Setup.UseCom<>0 then DeactivatePort(P,True);
  if not SwapInit(HeapPtr,Setup.Node_Dir+'CELSWAP.$$$') then begin
    SwapVectors;
    Exec(GetEnv('COMSPEC'),CommandLine);
    ExitStatus:=DosError;
    SwapVectors
  end else begin
    SwapVectors;
    ExitStatus:=SwapExec(GetEnv('COMSPEC'),CommandLine);
    ExitStatus:=DosExitCode;
    SwapDone;
    SwapVectors
  end;
  if RedirectOutput then Erase(Batch);
  if Setup.UseCom<>0 then ActivatePort(P,True);
  changedir(Setup.Node_Dir)
end;

procedure execcomcom;
var UnusedFile: File;
    UnusedWords: array[1..2] of Word;
    ExitStatus: Word;
    Unused: Word;
begin
  SaveScreen(2);
  Write(Setup.WaitText);
  TextColor(7);
  TextBackground(0);
  ClrScr;
  Writeln(Usr,'Type EXIT to return to Celerity');
  TextColor(7);
  runcommand(False,'',ExitStatus);
  setscreen(10);
  RestoreScreen(2);
  DisposeScreen(2)
end;

procedure clearbreak;
begin
  UserBreak:=False;
  xpressed:=False;
  dontstop:=False;
  AbortOutput:=False
end;

procedure ReadDataArea;
var
  F: file of Byte;
begin
  Assign(F,Setup.Node_Dir+'kau.Dat');
  Reset(F);
  if IOResult<>0 then UNum:=-1
  else begin
    Dos.FileRec(F).RecSize:=Ofs(LastVariable)-Ofs(FirstVariable);
    Read(F,FirstVariable);
    close(F)
  end
end;

procedure WriteDataArea;
var
  F: file of Byte;
begin
  Assign(F,Setup.Node_Dir+'kau.Dat');
  Rewrite(F);
  Dos.FileRec(F).RecSize:=Ofs(LastVariable)-Ofs(FirstVariable);
  Write(F,FirstVariable);
  close(F)
end;

{Door callers use the existing swap-aware executor. The full command
 parsing and DOS output redirection are part of the remaining SUBS1 work.}
function wordreal(Value: Integer): Real;
begin
  if Value>=0 then wordreal:=Value
  else wordreal:=Value+65536.0
end;

function drivespace(Path: Path80): String;
var
  Unused: Word;
  Regs: Registers;
  ClusterBytes, FreeSpace, TotalSpace: Real;
  Summary: String;
begin
  Summary:='';
  Regs.AH:=$36;
  Regs.DL:=Ord(UpCase(Path[1]))-64;
  Intr($21,Regs);
  if LongInt(Regs.AX)=-1 then begin
    Summary:='Invalid Drive';
    drivespace:=Summary
  end else begin
    ClusterBytes:=wordreal(Regs.AX)*wordreal(Regs.CX);
    FreeSpace:=ClusterBytes*wordreal(Regs.BX);
    TotalSpace:=ClusterBytes*wordreal(Regs.DX);
    FreeSpace:=FreeSpace/1024;
    TotalSpace:=TotalSpace/1024;
    if FreeSpace>1024 then
      Summary:=strlong(Trunc(FreeSpace/1024))+'M'
    else
      Summary:=strlong(Trunc(FreeSpace))+'k';
    if TotalSpace>8192 then
      Summary:=Summary+' out of '+strlong(Trunc(TotalSpace/1024))+'M'
    else
      Summary:=Summary+' out of '+strlong(Trunc(TotalSpace))+'k';
    drivespace:=Summary
  end
end;

procedure resettimeout;
begin
  NodeTimeout:=1500
end;

procedure setnodestatus(Activity: Byte);
var
  F: File of NodeIDRec;
  Previous: NodeIDRec;
begin
  SavedNodeActivity:=NodeStatus.Activity;
  if Setup.BBSNode<>0 then begin
    Assign(F,Setup.Multi_Dir+'Nodelist.nod');
    Reset(F);
    Seek(F,Setup.BBSNode);
    Read(F,Previous);
    NodeStatus.Activity:=Activity;
    NodeStatus.Update:=now;
    NodeStatus.NodeDescript:=Setup.NodeName;
    if Stealth or issysop(9) then begin
      NodeStatus.Activity:=2;
      NodeStatus.Update:=Previous.Update
    end;
    Seek(F,Setup.BBSNode);
    Write(F,NodeStatus);
    close(F)
  end
end;

procedure initnodelist;
var
  F: File of NodeIDRec;
  EmptyNode: NodeIDRec;
  Node: Byte;
  Unused: array[1..80] of Byte;
begin
  Assign(F,Setup.Multi_Dir+'Nodelist.nod');
  Rewrite(F);
  EmptyNode.Username:='Nobody';
  EmptyNode.ChatAvail:=False;
  EmptyNode.ChatRequest:=0;
  EmptyNode.Activity:=0;
  EmptyNode.Update:=now;
  for Node:=0 to 1 do begin
    Seek(F,Node);
    Write(F,EmptyNode)
  end;
  close(F)
end;

function drivefree(Path: Path80): LongInt;
var DriveLetter: Char;
    DriveNumber: Byte;
begin
  DriveLetter:=UpCase(Path[1]);
  DriveNumber:=Ord(DriveLetter)-64;
  drivefree:=DiskFree(DriveNumber)
end;

function checksumexe(Mask: Byte): LongInt;
var
  F: File;
  Count: Word;
  Buffer: array[1..2048] of Byte;
  Total, Sum, Index: LongInt;
  OldMode: Byte;
begin
  OldMode:=FileMode;
  FileMode:=0;
  Total:=0;
  Assign(F,'celerity.exe');
  Reset(F,1);
  repeat
    BlockRead(F,Buffer,SizeOf(Buffer),Count);
    Sum:=0;
    for Index:=1 to Count do
      Sum:=Sum+(Buffer[Index] and Mask);
    Total:=Total+Sum
  until Count=0;
  close(F);
  Assign(F,'celerity.ovr');
  Reset(F,1);
  repeat
    BlockRead(F,Buffer,SizeOf(Buffer),Count);
    Sum:=0;
    for Index:=1 to Count do
      Sum:=Sum+(Buffer[Index] and Mask);
    Total:=Total+Sum
  until Count=0;
  close(F);
  FileMode:=OldMode;
  checksumexe:=Total
end;

function checkkey(Mask: Byte): Boolean;
var
  F: File;
  Count: Word;
  Buffer: array[1..512] of Byte;
  Total, Sum, Index: LongInt;
  OldMode: Byte;
  Unused: array[1..10] of Byte;
begin
  OldMode:=FileMode;
  FileMode:=0;
  Total:=0;
  checkkey:=False;
  if not exist('celerity.key') then Exit;
  Assign(F,'celerity.key');
  Reset(F,1);
  repeat
    BlockRead(F,Buffer,SizeOf(Buffer),Count);
    Sum:=0;
    for Index:=1 to Count do
      if (Index<253) or (Index>256) then
        Sum:=Sum+(Buffer[Index] and Mask);
    Total:=Total+Sum
  until Count=0;
  Seek(F,252);
  BlockRead(F,Sum,SizeOf(Sum));
  close(F);
  FileMode:=OldMode;
  checkkey:=Total=Sum;
  if Total<>Sum then begin end
end;

function daystoexpire: Integer;
var
  Year, Month, Day, DayOfWeek: Word;
  ExpiryDate, Today: LongInt;
begin
  GetDate(Year,Month,Day,DayOfWeek);
  ExpiryDate:=ExpiryDay+ExpiryMonth*30+(ExpiryYear+1990)*365;
  Today:=Year*365+Month*30+Day;
  daystoexpire:=ExpiryDate-Today
end;

procedure readsetup;
var
  F: File;
  UnusedFile: File;
  Count: LongInt;
  Error: Word;
begin
  if exist('SETUP.DAT') then begin
    Assign(F,'setup.dat');
    repeat
      Reset(F,1);
      Error:=IOResult;
      if Error<>0 then Writeln('Error ',Error,' reading setup.  Re-reading.')
    until Error=0;
    Count:=FileSize(F);
    BlockRead(F,Setup,Count);
    close(F)
  end else begin
    Writeln('SETUP.DAT not found!  Create with SETUP.EXE');
    Halt
  end
end;

{Forum and TCS SUBS1 save the session's contiguous node data area.}
procedure slicedelay(Milliseconds: Word);
begin
  TimeSlice;
  Delay(Milliseconds)
end;

function makedir(Path: String): Boolean;
var Unused: Word;
begin
  if Path[Length(Path)]='\' then Dec(Path[0]);
  MkDir(Path);
  makedir:=IOResult=0
end;

begin
  PipeSeen:=False;
  InPipe:=False;
  PipeFlag:=False;
  RepeatOn:=False;
  ShowTitle:=False;
  InstantLogon:=False;
  NewDay:=False;
  BiosTicks:=Ptr(0,$046C)
end.
