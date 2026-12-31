{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit MSGREAD;
{Message browsing, thread maintenance, and posting for Celerity message bases.}
{Unused locals preserve the stack slots present in the original overlay.}

interface

uses Records, EditTyp;

type
  PostDetails = packed record
    Recipient: String[30];  { +0x00 Recipient in PostDetails }
    Address: String[127];  { +0x1F Address in PostDetails }
    Subject: String[80];  { +0x9F Subject in PostDetails }
    Anonymous: Boolean  { +0xF0 Anonymous flag in PostDetails }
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

{ Link the reply to its parent message. }
procedure LinkReply(Position: LongInt; Index: MsgIndexRec; Child: LongInt);
var
  NextIndex: MsgIndexRec;  { Data read from F }
  FoundPosition, Count, ScanPosition: LongInt;  { Found position, count and scan position for LinkReply }
  F: File of MsgIndexRec;  { File opened using CurrentBase.IndexPath }
  Found: Boolean;  { Indicates a matching entry }
  Error: Byte;  { Error from ResetFile }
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

{ Update Base.CurrentMsgCount during DecMsgCount. }
procedure DecMsgCount(Count: Integer; var Base: MsgBaseRec; Path: EditorPath);
var Saved: Boolean;  { Saved from WriteBase }
begin
  if Base.CurrentMsgCount > 0 then begin
    Base.CurrentMsgCount := Base.CurrentMsgCount - Count;
    Saved := WriteBase(Base, Path)
  end
end;

{ Advance the counter for IncMsgCount. }
procedure IncMsgCount(var Base: MsgBaseRec; Path: EditorPath);
var Saved: Boolean;  { Saved from WriteBase }
begin
  Inc(Base.CurrentMsgCount);
  Saved := WriteBase(Base, Path)
end;

{ Show message header and update LastId. }
procedure ShowMsgHeader(Index: MsgIndexRec; Position: LongInt);
var
  LastId: LongInt;  { Last ID for ShowMsgHeader }
  Base: MsgBaseRec;  { Working MsgBaseRec record }
  UnusedScratch: array[1..82] of Byte;  { Reserved storage }
begin
  if (Index.Size < 0) or (Index.Offset < 0) or Index.Deleted then Exit;
  if ReadBase(Base, CurrentAreaPath) then LastId := Base.CurMsgRefID
  else LastId := 0;
  if Index.MsgRefId > LastId then
    Write(Txt10(4700, CurrentBase.Name, strlong(Index.MsgRefId),
              '??', Index.Title, Index.LeftTo, Index.LeftAddr, strword(Index.TimesRead),
              strlong(Index.Parent), strlong(Index.Child), ''))
  else
    Write(Txt10(4700, CurrentBase.Name, strlong(Index.MsgRefId),
              strlong(LastId), Index.Title, Index.LeftTo, Index.LeftAddr,
              strword(Index.TimesRead), strlong(Index.Parent),
              strlong(Index.Child), ''));
  if issysop(5) or (CurrentUser.Level >= Setup.ReadAnonLvl) or not Index.Anon then
    Write(Txt5(4701, datestr(Index.When), timestr(Index.When),
                         Index.Author, Index.AuthorAddr, Index.AuthorNote))
  else
    Write(Txt5(4702, 'Unknown', 'Unknown', Setup.AnonymousStr, '', ''))
end;

{ Find message and update LostFile. }
function FindMsg(RefId: LongInt; Base: MsgBaseRec): LongInt;
var
  Index: MsgIndexRec;  { Working MsgIndexRec record }
  Low, Mid, High: LongInt;  { Low, mid and high for FindMsg }
  LostFile: Boolean;  { Lost file flag for FindMsg }
  Error: Integer;  { Error from ReadIndex }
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

{ Return Index.MsgRefId. }
function LastMsgId(Base: MsgBaseRec): LongInt;
var
  Index: MsgIndexRec;  { Working MsgIndexRec record }
  Count: Integer;  { Count for LastMsgId }
  Error: Byte;  { Error from ReadIndex }
begin
  LastMsgId := 0;
  Count := Integer(NumMsgs(Base.IndexPath));
  if Count = 0 then begin end else begin
    Error := ReadIndex(Count - 1, Index, Base.IndexPath);
    LastMsgId := Index.MsgRefId
  end
end;

{ Return Index.MsgRefId. }
function FirstMsgId(Base: MsgBaseRec): LongInt;
var
  Index: MsgIndexRec;  { Working MsgIndexRec record }
  Count: Integer;  { Count for FirstMsgId }
  Error: Byte;  { Error from ReadIndex }
begin
  FirstMsgId := 0;
  Error := ReadIndex(0, Index, Base.IndexPath);
  FirstMsgId := Index.MsgRefId
end;

{ List messages and update Lines. }
procedure ListMsgs(Start, Count: Integer; Base: MsgBaseRec);
var
  Index: MsgIndexRec;  { Working MsgIndexRec record }
  Key: Char;  { Key for ListMsgs }
  Error, Lines: Integer;  { Error and lines for ListMsgs }
  Heading: Boolean;  { Heading flag for ListMsgs }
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
          Write(Txt(4716));
          Heading := False
        end;
        if Index.Anon then
          Write(Txt10(4718, StrInt(Index.MsgRefId), Index.Title,
                    Setup.AnonymousStr, '??/??/??', '??:??', Index.LeftTo,
                    StrInt(Index.TimesRead), strlong(Index.Parent), '', ''))
        else if not Index.Deleted then
          Write(Txt10(4718, StrInt(Index.MsgRefId), Index.Title,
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
        Write(Txt(4719));
        Exit
      end;
      Lines := 0
    end
  end;
  Write(Txt(4719))
end;

{ List messages and update Position. }
procedure ListMessages(Base: MsgBaseRec);
var
  Index: MsgIndexRec;  { Working MsgIndexRec record }
  Position, UnusedPosition, Count: Integer;  { Position, unused position and count for ListMessages }
  Error: Byte;  { Error from ReadIndex }
  UnusedScratch: array[1..7] of Byte;  { Reserved storage }
begin
  Write(Txt(4710));
  Count := Integer(NumMsgs(Base.IndexPath));
  if Count = 0 then Write(Txt(4712))
  else begin
    Position := 0;
    writestr(Txt2(4714, strlong(LastMsgId(Base)),
                                strlong(FirstMsgId(Base))) + '*');
    Write(Txt(4713));
    Position := 0;
    Error := ReadIndex(Position, Index, Base.IndexPath);
    while (valu(LastInput) > Index.MsgRefId) and (Position < Count) do begin
      Inc(Position);
      Error := ReadIndex(Position, Index, Base.IndexPath)
    end;
    ListMsgs(Position, Count, Base)
  end
end;

{ Update Error during NextMsg. }
function NextMsg(var Position: LongInt): Boolean;
var
  Index: MsgIndexRec;  { Working MsgIndexRec record }
  Count: LongInt;  { Count from NumMsgs }
  Found: Boolean;  { Indicates a matching entry }
  Error: Integer;  { Error from ReadIndex }
  UnusedScratch: array[1..58] of Byte;  { Reserved storage }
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
      Write(Txt1(1532, UpString(Index.FileName)));
      if GetYN(False) then begin
        if DownloadFile('?', CurrentBase.AttachedPath, Index.FileName) then begin
          Write(Txt(1535));
          WriteSystemLog(12, 8, Index.FileName)
        end else Write(Txt(1536))
      end
    end
  end
end;

{ Update Error during PrevMsg. }
function PrevMsg(var Position: LongInt): Boolean;
var
  Index: MsgIndexRec;  { Working MsgIndexRec record }
  Count: LongInt;  { Count from NumMsgs }
  Found: Boolean;  { Indicates a matching entry }
  Error: Integer;  { Error from ReadIndex }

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
      Write(Txt1(1532, UpString(Index.FileName)));
      if GetYN(False) then begin
        if DownloadFile('?', CurrentBase.AttachedPath, Index.FileName) then begin
          Write(Txt(1535));
          WriteSystemLog(12, 8, Index.FileName)
        end else Write(Txt(1536))
      end
    end
  end
end;

{ Export message and update RefId. }
procedure ExportMsg(Position: LongInt; Base: MsgBaseRec);
var
  UnusedState: array[1..16] of Byte;  { Reserved storage }
  RefId: LongInt;  { Ref ID from longvalu }
  Index, UnusedIndex: MsgIndexRec;  { Working MsgIndexRec record }
  HaveId: Boolean;  { Have ID flag for ExportMsg }
  UnusedFlag: Boolean;  { Reserved storage }
  Append: Boolean;  { Append from GetYN }
  UnusedByte: Byte;  { Reserved storage }
  FileName: String;  { File name from abbreviate }
begin
  if not Base.AllowDnload then Exit;
  Write(Txt(4720));
  if ReadIndex(Position, Index, Base.IndexPath) = 0 then RefId := Index.MsgRefId;
  HaveId := False;
  repeat
    writestr(Txt1(4722, strlong(RefId)) + '*');
    if UpCase(LastInput[1]) = 'Q' then Exit
    else if LastInput = '?' then ListMessages(Base)
    else if Length(LastInput) > 0 then begin
      RefId := longvalu(LastInput);
      if RefId < 0 then begin
        Write(Txt(4723));
        Exit
      end;
      HaveId := True
    end else if LastInput = '' then HaveId := True
  until HaveId or hungupon;
  Position := FindMsg(RefId, Base);
  if ReadIndex(Position, Index, Base.IndexPath) <> 0 then begin
    Write(Txt(4724));
    Exit
  end;
  InputLimit := 12;
  FileName := abbreviate(Index.Title, 8) + '.TXT';
  repeat
    writestr(Txt1(4725, FileName) + '*');
    if (LastInput <> '') and validfilename(LastInput) then FileName := UpString(LastInput)
  until hungupon or validfilename(FileName);
  if Online then FileName := Setup.Temp_Dir + FileName
  else begin
    writestr(Txt1(4726, Setup.Temp_Dir) + '*');
    if LastInput <> '' then begin
      if LastInput[Length(LastInput)] <> '\' then LastInput := LastInput + '\';
      FileName := LastInput + FileName
    end else FileName := Setup.Temp_Dir + FileName
  end;
  Write(Txt(4738));
  Append := GetYN(True);
  Write(Txt(4727));
  ExportText(Index.Size, Index.Offset, Base.DataPath, FileName, Append);
  if LocalCall then Write(Txt1(4728, FileName))
  else if not DownloadFile('?', FileName, '') then begin
    AbortOutput := True;
    clearbreak;
    Write(Txt(4729))
  end else begin
    Write(Txt(4730));
    WriteSystemLog(17, 27, Index.Title)
  end
end;

{ Edit message and update RefId. }
procedure EditMsg(Position: LongInt; Base: MsgBaseRec);
var
  UnusedState: array[1..16] of Byte;  { Reserved storage }
  RefId: LongInt;  { Ref ID from longvalu }
  Index, UnusedIndex: MsgIndexRec;  { Working MsgIndexRec record }
  HaveId: Boolean;  { Have ID flag for EditMsg }
  UnusedByte: Byte;  { Reserved storage }
  UnusedFileName: String;  { Reserved storage }
begin
  Write(Txt(4758));
  if ReadIndex(Position, Index, Base.IndexPath) = 0 then RefId := Index.MsgRefId;
  HaveId := False;
  repeat
    writestr(Txt1(4759, strlong(RefId)) + '*');
    if UpCase(LastInput[1]) = 'Q' then Exit
    else if LastInput = '?' then ListMessages(Base)
    else if Length(LastInput) > 0 then begin
      RefId := longvalu(LastInput);
      if RefId < 0 then begin
        Write(Txt(4760));
        Exit
      end;
      HaveId := True
    end else if LastInput = '' then HaveId := True
  until HaveId or hungupon;
  Position := FindMsg(RefId, Base);
  if ReadIndex(Position, Index, Base.IndexPath) <> 0 then begin
    Write(Txt(4761));
    Exit
  end;
  if (OnlineName <> Index.Author) and not issysop(20) then begin
    Write(Txt(4762));
    Exit
  end;
  EditIndexedMessage(Position);
  WriteSystemLog(17, 31, Index.Title)
end;

{ Delete message and update RefId. }
procedure DeleteMsg(Position: LongInt; Base: MsgBaseRec; FromPurge: Boolean);
var
  ChildPosition, ParentPosition, PreviousPosition, FollowingPosition, RefId: LongInt;  { Child position, parent position, previous position, following position and ref ID for DeleteMsg }
  Index, RelatedIndex: MsgIndexRec;  { Working MsgIndexRec record }
  HaveId, UnusedFlag: Boolean;  { Have ID and unused flag flag for DeleteMsg }
  Error: Byte;  { Error from ReadIndex }
  UnusedByte: Byte;  { Reserved storage }
  Count: LongInt;  { Count from NumMsgs }
begin
  if not FromPurge then Write(Txt($127B))
  else Write(Txt(4732));
  if ReadIndex(Position, Index, Base.IndexPath) = 0 then RefId := Index.MsgRefId;
  Count := NumMsgs(CurrentBase.IndexPath);
  Error := ReadIndex(Count - 1, RelatedIndex, CurrentBase.IndexPath);
  HaveId := False;
  if not FromPurge then repeat
    writestr(Txt1(4733, strlong(RefId)) + '*');
    if UpCase(LastInput[1]) = 'Q' then Exit
    else if LastInput = '?' then ListMessages(Base)
    else if Length(LastInput) > 0 then begin
      RefId := longvalu(LastInput);
      if (RefId < 0) or (RefId > RelatedIndex.MsgRefId) then begin
        Write(Txt(4734));
        Exit
      end;
      HaveId := True
    end else if LastInput = '' then HaveId := True
  until HaveId or hungupon;
  Position := FindMsg(RefId, Base);
  if ReadIndex(Position, Index, Base.IndexPath) <> 0 then begin
    Write(Txt(4735));
    Exit
  end;
  if (OnlineName <> Index.Author) and not issysop(20) and not FromPurge then begin
    Write(Txt(4736));
    Exit
  end;
  if not FromPurge then begin
    Write(Txt5(4718, StrInt(Index.MsgRefId), Index.Title, Index.Author,
                         datestr(Index.When), timestr(Index.When)));
    Write(Txt(4737));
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

{ Update LostFile and Left during PurgeMsgs. }
procedure PurgeMsgs(Count: Integer; var Base: MsgBaseRec; Path: EditorPath);
var
  LostFile: Boolean;  { Lost file flag for PurgeMsgs }
  Index: MsgIndexRec;  { Working MsgIndexRec record }
  Position, Left, Total: LongInt;  { Position, left and total for PurgeMsgs }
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

{ Retrieve post details and update DefaultText. }
function GetPostDetails(var Details: PostDetails; Base: MsgBaseRec; KeepSubject: Boolean): Boolean;
var
  DefaultText: String[71];  { Default text for GetPostDetails }
  UnusedValue: Word;  { Reserved storage }
begin
  if KeepSubject then DefaultText := Details.Subject else DefaultText := '';
  InputLimit := 30;
  writestr(Txt1(4740, DefaultText) + '*');
  if LastInput = '' then Details.Subject := DefaultText else Details.Subject := LastInput;
  if Details.Subject = '' then GetPostDetails := False
  else begin
    InputLimit := 30;
    if Details.Recipient <> '' then DefaultText := Details.Recipient else DefaultText := 'Everyone';
    writestr(Txt1(4741, DefaultText) + '*');
    if LastInput = '' then begin
      if Details.Recipient = '' then Details.Recipient := 'Everyone'
    end else Details.Recipient := LastInput;
    if Base.NetType <> 0 then begin
      writestr(Txt1(4742, Details.Address) + '*');
      if LastInput <> '' then Details.Address := LastInput
    end else Details.Address := Details.Address;
    if Base.AllowAnony then begin
      Write(Txt(4743));
      Details.Anonymous := GetYN(False)
    end else Details.Anonymous := False;
    GetPostDetails := True
  end
end;

{ Count post using WriteStatus. }
procedure CountPost;
var
  Status: SystemCallsRec;  { Working SystemCallsRec record }
  History: SystemHistoryRec;  { Working SystemHistoryRec record }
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

{ Update CurrentAreaPath and Details.Recipient during ReplyMsg. }
procedure ReplyMsg(Position: LongInt; Path: EditorPath);
var
  Index, Original: MsgIndexRec;  { Working MsgIndexRec record }
  UnusedHeaderWord: Word;  { Reserved storage }
  Details: PostDetails;  { Details for ReplyMsg }
  UnusedDetailsBytes: array[1..6] of Byte;  { Reserved storage }
  NewPosition: LongInt;  { New position for ReplyMsg }
  Error: Word;  { Error from ResetFile }
  RemoveCount: Integer;  { Remove count for ReplyMsg }
  FileName: EditorPath;  { File name from EditMessageFile }
  F: File;  { File opened using FileName }
  Credit: Integer;  { Credit for ReplyMsg }
begin
  if not exist(Path) then begin
    Write(Txt(4744));
    Exit
  end;
  CurrentAreaPath := Path;
  if not ReadBase(CurrentBase, CurrentAreaPath) then begin
    Write(Txt(4744));
    Exit
  end;
  FillChar(Index, SizeOf(Index), 0);
  if CurrentUser.Level < Setup.PostLevel then Exit;
  if not check_ACS(CurrentUser, Integer(StatusBaud), Setup.BBSNode, TimeLeft,
                       CurrentConfEntry.PostAccess) then begin
    Write(Txt1(2405, CurrentConfEntry.Name));
    Exit
  end;
  if ReadIndex(Position, Original, CurrentBase.IndexPath) <> 0 then begin
    Write(Txt(4745));
    Exit
  end;
  Write(Txt(4752));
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
    Error := ResetFile(F, 1, 34);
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
      Write(Txt(4746));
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
    Write(Txt1(4763, StrInt(Credit)));
    CurrentUser.udpoints := Credit + CurrentUser.udpoints
  end
end;

{ Update CurrentAreaPath and FileName during PostMsg. }
procedure PostMsg(Path: EditorPath);
var
  Index: MsgIndexRec;  { Working MsgIndexRec record }
  UnusedHeaderWord: Word;  { Reserved storage }
  Details: PostDetails;  { Details for PostMsg }
  UnusedDetailsBytes: array[1..2] of Byte;  { Reserved storage }
  NewPosition: LongInt;  { New position for PostMsg }
  Error: Word;  { Error from ResetFile }
  RemoveCount: Integer;  { Remove count for PostMsg }
  F: File;  { File opened using FileName }
  FileName: EditorPath;  { File name from EditMessageFile }
  Credit: Integer;  { Credit for PostMsg }
begin
  if CurrentUser.Level < Setup.PostLevel then Exit;
  if not check_ACS(CurrentUser, Integer(StatusBaud), Setup.BBSNode, TimeLeft,
                       CurrentConfEntry.PostAccess) then begin
    Write(Txt1(2405, CurrentConfEntry.Name));
    Exit
  end;
  if not exist(Path) then begin
    Write(Txt(4744));
    Exit
  end;
  CurrentAreaPath := Path;
  if not ReadBase(CurrentBase, CurrentAreaPath) then begin
    Write(Txt(4744));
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
    Error := ResetFile(F, 1, 34);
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
      Write(Txt(4746));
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
    Write(Txt1(4763, StrInt(Credit)));
    CurrentUser.udpoints := Credit + CurrentUser.udpoints
  end
end;

begin
end.
