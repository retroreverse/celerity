{ Private mail handling. }
{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit EMAIL;

interface

uses Records, EditTyp;

type
  EmailText = packed record
    Text: array[1..MaxMessageSize] of LongString;  { +0x00 Text entries in EmailText }
    LeftTo: MStr;  { Left to in EmailText }
    Title: LongString;  { Title in EmailText }
    Anon: Boolean;  { Anon flag in EmailText }
    NumLines: Integer  { Number of lines }
  end;


procedure copymail(Recipient, Address, Subject, DataPath: String;
                        Size, Offset: LongInt; Forwarding: Boolean);
procedure MailHeader(Entry: MsgIndexRec);
procedure sendmail(Subject, Recipient: MStr; Address: String; Feedback: Boolean);
procedure SystemMail(Recipient: MStr; Msg: EmailText);
procedure SysopFeedback;
function MailPos(Index: Word; Outgoing: Boolean): Word;
procedure NewUserFeedback;
procedure readmail(Index: Word);
procedure FreeMailList;
procedure LoadMailList(ShowCounts: Boolean);
procedure forwardmail(Index: Word; Entry: MsgIndexRec);
procedure MarkRead(Index: Word; var Entry: MsgIndexRec);
procedure ReturnReceipt(Entry: MsgIndexRec);
procedure GetMailEntry(Index: Word; var Entry: MsgIndexRec; Outgoing: Boolean);
procedure readit(Index: Word; var Entry: MsgIndexRec; Outgoing: Boolean);
procedure listmail(Outgoing: Boolean);
procedure ExportMail(Entry: MsgIndexRec);
procedure deletemail(Index: Word; Entry: MsgIndexRec; Outgoing: Boolean);

implementation

uses Vars, MsgBase, LangText, UserRet, GenSubs, Subs1, CalLog, MainCore, Protocol, MsgIO, SysAvail;

type
  PLongInt = ^LongInt;

{ Export mail and update FileName. }
procedure ExportMail(Entry: MsgIndexRec);
var
  Reserved: array[1..770] of Byte;  { Reserved storage }
  FileName: String;  { File name from abbreviate }
  StripControlLines: Boolean;  { Strip control lines from GetYN }
begin
  Write(Txt(4720));
  InputLimit := 12;
  FileName := abbreviate(Entry.Title, 8) + '.TXT';
  repeat
    writestr(Txt1(4725, FileName) + '*');
    if (LastInput <> '') and validfilename(LastInput) then
      FileName := UpString(LastInput)
  until hungupon or validfilename(FileName);
  if Online then FileName := Setup.Temp_Dir + FileName
  else begin
    writestr(Txt1(4726, Setup.Temp_Dir) + '*');
    if LastInput <> '' then FileName := LastInput + FileName
    else FileName := Setup.Temp_Dir + FileName
  end;
  Write(Txt(4738));
  StripControlLines := GetYN(True);
  Write(Txt(4727));
  ExportText(Entry.Size, Entry.Offset, Setup.Mail_Dir + 'mail.dat', FileName, StripControlLines);
  if LocalCall then
    Write(Txt1(4728, FileName))
  else if not DownloadFile('?', FileName, '') then begin
    AbortOutput := True;
    clearbreak;
    Write(Txt(4729))
  end else
    Write(Txt(4730))
end;

{ Display the mail header. }
procedure MailHeader(Entry: MsgIndexRec);
var
  Reserved: array[1..6] of Byte;  { Reserved storage }
begin
  WriteSystemLog(12, 1, Entry.Author);
  if Entry.Anon and not issysop(5) then
    Write(Txt2(1514, Entry.Title, Setup.AnonymousStr))
  else
    Write(Txt2(1514, Entry.Title, Entry.Author + ' @ ' + Entry.AuthorAddr));
  if Length(Entry.ForwardBy) > 0 then
    Write(Txt1(1515, Entry.ForwardBy));
  if not Entry.Anon then
    Write(Txt2(1516, datestr(Entry.When), timestr(Entry.When)))
end;

{ Free mail list and update Link. }
procedure FreeMailList;
var
  Link, Next: MailLinkPtr;  { Link and next for FreeMailList }
begin
  Link := IncomingHead;
  while Link <> nil do begin
    Next := Link^.Next;
    Dispose(Link);
    Link := Next
  end;
  Link := OutgoingHead;
  while Link <> nil do begin
    Next := Link^.Next;
    Dispose(Link);
    Link := Next
  end
end;

{ Load mail list using mail.idx. }
procedure LoadMailList(ShowCounts: Boolean);
var
  Index: File of MsgIndexRec;  { File opened using Setup.Mail_Dir }
  Entry: MsgIndexRec;  { Data written to Index }
  IncomingTail, OutgoingTail, Previous: MailLinkPtr;  { Incoming tail, outgoing tail and previous for LoadMailList }
  I, IncomingOrdinal: LongInt;  { I and incoming ordinal for LoadMailList }
  Reserved: Word;  { Reserved storage }
  Entries: LongInt;  { Entries from FileSize }
  Error: Byte;  { Error from ResetFile }
begin
  IncomingHead := nil;
  OutgoingHead := nil;
  OutgoingCount := 0;
  IncomingCount := 0;
  UnreadCount := 0;
  FirstUnread := 0;
  IncomingOrdinal := 0;
  Assign(Index, Setup.Mail_Dir + 'mail.idx');
  Error := ResetFile(File(Index), SizeOf(MsgIndexRec), 2);
  if Error = 2 then begin
    Rewrite(Index);
    FillChar(Entry, SizeOf(Entry), 0);
    Write(Index, Entry);
    close(Index);
    Exit
  end;
  Entries := FileSize(Index);
  for I := 0 to Entries - 1 do begin
    Read(Index, Entry);
    if ((UpString(Entry.LeftTo) = UpString(OnlineName)) or
        (UpString(Entry.LeftTo) = UpString(CurrentUser.RealName))) and not Entry.Deleted then begin
      if IncomingHead = nil then begin
        Inc(IncomingOrdinal);
        New(IncomingHead);
        IncomingTail := IncomingHead;
        IncomingTail^.Previous := nil
      end else begin
        Inc(IncomingOrdinal);
        Previous := IncomingTail;
        New(IncomingTail);
        Previous^.Next := IncomingTail;
        IncomingTail^.Previous := Previous
      end;
      IncomingTail^.Position := I;
      IncomingTail^.Next := nil;
      Inc(IncomingCount);
      if Entry.TimesRead = 0 then begin
        Inc(UnreadCount);
        if FirstUnread = 0 then FirstUnread := Word(IncomingOrdinal)
      end
    end;
    if ((UpString(Entry.Author) = UpString(OnlineName)) or
        (UpString(Entry.Author) = UpString(CurrentUser.RealName))) and not Entry.Deleted then begin
      if OutgoingHead = nil then begin
        New(OutgoingHead);
        OutgoingTail := OutgoingHead;
        OutgoingTail^.Previous := nil
      end else begin
        Previous := OutgoingTail;
        New(OutgoingTail);
        Previous^.Next := OutgoingTail;
        OutgoingTail^.Previous := Previous
      end;
      OutgoingTail^.Position := I;
      OutgoingTail^.Next := nil;
      Inc(OutgoingCount)
    end
  end;
  close(Index);
  if ShowCounts then
    Write(Txt5(1518, StrInt(UnreadCount), StrInt(IncomingCount - UnreadCount),
                         StrInt(OutgoingCount), '', ''))
end;

{ List mail and update Head. }
procedure listmail(Outgoing: Boolean);
var
  Head, Link: MailLinkPtr;  { Head and link for listmail }
  Entry: MsgIndexRec;  { Working MsgIndexRec record }
  I: Word;
begin
  if Outgoing then Head := OutgoingHead
  else Head := IncomingHead;
  I := 0;
  Link := Head;
  if Outgoing then Write(Txt(1519))
  else Write(Txt(1517));
  Inc(I);
  if ReadIndex(Link^.Position, Entry, Setup.Mail_Dir + 'mail.idx') = -2 then begin
    Write(Txt(50));
    Exit
  end;
  if Outgoing then
    Write(Txt5(1520, StrInt(I), Entry.Title, datestr(Entry.When), Entry.LeftTo, ''))
  else
    Write(Txt5(1520, StrInt(I), Entry.Title, datestr(Entry.When), Entry.Author, ''));
  if Entry.Deleted then Write(Txt(500))
  else if Entry.TimesRead > 0 then Write(Txt(503))
  else Write(Txt(501));
  while Link^.Next <> nil do begin
    Link := Link^.Next;
    Inc(I);
    if ReadIndex(Link^.Position, Entry, Setup.Mail_Dir + 'mail.idx') = -2 then begin
      Write(Txt(50));
      Exit
    end;
    if Outgoing then
      Write(Txt5(1520, StrInt(I), Entry.Title, datestr(Entry.When), Entry.LeftTo, ''))
    else
      Write(Txt5(1520, StrInt(I), Entry.Title, datestr(Entry.When), Entry.Author, ''));
    if Entry.Deleted then Write(Txt(500))
    else if Entry.TimesRead > 0 then Write(Txt(503))
    else Write(Txt(501))
  end;
  Write(Txt(1521))
end;

{ Return the result of Word. }
function MailPos(Index: Word; Outgoing: Boolean): Word;
var
  Link: MailLinkPtr;  { Link for MailPos }
  I: Word;
begin
  if Outgoing then Link := OutgoingHead
  else Link := IncomingHead;
  I := 1;
  while I < Index do begin
    Link := Link^.Next;
    Inc(I)
  end;
  MailPos := Word(Link^.Position)
end;

{ Retrieve mail entry and update Position. }
procedure GetMailEntry(Index: Word; var Entry: MsgIndexRec; Outgoing: Boolean);
var
  Position: Word;  { Position from MailPos }
begin
  Position := MailPos(Index, Outgoing);
  if ReadIndex(Position, Entry, Setup.Mail_Dir + 'mail.idx') <> 0 then
    Write(Txt(600))
end;

{ Send mail using mail.dat and mail.idx. }
procedure sendmail(Subject, Recipient: MStr; Address: String; Feedback: Boolean);
type
  RecipientPtr = ^RecipientLink;
  RecipientLink = record
    Name: String[35];  { +0x00 Name in RecipientLink }
    Address: String[127];  { Address in RecipientLink }
    Next: RecipientPtr  { Next in RecipientLink }
  end;
var
  Entry: MsgIndexRec;  { Working MsgIndexRec record }
  Error: Word;  { Error from ResetFile }
  Reserved: array[1..6] of Byte;  { Reserved storage }
  UserNo: Integer;  { User no for sendmail }
  Position: LongInt;  { Position for sendmail }
  History: SystemHistoryRec;  { Working SystemHistoryRec record }
  TextFile: File;  { File opened using TextPath }
  TextPath: String;  { Text path from EditMessageFile }
  UseAddress: Boolean;  { Use address flag for sendmail }
  First, Last, Previous: RecipientPtr;  { First, last and previous for sendmail }
  User: UserRec;  { Data read from UFile }
  I, Sent: Integer;  { I and sent for sendmail }

  { Update Name and Link for sendmail. }
  function AlreadyAdded(Name: String): Boolean;
  var
    Link: RecipientPtr;  { Link for AlreadyAdded }
  begin
    AlreadyAdded := False;
    Name := UpString(Name);
    Link := First;
    while Link <> nil do begin
      if UpString(Link^.Name) = Name then AlreadyAdded := True;
      Link := Link^.Next
    end
  end;

  { Update Last and Previous for sendmail. }
  procedure addit(Name, NetAddress: String);
  begin
    if (Name <> '-') and (Name <> '') then begin
      if First = nil then begin
        New(First);
        Last := First
      end else begin
        Previous := Last;
        New(Last);
        Previous^.Next := Last
      end;
      Last^.Next := nil;
      Last^.Name := Name;
      Last^.Address := NetAddress
    end
  end;

  { Retrieve recipients and update First. }
  function GetRecipients: Boolean;
  var
    NetAddress, Name, SearchName: String;  { Net address, name and search name for GetRecipients }
    Found: Boolean;  { Indicates a matching entry }
  begin
    First := nil;
    GetRecipients := False;
    repeat
      if Recipient <> '' then begin
        Name := Recipient;
        NetAddress := Address;
        Recipient := '';
        Address := ''
      end else begin
        writestr(Txt(1522) + '*');
        Name := LastInput;
        if Name <> '' then begin
          Write(Txt(1534));
          UseAddress := GetYN(False);
          if UseAddress then begin
            writestr(Txt1(1533, '') + '*');
            NetAddress := LastInput
          end else NetAddress := ''
        end
      end;
      if (Name = 'ALL USERS') and issysop(17) then begin
        addit(Name, NetAddress);
        GetRecipients := True;
        Exit
      end;
      if AlreadyAdded(Name) then begin
        GetRecipients := True;
        Exit
      end;
      if (NetAddress = '') and (Name <> '') then begin
        UserNo := LookupUser(Name);
        if UserNo = 0 then begin
          SearchName := UpString(Name);
          Reset(UFile);
          I := 0;
          Found := False;
          while (I < FileSize(UFile)) and not Found do begin
            Inc(I);
            Read(UFile, User);
            if (User.Handle <> '') and (Pos(SearchName, UpString(User.Handle)) > 0) then begin
              Write(Txt1(1544, User.Handle));
              if GetYN(SearchName = UpString(User.Handle)) then Found := True
            end
          end;
          close(UFile);
          if not Found then begin
            Write(Txt(600));
            Name := '-'
          end else Name := User.Handle
        end
      end;
      addit(Name, NetAddress)
    until (Name = '') or hungupon or not Feedback;
    if First <> nil then GetRecipients := True
  end;

begin
  FillChar(Entry, SizeOf(Entry), 0);
  if not GetRecipients then Exit;
  Last := First;
  Entry.Author := OnlineName;
  Entry.AuthorNote := CurrentUser.Note;
  if Subject = '' then begin
    writestr(Txt1(1524, First^.Name) + '*');
    Entry.Title := LastInput;
    if LastInput = '' then Exit
  end else Entry.Title := Subject;
  TextPath := EditMessageFile(True, True, MessageOffset, MessageSize, Setup.Mail_Dir + 'mail.dat', '');
  if TextPath = '' then Exit;
  Entry.LeftTo := Last^.Name;
  Entry.LeftAddr := Last^.Address;
  if Entry.LeftAddr = '' then Entry.FidoToss := True;
  Write(Txt(1526));
  if GetYN(False) then Entry.Return := True
  else Entry.Return := False;
  Write(Txt(1527));
  if GetYN(False) then AttachFile(Entry, Setup.Mail_Dir);
  Entry.When := now;
  Entry.Deleted := False;
  Entry.Anon := False;
  Entry.TimesRead := 0;
  Entry.AuthorAddr := '';
  Assign(TextFile, TextPath);
  Error := ResetFile(TextFile, 1, 2);
  Entry.Size := FileSize(TextFile);
  close(TextFile);
  Position := -1;
  WriteLn('Sending mail to: ');
  Write(Entry.LeftTo);
  if Entry.LeftAddr <> '' then Write('@', Entry.LeftAddr);
  WriteLn;
  WriteIndex(Position, Entry, Setup.Mail_Dir + 'mail.idx');
  SaveMsg(Entry, Position, TextPath, Setup.Mail_Dir + 'mail.dat');
  WriteIndex(Position, Entry, Setup.Mail_Dir + 'mail.idx');
  SendNodeNote(Entry.LeftTo, '!|1Mail received from ' + OnlineName + '.');
  ReadHistory(History);
  Inc(History.Email);
  WriteHistory(History);
  if UpString(Entry.LeftTo) = 'ALL USERS' then begin
    Error := ResetFile(File(UFile), SizeOf(UserRec), 2);
    I := 0;
    Sent := 0;
    Entry.LeftAddr := '';
    Entry.FidoToss := True;
    while I < FileSize(UFile) do begin
      Inc(I);
      Read(UFile, User);
      if User.Handle <> '' then begin
        Entry.LeftTo := User.Handle;
        Position := -1;
        WriteLn(Entry.LeftTo);
        WriteIndex(Position, Entry, Setup.Mail_Dir + 'mail.idx');
        SaveMsg(Entry, Position, TextPath, Setup.Mail_Dir + 'mail.dat');
        WriteIndex(Position, Entry, Setup.Mail_Dir + 'mail.idx')
      end
    end;
    close(UFile);
    ReadHistory(History);
    History.Email := History.Email + Sent;
    WriteHistory(History)
  end else if Last^.Next <> nil then
    repeat
      Last := Last^.Next;
      Entry.LeftTo := Last^.Name;
      Entry.LeftAddr := Last^.Address;
      if Entry.LeftAddr = '' then Entry.FidoToss := True
      else Entry.FidoToss := False;
      Position := -1;
      Write(Entry.LeftTo);
      if Entry.LeftAddr <> '' then Write(' @ ', Entry.LeftAddr);
      WriteLn;
      WriteIndex(Position, Entry, Setup.Mail_Dir + 'mail.idx');
      SaveMsg(Entry, Position, TextPath, Setup.Mail_Dir + 'mail.dat');
      WriteIndex(Position, Entry, Setup.Mail_Dir + 'mail.idx');
      SendNodeNote(Entry.LeftTo, '!|1Mail received from ' + OnlineName + '.');
      ReadHistory(History);
      Inc(History.Email);
      WriteHistory(History)
    until Last^.Next = nil
end;

{ Copy mail using mail.idx and mail.dat. }
procedure copymail(Recipient, Address, Subject, DataPath: String;
                        Size, Offset: LongInt; Forwarding: Boolean);
var
  Entry: MsgIndexRec;  { Working MsgIndexRec record }
  Error: Word;  { Error from ResetFile }
  Reserved: array[1..6] of Byte;  { Reserved storage }
  UserNo: Integer;  { User no from LookupUser }
  Position: LongInt;  { Position for copymail }
  History: SystemHistoryRec;  { Working SystemHistoryRec record }
  TextFile: File;  { File opened using TextPath }
  TextPath: String;  { Text path from EditMessageFile }
begin
  FillChar(Entry, SizeOf(Entry), 0);
  Entry.LeftAddr := Address;
  if Entry.LeftAddr = '' then begin
    Entry.FidoToss := True;
    UserNo := LookupUser(Recipient);
    if UserNo = 0 then begin
      Write(Txt(600));
      Exit
    end
  end else Entry.FidoToss := False;
  Entry.LeftTo := Recipient;
  Entry.Author := OnlineName;
  Entry.AuthorNote := CurrentUser.Note;
  writestr(Txt2(1550, Entry.LeftTo, Subject) + '*');
  Entry.Title := LastInput;
  if LastInput = '' then Entry.Title := Subject;
  TextPath := EditMessageFile(True, True, Size, Offset, DataPath, Recipient);
  if TextPath = '' then Exit;
  Write(Txt(1526));
  if GetYN(False) then Entry.Return := True
  else Entry.Return := False;
  Entry.When := now;
  Entry.Deleted := False;
  Entry.Anon := False;
  Entry.TimesRead := 0;
  Entry.AuthorAddr := '';
  Assign(TextFile, TextPath);
  Error := ResetFile(TextFile, 1, 2);
  Entry.Size := FileSize(TextFile);
  close(TextFile);
  Position := -1;
  WriteIndex(Position, Entry, Setup.Mail_Dir + 'mail.idx');
  SaveMsg(Entry, Position, TextPath, Setup.Mail_Dir + 'mail.dat');
  WriteIndex(Position, Entry, Setup.Mail_Dir + 'mail.idx');
  ReadHistory(History);
  Inc(History.Email);
  WriteHistory(History);
  if Forwarding then begin
    Write(Txt(1525));
    if GetYN(False) then
      repeat
        writestr(Txt(1523) + '*');
        Recipient := LastInput;
        if Recipient <> '' then begin
          UserNo := LookupUser(Recipient);
          if UserNo = 0 then Write(Txt(600))
          else begin
            Entry.LeftTo := Recipient;
            Position := -1;
            WriteIndex(Position, Entry, Setup.Mail_Dir + 'mail.idx');
            SaveMsg(Entry, Position, TextPath, Setup.Mail_Dir + 'mail.dat');
            WriteIndex(Position, Entry, Setup.Mail_Dir + 'mail.idx');
            ReadHistory(History);
            Inc(History.Email);
            WriteHistory(History)
          end
        end
      until (Recipient = '') or hungupon
  end;
  Write(Txt(1527));
  if GetYN(False) then begin
    AttachFile(Entry, Setup.Mail_Dir);
    if Entry.FileName <> '' then
      WriteIndex(Position, Entry, Setup.Mail_Dir + 'mail.idx')
  end
end;

{ Update UserNo and Entry.LeftTo during SystemMail. }
procedure SystemMail(Recipient: MStr; Msg: EmailText);
var
  Entry: MsgIndexRec;  { Working MsgIndexRec record }
  Reserved: Word;  { Reserved storage }
  Buffer: MessageBytePtr;  { Buffer for SystemMail }
  UserNo: Integer;  { User no from LookupUser }
  Position: LongInt;  { Position for SystemMail }
begin
  FillChar(Entry, SizeOf(Entry), 0);
  UserNo := LookupUser(Recipient);
  if UserNo = 0 then begin
    Write(Txt(600));
    Exit
  end;
  Entry.LeftTo := Recipient;
  Entry.Author := OnlineName;
  Entry.Title := Msg.Title;
  Entry.Return := False;
  Entry.FileName := '';
  Entry.LeftAddr := '';
  Entry.When := now;
  Entry.Deleted := False;
  Entry.Anon := False;
  Entry.TimesRead := 0;
  Entry.AuthorAddr := '';
  Entry.Size := MsgBytes(MessageBuffer(Msg));
  GetMem(Buffer, Entry.Size);
  MsgToBuffer(PLongInt(@Entry)^, MessageBuffer(Msg), Buffer);
  Position := -1;
  WriteIndex(Position, Entry, Setup.Mail_Dir + 'mail.idx');
  SaveMsgBuffer(Entry, Position, Buffer, Setup.Mail_Dir + 'mail.dat');
  WriteIndex(Position, Entry, Setup.Mail_Dir + 'mail.idx');
  FreeMem(Buffer, Entry.Size)
end;

{ Update Forwarded and Recipient during forwardmail. }
procedure forwardmail(Index: Word; Entry: MsgIndexRec);
var
  Forwarded: MsgIndexRec;  { Working MsgIndexRec record }
  DestBuffer, SourceBuffer, DestCursor, SourceCursor: MessageBytePtr;  { Dest buffer, source buffer, dest cursor and source cursor for forwardmail }
  I, J: Word;
  UserNo: Integer;  { User no from LookupUser }
  Recipient: MStr;  { Recipient for forwardmail }
  Header: LongString;  { Header for forwardmail }
  Position: LongInt;  { Position for forwardmail }
begin
  FillChar(Forwarded, SizeOf(Forwarded), 0);
  Forwarded := Entry;
  writestr(Txt(1529) + '*');
  Recipient := LastInput;
  UserNo := LookupUser(Recipient);
  if UserNo = 0 then begin
    Write(Txt(600));
    Exit
  end;
  Forwarded.LeftTo := Recipient;
  Forwarded.ForwardBy := OnlineName;
  Write(Txt(1526));
  if GetYN(False) then Forwarded.Return := True
  else Forwarded.Return := False;
  Forwarded.LeftAddr := '';
  Forwarded.When := now;
  Forwarded.Deleted := False;
  Forwarded.Anon := False;
  Forwarded.TimesRead := 0;
  Forwarded.AuthorAddr := '';
  Header := '  << Forwarded by ' + Forwarded.ForwardBy + ' to ' + Forwarded.LeftTo + '. >>';
  Forwarded.Size := Length(Header) + Forwarded.Size + 1;
  GetMem(SourceBuffer, Entry.Size);
  ReadMsgBuffer(Entry.Offset, Entry.Size, SourceBuffer, Setup.Mail_Dir + 'mail.dat');
  SourceCursor := SourceBuffer;
  GetMem(DestBuffer, Forwarded.Size);
  DestCursor := DestBuffer;
  for I := 1 to Length(Header) do begin
    DestCursor^ := Header[I];
    Inc(MessageByteAddress(DestCursor).Offset)
  end;
  DestCursor^ := #13;
  Inc(MessageByteAddress(DestCursor).Offset);
  for J := 1 to Word(Entry.Size) do begin
    DestCursor^ := SourceCursor^;
    Inc(MessageByteAddress(DestCursor).Offset);
    Inc(MessageByteAddress(SourceCursor).Offset)
  end;
  FreeMem(SourceBuffer, Entry.Size);
  Position := -1;
  WriteIndex(Position, Forwarded, Setup.Mail_Dir + 'mail.idx');
  SaveMsgBuffer(Forwarded, Position, DestBuffer, Setup.Mail_Dir + 'mail.dat');
  WriteIndex(Position, Forwarded, Setup.Mail_Dir + 'mail.idx');
  FreeMem(DestBuffer, Forwarded.Size);
  WriteSystemLog(12, 4, Forwarded.LeftTo)
end;

{ Mark read and update Link. }
procedure MarkRead(Index: Word; var Entry: MsgIndexRec);
var
  I: Word;
  Link: MailLinkPtr;  { Link for MarkRead }
begin
  I := 1;
  Link := IncomingHead;
  while I < Index do begin
    Link := Link^.Next;
    Inc(I)
  end;
  Inc(Entry.TimesRead);
  Entry.Return := False;
  WriteIndex(Link^.Position, Entry, Setup.Mail_Dir + 'mail.idx')
end;

{ Return receipt using datestr. }
procedure ReturnReceipt(Entry: MsgIndexRec);
var
  Receipt: MsgIndexRec;  { Working MsgIndexRec record }
  Lines: array[1..4] of LongString;  { Lines table for ReturnReceipt }
  I, J, Bytes: Word;  { I, j and bytes for ReturnReceipt }
  Buffer, Cursor: MessageBytePtr;  { Buffer and cursor for ReturnReceipt }
  Line: LongString;  { Line for ReturnReceipt }
  Position: LongInt;  { Position for ReturnReceipt }
begin
  Receipt := Entry;
  Receipt.Title := '<< RETURN RECEIPT >>';
  if Length(Entry.ForwardBy) > 0 then Receipt.LeftTo := Entry.ForwardBy
  else Receipt.LeftTo := Entry.Author;
  Receipt.Author := Entry.LeftTo;
  Receipt.Return := False;
  Receipt.LeftAddr := '';
  Receipt.When := now;
  Receipt.Deleted := False;
  Receipt.Anon := False;
  Receipt.TimesRead := 0;
  Receipt.AuthorAddr := '';
  Receipt.FileName := '';
  Lines[1] := '   << RETURN RECEIPT >>';
  Lines[2] := '   ' + CurrentUser.Handle + ' read your message "' + Entry.Title + '."';
  Lines[3] := '   Read at ' + timestr(now) + ' on ' +
              datestr(now) + '.';
  Lines[4] := '  ';
  Bytes := 0;
  for I := 1 to 4 do Bytes := Bytes + Length(Lines[I]) + 1;
  Receipt.Size := Bytes;
  GetMem(Buffer, Receipt.Size);
  Cursor := Buffer;
  for I := 1 to 4 do begin
    Line := Lines[I];
    for J := 1 to Length(Line) do begin
      Cursor^ := Line[J];
      Inc(MessageByteAddress(Cursor).Offset)
    end;
    Cursor^ := #13;
    Inc(MessageByteAddress(Cursor).Offset)
  end;
  Position := -1;
  WriteIndex(Position, Receipt, Setup.Mail_Dir + 'mail.idx');
  SaveMsgBuffer(Receipt, Position, Buffer, Setup.Mail_Dir + 'mail.dat');
  WriteIndex(Position, Receipt, Setup.Mail_Dir + 'mail.idx');
  FreeMem(Buffer, Receipt.Size)
end;

{ Access mail.dat. }
procedure readit(Index: Word; var Entry: MsgIndexRec; Outgoing: Boolean);
var
  Reserved: LongInt;  { Reserved storage }
  SendReceipt: Boolean;  { Send receipt flag for readit }
begin
  MailHeader(Entry);
  ShowMsgText(Entry, Setup.Mail_Dir + 'mail.dat', False);
  if not Outgoing then begin
    if Entry.Return then begin
      if CurrentUser.Level = 100 then begin
        Write(Txt(1530));
        if GetYN(True) then SendReceipt := True
        else SendReceipt := False
      end;
      if SendReceipt then begin
        ReturnReceipt(Entry);
        Write(Txt(1531))
      end
    end;
    Entry.Return := False;
    MarkRead(Index, Entry)
  end;
  if (Length(Entry.FileName) > 0) and exist(Setup.Mail_Dir + Entry.FileName) then
    if LocalCall then
      Write(Txt2(1537, Setup.Mail_Dir, UpString(Entry.FileName)))
    else begin
      Write(Txt1(1532, UpString(Entry.FileName)));
      if GetYN(True) then
        if DownloadFile('?', Setup.Mail_Dir, Entry.FileName) then begin
          Write(Txt(1535));
          WriteSystemLog(12, 8, Entry.FileName)
        end else
          Write(Txt(1536))
    end;
  Write(Txt(1548))
end;

{ Delete mail using mail.idx. }
procedure deletemail(Index: Word; Entry: MsgIndexRec; Outgoing: Boolean);
var
  Position: LongInt;  { Position from MailPos }
  I: Word;
  Link, Previous: MailLinkPtr;  { Link and previous for deletemail }
  Attachment: File;  { File opened using Setup.Mail_Dir }
begin
  Position := MailPos(Index, Outgoing);
  Entry.Deleted := True;
  if (Length(Entry.FileName) > 0) and exist(Setup.Mail_Dir + Entry.FileName) then begin
    Assign(Attachment, Setup.Mail_Dir + Entry.FileName);
    Erase(Attachment);
    Entry.FileName := ''
  end;
  WriteIndex(Position, Entry, Setup.Mail_Dir + 'mail.idx');
  I := 1;
  if Outgoing then begin
    Link := OutgoingHead;
    Previous := OutgoingHead
  end else begin
    Link := IncomingHead;
    Previous := IncomingHead
  end;
  while I < Index do begin
    Previous := Link;
    Link := Link^.Next;
    Inc(I)
  end;
  if I = 1 then begin
    if Outgoing then begin
      Link := OutgoingHead^.Next;
      Dispose(OutgoingHead);
      OutgoingHead := Link;
      Dec(OutgoingCount)
    end else begin
      Link := IncomingHead^.Next;
      Dispose(IncomingHead);
      IncomingHead := Link;
      Dec(IncomingCount)
    end
  end else begin
    Previous^.Next := Link^.Next;
    if Link <> nil then Dispose(Link);
    if Outgoing then Dec(OutgoingCount)
    else Dec(IncomingCount)
  end
end;

{$I+}
{ Read mail and update Reserved. }
procedure readmail(Index: Word);
var
  Entry: MsgIndexRec;  { Working MsgIndexRec record }
  Count, Reserved: Word;  { Count and reserved for readmail }
  Outgoing: Boolean;  { Outgoing flag for readmail }
begin
  Reserved := 0;
  Index := FirstUnread;
  Count := 0;
  if (IncomingCount = 0) and (OutgoingCount = 0) then begin
    Write(Txt(1538))
  end else begin
    if (IncomingCount > 0) and (OutgoingCount > 0) then begin
      repeat
        writestr(Txt(1539) + '*')
      until (UpCase(LastInput[1]) = 'Q') or (UpCase(LastInput[1]) = 'O') or
            (UpCase(LastInput[1]) = 'I') or hungupon;
      if UpCase(LastInput[1]) = 'Q' then Exit;
      if UpCase(LastInput[1]) = 'I' then Outgoing := False;
      if UpCase(LastInput[1]) = 'O' then Outgoing := True
    end else if IncomingCount > 0 then Outgoing := False
    else Outgoing := True;
    listmail(Outgoing);
    if Outgoing then Count := OutgoingCount
    else Count := IncomingCount;
    repeat
      writestr(Txt1(1466, StrInt(Count)) + '*');
      if LastInput[1] = '?' then listmail(Outgoing)
      else if (UpCase(LastInput[1]) <> 'Q') and (valu(LastInput) <> 0) then begin
        Index := valu(LastInput);
        if Index > Count then Index := Count;
        if Index < 1 then Index := 1;
        GetMailEntry(Index, Entry, Outgoing);
        readit(Index, Entry, Outgoing);
        if not Outgoing or (Outgoing and (Entry.TimesRead = 0) and
           ((Entry.Title <> '<< RETURN RECEIPT >>') or issysop(17))) then begin
          Write(Txt(1549));
          if GetYN(False) then begin
            if Outgoing then Count := OutgoingCount
            else Count := IncomingCount;
            deletemail(Index, Entry, Outgoing);
            if Outgoing then Count := OutgoingCount
            else Count := IncomingCount
          end
        end
      end
    until hungupon or (UpCase(LastInput[1]) = 'Q') or (Count < 1)
  end;
  if Outgoing then OutgoingCount := Count
  else IncomingCount := Count
end;

{ Update Error and Recipient during SysopFeedback. }
procedure SysopFeedback;
var
  I: Integer;
  Recipient: String;  { Recipient for SysopFeedback }
  User: UserRec;  { Data read from UFile }
  Error: Integer;  { Error from ResetFile }
begin
  Write(Txt(1541));
  if exist(Setup.Display_Dir + 'sysoplst') then
    printfile(Setup.Display_Dir + 'sysoplst')
  else begin
    repeat
      close(UFile);
      Error := ResetFile(File(UFile), SizeOf(UserRec), 2)
    until (Error = 0) or hungupon;
    for I := 1 to NumUsers do begin
      Seek(UFile, I);
      Read(UFile, User);
      if flagset(8, User.SysopFlags) then begin
        Write(Txt1(1543, User.Handle))
      end
    end;
    close(UFile)
  end;
  writestr(Txt(1542) + '*');
  I := FindUserNumber(LastInput);
  if (LastInput = '') or (UpCase(LastInput[1]) = 'Q') or (I = 0) then
    setnodestatus(SavedNodeActivity)
  else begin
    repeat
      close(UFile);
      Error := ResetFile(File(UFile), SizeOf(UserRec), 2)
    until (Error = 0) or hungupon;
    Seek(UFile, I);
    Read(UFile, User);
    close(UFile);
    if not flagset(8, User.SysopFlags) then Exit;
    Recipient := LastInput;
    sendmail('Feedback', Recipient, '', True);
    WriteSystemLog(12, 6, Recipient)
  end
end;

{$I-}
{ Call setnodestatus and sendmail from NewUserFeedback. }
procedure NewUserFeedback;
var
  Reserved: array[1..898] of Byte;  { Reserved storage }
begin
  setnodestatus(21);
  if Setup.SendNUFeedBackTo <> '' then begin
    sendmail('New User Feedback', Setup.SendNUFeedBackTo, '', True);
    WriteSystemLog(12, 6, Setup.SendNUFeedBackTo)
  end else begin
    sendmail('New User Feedback', Setup.Sysop_Name, '', True);
    WriteSystemLog(12, 6, Setup.Sysop_Name)
  end;
  setnodestatus(SavedNodeActivity)
end;


begin
  MessageOffset := 0;
  MessageSize := 0
end.
