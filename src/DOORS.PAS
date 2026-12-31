{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit DOORS;
{Door management. DOORS.PAS from TCS, Forum and Vision supplies the
 lineage. DoorRecord and the language message IDs are Celerity-specific.}

interface

uses Records;

type DoorPath = String[80];

procedure ExecuteDoor(Door: DoorRecord);
procedure PrintDoorEntry(Door: DoorRecord; Number: Byte);
function DoorCount(FileName: DoorPath): Byte;
procedure ListDoors(FileName: DoorPath);
procedure OpenDoor(SelectedDoor: Byte; FileName: DoorPath);
procedure ExecuteExternal(CommandLine: DoorPath);
procedure ShowDoorOptions(Door: DoorRecord);
procedure EditDoor(var Door: DoorRecord);
procedure CreateDoor(FileName: DoorPath);
procedure DeleteDoor(FileName: DoorPath);
procedure ChangeDoor(FileName: DoorPath);

implementation

uses Dos, Vars, DROPFILE, CALLOG, USERRET, SUBS1, ACS, GENSUBS, MAINCORE, LANGTEXT, TERMIO;

{ Execute door using setnodestatus. }
procedure ExecuteDoor(Door: DoorRecord);
var
  Reserved: array[1..168] of Byte;  { Reserved storage }
  ExitStatus: Word;  { Exit status for ExecuteDoor }
begin
  setnodestatus(12);
  UpdateUserStats(False);
  MakeDorInfo;
  MakeDoorSys;
  MakeChainTxt;
  close(UFile);
  if Door.BatchDoor then runcommand(False,Setup.Door_Dir+Door.CommandLine,ExitStatus)
  else runcommand(False,Door.CommandLine,ExitStatus);
  case DosError of
    0: ;
    8: ;
    162: Write(Txt(1505))
  end;
  ReadURec;
  settimeleft(Integer(CurrentUser.RemainingTimeCredit));
  ReadDataArea;
  setnodestatus(4)
end;

{ Print door entry. }
procedure PrintDoorEntry(Door: DoorRecord; Number: Byte);
begin
  Write(Txt5(1507,StrInt(Number),Door.Name,'',StrInt(Door.NumUsed),''))
end;

{ Count configured doors. }
function DoorCount(FileName: DoorPath): Byte;
var F: File of DoorRecord;  { File opened using FileName }
begin
  Assign(F,FileName);
  Reset(F);
  DoorCount:=FileSize(F);
  close(F)
end;

{ List doors using FSplit. }
procedure ListDoors(FileName: DoorPath);
var
  F: File of DoorRecord;  { File opened using FileName }
  Door: DoorRecord;  { Data read from F }
  I: Byte;
  Directory, BaseName, Extension: String;  { Directory, base name and extension for ListDoors }
begin
  FSplit(FileName,Directory,BaseName,Extension);
  if exist(Directory+BaseName+'.DAL') then
    showfile(Directory+BaseName+'.DAL')
  else begin
    Assign(F,FileName);
    if exist(FileName) then Reset(F)
    else begin
      Rewrite(F);
      close(F);
      Exit
    end;
    ansicls;
    Write(Txt(1482));
    for I:=1 to FileSize(F) do begin
      Seek(F,I-1);
      Read(F,Door);
      if check_ACS(CurrentUser,Integer(StatusBaud),Setup.BBSNode,TimeLeft,Door.Access) then PrintDoorEntry(Door,I);
      if I+1 mod (CurrentUser.DisplayLen-1)=0 then writeprompt
    end;
    close(F);
    Write(Txt(1483))
  end
end;

{ Open door and update Number. }
procedure OpenDoor(SelectedDoor: Byte; FileName: DoorPath);
var
  Number: Byte;  { Record position for F }
  F: File of DoorRecord;  { File opened using FileName }
  Door: DoorRecord;  { Data read from F }
begin
  if CurrentUser.HelpLevel>=2 then ListDoors(FileName);
  Number:=SelectedDoor;
  if SelectedDoor=0 then begin
    repeat
      writestr(Txt1(1484,StrInt(DoorCount(FileName)))+'*');
      Number:=valu(LastInput);
      if UpCase(LastInput[1])='L' then ListDoors(FileName);
      if UpCase(LastInput[1])='Q' then Exit
    until ((Number>0) and (Number<DoorCount(FileName)+1)) or hungupon
  end;
  if Number<=0 then Exit;
  if Number>=DoorCount(FileName)+1 then Exit;
  Assign(F,FileName);
  Reset(F);
  Seek(F,Number-1);
  Read(F,Door);
  if check_ACS(CurrentUser,Integer(StatusBaud),Setup.BBSNode,TimeLeft,Door.Access) then begin
    PrintDoorEntry(Door,Number);
    Inc(Door.NumUsed);
    Seek(F,Number-1);
    Write(F,Door);
    close(F);
    WriteSystemLog(9,1,Door.Name);
    ExecuteDoor(Door)
  end else close(F)
end;

{ Execute external and update Door.Name. }
procedure ExecuteExternal(CommandLine: DoorPath);
var Door: DoorRecord;  { Door for ExecuteExternal }
begin
  Door.Name:='<External>';
  Door.Access:='';
  Door.NumUsed:=0;
  Door.CommandLine:=CommandLine;
  Door.DoorType:=1;
  Door.BatchDoor:=False;
  WriteSystemLog(9,1,Door.Name);
  ExecuteDoor(Door)
end;

{ Show door options using ansicls. }
procedure ShowDoorOptions(Door: DoorRecord);
begin
  ansicls;
  Write(Txt1(1487,Door.Name));
  Write(Txt1(1488,Door.Access));
  case Door.DoorType of
    0: Write(Txt1(1489,'None'));
    1: Write(Txt1(1489,'DOOR.SYS / GAP'));
    2: Write(Txt1(1489,'DORINFO1.DEF / RBBS / QuickBBS'));
    3: Write(Txt1(1489,'CHAIN.TXT / WWIV'))
  end;
  Write(Txt1(1490,Door.CommandLine));
  if Door.BatchDoor then Write(Txt1(1491,'Yes'))
  else Write(Txt1(1491,'No'));
  Write(Txt1(1492,StrInt(Door.NumUsed)))
end;

{ Edit door and update Door.Name. }
procedure EditDoor(var Door: DoorRecord);
var Done: Boolean;  { Signals completion of the loop }
begin
  Done:=False;
  repeat
    ShowDoorOptions(Door);
    Writeln;
    writestr(Txt(1460)+'*');
    case valu(LastInput) of
      1: begin
        writestr(Txt(1496)+'*');
        if LastInput<>'' then Door.Name:=LastInput
      end;
      2: begin
        writestr(Txt(1497)+'*');
        if LastInput<>'' then Door.Access:=LastInput
      end;
      3: begin
        writestr(Txt(1498)+'*');
        if LastInput<>'' then Door.DoorType:=valu(LastInput)
      end;
      4: begin
        writestr(Txt(1499)+'*');
        if LastInput<>'' then Door.CommandLine:=LastInput
      end;
      5: begin
        Write(Txt(1500));
        if GetYN(False) then Door.BatchDoor:=True
        else Door.BatchDoor:=False
      end;
      6: begin
        writestr(Txt(1501)+'*');
        if LastInput<>'' then Door.NumUsed:=valu(LastInput)
      end
      else Done:=True
    end
  until Done or hungupon
end;

{ Change door and update Number. }
procedure ChangeDoor(FileName: DoorPath);
var
  Number, Reserved: Byte;  { Number and reserved for ChangeDoor }
  F: File of DoorRecord;  { File opened using FileName }
  Door: DoorRecord;  { Data read from F }
begin
  writestr(Txt1(1464,StrInt(DoorCount(FileName)))+'*');
  Number:=valu(LastInput);
  if UpCase(LastInput[1])='L' then ListDoors(FileName);
  if Number<=0 then Exit;
  if Number>DoorCount(FileName) then Exit;
  Assign(F,FileName);
  Reset(F);
  Seek(F,Number-1);
  Read(F,Door);
  EditDoor(Door);
  Seek(F,Number-1);
  Write(F,Door);
  close(F);
  WriteSystemLog(9,2,Door.Name)
end;

{ Create door using door.bat. }
procedure CreateDoor(FileName: DoorPath);
var
  Door: DoorRecord;  { Data written to F }
  F: File of DoorRecord;  { File opened using FileName }
  Reserved, Error: Word;  { Reserved storage }
begin
  Write(Txt(1503));
  if not GetYN(False) then Exit;
  Door.Name:='New Door';
  Door.Access:='';
  Door.BatchDoor:=False;
  Door.DoorType:=1;
  Door.NumUsed:=0;
  Door.CommandLine:='door.bat';
  EditDoor(Door);
  Assign(F,FileName);
  repeat
    close(F);
    Error:=ResetFile(File(F),SizeOf(Door),2);
    if Error=2 then Rewrite(F)
  until (Error=0) or hungupon;
  Seek(F,FileSize(F));
  Write(F,Door);
  close(F);
  WriteSystemLog(9,4,Door.Name)
end;

{ Delete door and update Number. }
procedure DeleteDoor(FileName: DoorPath);
var
  Number, I: Byte;  { Number and i for DeleteDoor }
  F: File of DoorRecord;  { File opened using FileName }
  Door: DoorRecord;  { Data read from F }
begin
  repeat
    writestr(Txt1(1357,StrInt(DoorCount(FileName)))+'*');
    Number:=valu(LastInput);
    if LastInput[1]='?' then ListDoors(FileName)
  until (LastInput<>'?') or hungupon;
  if (UpCase(LastInput[1])='Q') or (LastInput='') then Exit;
  if UpCase(LastInput[1])='L' then ListDoors(FileName);
  if (Number>0) and (Number<=DoorCount(FileName)) then begin
    Assign(F,FileName);
    Reset(F);
    Seek(F,Number-1);
    Read(F,Door);
    PrintDoorEntry(Door,Number);
    Write(Txt(1508));
    if GetYN(False) then begin
      WriteSystemLog(9,3,Door.Name);
      for I:=Number to FileSize(F)-1 do begin
        Seek(F,I);
        Read(F,Door);
        Seek(F,I-1);
        Write(F,Door)
      end;
      Seek(F,FileSize(F)-1);
      Truncate(F)
    end
  end;
  close(F)
end;

begin
end.
