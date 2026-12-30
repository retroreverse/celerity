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

procedure ExecuteDoor(Door: DoorRecord);
var
  Reserved: array[1..168] of Byte;
  ExitStatus: Word;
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
    $A2: Write(Txt($5E1))
  end;
  ReadURec;
  settimeleft(Integer(CurrentUser.RemainingTimeCredit));
  ReadDataArea;
  setnodestatus(4)
end;

procedure PrintDoorEntry(Door: DoorRecord; Number: Byte);
begin
  Write(Txt5($5E3,StrInt(Number),Door.Name,'',StrInt(Door.NumUsed),''))
end;

function DoorCount(FileName: DoorPath): Byte;
var F: File of DoorRecord;
begin
  Assign(F,FileName);
  Reset(F);
  DoorCount:=FileSize(F);
  close(F)
end;

procedure ListDoors(FileName: DoorPath);
var
  F: File of DoorRecord;
  Door: DoorRecord;
  I: Byte;
  Directory, BaseName, Extension: String;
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
    Write(Txt($5CA));
    for I:=1 to FileSize(F) do begin
      Seek(F,I-1);
      Read(F,Door);
      if check_ACS(CurrentUser,Integer(StatusBaud),Setup.BBSNode,TimeLeft,Door.Access) then PrintDoorEntry(Door,I);
      if I+1 mod (CurrentUser.DisplayLen-1)=0 then writeprompt
    end;
    close(F);
    Write(Txt($5CB))
  end
end;

procedure OpenDoor(SelectedDoor: Byte; FileName: DoorPath);
var
  Number: Byte;
  F: File of DoorRecord;
  Door: DoorRecord;
begin
  if CurrentUser.HelpLevel>=2 then ListDoors(FileName);
  Number:=SelectedDoor;
  if SelectedDoor=0 then begin
    repeat
      writestr(Txt1($5CC,StrInt(DoorCount(FileName)))+'*');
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

procedure ExecuteExternal(CommandLine: DoorPath);
var Door: DoorRecord;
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

procedure ShowDoorOptions(Door: DoorRecord);
begin
  ansicls;
  Write(Txt1($5CF,Door.Name));
  Write(Txt1($5D0,Door.Access));
  case Door.DoorType of
    0: Write(Txt1($5D1,'None'));
    1: Write(Txt1($5D1,'DOOR.SYS / GAP'));
    2: Write(Txt1($5D1,'DORINFO1.DEF / RBBS / QuickBBS'));
    3: Write(Txt1($5D1,'CHAIN.TXT / WWIV'))
  end;
  Write(Txt1($5D2,Door.CommandLine));
  if Door.BatchDoor then Write(Txt1($5D3,'Yes'))
  else Write(Txt1($5D3,'No'));
  Write(Txt1($5D4,StrInt(Door.NumUsed)))
end;

procedure EditDoor(var Door: DoorRecord);
var Done: Boolean;
begin
  Done:=False;
  repeat
    ShowDoorOptions(Door);
    Writeln;
    writestr(Txt($5B4)+'*');
    case valu(LastInput) of
      1: begin
        writestr(Txt($5D8)+'*');
        if LastInput<>'' then Door.Name:=LastInput
      end;
      2: begin
        writestr(Txt($5D9)+'*');
        if LastInput<>'' then Door.Access:=LastInput
      end;
      3: begin
        writestr(Txt($5DA)+'*');
        if LastInput<>'' then Door.DoorType:=valu(LastInput)
      end;
      4: begin
        writestr(Txt($5DB)+'*');
        if LastInput<>'' then Door.CommandLine:=LastInput
      end;
      5: begin
        Write(Txt($5DC));
        if GetYN(False) then Door.BatchDoor:=True
        else Door.BatchDoor:=False
      end;
      6: begin
        writestr(Txt($5DD)+'*');
        if LastInput<>'' then Door.NumUsed:=valu(LastInput)
      end
      else Done:=True
    end
  until Done or hungupon
end;

procedure ChangeDoor(FileName: DoorPath);
var
  Number, Reserved: Byte;
  F: File of DoorRecord;
  Door: DoorRecord;
begin
  writestr(Txt1($5B8,StrInt(DoorCount(FileName)))+'*');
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

procedure CreateDoor(FileName: DoorPath);
var
  Door: DoorRecord;
  F: File of DoorRecord;
  Reserved, Error: Word;
begin
  Write(Txt($5DF));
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

procedure DeleteDoor(FileName: DoorPath);
var
  Number, I: Byte;
  F: File of DoorRecord;
  Door: DoorRecord;
begin
  repeat
    writestr(Txt1($54D,StrInt(DoorCount(FileName)))+'*');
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
    Write(Txt($5E4));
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
