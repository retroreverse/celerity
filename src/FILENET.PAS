{ File network sessions and replies. }
{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit FILENET;

interface

function AbortKey: Boolean;
function WaitForReply(Expected: String): Boolean;
procedure HostSession;
procedure CallSession(Request: String);

implementation

uses Crt, Modem, GenSubs, TitlePg, Records, Vars, Dos, Subs1,
     ModemCmd, MsgBase, LangText, XferUtil, MainCore, Protocol, EditTyp;

{ Update Key during AbortKey. }
function AbortKey: Boolean;
var
  Key: Char;  { Key for AbortKey }
begin
  if KeyPressed then Key := ReadKey;
  if Key = #27 then AbortKey := True
  else AbortKey := False;
  if not Carrier then AbortKey := True
  else AbortKey := False
end;

{ Wait for the response to the request. }
function WaitForReply(Expected: String): Boolean;
var
  Reply: String;  { Reply for WaitForReply }
  Done: Boolean;  { Signals completion of the loop }
  Deadline: LongInt;  { Deadline for WaitForReply }
begin
  Done := False;
  Deadline := now + 7500;
  Reply := '';
  GotoXY(1, 24);
  ClrEol;
  repeat
    repeat until (NumChars > 0) or (now > Deadline) or not Carrier;
    while NumChars > 0 do begin
      Delay(20);
      Reply := Reply + GetChar;
      Write(Usr, Reply[Length(Reply)])
    end;
    if Pos(Expected, Reply) > 0 then Done := True;
    if Pos('000000', Reply) > 0 then Done := True;
    if AbortKey then Done := True
  until Done or (now > Deadline);
  WaitForReply := Done
end;

{ Update NetName and Password during HostSession. }
procedure HostSession;
var
  SendList: array[1..20] of String;  { Send list table for HostSession }
  SendCount: Byte;  { Index into SendList }
  ReceiveList: array[1..20] of String;  { Receive list table for HostSession }
  ReceiveCount: Byte;  { Receive count for HostSession }
  AccountName, ReceivePath, NetName, Password, DateText, ConfigPass, Line: String;  { Account name through line for HostSession }
  I: Integer;
  Config: Text;  { File opened using Setup.Data_Dir }
  ProtocolName: String;  { Protocol name for HostSession }
  Transfer: ProtoRec;  { Working ProtoRec record }
  ReservedProtocol: Byte; { Preserves the temporary string layout. }

  { Install caller files using SENDFILE.DIR and sendfile.des. }
  procedure InstallCallerFiles;
  var
    SourceName, DestName: String[128];  { Source name and dest name for InstallCallerFiles }
    ReservedBeforeEntry: array[1..130] of Byte;  { Reserved storage }
    Entry: Records.FileRec;  { Data read from Index }
    ReservedBeforeDrive: array[1..20] of Byte;  { Reserved storage }
    Drive: Char;  { Drive for InstallCallerFiles }
    Error: Word;  { Error from ResetFile }
    ReservedSpace: Real;  { Reserved storage }
    MovedFile: File;  { File opened using SourceName }
    Mapping, Dir, Name, Ext: String;  { Mapping, directory, name and extension for InstallCallerFiles }
    I, J: Integer;
    Dest, Index: File of Records.FileRec;  { File of Records.FileRec records }
  begin
    Assign(Index, Setup.Temp_Dir + 'SENDFILE.DIR');
    Reset(Index);
    if IOResult <> 0 then Exit;
    for I := 1 to Integer(FileSize(Index)) do begin
      Read(Index, Entry);
      SourceName := MakePath(Setup.Temp_Dir, Entry.FileName);
      J := 0;
      Mapping := '';
      while J < ReceiveCount do begin
        Inc(J);
        if Entry.ProgName = Copy(ReceiveList[J], 1, Pos(';', ReceiveList[J]) - 1) then
          Mapping := ReceiveList[J]
      end;
      if Mapping <> '' then Delete(Mapping, 1, Pos(';', Mapping));
      FSplit(Mapping, Dir, Name, Ext);
      DestName := MakePath(ReceivePath, Entry.FileName);
      Drive := UpCase(DestName[1]);
      if DiskFree(Ord(Drive) - 64) < Entry.FileSize then begin
        Write(Txt1(1844, streal(Entry.FileSize - ReservedSpace)));
        Exit
      end else if DiskFree(Ord(Drive) - 64) = -1 then begin
        Write(Txt(1840));
        Exit
      end;
      if UpCase(SourceName[1]) = UpCase(DestName[1]) then begin
        Write(Txt2(1846, SourceName, DestName));
        Assign(MovedFile, SourceName);
        Rename(MovedFile, DestName)
      end else begin
        Write(Txt2(1848, SourceName, DestName));
        if copyfile(SourceName, DestName, True, True) then killfile(SourceName)
        else begin
          Write(Txt(1850));
          Exit
        end
      end;
      if Entry.DescSize > 0 then
        CopyMsgData(Entry.DescSize, Entry.DescOffset, Setup.Temp_Dir + 'sendfile.des',
                      Dir + Name + '.des');
      if Entry.ExtDescSize > 0 then begin
        Entry.ExtDescSize := 0;
        Entry.ExtDescOffset := 0
      end;
      Entry.Path := ReceivePath;
      Entry.DateMoved := now;
      Entry.When := now;
      Entry.SentBy := AccountName;
      Entry.Downloaded := 0;
      Entry.DLPW := '';
      Entry.FreeFile := False;
      Entry.PtsGiven := 0;
      Entry.Points := Entry.FileSize div 1024 div Setup.PointVal;
      Assign(Dest, Mapping);
      repeat
        close(Dest);
        Error := ResetFile(File(Dest), SizeOf(Records.FileRec), 2)
      until Byte(Error) in [0, 2];
      if Error = 2 then Rewrite(Dest);
      Seek(Dest, FileSize(Dest));
      Write(Dest, Entry);
      close(Dest)
    end
  end;

  { Build caller send list using xferlist.kau and recfiles.dir. }
  procedure BuildCallerSendList;
  var
    Incoming, DescFile: File of Records.FileRec;  { File of Records.FileRec records }
    ListFile: Text;  { File opened using Setup.Node_Dir }
    I, J: Integer;
    Mapping, Dir, Name, Ext: String;  { Mapping, directory, name and extension for BuildCallerSendList }
    Entry: Records.FileRec;  { Data read from Incoming }
  begin
    Assign(ListFile, Setup.Node_Dir + 'xferlist.kau');
    Rewrite(ListFile);
    WriteLn(ListFile, Setup.Temp_Dir + 'recfiles.dir');
    WriteLn(ListFile, Setup.Temp_Dir + 'recfiles.des');
    Assign(Incoming, Setup.Temp_Dir + 'CALLREQ');
    Reset(Incoming);
    for I := 1 to Integer(FileSize(Incoming)) do begin
      Read(Incoming, Entry);
      J := 0;
      Mapping := '';
      while J < ReceiveCount do begin
        Inc(J);
        if Entry.ProgName = Copy(ReceiveList[J], 1, Pos(';', ReceiveList[J]) - 1) then
          Mapping := ReceiveList[J]
      end;
      if Mapping <> '' then begin
        Delete(Mapping, 1, Pos(';', Mapping));
        FSplit(Mapping, Dir, Name, Ext);
        CopyMsgData(Entry.DescSize, Entry.DescOffset, Dir + Name + '.DES',
                      Setup.Temp_Dir + 'CALLREQ.DES')
      end;
      WriteLn(ListFile, MakePath(BatchFiles[I].Path, BatchFiles[I].Name))
    end;
    TextClose(ListFile);
    close(ListFile);
    close(Incoming);
    Rename(Incoming, Setup.Temp_Dir + 'recfiles.dir');
    Assign(DescFile, Setup.Temp_Dir + 'CALLREQ.DES');
    Rename(DescFile, Setup.Temp_Dir + 'recfiles.des')
  end;

  { Update Mapping and Error for HostSession. }
  procedure MergeCallerRequests;
  var
    Mapping: String;  { Mapping for MergeCallerRequests }
    Host, Incoming, Dest: File of Records.FileRec;  { File of Records.FileRec records }
    Entry, Existing: Records.FileRec;  { Working Records.FileRec record }
    Error: Word;  { Error from ResetFile }
    I, J: Integer;
    Seen: Boolean;  { Seen from UpString }
  begin
    Assign(Incoming, Setup.Temp_Dir + 'CALLFILE');
    Reset(Incoming);
    if IOResult <> 0 then Exit;
    Assign(Host, Setup.Temp_Dir + 'HOSTREQ');
    Reset(Host);
    if IOResult <> 0 then Rewrite(Host);
    for I := 1 to Integer(FileSize(Incoming)) do begin
      Read(Incoming, Entry);
      J := 0;
      Mapping := '';
      while J < ReceiveCount do begin
        Inc(J);
        if Entry.ProgName = Copy(ReceiveList[J], 1, Pos(';', ReceiveList[J]) - 1) then
          Mapping := ReceiveList[J]
      end;
      if Mapping <> '' then begin
        Delete(Mapping, 1, Pos(';', Mapping));
        Assign(Dest, Mapping);
        repeat
          close(Dest);
          Error := ResetFile(File(Dest), SizeOf(Records.FileRec), 2)
        until (Error = 0) or hungupon;
        J := 0;
        Seen := False;
        while (J < FileSize(Dest)) and not Seen do begin
          Inc(J);
          Read(Dest, Existing);
          Seen := UpString(Entry.FileName) = UpString(Existing.FileName)
        end;
        if not Seen then begin
          Seek(Host, FileSize(Host));
          Write(Host, Entry)
        end
      end
    end;
    close(Host);
    close(Dest);
    close(Incoming)
  end;

  { Update Stamp and Area for HostSession. }
  procedure CollectCallerFileList(SourceName, Since: String);
  var
    Host, Source: File of Records.FileRec;  { File of Records.FileRec records }
    Entry: Records.FileRec;  { Data read from Source }
    I: Integer;
    Error: Word;  { Error from ResetFile }
    Area: String;  { Area from UpString }
    Stamp: LongInt;  { Stamp from dateval }
  begin
    Stamp := dateval(Copy(Since, 1, 8));
    Area := UpString(Copy(SourceName, 1, Pos(';', SourceName) - 1));
    Delete(SourceName, 1, Pos(';', SourceName));
    Assign(Source, SourceName);
    Error := ResetFile(File(Source), SizeOf(Records.FileRec), 2);
    if Error <> 0 then Exit;
    Writeln('FileNet area: ', Area, '  Collating from ', SourceName);
    Assign(Host, Setup.Temp_Dir + 'HOSTFILE');
    Reset(Host);
    if IOResult = 2 then Rewrite(Host);
    for I := 1 to Integer(FileSize(Source)) do begin
      Read(Source, Entry);
      if Entry.When > Stamp then begin
        Entry.ProgName := Area;
        Seek(Host, FileSize(Host));
        Write(Host, Entry)
      end
    end;
    close(Source);
    close(Host)
  end;


begin
  writestr(':Account Info?*');
  NetName := UpString(LastInput);
  writestr(':Pass?*');
  Password := LastInput;
  writestr(':Date?*');
  DateText := LastInput;
  writestr(':Protocol?*');
  ProtocolName := LastInput;
  Assign(Config, Setup.Data_Dir + NetName + '.NET');
  Reset(Config);
  if IOResult <> 0 then begin
    WriteLn('Could not find file: ', NetName + '.NET');
    disconnect(True);
    Exit
  end;
  Readln(Config, AccountName);
  Readln(Config, ConfigPass);
  Readln(Config, ReceivePath);
  if not match(ConfigPass, Password) then begin
    WriteLn('Incorrect Password');
    disconnect(True);
    Exit
  end;
  WriteLn('Collating...');
  killfile(Setup.Temp_Dir + 'HOSTFILE');
  SendCount := 0;
  ReceiveCount := 0;
  repeat
    Readln(Config, Line);
    if UpString(Copy(Line, 1, 5)) = 'SEND ' then begin
      Inc(SendCount);
      Delete(Line, 1, 5);
      SendList[SendCount] := Line
    end;
    if UpString(Copy(Line, 1, 8)) = 'RECEIVE ' then begin
      Inc(ReceiveCount);
      Delete(Line, 1, 8);
      ReceiveList[SendCount] := Line
    end
  until Eof(Config) or hungupon;
  close(Config);
  for I := 1 to SendCount do CollectCallerFileList(SendList[SendCount], DateText);
  WriteLn('** Sending HostFile');
  repeat until WaitForReply('%% Send Hostfile Please') or hungupon;
  case UpCase(ProtocolName[1]) of
    'H': begin
      if not FindProtocol(5, 'H', Transfer) then;
      I := SendFile(Transfer, Setup.Temp_Dir, 'HOSTFILE')
    end;
    'Z': begin
      if not FindProtocol(1, 'Z', Transfer) then;
      I := SendFile(Transfer, Setup.Temp_Dir, 'HOSTFILE');
      if not FindProtocol(2, 'Z', Transfer) then;
      I := SendFile(Transfer, Setup.Temp_Dir, 'CALLFILE')
    end
  end;
  MergeCallerRequests;
  WriteLn('** Sending HostReq');
  repeat until WaitForReply('%% Send HostReq Please') or hungupon;
  case UpCase(ProtocolName[1]) of
    'H': begin
      if not FindProtocol(5, 'H', Transfer) then;
      I := SendFile(Transfer, Setup.Temp_Dir, 'HOSTREQ')
    end;
    'Z': begin
      if not FindProtocol(1, 'Z', Transfer) then;
      I := SendFile(Transfer, Setup.Temp_Dir, 'HOSTREQ');
      if not FindProtocol(2, 'Z', Transfer) then;
      I := SendFile(Transfer, Setup.Temp_Dir, 'CALLREQ')
    end
  end;
  BuildCallerSendList;
  WriteLn('** Sending Requested Files');
  repeat until WaitForReply('%% Send Files Please') or hungupon;
  case UpCase(ProtocolName[1]) of
    'H': begin
      if not FindProtocol(5, 'H', Transfer) then;
      I := ReceiveFile(Transfer, Setup.Temp_Dir)
    end;
    'Z': begin
      if not FindProtocol(1, 'Z', Transfer) then;
      I := ReceiveFile(Transfer, Setup.Temp_Dir);
      if not FindProtocol(2, 'Z', Transfer) then;
      I := ReceiveFile(Transfer, Setup.Temp_Dir)
    end
  end;
  WriteLn('Complete.  Date: ', datestr(now), ' ',
        timestr(now));
  disconnect(True);
  InstallCallerFiles
end;

{ Call session and update SendCount. }
procedure CallSession(Request: String);
var
  SendList: array[1..20] of String;  { Send list table for CallSession }
  SendCount: Byte;  { Index into SendList }
  ReceiveList: array[1..20] of String;  { Receive list table for CallSession }
  ReceiveCount: Byte;  { Receive count for CallSession }
  AccountName, ReceivePath, Reserved1, Reserved2, Reply, Password, Number, Line: String;  { Account name through line for CallSession }
  I: Integer;
  Key: Char;  { Key for CallSession }
  Config: Text;  { File opened using Setup.Data_Dir }
  ProtocolName: String;  { Protocol name for CallSession }
  Transfer: ProtoRec;  { Working ProtoRec record }
  ReservedDate: Word;  { Reserved storage }
  DateStamp: LongInt;  { Date stamp from dateval }

  { Install host files using RECFILES.DIR and RECFILES.des. }
  procedure InstallHostFiles;
  var
    SourceName, DestName: String[128];  { Source name and dest name for InstallHostFiles }
    ReservedBeforeEntry: array[1..130] of Byte;  { Reserved storage }
    Entry: Records.FileRec;  { Data read from Index }
    ReservedBeforeDrive: array[1..20] of Byte;  { Reserved storage }
    Drive: Char;  { Drive for InstallHostFiles }
    Error: Word;  { Error from ResetFile }
    ReservedSpace: Real;  { Reserved storage }
    MovedFile: File;  { File opened using SourceName }
    Mapping, Dir, Name, Ext: String;  { Mapping, directory, name and extension for InstallHostFiles }
    I, J: Integer;
    Dest, Index: File of Records.FileRec;  { File of Records.FileRec records }
  begin
    Assign(Index, Setup.Temp_Dir + 'RECFILES.DIR');
    Reset(Index);
    if IOResult <> 0 then Exit;
    for I := 1 to Integer(FileSize(Index)) do begin
      Read(Index, Entry);
      SourceName := MakePath(Setup.Temp_Dir, Entry.FileName);
      J := 0;
      Mapping := '';
      while J < ReceiveCount do begin
        Inc(J);
        if Entry.ProgName = Copy(ReceiveList[J], 1, Pos(';', ReceiveList[J]) - 1) then
          Mapping := ReceiveList[J]
      end;
      if Mapping <> '' then Delete(Mapping, 1, Pos(';', Mapping));
      FSplit(Mapping, Dir, Name, Ext);
      DestName := MakePath(ReceivePath, Entry.FileName);
      Drive := UpCase(DestName[1]);
      if DiskFree(Ord(Drive) - 64) < Entry.FileSize then begin
        Write(Txt1(1844, streal(Entry.FileSize - ReservedSpace)));
        Exit
      end else if DiskFree(Ord(Drive) - 64) = -1 then begin
        Write(Txt(1840));
        Exit
      end;
      if UpCase(SourceName[1]) = UpCase(DestName[1]) then begin
        Write(Txt2(1846, SourceName, DestName));
        Assign(MovedFile, SourceName);
        Rename(MovedFile, DestName)
      end else begin
        Write(Txt2(1848, SourceName, DestName));
        if copyfile(SourceName, DestName, True, True) then killfile(SourceName)
        else begin
          Write(Txt(1850));
          Exit
        end
      end;
      if Entry.DescSize > 0 then
        CopyMsgData(Entry.DescSize, Entry.DescOffset, Setup.Temp_Dir + 'RECFILES.des',
                      Dir + Name + '.des');
      if Entry.ExtDescSize > 0 then begin
        Entry.ExtDescSize := 0;
        Entry.ExtDescOffset := 0
      end;
      Entry.Path := ReceivePath;
      Entry.DateMoved := now;
      Entry.When := now;
      Entry.SentBy := AccountName;
      Entry.Downloaded := 0;
      Entry.DLPW := '';
      Entry.FreeFile := False;
      Entry.PtsGiven := 0;
      Entry.Points := Entry.FileSize div 1024 div Setup.PointVal;
      Assign(Dest, Mapping);
      repeat
        close(Dest);
        Error := ResetFile(File(Dest), SizeOf(Records.FileRec), 2)
      until Byte(Error) in [0, 2];
      if Error = 2 then Rewrite(Dest);
      Seek(Dest, FileSize(Dest));
      Write(Dest, Entry);
      close(Dest)
    end
  end;

  { Build host send list using xferlist.kau and SENDFILE.dir. }
  procedure BuildHostSendList;
  var
    Incoming, DescFile: File of Records.FileRec;  { File of Records.FileRec records }
    ListFile: Text;  { File opened using Setup.Node_Dir }
    I, J: Integer;
    Mapping, Dir, Name, Ext: String;  { Mapping, directory, name and extension for BuildHostSendList }
    Entry: Records.FileRec;  { Data read from Incoming }
  begin
    Assign(ListFile, Setup.Node_Dir + 'xferlist.kau');
    Rewrite(ListFile);
    WriteLn(ListFile, Setup.Temp_Dir + 'SENDFILE.dir');
    WriteLn(ListFile, Setup.Temp_Dir + 'SENDFILE.des');
    Assign(Incoming, Setup.Temp_Dir + 'HOSTREQ');
    Reset(Incoming);
    for I := 1 to Integer(FileSize(Incoming)) do begin
      Read(Incoming, Entry);
      J := 0;
      Mapping := '';
      while J < ReceiveCount do begin
        Inc(J);
        if Entry.ProgName = Copy(ReceiveList[J], 1, Pos(';', ReceiveList[J]) - 1) then
          Mapping := ReceiveList[J]
      end;
      if Mapping <> '' then begin
        Delete(Mapping, 1, Pos(';', Mapping));
        FSplit(Mapping, Dir, Name, Ext);
        CopyMsgData(Entry.DescSize, Entry.DescOffset, Dir + Name + '.DES',
                      Setup.Temp_Dir + 'HOSTREQ.DES')
      end;
      WriteLn(ListFile, MakePath(BatchFiles[I].Path, BatchFiles[I].Name))
    end;
    TextClose(ListFile);
    close(ListFile);
    close(Incoming);
    Rename(Incoming, Setup.Temp_Dir + 'SENDFILE.dir');
    Assign(DescFile, Setup.Temp_Dir + 'HOSTREQ.DES');
    Rename(DescFile, Setup.Temp_Dir + 'SENDFILE.des')
  end;

  { Update Mapping and Error for CallSession. }
  procedure MergeHostRequests;
  var
    Mapping: String;  { Mapping for MergeHostRequests }
    Host, Incoming, Dest: File of Records.FileRec;  { File of Records.FileRec records }
    Entry, Existing: Records.FileRec;  { Working Records.FileRec record }
    Error: Word;  { Error from ResetFile }
    I, J: Integer;
    Seen: Boolean;  { Seen from UpString }
  begin
    Assign(Incoming, Setup.Temp_Dir + 'HOSTFILE');
    Reset(Incoming);
    if IOResult <> 0 then Exit;
    Assign(Host, Setup.Temp_Dir + 'CALLREQ');
    Reset(Host);
    if IOResult <> 0 then Rewrite(Host);
    for I := 1 to Integer(FileSize(Incoming)) do begin
      Read(Incoming, Entry);
      J := 0;
      Mapping := '';
      while J < ReceiveCount do begin
        Inc(J);
        if Entry.ProgName = Copy(ReceiveList[J], 1, Pos(';', ReceiveList[J]) - 1) then
          Mapping := ReceiveList[J]
      end;
      if Mapping <> '' then begin
        Delete(Mapping, 1, Pos(';', Mapping));
        Assign(Dest, Mapping);
        repeat
          close(Dest);
          Error := ResetFile(File(Dest), SizeOf(Records.FileRec), 2)
        until (Error = 0) or hungupon;
        J := 0;
        Seen := False;
        while (J < FileSize(Dest)) and not Seen do begin
          Inc(J);
          Read(Dest, Existing);
          Seen := UpString(Entry.FileName) = UpString(Existing.FileName)
        end;
        if not Seen then begin
          Seek(Host, FileSize(Host));
          Write(Host, Entry)
        end
      end
    end;
    close(Host);
    close(Dest);
    close(Incoming)
  end;

  { Update Stamp and Area for CallSession. }
  procedure CollectHostFileList(SourceName, Since: String);
  var
    Host, Source: File of Records.FileRec;  { File of Records.FileRec records }
    Entry: Records.FileRec;  { Data read from Source }
    I: Integer;
    Error: Word;  { Error from ResetFile }
    Area: String;  { Area from UpString }
    Stamp: LongInt;  { Stamp from dateval }
  begin
    Stamp := dateval(Copy(Since, 1, 8));
    Area := UpString(Copy(SourceName, 1, Pos(';', SourceName) - 1));
    Delete(SourceName, 1, Pos(';', SourceName));
    Assign(Source, SourceName);
    Error := ResetFile(File(Source), SizeOf(Records.FileRec), 2);
    if Error <> 0 then Exit;
    Writeln('FileNet area: ', Area, '  Collating from ', SourceName);
    Assign(Host, Setup.Temp_Dir + 'CALLFILE');
    Reset(Host);
    if IOResult = 2 then Rewrite(Host);
    for I := 1 to Integer(FileSize(Source)) do begin
      Read(Source, Entry);
      if Entry.When > Stamp then begin
        Entry.ProgName := Area;
        Seek(Host, FileSize(Host));
        Write(Host, Entry)
      end
    end;
    close(Source);
    close(Host)
  end;

  { Update Reserved and Reply for CallSession. }
  function DialHost(Number: String): Boolean;
  var
    ReservedBeforeReply: array[1..81] of Byte;  { Reserved storage }
    Reply: LongString;  { Reply for DialHost }
    Reserved, Attempts: Integer;  { Reserved storage }
    Padding: array[1..4] of Byte;  { Reserved storage }
    Deadline: LongInt;  { Deadline for DialHost }
    Done: Boolean;  { Signals completion of the loop }
    ReservedAfterDone: Byte;  { Reserved storage }
    { Update Reply for DialHost. }
    function DialFailed: Boolean;
    var
      Reply: String;  { Reply for DialFailed }
      Reserved: Byte;  { Reserved storage }
    begin
      DialFailed := False;
      Reply := '';
      while NumChars > 0 do Reply := Reply + GetChar;
      if Pos('NO CARRIER', Reply) > 0 then DialFailed := True;
      if Pos('BUSY', Reply) > 0 then DialFailed := True;
      if Pos('NO DIALTONE', Reply) > 0 then DialFailed := True
    end;

  begin
    WriteLn('Dialing filenet host at ' + Number);
    Reserved := 0;
    SetBaud(BaudRate(Setup.LockedDTERate));
    while NumChars > 0 do Reply := GetChar;
    Delay(500);
    DialNumber(Number);
    Attempts := 0;
    Done := False;
    Deadline := now + 120;
    repeat
      Inc(Attempts);
      Delay(5);
      if DialFailed then begin
        Done := True;
        WriteLn(Usr, '  Server busy.')
      end;
      if KeyPressed then begin
        Done := True;
        WriteLn(Usr, 'Keyboard Abort')
      end;
      if Carrier then Done := True
    until Done or (now > Deadline);
    if Carrier then DialHost := True
    else begin
      DialHost := False;
      WriteLn(Usr, 'Carrier lost')
    end
  end;


begin
  Assign(Config, Setup.Data_Dir + Request + '.NET');
  Reset(Config);
  if IOResult <> 0 then begin
    WriteLn('Could not find file: ', Request + '.NET');
    Delay(2000);
    Exit
  end;
  Readln(Config, AccountName);
  Readln(Config, Password);
  Readln(Config, ReceivePath);
  Readln(Config, Number);
  Readln(Config, ProtocolName);
  SendCount := 0;
  ReceiveCount := 0;
  repeat
    Readln(Config, Line);
    if UpString(Copy(Line, 1, 5)) = 'SEND ' then begin
      Inc(SendCount);
      Delete(Line, 1, 5);
      SendList[SendCount] := Line
    end;
    if UpString(Copy(Line, 1, 8)) = 'RECEIVE ' then begin
      Inc(ReceiveCount);
      Delete(Line, 1, 8);
      ReceiveList[SendCount] := Line
    end
  until Eof(Config) or hungupon;
  GetFTime(Config, DateStamp);
  close(Config);
  if not DialHost(Number) then begin
    disconnect(False);
    Delay(1000);
    Exit
  end;
  Online := True;
  LocalCall := False;
  ModemOutLock := False;
  ModemInLock := False;
  I := 0;
  while (NumChars < 10) and (I < 1000) do begin
    Delay(1);
    Inc(I)
  end;
  Delay(2000);
  SendChar(#13);
  SendChar(#13);
  GotoXY(1, 24);
  while NumChars > 0 do begin
    Key := GetChar;
    if (Key <> #13) and (Key <> #10) then Write(Usr, Key);
    Delay(10)
  end;
  WriteLn('#@DOFILES');
  if not WaitForReply(':Account Info?') then Exit;
  WriteLn(UpString(Request));
  if not WaitForReply(':Pass?') then Exit;
  WriteLn(UpString(Password));
  if not WaitForReply(':Date?') then Exit;
  WriteLn(datestr(DateStamp) + ' ' + timestr(DateStamp));
  if not WaitForReply(':Protocol?') then Exit;
  WriteLn(ProtocolName);
  killfile(Setup.Temp_Dir + 'CALLFILE');
  for I := 1 to SendCount do CollectHostFileList(SendList[SendCount], Reply);
  if not WaitForReply('** Sending HostFile') then Exit;
  WriteLn('%% Send Hostfile Please');
  case UpCase(ProtocolName[1]) of
    'H': begin
      if not FindProtocol(5, 'H', Transfer) then;
      I := SendFile(Transfer, Setup.Temp_Dir, 'CALLFILE')
    end;
    'Z': begin
      if not FindProtocol(2, 'Z', Transfer) then;
      I := SendFile(Transfer, Setup.Temp_Dir, 'HOSTFILE');
      if not FindProtocol(1, 'Z', Transfer) then;
      I := SendFile(Transfer, Setup.Temp_Dir, 'CALLFILE')
    end
  end;
  MergeHostRequests;
  if hungupon then Exit;
  if not WaitForReply('** Sending HostReq') then;
  WriteLn('%% Send HostReq Please');
  case UpCase(ProtocolName[1]) of
    'H': begin
      if not FindProtocol(5, 'H', Transfer) then;
      I := SendFile(Transfer, Setup.Temp_Dir, 'CALLREQ')
    end;
    'Z': begin
      if not FindProtocol(2, 'Z', Transfer) then;
      I := SendFile(Transfer, Setup.Temp_Dir, 'HOSTREQ');
      if not FindProtocol(1, 'Z', Transfer) then;
      I := SendFile(Transfer, Setup.Temp_Dir, 'CALLREQ')
    end
  end;
  BuildHostSendList;
  if not WaitForReply('** Sending Requested Files') then;
  WriteLn('%% Send Files Please');
  case UpCase(ProtocolName[1]) of
    'H': begin
      if not FindProtocol(5, 'H', Transfer) then;
      I := ReceiveFile(Transfer, Setup.Temp_Dir)
    end;
    'Z': begin
      if not FindProtocol(2, 'Z', Transfer) then;
      I := ReceiveFile(Transfer, Setup.Temp_Dir);
      if not FindProtocol(1, 'Z', Transfer) then;
      I := ReceiveFile(Transfer, Setup.Temp_Dir)
    end
  end;
  if not WaitForReply('Complete.  Date: ') then;
  Reply := '';
  Delay(50);
  while NumChars > 0 do Reply := Reply + GetChar;
  DateStamp := dateval(Copy(Reply, 1, 8)) +
               timeval(Copy(Reply, 9, Length(Reply) - 9));
  disconnect(True);
  Reset(Config);
  SetFTime(Config, DateStamp);
  TextClose(Config);
  close(Config);
  InstallHostFiles
end;

begin
end.
