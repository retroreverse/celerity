{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit MSGREAD;
{Message browsing, thread maintenance, and posting for Celerity message bases.}
{Unused locals preserve the stack slots present in the original overlay.}

interface

uses Records, EditTyp;

type
  PostDetails = packed record
    Recipient: String[30];
    Address: String[127];
    Subject: String[80];
    Anonymous: Boolean
  end;

procedure LinkReply(Position: LongInt; Index: MsgIndexRec; Child: LongInt);
procedure DecMsgCount(Count: Integer; var Base: MsgBaseRec; Path: EditorPath);
procedure ShowMsgHeader(Index: MsgIndexRec; Position: LongInt);
procedure PostMsg(Path: EditorPath);
function LastMsgId(Base: MsgBaseRec): LongInt;
function FirstMsgId(Base: MsgBaseRec): LongInt;
procedure ListMsgs(Start, Count: Integer; Base: MsgBaseRec);
procedure ListMessages(Base: MsgBaseRec);
procedure ReplyMsg(Position: LongInt; Path: EditorPath);
function NextMsg(var Position: LongInt): Boolean;
function PrevMsg(var Position: LongInt): Boolean;
procedure DeleteMsg(Position: LongInt; Base: MsgBaseRec; FromPurge: Boolean);
procedure ExportMsg(Position: LongInt; Base: MsgBaseRec);
procedure EditMsg(Position: LongInt; Base: MsgBaseRec);
procedure PurgeMsgs(Count: Integer; var Base: MsgBaseRec; Path: EditorPath);
function GetPostDetails(var Details: PostDetails; Base: MsgBaseRec; KeepSubject: Boolean): Boolean;
procedure CountPost;
function FindMsg(RefId: LongInt; Base: MsgBaseRec): LongInt;
procedure IncMsgCount(var Base: MsgBaseRec; Path: EditorPath);

implementation

uses Vars, MSGBASE, GENSUBS, SUBS1, SYSAVAIL, USERRET, LANGTEXT, MAINCORE, CALLOG, TITLEPG, PROTOCOL, MSGIO, ACS, EMAIL;

procedure LinkReply(Position: LongInt; Index: MsgIndexRec; Child: LongInt);
var
  NextIndex: MsgIndexRec;
  FoundPosition, Count, ScanPosition: LongInt;
  F: File of MsgIndexRec;
  Found: Boolean;
  Error: Byte;
begin
  if Index.Child = -1 then begin
    Index.Child := Child;
    WriteIndex(Position, Index, CurrentBase.IndexPath)
  end else begin
    Assign(F, CurrentBase.IndexPath);
    Error := ResetFile(File(F), SizeOf(MsgIndexRec), 2);
    if Error <> 0 then Exit else begin
      Count := FileSize(F);
      ScanPosition := Position + 1;
      Found := False;
      while (ScanPosition < Count) and not Found and not hungupon do begin
        Seek(F, ScanPosition);
        Read(F, NextIndex);
        if (NextIndex.Parent = Index.MsgRefId) and (NextIndex.NextSibling = -1) then begin
          NextIndex.NextSibling := Child;
          Found := True;
          FoundPosition := ScanPosition
        end;
        Inc(ScanPosition)
      end;
    end;
    close(F);
    if Found then WriteIndex(FoundPosition, NextIndex, CurrentBase.IndexPath)
  end
end;

procedure DecMsgCount(Count: Integer; var Base: MsgBaseRec; Path: EditorPath);
var Saved: Boolean;
begin
  if Base.CurrentMsgCount > 0 then begin
    Base.CurrentMsgCount := Base.CurrentMsgCount - Count;
    Saved := WriteBase(Base, Path)
  end
end;

procedure IncMsgCount(var Base: MsgBaseRec; Path: EditorPath);
var Saved: Boolean;
begin
  Inc(Base.CurrentMsgCount);
  Saved := WriteBase(Base, Path)
end;

procedure ShowMsgHeader(Index: MsgIndexRec; Position: LongInt);
var
  LastId: LongInt;
  Base: MsgBaseRec;
  UnusedScratch: array[1..82] of Byte;
begin
  if (Index.Size < 0) or (Index.Offset < 0) or Index.Deleted then Exit;
  if ReadBase(Base, CurrentAreaPath) then LastId := Base.CurMsgRefID
  else LastId := 0;
  if Index.MsgRefId > LastId then
    Write(Txt10($125C, CurrentBase.Name, strlong(Index.MsgRefId),
              '??', Index.Title, Index.LeftTo, Index.LeftAddr, strword(Index.TimesRead),
              strlong(Index.Parent), strlong(Index.Child), ''))
  else
    Write(Txt10($125C, CurrentBase.Name, strlong(Index.MsgRefId),
              strlong(LastId), Index.Title, Index.LeftTo, Index.LeftAddr,
              strword(Index.TimesRead), strlong(Index.Parent),
              strlong(Index.Child), ''));
  if issysop(5) or (CurrentUser.Level >= Setup.ReadAnonLvl) or not Index.Anon then
    Write(Txt5($125D, datestr(Index.When), timestr(Index.When),
                         Index.Author, Index.AuthorAddr, Index.AuthorNote))
  else
    Write(Txt5($125E, 'Unknown', 'Unknown', Setup.AnonymousStr, '', ''))
end;

function FindMsg(RefId: LongInt; Base: MsgBaseRec): LongInt;
var
  Index: MsgIndexRec;
  Low, Mid, High: LongInt;
  LostFile: Boolean;
  Error: Integer;
begin
  LostFile := False;
  High := NumMsgs(Base.IndexPath);
  Low := 0;
  while (High >= Low) and not LostFile and not hungupon do begin
    Mid := Trunc((High + Low) div 2);
    Error := ReadIndex(Mid, Index, Base.IndexPath);
    if Error <> -2 then begin
      if RefId > Index.MsgRefId then Low := Mid + 1
      else if RefId < Index.MsgRefId then High := Mid - 1
      else High := -1
    end else LostFile := True
  end;
  if LostFile then FindMsg := -2
  else if High = -1 then begin
    if Index.Deleted then FindMsg := Mid
    else FindMsg := Mid
  end else FindMsg := -1
end;

function LastMsgId(Base: MsgBaseRec): LongInt;
var
  Index: MsgIndexRec;
  Count: Integer;
  Error: Byte;
begin
  LastMsgId := 0;
  Count := Integer(NumMsgs(Base.IndexPath));
  if Count = 0 then begin end else begin
    Error := ReadIndex(Count - 1, Index, Base.IndexPath);
    LastMsgId := Index.MsgRefId
  end
end;

function FirstMsgId(Base: MsgBaseRec): LongInt;
var
  Index: MsgIndexRec;
  Count: Integer;
  Error: Byte;
begin
  FirstMsgId := 0;
  Error := ReadIndex(0, Index, Base.IndexPath);
  FirstMsgId := Index.MsgRefId
end;

procedure ListMsgs(Start, Count: Integer; Base: MsgBaseRec);
var
  Index: MsgIndexRec;
  Key: Char;
  Error, Lines: Integer;
  Heading: Boolean;
begin
  Lines := 0;
  Heading := True;
  WriteSystemLog(17, 26, Base.Name);
  UserBreak := False;
  AbortOutput := False;
  while (Start < Count) and not hungupon and not xpressed and not UserBreak do begin
    while (CurrentUser.DisplayLen - 4 > Lines) and (Start < Count) and
          not xpressed and not UserBreak do begin
      Error := ReadIndex(Start, Index, Base.IndexPath);
      if Error = 0 then begin
        if Heading then begin
          Write(Txt($126C));
          Heading := False
        end;
        if Index.Anon then
          Write(Txt10($126E, StrInt(Index.MsgRefId), Index.Title,
                    Setup.AnonymousStr, '??/??/??', '??:??', Index.LeftTo,
                    StrInt(Index.TimesRead), strlong(Index.Parent), '', ''))
        else if not Index.Deleted then
          Write(Txt10($126E, StrInt(Index.MsgRefId), Index.Title,
                    Index.Author, datestr(Index.When), timestr(Index.When),
                    Index.LeftTo, StrInt(Index.TimesRead), strlong(Index.Parent),
                    Index.AuthorNote, ''));
        Inc(Lines)
      end;
      Inc(Start)
    end;
    if Start < Count then begin
      LastInput := '';
      if not xpressed then Write(Txt($1271));
      Heading := True;
      Key := LastInput[1];
      if (UpCase(Key) in ['Q', 'X']) or xpressed then begin
        Write(Txt($126F));
        Exit
      end;
      Lines := 0
    end
  end;
  Write(Txt($126F))
end;

procedure ListMessages(Base: MsgBaseRec);
var
  Index: MsgIndexRec;
  Position, UnusedPosition, Count: Integer;
  Error: Byte;
  UnusedScratch: array[1..7] of Byte;
begin
  Write(Txt($1266));
  Count := Integer(NumMsgs(Base.IndexPath));
  if Count = 0 then Write(Txt($1268))
  else begin
    Position := 0;
    writestr(Txt2($126A, strlong(LastMsgId(Base)),
                                strlong(FirstMsgId(Base))) + '*');
    Write(Txt($1269));
    Position := 0;
    Error := ReadIndex(Position, Index, Base.IndexPath);
    while (valu(LastInput) > Index.MsgRefId) and (Position < Count) do begin
      Inc(Position);
      Error := ReadIndex(Position, Index, Base.IndexPath)
    end;
    ListMsgs(Position, Count, Base)
  end
end;

function NextMsg(var Position: LongInt): Boolean;
var
  Index: MsgIndexRec;
  Count: LongInt;
  Found: Boolean;
  Error: Integer;
  UnusedScratch: array[1..58] of Byte;
begin
  Count := NumMsgs(CurrentBase.IndexPath);
  Found := False;
  while (Position < Count) and not Found and not hungupon do begin
    Error := ReadIndex(Position, Index, CurrentBase.IndexPath);
    if (Error = 0) and not Index.Deleted and
       ((not PersonalOnly) or (UpString(Index.LeftTo) = UpString(CurrentUser.Handle)) or
        (UpString(Index.Author) = UpString(CurrentUser.Handle))) and
       ((Index.Personal <> True) or (UpString(Index.LeftTo) <> UpString(CurrentUser.Handle))) then Found := True
    else begin
      SetLastRead(CurrentUser.UserID, Index.MsgRefId, QscanRecNo, CurrentBase.QscanPath);
      Inc(Position)
    end
  end;
  if not Found then NextMsg := False
  else begin
    ShowMsgHeader(Index, Position);
    ShowMsgText(Index, CurrentBase.DataPath, ShowKludges);
    SetLastRead(CurrentUser.UserID, Index.MsgRefId, QscanRecNo, CurrentBase.QscanPath);
    Inc(Index.TimesRead);
    WriteIndex(Position, Index, CurrentBase.IndexPath);
    
    NextMsg := True;
    Write('|1');
    if CurrentUser.UseFloatPrompt then WriteLn(#13);
    if (Length(Index.FileName) > 0) and exist(CurrentBase.AttachedPath + Index.FileName) then begin
      Write(Txt1($5FC, UpString(Index.FileName)));
      if GetYN(False) then begin
        if DownloadFile('?', CurrentBase.AttachedPath, Index.FileName) then begin
          Write(Txt($5FF));
          WriteSystemLog(12, 8, Index.FileName)
        end else Write(Txt($600))
      end
    end
  end
end;

function PrevMsg(var Position: LongInt): Boolean;
var
  Index: MsgIndexRec;
  Count: LongInt;
  Found: Boolean;
  Error: Integer;

begin
  Count := NumMsgs(CurrentBase.IndexPath);
  Found := False;
  while (Position < Count) and (Position > 0) and not Found and not hungupon do begin
    Error := ReadIndex(Position, Index, CurrentBase.IndexPath);
    if (Error = 0) and not Index.Deleted and
       ((not PersonalOnly) or (UpString(Index.LeftTo) = UpString(CurrentUser.Handle)) or
        (UpString(Index.Author) = UpString(CurrentUser.Handle))) then Found := True
    else begin
      
      Dec(Position)
    end
  end;
  if not Found then PrevMsg := False
  else begin
    ShowMsgHeader(Index, Position);
    ShowMsgText(Index, CurrentBase.DataPath, ShowKludges);
    
    Inc(Index.TimesRead);
    WriteIndex(Position, Index, CurrentBase.IndexPath);
    SetLastRead(CurrentUser.UserID, Index.MsgRefId, QscanRecNo, CurrentBase.QscanPath);
    PrevMsg := True;
    
    
    if (Length(Index.FileName) > 0) and exist(CurrentBase.AttachedPath + Index.FileName) then begin
      Write(Txt1($5FC, UpString(Index.FileName)));
      if GetYN(False) then begin
        if DownloadFile('?', CurrentBase.AttachedPath, Index.FileName) then begin
          Write(Txt($5FF));
          WriteSystemLog(12, 8, Index.FileName)
        end else Write(Txt($600))
      end
    end
  end
end;

procedure ExportMsg(Position: LongInt; Base: MsgBaseRec);
var
  UnusedState: array[1..16] of Byte;
  RefId: LongInt;
  Index, UnusedIndex: MsgIndexRec;
  HaveId: Boolean;
  UnusedFlag: Boolean;
  Append: Boolean;
  UnusedByte: Byte;
  FileName: String;
begin
  if not Base.AllowDnload then Exit;
  Write(Txt($1270));
  if ReadIndex(Position, Index, Base.IndexPath) = 0 then RefId := Index.MsgRefId;
  HaveId := False;
  repeat
    writestr(Txt1($1272, strlong(RefId)) + '*');
    if UpCase(LastInput[1]) = 'Q' then Exit
    else if LastInput = '?' then ListMessages(Base)
    else if Length(LastInput) > 0 then begin
      RefId := longvalu(LastInput);
      if RefId < 0 then begin
        Write(Txt($1273));
        Exit
      end;
      HaveId := True
    end else if LastInput = '' then HaveId := True
  until HaveId or hungupon;
  Position := FindMsg(RefId, Base);
  if ReadIndex(Position, Index, Base.IndexPath) <> 0 then begin
    Write(Txt($1274));
    Exit
  end;
  InputLimit := 12;
  FileName := abbreviate(Index.Title, 8) + '.TXT';
  repeat
    writestr(Txt1($1275, FileName) + '*');
    if (LastInput <> '') and validfilename(LastInput) then FileName := UpString(LastInput)
  until hungupon or validfilename(FileName);
  if Online then FileName := Setup.Temp_Dir + FileName
  else begin
    writestr(Txt1($1276, Setup.Temp_Dir) + '*');
    if LastInput <> '' then begin
      if LastInput[Length(LastInput)] <> '\' then LastInput := LastInput + '\';
      FileName := LastInput + FileName
    end else FileName := Setup.Temp_Dir + FileName
  end;
  Write(Txt($1282));
  Append := GetYN(True);
  Write(Txt($1277));
  ExportText(Index.Size, Index.Offset, Base.DataPath, FileName, Append);
  if LocalCall then Write(Txt1($1278, FileName))
  else if not DownloadFile('?', FileName, '') then begin
    AbortOutput := True;
    clearbreak;
    Write(Txt($1279))
  end else begin
    Write(Txt($127A));
    WriteSystemLog(17, 27, Index.Title)
  end
end;

procedure EditMsg(Position: LongInt; Base: MsgBaseRec);
var
  UnusedState: array[1..16] of Byte;
  RefId: LongInt;
  Index, UnusedIndex: MsgIndexRec;
  HaveId: Boolean;
  UnusedByte: Byte;
  UnusedFileName: String;
begin
  Write(Txt($1296));
  if ReadIndex(Position, Index, Base.IndexPath) = 0 then RefId := Index.MsgRefId;
  HaveId := False;
  repeat
    writestr(Txt1($1297, strlong(RefId)) + '*');
    if UpCase(LastInput[1]) = 'Q' then Exit
    else if LastInput = '?' then ListMessages(Base)
    else if Length(LastInput) > 0 then begin
      RefId := longvalu(LastInput);
      if RefId < 0 then begin
        Write(Txt($1298));
        Exit
      end;
      HaveId := True
    end else if LastInput = '' then HaveId := True
  until HaveId or hungupon;
  Position := FindMsg(RefId, Base);
  if ReadIndex(Position, Index, Base.IndexPath) <> 0 then begin
    Write(Txt($1299));
    Exit
  end;
  if (OnlineName <> Index.Author) and not issysop(20) then begin
    Write(Txt($129A));
    Exit
  end;
  EditIndexedMessage(Position);
  WriteSystemLog(17, 31, Index.Title)
end;

procedure DeleteMsg(Position: LongInt; Base: MsgBaseRec; FromPurge: Boolean);
var
  ChildPosition, ParentPosition, PreviousPosition, FollowingPosition, RefId: LongInt;
  Index, RelatedIndex: MsgIndexRec;
  HaveId, UnusedFlag: Boolean;
  Error: Byte;
  UnusedByte: Byte;
  Count: LongInt;
begin
  if not FromPurge then Write(Txt($127B))
  else Write(Txt($127C));
  if ReadIndex(Position, Index, Base.IndexPath) = 0 then RefId := Index.MsgRefId;
  Count := NumMsgs(CurrentBase.IndexPath);
  Error := ReadIndex(Count - 1, RelatedIndex, CurrentBase.IndexPath);
  HaveId := False;
  if not FromPurge then repeat
    writestr(Txt1($127D, strlong(RefId)) + '*');
    if UpCase(LastInput[1]) = 'Q' then Exit
    else if LastInput = '?' then ListMessages(Base)
    else if Length(LastInput) > 0 then begin
      RefId := longvalu(LastInput);
      if (RefId < 0) or (RefId > RelatedIndex.MsgRefId) then begin
        Write(Txt($127E));
        Exit
      end;
      HaveId := True
    end else if LastInput = '' then HaveId := True
  until HaveId or hungupon;
  Position := FindMsg(RefId, Base);
  if ReadIndex(Position, Index, Base.IndexPath) <> 0 then begin
    Write(Txt($127F));
    Exit
  end;
  if (OnlineName <> Index.Author) and not issysop(20) and not FromPurge then begin
    Write(Txt($1280));
    Exit
  end;
  if not FromPurge then begin
    Write(Txt5($126E, StrInt(Index.MsgRefId), Index.Title, Index.Author,
                         datestr(Index.When), timestr(Index.When)));
    Write(Txt($1281));
    if not GetYN(True) then Exit
  end;
  PreviousPosition := -1;
  FollowingPosition := -1;
  ChildPosition := -1;
  ParentPosition := -1;
  if Index.PrevSibling > -1 then PreviousPosition := FindRefId(Index.PrevSibling, 0, Base.IndexPath);
  if Index.NextSibling > -1 then PreviousPosition := FindRefId(Index.NextSibling, Position + 1, Base.IndexPath);
  if PreviousPosition > -1 then
    if ReadIndex(PreviousPosition, RelatedIndex, Base.IndexPath) = 0 then begin
      RelatedIndex.NextSibling := Index.NextSibling;
      WriteIndex(PreviousPosition, RelatedIndex, Base.IndexPath)
    end;
  if FollowingPosition > -1 then
    if ReadIndex(FollowingPosition, RelatedIndex, Base.IndexPath) = 0 then begin
      RelatedIndex.PrevSibling := Index.PrevSibling;
      WriteIndex(FollowingPosition, RelatedIndex, Base.IndexPath)
    end;
  if (PreviousPosition = -1) and (FollowingPosition = -1) then begin
    if Index.Parent > -1 then ParentPosition := FindRefId(Index.Parent, 0, Base.IndexPath);
    if Index.Child > -1 then ChildPosition := FindRefId(Index.Child, Position + 1, Base.IndexPath);
    if ParentPosition > -1 then
      if ReadIndex(ParentPosition, RelatedIndex, Base.IndexPath) = 0 then begin
        RelatedIndex.Child := Index.Child;
        WriteIndex(ParentPosition, RelatedIndex, Base.IndexPath)
      end;
    if ChildPosition > -1 then
      if ReadIndex(ChildPosition, RelatedIndex, Base.IndexPath) = 0 then begin
        RelatedIndex.Parent := Index.Parent;
        WriteIndex(ChildPosition, RelatedIndex, Base.IndexPath)
      end
  end;
  Index.Deleted := True;
  WriteIndex(Position, Index, Base.IndexPath);
  WriteSystemLog(17, 28, Index.Title)
end;

procedure PurgeMsgs(Count: Integer; var Base: MsgBaseRec; Path: EditorPath);
var
  LostFile: Boolean;
  Index: MsgIndexRec;
  Position, Left, Total: LongInt;
begin
  LostFile := False;
  Left := Count;
  Position := 0;
  Total := NumMsgs(Base.IndexPath);
  FillChar(Index, SizeOf(Index), 0);
  while (Left > 0) and (Position < Total) and not LostFile and not hungupon do begin
    if ReadIndex(Position, Index, Base.IndexPath) = -2 then LostFile := True;
    if not Index.Deleted then begin
      DeleteMsg(Position, Base, True);
      Dec(Left)
    end else Inc(Position)
  end;
  DecMsgCount(Count - Left, Base, Path)
end;

function GetPostDetails(var Details: PostDetails; Base: MsgBaseRec; KeepSubject: Boolean): Boolean;
var
  DefaultText: String[71];
  UnusedValue: Word;
begin
  if KeepSubject then DefaultText := Details.Subject else DefaultText := '';
  InputLimit := 30;
  writestr(Txt1($1284, DefaultText) + '*');
  if LastInput = '' then Details.Subject := DefaultText else Details.Subject := LastInput;
  if Details.Subject = '' then GetPostDetails := False
  else begin
    InputLimit := 30;
    if Details.Recipient <> '' then DefaultText := Details.Recipient else DefaultText := 'Everyone';
    writestr(Txt1($1285, DefaultText) + '*');
    if LastInput = '' then begin
      if Details.Recipient = '' then Details.Recipient := 'Everyone'
    end else Details.Recipient := LastInput;
    if Base.NetType <> 0 then begin
      writestr(Txt1($1286, Details.Address) + '*');
      if LastInput <> '' then Details.Address := LastInput
    end else Details.Address := Details.Address;
    if Base.AllowAnony then begin
      Write(Txt($1287));
      Details.Anonymous := GetYN(False)
    end else Details.Anonymous := False;
    GetPostDetails := True
  end
end;

procedure CountPost;
var
  Status: SystemCallsRec;
  History: SystemHistoryRec;
begin
  if ReadStatus(Status, Setup.BBSNode) then begin
    Inc(Status.TotalMessages);
    WriteStatus(Status, Setup.BBSNode)
  end;
  if ReadStatus(Status, 0) then begin
    Inc(Status.TotalMessages);
    WriteStatus(Status, 0)
  end;
  ReadURec;
  Inc(CurrentUser.Posts_all);
  WriteURec;
  ReadHistory(History);
  Inc(History.Posts);
  WriteHistory(History)
end;

procedure ReplyMsg(Position: LongInt; Path: EditorPath);
var
  Index, Original: MsgIndexRec;
  UnusedHeaderWord: Word;
  Details: PostDetails;
  UnusedDetailsBytes: array[1..6] of Byte;
  NewPosition: LongInt;
  Error: Word;
  RemoveCount: Integer;
  FileName: EditorPath;
  F: File;
  Credit: Integer;
begin
  if not exist(Path) then begin
    Write(Txt($1288));
    Exit
  end;
  CurrentAreaPath := Path;
  if not ReadBase(CurrentBase, CurrentAreaPath) then begin
    Write(Txt($1288));
    Exit
  end;
  FillChar(Index, SizeOf(Index), 0);
  if CurrentUser.Level < Setup.PostLevel then Exit;
  if not check_ACS(CurrentUser, Integer(StatusBaud), Setup.BBSNode, TimeLeft,
                       CurrentConfEntry.PostAccess) then begin
    Write(Txt1($965, CurrentConfEntry.Name));
    Exit
  end;
  if ReadIndex(Position, Original, CurrentBase.IndexPath) <> 0 then begin
    Write(Txt($1289));
    Exit
  end;
  Write(Txt($1290));
  if GetYN(False) then begin
    copymail(Original.Author, Original.AuthorAddr, Original.Title,
                  CurrentBase.DataPath, Original.Size, Original.Offset, False);
    Exit
  end;
  Details.Recipient := Original.Author;
  Details.Address := Original.AuthorAddr;
  Details.Subject := Original.Title;
  if not GetPostDetails(Details, CurrentBase, True) then Exit;
  FileName := EditMessageFile(True, CurrentBase.AllowUpload, Original.Size, Original.Offset,
                              CurrentBase.DataPath, Original.Author);
  if FileName <> '' then begin
    CountPost;
    Index.Anon := Details.Anonymous;

    Index.Author := OnlineName;
    if CurrentBase.RealNames then Index.Author := CurrentUser.RealName;
    Index.AuthorNote := #19 + CurrentUser.Note;
    Index.TimesRead := 0;
    Index.LeftTo := Details.Recipient;
    Index.LeftAddr := Details.Address;
    Index.Title := Details.Subject;
    Index.When := now;
    Index.Deleted := False;
    Index.TimesRead := 0;
    Assign(F, FileName);
    Error := ResetFile(F, 1, $22);
    Index.Size := FileSize(F);
    close(F);
    Index.MsgRefId := NextMsgId(CurrentBase, CurrentAreaPath);
    LinkReply(Position, Original, Index.MsgRefId);
    NewPosition := -1;
    WriteIndex(NewPosition, Index, CurrentBase.IndexPath);
    Index.Origin := Original.Origin;
    Index.Parent := Original.MsgRefId;
    Index.NextSibling := -1;
    Index.Child := -1;
    SaveMsg(Index, NewPosition, FileName, CurrentBase.DataPath);
    WriteIndex(NewPosition, Index, CurrentBase.IndexPath);
    IncMsgCount(CurrentBase, CurrentAreaPath);
    if CurrentBase.CurrentMsgCount > CurrentBase.BoardMsgLimit then begin
      RemoveCount := CurrentBase.CurrentMsgCount - CurrentBase.BoardMsgLimit;
      PurgeMsgs(RemoveCount, CurrentBase, CurrentAreaPath)
    end;
    if CurrentBase.AllowFileAttach then begin
      Write(Txt($128A));
      if GetYN(False) then begin
        AttachFile(Index, CurrentBase.AttachedPath);
        if Index.FileName <> '' then WriteIndex(NewPosition, Index, CurrentBase.IndexPath)
      end
    end;
    WriteSystemLog(5, 1, Index.Title + ' on ' + CurrentBase.Name)
  end;
  if Setup.UseFPS and (CurrentBase.FileCredit <> 0) then begin
    if CurrentBase.FileCredit < 0 then Credit := Abs(CurrentBase.FileCredit)
    else Credit := Index.Size div CurrentBase.FileCredit;
    Write(Txt1($129B, StrInt(Credit)));
    CurrentUser.udpoints := Credit + CurrentUser.udpoints
  end
end;

procedure PostMsg(Path: EditorPath);
var
  Index: MsgIndexRec;
  UnusedHeaderWord: Word;
  Details: PostDetails;
  UnusedDetailsBytes: array[1..2] of Byte;
  NewPosition: LongInt;
  Error: Word;
  RemoveCount: Integer;
  F: File;
  FileName: EditorPath;
  Credit: Integer;
begin
  if CurrentUser.Level < Setup.PostLevel then Exit;
  if not check_ACS(CurrentUser, Integer(StatusBaud), Setup.BBSNode, TimeLeft,
                       CurrentConfEntry.PostAccess) then begin
    Write(Txt1($965, CurrentConfEntry.Name));
    Exit
  end;
  if not exist(Path) then begin
    Write(Txt($1288));
    Exit
  end;
  CurrentAreaPath := Path;
  if not ReadBase(CurrentBase, CurrentAreaPath) then begin
    Write(Txt($1288));
    Exit
  end;
  FillChar(Index, SizeOf(Index), 0);
  FillChar(Details, SizeOf(Details), 0);
  if CurrentUser.Level < Setup.PostLevel then Exit;
  if not GetPostDetails(Details, CurrentBase, False) then Exit;
  FileName := EditMessageFile(False, CurrentBase.AllowUpload, 0, 0, '', '');
  if FileName <> '' then begin
    CountPost;
    Index.Anon := Details.Anonymous;
    Index.Title := Details.Subject;
    Index.Author := OnlineName;
    if CurrentBase.RealNames then Index.Author := CurrentUser.RealName;
    Index.AuthorNote := #19 + CurrentUser.Note;
    Index.TimesRead := 0;
    Index.LeftTo := Details.Recipient;
    Index.LeftAddr := Details.Address;

    Index.When := now;
    Index.Deleted := False;
    Index.TimesRead := 0;
    Assign(F, FileName);
    Error := ResetFile(F, 1, $22);
    Index.Size := FileSize(F);
    close(F);
    NewPosition := -1;
    WriteIndex(NewPosition, Index, CurrentBase.IndexPath);
    Index.MsgRefId := NextMsgId(CurrentBase, CurrentAreaPath);
    Index.Origin := Index.MsgRefId;
    Index.Parent := -1;
    Index.NextSibling := -1;
    Index.Child := -1;
    SaveMsg(Index, NewPosition, FileName, CurrentBase.DataPath);
    WriteIndex(NewPosition, Index, CurrentBase.IndexPath);
    IncMsgCount(CurrentBase, CurrentAreaPath);
    if CurrentBase.CurrentMsgCount > CurrentBase.BoardMsgLimit then begin
      RemoveCount := CurrentBase.CurrentMsgCount - CurrentBase.BoardMsgLimit;
      PurgeMsgs(RemoveCount, CurrentBase, CurrentAreaPath)
    end;
    if CurrentBase.AllowFileAttach then begin
      Write(Txt($128A));
      if GetYN(False) then begin
        AttachFile(Index, CurrentBase.AttachedPath);
        if Index.FileName <> '' then WriteIndex(NewPosition, Index, CurrentBase.IndexPath)
      end
    end;
    WriteSystemLog(5, 1, Index.Title + ' on ' + CurrentBase.Name)
  end;
  if Setup.UseFPS and (CurrentBase.FileCredit <> 0) then begin
    if CurrentBase.FileCredit < 0 then Credit := Abs(CurrentBase.FileCredit)
    else Credit := Index.Size div CurrentBase.FileCredit;
    Write(Txt1($129B, StrInt(Credit)));
    CurrentUser.udpoints := Credit + CurrentUser.udpoints
  end
end;

begin
end.
