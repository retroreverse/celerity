{ Transfer protocol selection and execution. }
{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit PROTOCOL;

interface

uses Records;

type
  ProtocolPath = String[80];


  TXferEntry = record
    Rec: FileRec;  { +0x00 Record in TXferEntry }
    Base: String[80];  { Base in TXferEntry }
    Number: Integer;  { Number in TXferEntry }
    Area: Byte  { Area in TXferEntry }
  end;
  ReceiveText = function(Protocol: Char; Path, FileName: String): Boolean;

var
  Receive, Send: ReceiveText;  { Receive and send }

function CheckBadFiles(var Name: String): Boolean;
function DupeScan(Lookup: ProtocolPath; Flag: Boolean): Boolean;
function SubstParams(Command, FileSpec: String): String;
procedure ProtocolScreen(BeforeRun: Boolean);
procedure RunProtocol(var Status: Integer; Command, Params: String);
function SendFile(Transfer: ProtoRec; Path, FileName: String): Integer;
function CountTempFiles: Integer;
function ReceiveFile(Transfer: ProtoRec; Path: ProtocolPath): Integer;
function BatchSize: LongInt;
function ConnectOk: Boolean;
procedure DelFromBatch(Index: Integer);
function InBatch(var Rec: FileRec): Boolean;
function BatchPoints: Integer;
function FileCost(var Rec: FileRec): Integer;
procedure AddToBatch(Flag: Boolean);
function ProcessResult(Name: ProtocolPath; Entry: TXferEntry): Boolean;
function GetDiz(var Rec: FileRec; Mode: Integer): Boolean;
procedure AddUploads(var Rec: FileRec; Area: Integer; AddDescription: Boolean; Mode: Byte);
procedure SetFileSize(var Rec: FileRec);
procedure AppendUpload(Rec: FileRec);
procedure TestArchive(var Rec: FileRec);
procedure ScanVirus(var Rec: FileRec);
procedure CleanAds(var Rec: FileRec);
procedure CommentArchive(var Rec: FileRec);
function ReadDiz(var Rec: FileRec; Name: String; Mode: Byte): Boolean;
function ImportDescText(var Rec: FileRec; Name: String): Boolean;
function UploadFile(Protocol: Char; Path, FileName: ProtocolPath): Boolean;
function ProcessUpload(var Rec: FileRec; HaveDescription: Boolean): Boolean;
function DownloadFile(Protocol: Char; Path, FileName: ProtocolPath): Boolean;
procedure ScanUploads;
procedure CarrierLoss;
procedure SelectProtocol(Mode: Byte; var Transfer: ProtoRec);
procedure BatchUpload;
procedure ListBatch;
procedure ClearBatch;
procedure ListProtocols(Mode: Byte);
function PrepDownload: Boolean;
function DownloadResults: Boolean;
procedure RemoveFromBatch;
function RatioCheck: Boolean;
procedure BatchDownload;
procedure BiDirectional;
procedure AttachFile(var Index: MsgIndexRec; Path: String);
function FindProtocol(Mode: Byte; Code: Char; var Transfer: ProtoRec): Boolean;
procedure RestoreBatch;
procedure protocoldummy;

implementation

uses Dos, Crt, Vars, Modem, MainCore, Subs1, TitlePg, Windows, TermIO,
     GenSubs, LangText, ArcList, XferUtil, ModemCmd, Callog, FileArea, UserRet, WinTTT5, MsgBase, ACS, StatMenu, DirTTT5,
     SysAvail;

var
  BatchCount: Byte absolute Ovl16Flag;  { Batch count in PROTOCOL }
  UploadRecords: file of Records.FileRec absolute UploadData;  { File of Records.FileRec absolute UploadData records }

{ Check bad files using invalid.ext. }
function CheckBadFiles(var Name: String): Boolean;
var
  LocalName: String;  { Local name for CheckBadFiles }
  Policy: Text;  { File opened using Setup.Display_Dir }
  Blocked: Boolean;  { Blocked flag for CheckBadFiles }
  Pattern: String[12];  { Pattern for CheckBadFiles }
begin
  { Preserve the public var parameter while using a private copy of its value. }
  asm
    mov bx,ss
    mov es,bx
    mov bx,ds
    cld
    lea di,LocalName
    lds si,dword ptr [bp+6]
    lodsb
    stosb
    xchg cx,ax
    xor ch,ch
    rep movsb
    mov ds,bx
  end;
  CheckBadFiles := True;
  Blocked := False;
  Assign(Policy,Setup.Display_Dir+'invalid.ext');
  Reset(Policy);
  if IOResult<>0 then
  begin
    TextClose(Policy);
    close(Policy)
  end
  else
  begin
    repeat
      ReadLn(Policy,Pattern);
      if (Pattern<>'') and DosNameMatches(LocalName,Pattern) then
        Blocked := True
    until Eof(Policy) or Blocked;
    TextClose(Policy);
    close(Policy);
    CheckBadFiles := not Blocked
  end
end;

{ Update Lookup and First during DupeScan. }
function DupeScan(Lookup: ProtocolPath; Flag: Boolean): Boolean;
var
  EntryIndex, Reserved, Status: Integer;  { Entry index, reserved and status for DupeScan }
  Entry: Records.FileRec;  { Working Records.FileRec record }
  Found: Boolean;  { Indicates a matching entry }
  First, Last, SavedArea, AreaIndex: Integer;  { First, last, saved area and area index for DupeScan }
  DirectoryFile: File;  { File opened using ActiveArea.DataName }
  Entries: array[1..15] of Records.FileRec;  { Data read from DirectoryFile }
  BytesRead: Word;  { Bytes read for DupeScan }
  Started: LongInt;  { Started for DupeScan }
  Areas: file of AreaRec absolute FileAreaData;  { File of AreaRec absolute FileAreaData records }
begin
  DupeScan := False;
  Found := False;
  Lookup := UpString(trim(Lookup));
  Write(Txt1(3301,Lookup));
  if Flag then
  begin
    DupeScan := DupeCheck(Lookup);
    Exit
  end;
  First := CurArea;
  Last := CurArea;
  SavedArea := CurArea;
  Started := now;
  AreaIndex := First-1;
  while (AreaIndex<Last) and not Found do
  begin
    Inc(AreaIndex);
    close(UploadData);
    close(StartupFiles[2]);
    Status := ResetFile(FileAreaData,SizeOf(AreaRec),2);
    if Status<>0 then
    begin
      close(FileAreaData);
      LogError('Error %I reading area in AlreadyHere','','');
      Exit
    end;
    Seek(Areas,AreaIndex-1);
    Read(Areas,ActiveArea);
    close(FileAreaData);
    if ActiveArea.ScanThisArea or not Flag then
    begin
      if not check_ACS(CurrentUser,StatusBaud,Setup.BbsNode,TimeLeft,ActiveArea.AccessCode) then
        Write(Txt1(3300,Lookup))
      else
        Write(Txt2(3302,Lookup,ActiveArea.Name));
      EntryIndex := 0;
      Assign(DirectoryFile,ActiveArea.DataName+'.dir');
      Status := ResetFile(DirectoryFile,1,2);
      repeat
        BlockRead(DirectoryFile,Entries,SizeOf(Entries),BytesRead);
        EntryIndex := 0;
        repeat
          Entry:=Entries[EntryIndex+1];
          if SameName(Lookup,Entry.FileName) then
          begin
            if check_ACS(CurrentUser,StatusBaud,Setup.BbsNode,TimeLeft,ActiveArea.AccessCode) then
              Write(Txt1(3304,ActiveArea.Name))
            else
              Write(Txt1(3304,''));
            Found := True
          end;
          Inc(EntryIndex)
        until Found or (Word(EntryIndex*SizeOf(Entry))>=BytesRead) or (EntryIndex=15)
      until (BytesRead=0) or Found;
      close(DirectoryFile);
      Write(Txt(3306))
    end
  end;
  Started := now-Started;
  Write(Txt1(3308,StrInt(Started)));
  if Found then
  begin
    DupeScan := Found;
    setarea(SavedArea)
  end
  else
  begin
    DupeScan := Found;
    setarea(SavedArea)
  end
end;

{ Return Command after calling Copy. }
function SubstParams(Command, FileSpec: String): String;
var
  Position: Integer;  { Position for SubstParams }
begin
  if Command<>'' then
  begin
    repeat
      Position := Pos('%1',UpString(Command));
      if Position>0 then
        Command := Copy(Command,1,Position-1)+StrInt(Setup.UseCom)+
          Copy(Command,Position+2,Length(Command)-Position)
    until Position=0;
    repeat
      Position := Pos('%2',UpString(Command));
      if Position>0 then
        if Setup.LockDTERate then
          Command := Copy(Command,1,Position-1)+strlong(ConnectBaud)+
            Copy(Command,Position+2,Length(Command)-Position)
        else
          Command := Copy(Command,1,Position-1)+strlong(StatusBaud)+
            Copy(Command,Position+2,Length(Command)-Position)
    until Position=0;
    repeat
      Position := Pos('%3',UpString(Command));
      if Position>0 then
        Command := Copy(Command,1,Position-1)+FileSpec+
          Copy(Command,Position+2,Length(Command)-Position)
    until Position=0;
    repeat
      Position := Pos('%4',UpString(Command));
      if Position>0 then
        Command := Copy(Command,1,Position-1)+StrInt(CurrentUser.LastCps)+
          Copy(Command,Position+2,Length(Command)-Position)
    until Position=0;
    repeat
      Position := Pos('%5',UpString(Command));
      if Position>0 then
        Command := Copy(Command,1,Position-1)+Setup.Temp_Dir+
          Copy(Command,Position+2,Length(Command)-Position)
    until Position=0
  end;
  SubstParams := Command
end;

{ Update RestoreMainWindow during ProtocolScreen. }
procedure ProtocolScreen(BeforeRun: Boolean);
var
  SavedWindow: array[1..6] of Byte;  { Saved window table for ProtocolScreen }
begin
  if BeforeRun then
  begin
    WholeScreen;
    Write(TxtUsr1(410,timestr(now)))
  end
  else
  begin
    ansicls;
    RestoreMainWindow := True;
    Bottom;
    BottomLine
  end
end;

{ Run protocol and update Status. }
procedure RunProtocol(var Status: Integer; Command, Params: String);
begin
  killfile(DszLogPath);
  setnodestatus(7);
  ProtocolScreen(True);
  Status := swapexecstatus(Command, Params);
  ProtocolScreen(False);
  setnodestatus(6);
  clearbreak;
  AbortOutput := True;
  Delay(1500)
end;

{ Return Denied after calling StrInt. }
function RatioCheck: Boolean;
var
  Denied: Boolean;  { Denied flag for RatioCheck }
begin
  if IsAuthor then
  begin
    RatioCheck := False;
    Exit
  end;
  Denied := False;
  if not ConnectOk then Denied := True;
  if EmptyArea then Denied := True;
  if Setup.SystemType<>2 then
  begin
    if CurrentUser.KToday>DailyDownloadLimit then
    begin
      Write(Txt1(3312,strword(DailyDownloadLimit)));
      Denied := True
    end;
    if not ActiveArea.NoRatio then
    begin
      if (UploadDownloadRatio>0) and (CurrentUser.Level<Setup.UDExempt) and
         not CurrentUser.Exempt[2] and (LongInt(UploadDownloadRatio+5)>GetUDR) then
        Write(Txt(3314));
      if (CurrentUser.Level<Setup.UDExempt) and (UploadDownloadRatio>0) and
         not CurrentUser.Exempt[2] and (LongInt(UploadDownloadRatio)>GetUDR) then
      begin
        Write(Txt1(3316,strlong(GetPCR)));
        Denied := True
      end;
      if (CurrentUser.Level<Setup.GenExempt) and (GeneralRatio>0) and
         not CurrentUser.Exempt[3] and (LongInt(GeneralRatio+5)>GetRatio) then
        Write(Txt(3318));
      if (CurrentUser.Level<Setup.GenExempt) and (GeneralRatio>0) and
         not CurrentUser.Exempt[3] and (LongInt(GeneralRatio)>GetRatio) then
      begin
        Write(Txt2(3320,
          StrInt((GeneralRatio+(LongInt(GeneralRatio)-GetUDR)-GetPCR)*
            (CurrentUser.SpareLongs[17] div 100)),
          StrInt((GeneralRatio+(LongInt(GeneralRatio)-GetUDR)-GetPCR)*
            (CurrentUser.NumCalls div 100))));
        Denied := True
      end
    end
  end;
  if not ActiveArea.Download then
  begin
    Write(Txt(3322));
    Denied := True
  end;
  RatioCheck := Denied;
  if Denied then Write(Txt(3324))
end;

{ Count files in the temporary directory. }
function CountTempFiles: Integer;
var
  Entry: SearchRec;  { Working SearchRec record }
  Pattern: String[80];  { Pattern for CountTempFiles }
  Count: Integer;  { Count for CountTempFiles }
begin
  Pattern := Setup.Temp_Dir + '*.*';
  Count := 0;
  FindFirst(Pattern,$17,Entry);
  while DosError=0 do
  begin
    if not UserBreak and (Entry.Name[1]<>'.') then
      Count := Count+1;
    FindNext(Entry)
  end;
  CountTempFiles := Count
end;

{ Send the selected file and report transfer status. }
function SendFile(Transfer: ProtoRec; Path, FileName: String): Integer;
var
  Status: Integer;  { Status for SendFile }
begin
  AbortOutput := True;
  RunProtocol(Status,Setup.Main_Dir+Transfer.ProgName,
    SubstParams(Transfer.Param,Path+FileName));
  SendFile := Status;
  Delay(2000)
end;

{ Receive a file and report transfer status. }
function ReceiveFile(Transfer: ProtoRec; Path: ProtocolPath): Integer;
var
  Status: Integer;  { Status for ReceiveFile }
begin
  AbortOutput := True;
  RunProtocol(Status,Setup.Main_Dir+Transfer.ProgName,
    SubstParams(Transfer.Param,Path));
  ReceiveFile := Status
end;

{ Write output for ConnectOk. }
function ConnectOk: Boolean;
begin
  ConnectOk := False;
  if True and not Carrier then
    Write(Txt(3326))
  else
    ConnectOk := True
end;

{ Remove a file from the batch queue. }
procedure DelFromBatch(Index: Integer);
var
  I: Integer;
  Reserved: Records.FileRec;  { Reserved storage }
begin
  if BatchCount<Index then Exit;
  { The original buffer cleanup reads the loop variable before the loop assigns it. }
  if BatchFiles[I].Path=Setup.Buffer_Dir then
    killfile(BatchFiles[I].Path+BatchFiles[I].Name);
  for I := Index to BatchCount-1 do
    BatchFiles[I]:=BatchFiles[I+1];
  Dec(BatchCount)
end;

{ Return Total. }
function BatchSize: LongInt;
var
  Index: Byte;  { Index into BatchFiles }
  Total: LongInt;  { Total for BatchSize }
begin
  BatchSize := 0;
  if BatchCount=0 then Exit;
  Total := 0;
  for Index := 1 to BatchCount do
    Total := BatchFiles[Index].Size+Total;
  BatchSize := Total
end;

{ Return Total. }
function BatchPoints: Integer;
var
  Index: Byte;  { Index into BatchFiles }
  Total: Integer;  { Total for BatchPoints }
begin
  BatchPoints := 0;
  Total := 0;
  if BatchCount=0 then Exit;
  for Index := 1 to BatchCount do
    if not BatchFiles[Index].Free then
      Total := BatchFiles[Index].Points+Total;
  BatchPoints := Total
end;

{ List batch and update BatchCount. }
procedure ListBatch;
var
  Index: Integer;  { Index into BatchFiles }
begin
  if BatchCount>50 then BatchCount := 0;
  if BatchCount=0 then Exit;
  Write(Txt(3330));
  Write(Txt(3332));
  for Index := 1 to BatchCount do
    if Setup.UseFPS or ((BatchFiles[Index].Points<>0) and not BatchFiles[Index].Free) then
      Write(Txt5(3334,StrInt(Index),BatchFiles[Index].Name,
        strlong(BatchFiles[Index].Points),strlong(BatchFiles[Index].Size),
        XferTime(BatchFiles[Index].Size)))
    else
      Write(Txt5(3334,StrInt(Index),BatchFiles[Index].Name,'Free',
        strlong(BatchFiles[Index].Size),XferTime(BatchFiles[Index].Size)));
  if Setup.UseFPS or (BatchPoints<>0) then
    Write(Txt5(3336,strlong(BatchPoints),
      strlong(BatchSize),XferTime(BatchSize),'',''))
  else
    Write(Txt5(3336,'Free',strlong(BatchSize),
      XferTime(BatchSize),strlong(BatchSize div 1024),''));
  Write(Txt(3338))
end;

{ Check whether the file is already queued. }
function InBatch(var Rec: Records.FileRec): Boolean;
var
  Entry: Records.FileRec;  { Working Records.FileRec record }
begin
  { Keep the established var declaration while taking the original stack copy. }
  asm
    mov bx,ss
    mov es,bx
    mov bx,ds
    cld
    lea di,Entry
    lds si,dword ptr [bp+6]
    mov cx,269
    rep movsb
    mov ds,bx
  end;
  InBatch := Entry.FreeFile or CurrentUser.Exempt[5] or
    Setup.FreeDownloads or (CurrentUser.Level>Setup.UDExempt)
end;

{ Return Credit after calling cld. }
function FileCost(var Rec: Records.FileRec): Integer;
var
  Entry: Records.FileRec;  { Working Records.FileRec record }
  Credit, Debit: LongInt;  { Credit and debit for FileCost }
begin
  { The public var declaration is shared with the file transfer unit. }
  asm
    mov bx,ss
    mov es,bx
    mov bx,ds
    cld
    lea di,Entry
    lds si,dword ptr [bp+6]
    mov cx,269
    rep movsb
    mov ds,bx
  end;
  Credit := CurrentUser.SpareLongs[16]*100;
  if Credit<1600 then Credit := 1600;
  Debit := (BatchSize+Entry.FileSize) div 1024+CurrentUser.SpareLongs[17];
  if Debit=0 then Debit := 1;
  if Debit>0 then Credit := Credit div Debit
  else Credit := 100;
  if Credit>999 then Credit := 999;
  FileCost := Credit
end;

{ Update Name and LastInput during AddToBatch. }
procedure AddToBatch(Flag: Boolean);
var
  Name: ProtocolPath;  { Name for AddToBatch }
  Separator, Index, Last, First: Word;  { Separator, index, last and first for AddToBatch }
  Entry: Records.FileRec;  { Data read from UploadRecords }

  { Add batch entry and update Base. }
  procedure AddBatchEntry(RecordNumber: Integer);
  begin
    if (RecordNumber<1) or (numuds<RecordNumber) then Exit;
    if BatchCount>=50 then
    begin
      Write(Txt(3340));
      Exit
    end;
    WriteLn;
    Reset(UploadRecords);
    Seek(UploadRecords,RecordNumber-1);
    Read(UploadRecords,Entry);
    close(UploadRecords);
    if TimeAllowed(BatchSize+Entry.FileSize) then Exit;
    if not CanDownload(Entry) then Exit;
    if not InBatch(Entry) and not ActiveArea.FreeArea then
    begin
      if PointsAllowed(BatchPoints+Entry.Points) then Exit;
      if KbAllowed((BatchSize+Entry.FileSize) div 1024) then Exit;
      if LongInt(UploadDownloadRatio)>FileCost(Entry) then
      begin
        Write(Txt1(3316,strlong(
          Trunc(CurrentUser.SpareLongs[17]+
            ((BatchSize+Entry.FileSize) div 1024)*(UploadDownloadRatio/100))-
          CurrentUser.SpareLongs[16])));
        Exit
      end
    end;
    Inc(BatchCount);
    BatchFiles[BatchCount].Rec:=Entry;
    with BatchFiles[BatchCount] do
    begin
      Base := ActiveArea.dataname;
      Number := RecordNumber-1;
      Area := CurArea;
      if ActiveArea.FreeArea then Free := True
    end;
    Write(Txt5(3342,Entry.FileName,StrInt(BatchCount),
      strlong(BatchPoints),strlong(BatchSize),XferTime(BatchSize)));
    if ActiveArea.slowdrive then
    begin
      Write(Txt(1657));
      if copyfile(BatchFiles[BatchCount].Path+BatchFiles[BatchCount].Name,
         Setup.Buffer_Dir+BatchFiles[BatchCount].Name,False,False) then
        BatchFiles[BatchCount].Path := Setup.Buffer_Dir;
      ProcessFiles(BatchFiles[BatchCount].Rec,True)
    end
  end;

begin
  if ((Setup.SystemType=1) or (Setup.SystemType=2)) and
     withintime(Setup.TimeRestStart,Setup.TimeRestEnd) then
  begin
    Write(Txt2(3344,Setup.TimeRestStart,Setup.TimeRestEnd));
    Exit
  end;
  if BatchCount>=50 then
  begin
    Write(Txt(3340));
    Exit
  end;
  if RatioCheck then Exit;
  repeat
    if Length(LastInput)>1 then
    begin
      Name := Copy(LastInput,2,255);
      LastInput := ''
    end
    else
    begin
      Name := '';
      repeat
        writestr(Txt(3348)+'*');
        if LastInput[1]='?' then Write(Txt(3346));
        if LastInput[1]='/' then ShowArea(False)
        else if LastInput<>'' then Name := LastInput
        else if LastInput='' then Name := 'Q'
      until hungupon or (Name<>'');
      LastInput := '-'
    end;
    if UpString(Name)='Q' then Exit;
    if hungupon then Exit;
    First := 0;
    Last := 0;
    Separator := Pos('-',Name);
    if Name[1]='+' then Name := Copy(Name,2,Length(Name)-1);
    if Separator>0 then
    begin
      First := valu(Copy(Name,1,Separator-1));
      Last := valu(Copy(Name,Separator+1,255));
      if Last<First then Last := First
    end
    else
    begin
      First := valu(Name);
      Last := First
    end;
    if First<1 then
    begin
      Reset(UploadRecords);
      for Index := 1 to Word(FileSize(UploadRecords)) do
      begin
        Seek(UploadRecords,Index-1);
        Read(UploadRecords,Entry);
        if (Pos(UpString(Name),UpString(Entry.FileName))>0) or
           ((Pos('.',Name)>0) and DosNameMatches(Name,Entry.FileName)) then
        begin
          close(UploadRecords);
          AddBatchEntry(Index);
          Reset(UploadRecords)
        end
      end;
      close(UploadRecords)
    end
    else
      for Index := First to Last do AddBatchEntry(Index);
    Write(Txt(3349))
  until hungupon or (LastInput='')
end;

{ Return Successful after calling clearbreak. }
function ProcessResult(Name: ProtocolPath; Entry: TXferEntry): Boolean;
var
  DszLog: Text;  { File opened using DszLogPath }
  LogLine, Fields: String[128];  { Log line and fields for ProcessResult }
  ReservedField: ProtocolPath;  { Reserved storage }
  BytesText, PortText, ReservedPortField, CpsText, RetriesText: ProtocolPath;  { Bytes text, port text, reserved port field, cps text and retries text for ProcessResult }
  ReservedFields: array[1..164] of Byte;  { Reserved storage }
  ReservedCode: Byte;  { Reserved storage }
  Code: Char;  { Code for ProcessResult }
  Found: Boolean;  { Indicates a matching entry }
  Percent: LongInt;  { Percent from longvalu }
  ReservedProgress: array[1..20] of Byte;  { Reserved storage }
  Progress: String[15];  { Progress from strlong }
  Error, Position, ReservedPosition: Integer;  { Error, position and reserved position for ProcessResult }
  Directory, Stem, Extension: String;  { Directory, stem and extension for ProcessResult }
  Status: SystemCallsRec;  { Working SystemCallsRec record }
  History: SystemHistoryRec;  { Working SystemHistoryRec record }
  DirectoryFile: file of Records.FileRec;  { File opened using Entry.Base }
  Successful, Partial, RemoveAfter: Boolean;  { Successful, partial and remove after flag for ProcessResult }
  DirEntry, Rec: Records.FileRec;  { Working Records.FileRec record }
begin
  clearbreak;
  AbortOutput := True;
  Rec:=Entry.Rec;
  ProcessResult := False;
  Found := False;
  Name := UpString(Name);
  FSplit(Name,Directory,Stem,Extension);
  Assign(DszLog,DszLogPath);
  Reset(DszLog);
  Error := IOResult;
  if Error<>0 then
  begin
    close(DszLog);
    Exit
  end;
  Code := ' ';
  repeat
    if not Eof(DszLog) then ReadLn(DszLog,LogLine);
    if Pos(Name,UpString(LogLine))>0 then Found := True;
    if Pos(Stem+Extension,UpString(LogLine))>0 then Found := True
  until Eof(DszLog) or Found;
  TextClose(DszLog);
  close(DszLog);
  if not Found then Exit;
  if Found then
  begin
    Code := UpCase(LogLine[1]);
    Fields := LogLine;
    Position := 0;
    Delete(Fields,1,2);
    BytesText := '';
    while Fields[1]=' ' do Delete(Fields,1,1);
    repeat
      Inc(Position);
      if Fields[Position]<>' ' then BytesText := BytesText+Fields[Position]
    until Fields[Position]=' ';
    Delete(Fields,1,Position);
    Delete(Fields,1,Pos('bps ',Fields)+3);
    while Fields[1]=' ' do Delete(Fields,1,1);
    Position := 0;
    CpsText := '';
    repeat
      Inc(Position);
      if Fields[Position]<>' ' then CpsText := CpsText+Fields[Position]
    until Fields[Position]=' ';
    Delete(Fields,1,Position+4);
    while Fields[1]=' ' do Delete(Fields,1,1);
    Position := 0;
    RetriesText := '';
    repeat
      Inc(Position);
      if Fields[Position]<>' ' then RetriesText := RetriesText+Fields[Position]
    until Fields[Position]=' ';
    Delete(Fields,1,Position);
    Delete(Fields,1,Pos(':\',Fields)-2);
    while Fields[1]=' ' do Delete(Fields,1,1);
    Position := 0;
    PortText := '';
    repeat
      Inc(Position);
      if Fields[Position]<>' ' then PortText := PortText+Fields[Position]
    until Fields[Position]=' '
  end;
  Partial := False;
  RemoveAfter := False;
  Successful := Code in ['Z','R','S','H','h'];
  if Rec.FileSize>0 then
    Percent := longvalu(BytesText)*100 div Rec.FileSize
  else
    Percent := 0;
  if Percent>90 then
  begin
    Successful := True;
    if Percent<99 then ;
  end;
  Progress := strlong(Percent);
  if not Found then ProcessResult := False;
  case Code of
    'Z','R','S','H','h':
      Write(Txt5(3350,Rec.FileName,BytesText,CpsText,'',''));
    'E':
      if Partial then
        Write(Txt5(3353,Rec.FileName,BytesText,CpsText,Progress,''))
      else
        Write(Txt5(3352,Rec.FileName,BytesText,CpsText,Progress,''));
    'L':
      Write(Txt5(3354,Rec.FileName,BytesText,CpsText,'',''));
    'Q':
      Write(Txt5(3356,Rec.FileName,BytesText,CpsText,Progress,''))
  end;
  ProcessResult := Successful;
  if Successful and (longvalu(BytesText)>0) then
  begin
    if valu(CpsText)<1 then CpsText := '1';
    LogTransfer(Rec.FileName,Rec.SentBy,longvalu(BytesText),valu(CpsText),False);
    if (longvalu(BytesText)>15000) and (valu(CpsText)<StatusBaud div 8) then
    begin
      CurrentUser.lastcps := (CurrentUser.lastcps*CurrentUser.cpstimes+valu(CpsText)) div (CurrentUser.cpstimes+1);
      Inc(CurrentUser.cpstimes);
      if CurrentUser.cpstimes>20 then CurrentUser.cpstimes := 1
    end;
    if (Rec.Points=0) or not Setup.UseFPS or InBatch(Rec) or
       (not Partial and IsFailed(Rec.Path+Rec.FileName)) then
      Write(Txt(3358))
    else
      Write(Txt1(3360,StrInt(Rec.Points)));
    if not Partial then
    begin
      if Setup.Commission>0 then
        PayUploader(Rec,Rec.Points div Setup.Commission)
      else
        NotifyUser(#6+OnlineName+';'+Rec.FileName+';'+datestr(now),Rec.SentBy);
      if Rec.Path=Setup.Buffer_Dir then killfile(Setup.Buffer_Dir+Rec.FileName)
    end
    else
      ProcessResult := False;
    if Partial and IsFailed(Rec.Path+Rec.FileName) then
    begin
      Write(Txt(3416));
      WriteSystemLog(15,6,Rec.FileName+' '+BytesText+' from '+strlong(Rec.FileSize)+
        ' ('+Progress+'%)');
      Exit
    end;
    if InBatch(Rec) then
      WriteSystemLog(15,17,MakePath(Rec.Path,Rec.FileName));
    if not InBatch(Rec) then
      if (Partial and not IsFailed(Rec.Path+Rec.FileName)) or not Partial then
      begin
        CreditDownload(CurrentUser,Rec);
        if Setup.UseFPS then CurrentUser.udpoints := CurrentUser.udpoints-Rec.Points
      end;
    if ReadStatus(Status,0) then
    begin
      Inc(Status.TotalDns);
      Status.TotalDnK := Rec.FileSize div 1024+Status.TotalDnK;
      WriteStatus(Status,0)
    end;
    if ReadStatus(Status,Setup.BBSNode) then
    begin
      Inc(Status.TotalDns);
      Status.TotalDnK := Rec.FileSize div 1024+Status.TotalDnK;
      WriteStatus(Status,Setup.BBSNode)
    end;
    ReadHistory(History);
    Inc(History.Downloads);
    WriteHistory(History);
    Assign(DirectoryFile,Entry.Base+'.dir');
    Reset(DirectoryFile);
    if Word(Entry.Number)<FileSize(DirectoryFile) then
    begin
      Seek(DirectoryFile,Word(Entry.Number));
      Read(DirectoryFile,DirEntry);
      Inc(DirEntry.Downloaded);
      Seek(DirectoryFile,Word(Entry.Number));
      Write(DirectoryFile,DirEntry)
    end;
    close(DirectoryFile);
    Write(Txt(3416));
    WriteSystemLog(15,5,MakePath(Rec.Path,Rec.FileName));
    if RemoveAfter and not IsFailed(Rec.Path+Rec.FileName) then
      AddFailed(Rec.Path+Rec.FileName)
  end
  else
    WriteSystemLog(15,6,Rec.FileName+' '+BytesText+' from '+strlong(Rec.FileSize)+
      ' ('+Progress+'%)')
end;

{ Set file size and update Rec.FileSize. }
procedure SetFileSize(var Rec: Records.FileRec);
var
  F: File;  { File opened using MakePath }
begin
  Rec.FileSize := -1;
  Assign(F,MakePath(Rec.Path,Rec.FileName));
  Reset(F,1);
  if IOResult<>0 then
    close(F)
  else
  begin
    Rec.FileSize := FileSize(F);
    close(F)
  end
end;

{ Append upload. }
procedure AppendUpload(Rec: Records.FileRec);
begin
  Reset(UploadRecords);
  Seek(UploadRecords,FileSize(UploadRecords));
  Write(UploadRecords,Rec);
  close(UploadRecords)
end;

{ Test archive and update FullName. }
procedure TestArchive(var Rec: Records.FileRec);
var
  Directory, Stem, Extension, FullName: String;  { Directory, stem, extension and full name for TestArchive }
begin
  FullName := UpString(Rec.Path+Rec.FileName);
  FSplit(FullName,Directory,Stem,Extension);
  Write(Txt5(4064,Directory,Stem,Copy(Extension,2,Length(Extension)-1),'',''));
  SaveScreen(1);
  if Extension='.ZIP' then
  begin
    if swapexecstatus(Setup.PKUnzip_Path,FullName+' -t')<>0 then
    begin
      killfile(Rec.Path+Rec.FileName);
      Write(Txt1(4050,Rec.FileName));
      WriteSystemLog(24,0,FullName)
    end
  end
  else if Extension='.ARJ' then
  begin
    if swapexecstatus(Setup.Arj_Path,'t '+FullName)<>0 then
    begin
      killfile(Rec.Path+Rec.FileName);
      Write(Txt1(4050,Rec.FileName));
      WriteSystemLog(24,0,FullName)
    end
  end
  else if (Extension='.LHA') or (Extension='.LZH') then
  begin
    if swapexecstatus(Setup.Lha_Path,'t '+FullName+' /m1')<>0 then
    begin
      killfile(Rec.Path+Rec.FileName);
      Write(Txt1(4050,Rec.FileName));
      WriteSystemLog(24,0,FullName)
    end
  end;
  RestoreScreen(1);
  DisposeScreen(1)
end;

{ Scan virus and update FullName. }
procedure ScanVirus(var Rec: Records.FileRec);
var
  FullName, Directory, Stem, Extension, Command: String;  { Full name, directory, stem, extension and command for ScanVirus }
begin
  ansicls;
  killfiles(Setup.Archive_Dir);
  FullName := UpString(Rec.Path+Rec.FileName);
  FSplit(FullName,Directory,Stem,Extension);
  Write(Txt5(4066,Directory,Stem,Copy(Extension,2,Length(Extension)-1),'',''));
  SaveScreen(1);
  if Extension='.ZIP' then
    swapexecute(Setup.PKUnzip_Path,FullName+' '+Setup.Archive_Dir+' -o',0)
  else if Extension='.ARJ' then
    swapexecute(Setup.Arj_Path,'e '+FullName+' '+Setup.Archive_Dir+' -y',0)
  else if (Extension='.LHA') or (Extension='.LZH') then
    swapexecute(Setup.Lha_Path,'e '+FullName+' '+Setup.Archive_Dir+' /m1',0);
  RestoreScreen(1);
  DisposeScreen(1);
  ansicls;
  if Pos('%1',Setup.Virus_Command)>0 then
    Command := Copy(Setup.Virus_Command,1,Pos('%1',Setup.Virus_Command))+
      Setup.Archive_Dir+Copy(Setup.Virus_Command,Pos('%1',Setup.Virus_Command)+2,
        Length(Setup.Virus_Command)-Pos('%1',Setup.Virus_Command)+2)
  else
    Command := Setup.Archive_Dir+' '+Setup.Virus_Command;
  if swapexecstatus(Setup.Virus_Path,Command)<>0 then
  begin
    killfile(Rec.Path+Rec.FileName);
    Write(Txt1(4052,Rec.FileName));
    WriteSystemLog(24,1,FullName)
  end;
  killfiles(Setup.Archive_Dir)
end;

{ Update FullName during CleanAds. }
procedure CleanAds(var Rec: Records.FileRec);
var
  FullName, Directory, Stem, Extension, Reserved: String;  { Full name, directory, stem, extension and reserved for CleanAds }
begin
  FullName := UpString(Rec.Path+Rec.FileName);
  FSplit(FullName,Directory,Stem,Extension);
  Write(Txt5(4070,Directory,Stem,Copy(Extension,2,Length(Extension)-1),'',''));
  SaveScreen(1);
  if Extension='.ZIP' then
    swapexecute(Setup.PKZip_Path,' -d @'+Setup.Data_Dir+'delete.ads '+FullName,0)
  else if Extension='.ARJ' then
    swapexecute(Setup.Arj_Path,' d '+FullName+' !'+Setup.Data_Dir+'delete.ads -yr',0)
  else if (Extension='.LHA') or (Extension='.LZH') then
    swapexecute(GetEnv('COMSPEC'),
      '/c '+Setup.Lha_Path+' d '+FullName+' < '+Setup.Data_Dir+'delete.ads /m1',0);
  RestoreScreen(1);
  DisposeScreen(1)
end;

{ Update FullName during CommentArchive. }
procedure CommentArchive(var Rec: Records.FileRec);
var
  FullName, Directory, Stem, Extension, Reserved: String;  { Full name, directory, stem, extension and reserved for CommentArchive }
begin
  FullName := UpString(Rec.Path+Rec.FileName);
  FSplit(FullName,Directory,Stem,Extension);
  Write(Txt5(4072,Directory,Stem,Copy(Extension,2,Length(Extension)-1),'',''));
  SaveScreen(1);
  if Extension='.ZIP' then
    swapexecute(GetEnv('COMSPEC'),'/c '+Setup.PKZip_Path+' '+FullName+
      ' -z < '+Setup.Main_Dir+'comment.asc ',0)
  else if Extension='.ARJ' then
    swapexecute(Setup.Arj_Path,' c '+FullName+' -z'+Setup.Main_Dir+'comment.asc -yr',0)
  else if (Extension='.LHA') or (Extension='.LZH') then
  begin
    if copyfile(Setup.Main_Dir+'comment.asc',Setup.Archive_Dir+'!',True,False) then
      swapexecute(Setup.Lha_Path,' m '+FullName+' '+Setup.Archive_Dir+'! /m1',0)
  end;
  RestoreScreen(1);
  DisposeScreen(1)
end;

{ Read diz and update BeforeEntry. }
function ReadDiz(var Rec: Records.FileRec; Name: String; Mode: Byte): Boolean;
type
  BufferAddress = packed record
    Offset, Segment: Word  { +0x00 Offset and segment in BufferAddress }
  end;
var
  F: Text;  { File opened using Name }
  BeforeEntry, Found: Boolean;  { Before entry and found flag for ReadDiz }
  Cursor, Buffer: MessageBytePtr;  { Cursor and buffer for ReadDiz }
  Bytes, I, Position: Integer;  { Bytes, i and position for ReadDiz }
  Line, Content: String;  { Line and content for ReadDiz }
  Description: MsgIndexRec;  { Working MsgIndexRec record }
  StartColumn: Integer;  { Start column for ReadDiz }

  { Extract diz and update Cursor. }
  procedure ExtractDiz;
  var
    K: Integer;
  begin
    if (Carrier or LocalCall) and (ActiveArea.AskAboutDiz or issysop(6)) and
       (Rec.DescSize<>0) then
    begin
      Cursor := Buffer;
      for K := 1 to Bytes do
      begin
        Write(Cursor^);
        Inc(BufferAddress(Cursor).Offset)
      end;
      if Mode=0 then
      begin
        Write(Txt(3366));
        if not GetYN(True) then
        begin
          FreeMem(Buffer,8192);
          TextClose(F);
          close(F);
          Exit
        end
      end
    end;
    Write(Txt(3368));
    Rec.DescOffset := 0;
    Rec.DescSize := 0;
    Description.Size := Bytes-1;
    SaveMsgBuffer(Description,Position,Buffer,ActiveArea.DataName+'.des');
    FreeMem(Buffer,8192);
    Rec.DescOffset := Description.Offset;
    Rec.DescSize := Description.Size;
    TextClose(F);
    close(F);
    ReadDiz := True
  end;

begin
  ReadDiz := False;
  Assign(F,Name);
  Reset(F);
  BeforeEntry := True;
  Found := False;
  Rec.DescLength := 0;
  GetMem(Buffer,8192);
  repeat
    ReadLn(F,Line);
    if UpString(trim(Copy(Line,1,12)))=UpString(Rec.FileName) then
    begin
      ReadDiz := True;
      if (Line[14]='[') and (Line[17]=' ') then
        StartColumn := 18
      else if (Line[21] in ['0'..'9']) and (Line[20] in ['0'..'9']) then
        StartColumn := 34
      else
        StartColumn := 14;
      if (Copy(Line,24,2)='  ') and (Line[26]<>' ') then StartColumn := 26;
      Found := True;
      Bytes := 0;
      Rec.DescLength := 0;
      Cursor := Buffer;
      BeforeEntry := False;
      Rec.DescLength := 0;
      Content := Copy(Line,StartColumn,Length(Line)-(StartColumn-1));
      for I := 1 to Length(Content) do
      begin
        if I mod 48=0 then
        begin
          Cursor^ := #13;
          Inc(BufferAddress(Cursor).Offset);
          Inc(Bytes)
        end;
        Cursor^ := Content[I];
        Inc(BufferAddress(Cursor).Offset);
        Inc(Bytes)
      end;
      Cursor^ := #13;
      Inc(BufferAddress(Cursor).Offset);
      Inc(Bytes)
    end
    else if Found then
    begin
      if Line[1]<>' ' then
      begin
        ExtractDiz;
        Exit
      end
      else
      begin
        Content := Copy(Line,StartColumn,Length(Line)-(StartColumn-1));
        for I := 1 to Length(Content) do
        begin
          if I mod 48=0 then
          begin
            Cursor^ := #13;
            Inc(BufferAddress(Cursor).Offset);
            Inc(Bytes)
          end;
          Cursor^ := Content[I];
          Inc(BufferAddress(Cursor).Offset);
          Inc(Bytes)
        end;
        Cursor^ := #13;
        Inc(BufferAddress(Cursor).Offset);
        Inc(Bytes);
        Inc(Rec.DescLength)
      end
    end
  until Eof(F);
  if Found then ExtractDiz
  else
  begin
    FreeMem(Buffer,8192);
    TextClose(F);
    close(F)
  end
end;

{ Import description text and update Cursor. }
function ImportDescText(var Rec: Records.FileRec; Name: String): Boolean;
type
  BufferAddress = packed record
    Offset, Segment: Word  { +0x00 Offset and segment in BufferAddress }
  end;
var
  Source: Text;  { File opened using Name }
  Buffer, Cursor: MessageBytePtr;  { Buffer and cursor for ImportDescText }
  Entry: MsgIndexRec;  { Working MsgIndexRec record }
  Position, Column, Bytes: LongInt;  { Position, column and bytes for ImportDescText }
  Line: String;  { Line for ImportDescText }
  Rows: Byte;  { Rows for ImportDescText }
begin
  Assign(Source,Name);
  Reset(Source);
  GetMem(Buffer,8192);
  Cursor := Buffer;
  Rows := 0;
  Bytes := 0;
  repeat
    ReadLn(Source,Line);
    if Line<>'' then
    begin
      Column := 0;
      while Length(Line)>Column do
      begin
        Inc(Column);
        Cursor^ := Line[Column];
        Inc(BufferAddress(Cursor).Offset);
        Inc(Bytes);
        if Column mod 46=0 then
        begin
          Cursor^ := #13;
          Inc(BufferAddress(Cursor).Offset);
          Inc(Bytes);
          Inc(Rows)
        end
      end;
      Cursor^ := #13;
      Inc(BufferAddress(Cursor).Offset);
      Inc(Bytes);
      Inc(Rows)
    end
  until Eof(Source) or (Bytes>=8192);
  TextClose(Source);
  close(Source);
  Dec(BufferAddress(Cursor).Offset);
  Dec(Bytes);
  Entry.Size := Bytes;
  Position := 0;
  SaveMsgBuffer(Entry,Position,Buffer,ActiveArea.DataName+'.des');
  FreeMem(Buffer,8192);
  Rec.DescSize := Entry.Size;
  Rec.DescOffset := Entry.Offset;
  Rec.DescLength := Rows;
  ImportDescText := True
end;

{ Return Imported after calling killfile. }
function GetDiz(var Rec: Records.FileRec; Mode: Integer): Boolean;
var
  Choice: Byte;
  Name, Reserved: String;  { Name and reserved for GetDiz }
  Imported: Boolean;  { Imported from ReadDiz }
begin
  GetDiz := False;
  Imported := False;
  killfile(Setup.Node_Dir+Name);
  if exist(Setup.Temp_Dir+'files.bbs') then
    Imported := ReadDiz(Rec,Setup.Temp_Dir+'files.bbs',Byte(Mode));
  if not Imported and exist(Rec.Path+'files.bbs') then
    Imported := ReadDiz(Rec,Rec.Path+'files.bbs',Byte(Mode));
  if not Imported then
  begin
    ModemOutLock := True;
    killfile(Setup.Node_Dir+'file_id.clr');
    killfile(Setup.Node_Dir+'file_id.diz');
    killfile(Setup.Node_Dir+'desc.sdi');
    ExtractArchive('file_id.clr file_id.diz desc.sdi',Rec.Path+Rec.FileName,Setup.Node_Dir);
    for Choice := 1 to 3 do
    begin
      case Choice of
        1: Name := 'file_id.clr';
        2: Name := 'file_id.diz';
        3: Name := 'desc.sdi'
      end;
      ModemOutLock := False;
      if exist(Setup.Node_Dir+Name) then
      begin
        if Byte(Mode)<>0 then printfile(Setup.Node_Dir+Name)
        else if (Carrier or LocalCall) and (ActiveArea.AskAboutDiz or issysop(6)) and
           (Rec.DescSize<>0) then
        begin
          printfile(Setup.Node_Dir+Name);
          Write(Txt(3366));
          if not GetYN(True) then Exit
        end;
        Write(Txt(3368));
        if exist(Setup.DDD_Path) then
        begin
          SwapVectors;
          swapexecute(Setup.DDD_Path,Setup.Node_Dir+Name,0);
          SwapVectors
        end;
        Imported := ImportDescText(Rec,Setup.Node_Dir+Name);
        killfile(Setup.Node_Dir+'file_id.clr');
        killfile(Setup.Node_Dir+'file_id.diz');
        killfile(Setup.Node_Dir+'desc.sdi')
      end
    end
  end;
  GetDiz := Imported
end;

{ Process upload. }
function ProcessUpload(var Rec: Records.FileRec; HaveDescription: Boolean): Boolean;
var
  Imported: Boolean;  { Imported flag for ProcessUpload }
begin
  ProcessUpload := False;
  if Setup.Process then ProcessFiles(Rec,False);
  if Setup.VerifyUpload then TestArchive(Rec);
  if not exist(Rec.Path+Rec.FileName) then Exit;
  if Setup.VirusScan then ScanVirus(Rec);
  if not exist(Rec.Path+Rec.FileName) then Exit;
  if Setup.CleanUpload then CleanAds(Rec);
  if Setup.CommentUpload then CommentArchive(Rec);
  if not exist(Rec.Path+Rec.FileName) then Exit;
  if ActiveArea.ImportDiz then
  begin
    { This call passes the description mode in AL on the original stack ABI. }
    asm
      les di,dword ptr [bp+8]
      push es
      push di
      cmp byte ptr HaveDescription,0
      mov al,0
      jne @@HaveDescription
      inc ax
    @@HaveDescription:
      push ax
      push cs
      call near ptr GetDiz
      mov Imported,al
    end
  end;
  ProcessUpload := True
end;

{ Add uploads using upload.DES. }
procedure AddUploads(var Rec: Records.FileRec; Area: Integer; AddDescription: Boolean; Mode: Byte);
var
  DirectoryWithoutSlash, Extension: ProtocolPath;  { Directory without slash and extension for AddUploads }
  Reserved: array[1..786] of Byte;  { Reserved storage }
  SavedArea: Byte;  { Saved area for AddUploads }
  DescriptionPath: ProtocolPath;  { Description path for AddUploads }
  History: SystemHistoryRec;  { Working SystemHistoryRec record }
  Status: SystemCallsRec;  { Working SystemCallsRec record }
  Proceed: Boolean;  { Proceed from GetYN }
  ReservedBonus: Word;  { Reserved storage }
  Bonus: LongInt;  { Bonus for AddUploads }

  { Add upload using spool.up. }
  procedure AddUpload(Item: Records.FileRec; Destination: AreaRec; AddDescription: Boolean);
  var
    SpoolItem: UploadSpoolRec;  { Data written to Spool }
    Spool: file of UploadSpoolRec;  { File opened using Setup.Multi_Dir }
    Error: Integer;  { Error from ResetFile }
    Bonus: LongInt;  { Bonus for AddUpload }
  begin
    Write(Txt1(1711,Item.FileName));
    if copyfile(Item.Path+Item.FileName,Setup.Multi_Dir+Item.FileName,False,True) then
      Item.Path := Setup.Multi_Dir;
    FillChar(SpoolItem,SizeOf(SpoolItem),0);
    SpoolItem.Ud:=Item;
    SpoolItem.DestDir := Destination.XmodemDir;
    SpoolItem.DestArea := Destination.DataName;
    SpoolItem.UploaderID := CurrentUser.UserID;
    Assign(Spool,Setup.Multi_Dir+'spool.up');
    repeat
      close(Spool);
      Error := ResetFile(File(Spool),SizeOf(SpoolItem),18);
      if Error=2 then
      begin
        close(Spool);
        Rewrite(Spool)
      end;
      if Error<>0 then Delay(100)
    until (Error=0) or hungupon;
    Seek(Spool,FileSize(Spool));
    Write(Spool,SpoolItem);
    close(Spool);
    if Setup.ULpercent>0 then
    begin
      Bonus := Item.FileSize div CurrentUser.lastcps;
      Bonus := (Bonus div 60)*(Setup.ULpercent div 100);
      Write(Txt1(1684,StrInt(Bonus)));
      settimeleft(TimeLeft+Bonus);
      Error := (Setup.ULpercent div 100)*Item.FileSize div 1024;
      if DailyDownloadLimit+Error<65000 then
      begin
        DailyDownloadLimit := DailyDownloadLimit+Error;
        Write(Txt2(1712,StrInt(Error),strlong(DailyDownloadLimit)))
      end
    end
  end;

begin
  if Rec.Path[Length(Rec.Path)]<>'\' then Rec.Path := Rec.Path+'\';
  if not CheckBadFiles(Rec.FileName) then
  begin
    Write(Txt(3363));
    if Rec.Path<>Setup.Temp_Dir then Exit;
    killfile(Rec.Path+Rec.FileName);
    Exit
  end;
  SavedArea := CurArea;
  DirectoryWithoutSlash := Copy(ActiveArea.XmodemDir,1,Length(ActiveArea.XmodemDir)-1);
  DescriptionPath := Setup.Data_Dir+'$$upload.DES';
  setarea(Area);
  if Rec.DescSize>0 then
    CopyMsgData(Rec.DescSize,Rec.DescOffset,DescriptionPath,ActiveArea.dataname+'.DES');
  Extension := Copy(Rec.FileName,Length(Rec.FileName)-3,4);
  if not exist(Rec.Path+Rec.FileName) then Exit;
  Extension := UpString(Extension);
  Write(Txt1(3370,Rec.FileName));
  if AddDescription and DupeScan(Rec.FileName,ActiveArea.ScanAllAreas) then
  begin
    Write(Txt(3372));
    if Rec.Path<>Setup.Temp_Dir then Exit;
    killfile(Rec.Path+Rec.FileName);
    Exit
  end;
  SetFileSize(Rec);
  Rec.DateMoved := now;
  if Setup.Ext204.Unknown5To9[5]<>0 then
  begin
    AddUpload(Rec,ActiveArea,AddDescription);
    Exit
  end;
  case Mode of
    0: Proceed := True;
    1: begin
         Write(Txt1(1713,Rec.FileName));
         Proceed := GetYN(True)
       end;
    2: Proceed := True
  end;
  if Proceed then
    if not ProcessUpload(Rec,Mode<>2) then Exit;
  if not exist(Rec.Path+Rec.FileName) then Exit;
  if Mode=1 then
  begin
    Write(Txt(1707));
    Proceed := GetYN(True)
  end
  else
    Proceed := True;
  if (Rec.DescSize=0) and Carrier then
  begin
    Write(Txt1(3375,Rec.FileName));
    GetDescription(Rec,False);
    if Rec.DescSize>0 then
      CopyMsgData(Rec.DescSize,Rec.DescOffset,DescriptionPath,ActiveArea.dataname+'.DES')
  end;
  if Proceed then
  begin
    Write(Txt(3374));
    if copyfile(Rec.Path+Rec.FileName,ActiveArea.XmodemDir+Rec.FileName,False,True) then
      Rec.Path := ActiveArea.XmodemDir;
    if Rec.Path[Length(Rec.Path)]<>'\' then Rec.Path := Rec.Path+'\'
  end;
  WriteSystemLog(15,2,Rec.FileName);
  Rec.When := now;
  Rec.WhenRated := now;
  Rec.Downloaded := 0;
  Rec.FreeFile := False;
  FillChar(Rec.SystemNote,SizeOf(Rec.SystemNote),0);
  FillChar(Rec.Unused,SizeOf(Rec.Unused),0);
  SetFileSize(Rec);
  if Mode=0 then LogTransfer(Rec.FileName,Rec.SentBy,Rec.FileSize,0,True);
  Rec.NewFile := Mode=0;
  if Setup.AutoValidate and (Mode=0) then
  begin
    ValidateUpload(Rec);
    CreditUpload(CurrentUser,Rec);
    WriteURec
  end;
  AppendUpload(Rec);
  setarea(SavedArea);
  if Setup.ULpercent>0 then
  begin
    Bonus := Rec.FileSize div CurrentUser.lastcps;
    Bonus := (Bonus div 60)*(Setup.ULpercent div 100);
    Write(Txt1(1684,StrInt(Bonus)));
    settimeleft(TimeLeft+Bonus);
    Bonus := (Setup.ULpercent div 100)*Rec.FileSize div 1024;
    if DailyDownloadLimit+Bonus<65000 then
    begin
      DailyDownloadLimit := DailyDownloadLimit+Bonus;
      Write(Txt2(1712,StrInt(Bonus),strlong(DailyDownloadLimit)))
    end
  end;
  if ReadStatus(Status,0) then
  begin
    Inc(Status.TotalUps);
    Status.TotalUpK := Rec.FileSize div 1024+Status.TotalUpK;
    WriteStatus(Status,0)
  end;
  if ReadStatus(Status,Setup.BBSNode) then
  begin
    Inc(Status.TotalUps);
    Status.TotalUpK := Rec.FileSize div 1024+Status.TotalUpK;
    WriteStatus(Status,Setup.BBSNode)
  end;
  ReadHistory(History);
  Inc(History.Uploads);
  WriteSystemLog(16,8,Rec.FileName);
  WriteHistory(History)
end;

{ Scan uploads and update Pattern. }
procedure ScanUploads;
var
  ReservedFirst: array[1..20] of Byte;  { Reserved storage }
  Search: SearchRec;  { Working SearchRec record }
  Pattern: String[128];  { Pattern for ScanUploads }
  Count: Byte;  { Count for ScanUploads }
  ReservedCount: Integer;  { Reserved storage }
  ReservedText: String;  { Reserved storage }
  Entry: TXferEntry;  { Entry for ScanUploads }
begin
  Count := CountTempFiles;
  Write(Txt1(3376,StrInt(Count)));
  Pattern := Setup.Temp_Dir+'*.*';
  ReservedCount := 0;
  FindFirst(Pattern,$17,Search);
  while DosError=0 do
  begin
    if (Search.Name[1]<>'.') and (UpString(Search.Name)<>'FILES.BBS') then
    begin
      Entry.Rec.ProgName := 'zot';
      Entry.Rec.FileName := Search.Name;
      Entry.Rec.Path := Setup.Temp_Dir;
      if Carrier then
      begin
        clearbreak;
        Write(Txt1(3378,Entry.Rec.FileName));
        GetDestination(Entry,not Carrier);
        Entry.Rec.SentBy := OnlineName;
        Entry.Rec.When := now;
        Entry.Rec.FileSize := sizeoffile(Entry.Rec.Path+Entry.Rec.FileName);
        Entry.Rec.DlPw := '';
        Entry.Rec.SystemNote := '';
        Entry.Rec.DescLength := 0;
        Entry.Rec.DescOffset := 0;
        Entry.Rec.DescSize := 0;
        Entry.Rec.ExtDescOffset := 0;
        Entry.Rec.ExtDescSize := 0;
        Entry.Rec.Downloaded := 0;
        Entry.Rec.ProgName := '';
        Entry.Rec.OfWhat1 := 0;
        Entry.Rec.OfWhat2 := 0;
        Entry.Rec.Private := ''
      end
      else
      begin
        Entry.Rec.SystemNote := '';
        Entry.Rec.ProgName := '<Unknown>';
        Entry.Rec.OfWhat1 := 0;
        Entry.Rec.OfWhat2 := 0;
        Entry.Rec.Private := '';
        Entry.Rec.DlPw := '';
        Entry.Rec.Points := 0;
        Entry.Rec.PtsGiven := 0;
        Entry.Rec.DescSize := 0;
        Entry.Rec.DescLength := 0;
        Entry.Rec.DescOffset := 0;
        Entry.Rec.ExtDescSize := 0;
        Entry.Rec.ExtDescOffset := 0;
        Entry.Rec.SentBy := CurrentUser.Handle;
        Entry.Rec.NewFile := True;
        GetDestination(Entry,True);
        NotifyUser(#7+Entry.Rec.FileName,OnlineName);
        SetOffHook(False);
        Write(TxtUsr(420))
      end;
      AddUploads(Entry.Rec,Entry.Area,True,0)
    end;
    FindNext(Search)
  end;
  if not Carrier then WriteSystemLog(15,15,'')
end;

{ Update Pattern during CarrierLoss. }
procedure CarrierLoss;
var
  Pattern: String;  { Pattern for CarrierLoss }
  Count: Integer;  { Count for CarrierLoss }
  Entry: SearchRec;  { Working SearchRec record }
begin
  if not Carrier then
  begin
    SetOffHook(False);
    Write(TxtUsr(420))
  end;
  Exit;
  Pattern := Setup.Temp_Dir+'*.*';
  Count := 0;
  FindFirst(Pattern,$17,Entry);
  while DosError=0 do
  begin
    if (Entry.Name[1]<>'.') and (UpString(Entry.Name)<>'FILES.BBS') then Inc(Count);
    FindNext(Entry)
  end;
  WriteSystemLog(15,16,StrInt(Count))
end;

{ Select protocol and update Choice. }
procedure SelectProtocol(Mode: Byte; var Transfer: ProtoRec);
var
  Choice: Char;  { Selected option }
begin
  repeat
    ListProtocols(Mode);
    writestr(Txt1(1650,CurrentUser.DefProto)+'*');
    if LastInput='' then
      Choice := UpCase(CurrentUser.DefProto)
    else
      Choice := UpCase(LastInput[1]);
    if Choice<>'Q' then
      CurrentUser.DefProto := Choice
  until FindProtocol(Mode,Choice,Transfer) or (Choice='Q') or hungupon;
  if Choice='Q' then
    Transfer.Letter := 'Q'
end;

{ Update ReservedFlag and OldArea during BatchUpload. }
procedure BatchUpload;
var
  Status, Count, Index, Found, Start: Integer;  { Status, count, index, found and start for BatchUpload }
  ReservedFirst: array[1..262] of Byte;  { Reserved storage }
  TempPath: ProtocolPath;  { Temporary path for BatchUpload }
  ScratchRec: Records.FileRec;  { Working Records.FileRec record }
  Done, ReservedFlag: Boolean;  { Done and reserved flag flag for BatchUpload }
  ReservedSecond: array[1..4] of Byte;  { Reserved storage }
  Transfer: ProtoRec;  { Working ProtoRec record }
  OldArea: Byte;  { Old area for BatchUpload }
  HangUp: Boolean;  { Hang up from GetYN }
begin
  Count := 0;
  Done := False;
  ReservedFlag := False;
  if BatchCount>0 then ClearBatch;
  if BatchCount>0 then Exit;
  if not (ActiveArea.upload and check_ACS(CurrentUser,StatusBaud,Setup.BbsNode,TimeLeft,CurrentFileConference.PostAccess)) then
  begin
    Write(Txt(3380));
    Exit
  end;
  if timetillevent<30 then
  begin
    Write(Txt(3382));
    Exit
  end;
  killfile(DszLogPath);
  Write(Txt1(3384,ActiveArea.Name));
  OldArea := CurArea;
  repeat
    Inc(Count);
    InputLimit := 12;
    writestr(Txt1(3386,StrInt(Count))+'*');
    if (LastInput<>'') and not CheckBadFiles(LastInput) then
    begin
      Write(Txt(3363));
      Dec(Count)
    end
    else if (LastInput<>'') and CheckBadFiles(LastInput) then
    begin
      BatchFiles[Count].Rec.FileName := LastInput;
      GetDestination(TXferEntry(BatchFiles[Count]),False);
      setarea(BatchFiles[Count].Area);
      if (Length(BatchFiles[Count].Name)>0) and DupeScan(BatchFiles[Count].Name,ActiveArea.ScanAllAreas) then
      begin
        Write(Txt(3388));
        Dec(Count)
      end
      else if Length(BatchFiles[Count].Name)>0 then
      begin
        BatchFiles[Count].Path := Setup.Temp_Dir;
        BatchFiles[Count].Rec.DescSize := 0;
        BatchFiles[Count].Rec.DescLength := 0;
        BatchFiles[Count].Rec.DescOffset := 0;
        BatchFiles[Count].Rec.ExtDescSize := 0;
        BatchFiles[Count].Rec.ExtDescOffset := 0;
        BatchFiles[Count].Rec.NewFile := True;
        BatchFiles[Count].Rec.SentBy := CurrentUser.Handle;
        SetFileSize(BatchFiles[Count].Rec);
        GetUploadInfo(BatchFiles[Count].Rec)
      end
      else
        Done := True;
      if Count=50 then Done := True
    end
    else
      Done := True
  until Done or hungupon;
  setarea(OldArea);
  Dec(Count);
  TempPath := Setup.Temp_Dir;
  SelectProtocol(1,Transfer);
  if Transfer.Letter='Q' then Exit;
  if (Count=0) and (BatchCount>0) then ClearBatch;
  Write(Txt(3310));
  HangUp := GetYN(False);
  Start := timer;
  Status := ReceiveFile(Transfer,TempPath);
  if HangUp and AutoLogoff then
  begin
    disconnect(True);
    SetOffHook(False)
  end;
  CarrierLoss;
  Found := CountTempFiles;
  if Count>Found then Write(Txt(3392));
  if Count<Found then Write(Txt(3394));
  for Index := 1 to Count do
    if exist(Setup.Temp_Dir+BatchFiles[Index].Name) then
    begin
      ScratchRec.Points := 0;
      ScratchRec.DescSize := 0;
      AddUploads(BatchFiles[Index].Rec,BatchFiles[Index].Area,True,0)
    end;
  ScanUploads;
  ShowTransferStatistics;
  if not hungupon then ApplyUserNotices(CurrentUser)
end;

{ Clear batch and update BatchCount. }
procedure ClearBatch;
begin
  Write(Txt1(3397,StrInt(BatchCount)));
  if GetYN(True) then
    BatchCount := 0
end;

{ Update LastInput during RemoveFromBatch. }
procedure RemoveFromBatch;
var
  Index: Integer;  { Index from valu }
begin
  if BatchCount>=1 then
  begin
    repeat
      writestr(Txt1(3398,StrInt(BatchCount))+'*');
      if LastInput[1]='?' then
      begin
        ListBatch;
        LastInput := '-1'
      end;
      if UpCase(LastInput[1])='Q' then
        LastInput := '0';
      Index := valu(LastInput);
      if Index>0 then DelFromBatch(Index)
    until (Index=0) or hungupon or (BatchCount<1);
    if Index=0 then Exit
  end
end;

{ List protocols using PROTOCOL.DAT. }
procedure ListProtocols(Mode: Byte);
var
  F: file of ProtoRec;  { File opened using Path }
  Entry: ProtoRec;  { Data read from F }
  Path: ProtocolPath;  { Path for ListProtocols }
  Reserved: Word;  { Reserved storage }
  Index: Integer;
begin
  if exist(Setup.Display_Dir+'PROT'+StrInt(Mode)+'.BBS') then
    printfile(Setup.Display_Dir+'PROT'+StrInt(Mode)+'.BBS')
  else
  begin
    case Mode of
      0: ;
      1: Write(Txt(3437));
      2: Write(Txt(3438));
      3: Write(Txt(3439));
      4: Write(Txt(3440));
      5: Write(Txt(3441))
    end;
    Path := Setup.Node_Dir+'PROTOCOL.DAT';
    Assign(F,Path);
    Reset(F);
    if IOResult<>0 then
    begin
      Write(Txt(3402));
      close(F);
      Exit
    end
    else
    begin
      for Index := 0 to FileSize(F)-1 do
      begin
        Read(F,Entry);
        if Entry.Class=Mode then
          Write(Txt2(3404,Entry.Letter,Entry.Desc))
      end;
      close(F);
      Write(Txt(3406))
    end
  end
end;

{ Access download.lst. }
function PrepDownload: Boolean;
var
  TransferList: Text;  { File opened using Setup.Node_Dir }
  BatchList: file of FileNetBatchEntry;  { File opened using Setup.Mail_Dir }
  Index: Integer;  { Index into BatchFiles }
begin
  PrepDownload := False;
  if BatchCount=0 then
  begin
    killfile(Setup.Mail_Dir+strlong(CurrentUser.UserID)+'.LST');
    killfile(Setup.Node_Dir+'download.lst');
    Write(Txt(3408));
    Exit
  end;
  if TimeAllowed(BatchSize) then Exit;
  if PointsAllowed(BatchPoints) then Exit;
  if KbAllowed(BatchSize div 1024) then Exit;
  killfile(DszLogPath);
  Assign(TransferList,Setup.Node_Dir+'download.lst');
  Rewrite(TransferList);
  for Index := 1 to BatchCount do
    WriteLn(TransferList,MakePath(BatchFiles[Index].Path,BatchFiles[Index].Name));
  TextClose(TransferList);
  close(TransferList);
  Assign(BatchList,Setup.Mail_Dir+strlong(CurrentUser.UserID)+'.LST');
  Rewrite(BatchList);
  for Index := 1 to BatchCount do Write(BatchList,BatchFiles[Index]);
  close(BatchList);
  PrepDownload := True;
  if TempSysop then
  begin
    Write(Txt(3410));
    CurrentUser.Level := RegularLevel;
    CurrentUser.UDLevel := RegularXferLevel;
    TempSysop := False;
    WriteURec;
    BottomLine
  end
end;

{ Test whether BatchCount = 0. }
function DownloadResults: Boolean;
var
  Index: Integer;  { Index into BatchFiles }
  Entry: Records.FileRec;  { Working Records.FileRec record }
  Points: Integer;  { Points for DownloadResults }
begin
  Points := 0;
  Write(Txt(3412));
  AbortOutput := True;
  clearbreak;
  Write(Txt(3414));
  for Index := 1 to BatchCount do
  begin
    { The original reads the previous iteration's entry before loading this one. }
    Points := Points+Entry.Points;
    Entry:=BatchFiles[Index].Rec;
    if ProcessResult(MakePath(Entry.Path,Entry.FileName),
      TXferEntry(BatchFiles[Index])) then
      BatchFiles[Index].Name := ''
    else
      Write(Txt(3418))
  end;
  for Index := BatchCount downto 1 do
    if BatchFiles[Index].Name='' then DelFromBatch(Index);
  Write(Txt(3420));
  killfile(DszLogPath);
  if PrepDownload then;
  WriteURec;
  killfile(DszLogPath);
  DownloadResults := BatchCount=0
end;

{ Access download.lst. }
procedure BatchDownload;
var
  IndexOrStatus: Integer;  { Index or status from ReceiveFile }
  Transfer: ProtoRec;  { Working ProtoRec record }
  HangUp: Boolean;  { Hang up from GetYN }
  Destination: String;  { Destination for BatchDownload }
  Completed: Boolean;  { Completed from copyfile }
begin
  if not PrepDownload then Exit;
  if LocalCall then
  begin
    Destination := Setup.NUU_Dir;
    IndexOrStatus := 0;
    while BatchCount>IndexOrStatus do
    begin
      Inc(IndexOrStatus);
      if IsImage(BatchFiles[IndexOrStatus].Name) then
      begin
        if exist(Setup.GifView) then
          swapexecute(Setup.GifView,
            MakePath(BatchFiles[IndexOrStatus].Path,BatchFiles[IndexOrStatus].Name)+' /a',0)
      end
      else
      begin
        Write(Txt1(3423,BatchFiles[IndexOrStatus].Name));
        if GetYN(True) then
        begin
          writestr(Txt2(3424,BatchFiles[IndexOrStatus].Name,Destination)+'*');
          if LastInput<>'' then Destination := LastInput;
          if Destination[Length(Destination)]<>'\' then Destination := Destination+'\';
          Completed := copyfile(BatchFiles[IndexOrStatus].Path+BatchFiles[IndexOrStatus].Name,
            Destination+BatchFiles[IndexOrStatus].Name,False,False);
          if Completed then
          begin
            DelFromBatch(IndexOrStatus);
            Dec(IndexOrStatus)
          end
        end
        else
        begin
          Write(Txt1(3422,BatchFiles[IndexOrStatus].Name));
          if GetYN(False) then
            printfile(MakePath(BatchFiles[IndexOrStatus].Path,BatchFiles[IndexOrStatus].Name))
        end
      end
    end
  end
  else
  begin
    ListBatch;
    SelectProtocol(2,Transfer);
    if Transfer.Letter='Q' then Exit;
    Write(Txt(3310));
    HangUp := GetYN(False);
    Write(Txt(1658));
    IndexOrStatus := ReceiveFile(Transfer,Setup.Node_Dir+'download.lst');
    ModemInLock := False;
    Completed := DownloadResults;
    if HangUp and AutoLogoff then
    begin
      disconnect(True);
      SetOffHook(False)
    end
    else if not Completed then
      Write(Txt(1666));
    if CountTempFiles>0 then ScanUploads
  end
end;

{ Update HangUp and Status during BiDirectional. }
procedure BiDirectional;
var
  Status: Integer;  { Status from ReceiveFile }
  HangUp: Boolean;  { Hang up from GetYN }
  Transfer: ProtoRec;  { Working ProtoRec record }
  Completed: Boolean;  { Completed flag for BiDirectional }
begin
  if not PrepDownload then Exit;
  if LocalCall and not IsAuthor then
  begin
    Write(Txt(430));
    Exit
  end;
  ListBatch;
  SelectProtocol(5,Transfer);
  if Transfer.Letter='Q' then Exit;
  Write(Txt(3310));
  HangUp := GetYN(False);
  Write(Txt(3426));
  Status := ReceiveFile(Transfer,Setup.Node_Dir+'download.lst');
  ModemInLock := False;
  Completed := DownloadResults;
  if HangUp and AutoLogoff then
  begin
    disconnect(True);
    SetOffHook(False)
  end
  else if not Completed then
    Write(Txt(1666));
  if CountTempFiles>0 then
  begin
    Write(Txt(3428));
    ScanUploads
  end
end;

{ Call SelectProtocol from DownloadFile. }
function DownloadFile(Protocol: Char; Path, FileName: ProtocolPath): Boolean;
var
  Transfer: ProtoRec;  { Working ProtoRec record }
begin
  DownloadFile := False;
  SelectProtocol(4,Transfer);
  if Transfer.Letter<>'Q' then
    DownloadFile := (SendFile(Transfer,Path,FileName)=0) or True
end;

{ Test whether Status = 0. }
function UploadFile(Protocol: Char; Path, FileName: ProtocolPath): Boolean;
var
  Transfer: ProtoRec;  { Working ProtoRec record }
  Status, Reserved: Integer;  { Status and reserved for UploadFile }
begin
  if not validfilename(FileName) then
  begin
    Write(Txt(1680));
    UploadFile := False
  end
  else
  begin
    SelectProtocol(3,Transfer);
    if Transfer.Letter='Q' then
      UploadFile := False
    else
    begin
      Status := SendFile(Transfer,Path,FileName);
      UploadFile := Status=0
    end
  end
end;

{ Update Path and Status during AttachFile. }
procedure AttachFile(var Index: MsgIndexRec; Path: String);
var
  EntryType: Integer;  { Entry type for AttachFile }
  Copied: Boolean;  { Copied from copyfile }
  Directory, Stem, Extension: String[79];  { Directory, stem and extension for AttachFile }
  Search: SearchRec;  { Working SearchRec record }
  Status: Integer;  { Status for AttachFile }
begin
  if Path[Length(Path)]='\' then Path := Copy(Path,1,Length(Path)-1);
  FindFirst(Path,$3F,Search);
  if DosError<>0 then
  begin
    WriteLn('File Attached Directory at ',Path,' not found.');
    Status := IOResult;
    MkDir(Path);
    Status := IOResult;
    if Status<>0 then
    begin
      WriteLn('  Error creating directory - please create manually.');
      WriteLn('  Note: When running under a non-DOS environment,');
      WriteLn('        all directories may need to be created manually.')
    end
  end;
  if not Online then
  begin
    DTTT.AllowCD := True;
    LastInput := Display_Directory(Copy(Path,1,3)+'*.*',EntryType);
    FSplit(LastInput,Directory,Stem,Extension);
    if Path[Length(Path)]<>'\' then Path := Path+'\';
    if Directory<>Setup.Mail_Dir then
      Copied := copyfile(LastInput,Path+Stem+Extension,True,False);
    if exist(Path+Stem+Extension) then
      Index.FileName := Stem+Extension
    else
      Index.FileName := ''
  end
  else
  begin
    WriteLn;
    InputLimit := 12;
    writestr(Txt(3432)+'*');
    Index.FileName := LastInput;
    if Path[Length(Path)]<>'\' then Path := Path+'\';
    if Length(Index.FileName)>0 then
    begin
      if not UploadFile('?',Path,Index.FileName) then
      begin
        Index.FileName := '';
        Write(Txt(3434))
      end
      else
      begin
        Write(Txt(3436));
        WriteSystemLog(12,7,Index.FileName)
      end
    end
    else
      Index.FileName := ''
  end
end;

{ Find protocol using PROTOCOL.DAT. }
function FindProtocol(Mode: Byte; Code: Char; var Transfer: ProtoRec): Boolean;
var
  Item: ProtoRec;  { Data written to F }
  Index: Byte;  { Record position for F }
  F: file of ProtoRec;  { File opened using Setup.Node_Dir }
  Reserved: Boolean;  { Reserved storage }
  Status: Integer;  { Status from ResetFile }
begin
  FindProtocol := False;
  Reserved := False;
  Assign(F,Setup.Node_Dir+'PROTOCOL.DAT');
  Status := ResetFile(File(F),SizeOf(ProtoRec),2);
  if Status=2 then
  begin
    close(F);
    Item.Letter := 'Z';
    Item.Desc := 'Internal Zmodem';
    Item.ProgName := '!Z';
    Item.Param := '';
    Rewrite(F);
    for Index := 1 to 4 do
    begin
      Item.Class := Index;
      Write(F,Item)
    end;
    close(F)
  end
  else
  begin
    Index := 0;
    for Index := 0 to Byte(FileSize(F)) do
    begin
      Seek(F,Index);
      Read(F,Item);
      if (UpCase(Code)=Item.Letter) and (Item.Class=Mode) then
      begin
        Transfer:=Item;
        FindProtocol := True
      end
    end;
    close(F)
  end
end;

{ Restore batch using datestr. }
procedure RestoreBatch;
var
  List: file of FileNetBatchEntry;  { File opened using Setup.Mail_Dir }
  Entry: FileNetBatchEntry;  { Data read from List }
  Index: Integer;

  { Add net file and update Item.Rec.Path. }
  function AddNetFile(Item: FileNetBatchEntry): Boolean;
  var
    Directory: file of Records.FileRec;  { File opened using Item.Base }
    ListedFile: Records.FileRec;  { Data read from Directory }
  begin
    AddNetFile := False;
    Assign(Directory,Item.Base+'.dir');
    Reset(Directory);
    if Item.Number<FileSize(Directory) then
    begin
      Seek(Directory,Item.Number);
      Read(Directory,ListedFile);
      if ListedFile.FileName=Item.Rec.FileName then
      begin
        if exist(Item.Rec.Path+Item.Rec.FileName) then
          AddNetFile := True;
        if (ListedFile.Path<>Item.Rec.Path) and
           exist(ListedFile.Path+ListedFile.FileName) then
        begin
          Write(Txt(1657));
          if copyfile(ListedFile.Path+ListedFile.FileName,
            Setup.Buffer_Dir+ListedFile.FileName,False,False) then
          begin
            AddNetFile := True;
            Item.Rec.Path := Setup.Buffer_Dir;
            ProcessFiles(Item.Rec,True)
          end
        end
      end
    end;
    close(Directory)
  end;

begin
  if not exist(Setup.Mail_Dir+strlong(CurrentUser.UserID)+'.LST') then Exit;
  Assign(List,Setup.Mail_Dir+strlong(CurrentUser.UserID)+'.LST');
  Reset(List);
  Write(Txt5(3522,
    datestr(filetime(Setup.Mail_Dir+strlong(CurrentUser.UserID)+'.LST')),
    timestr(filetime(Setup.Mail_Dir+strlong(CurrentUser.UserID)+'.LST')),
    strlong(FileSize(List)),'',''));
  close(List);
  if not GetYN(True) then
  begin
    Erase(List);
    Exit
  end;
  Reset(List);
  for Index := 1 to FileSize(List) do
  begin
    Read(List,Entry);
    if AddNetFile(Entry) then
    begin
      Write(Txt1(3526,Entry.Name));
      Inc(BatchCount);
      BatchFiles[BatchCount]:=Entry
    end
    else
      Write(Txt1(3524,Entry.Name))
  end;
  close(List);
  Erase(List)
end;

{ Provide a placeholder entry point for PROTOCOL. }
procedure protocoldummy;
var
  Reserved: Word;  { Reserved storage }
begin
  Reserved := 0
end;

begin
end.
