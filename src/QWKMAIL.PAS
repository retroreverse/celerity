{ QWK control and message files. }
{$A+,B-,D-,E+,F+,G+,I-,L-,N+,O+,P-,Q-,R-,S-,T-,V-,X+}
unit QWKMAIL;

interface

uses RECORDS;

type
  TQwkPacketID = String[79];
  TQwkHeader = packed record
    Status: Char;  { +0x00 Status in TQwkHeader }
    MsgNumber: array[1..7] of Char;  { +0x01 Message number entries in TQwkHeader }
    DateText: array[1..8] of Char;  { +0x08 Date text entries in TQwkHeader }
    TimeText: array[1..5] of Char;  { +0x10 Time text entries in TQwkHeader }
    Recipient, Sender, Subject: array[1..25] of Char;  { +0x15 Recipient, sender and subject entries in TQwkHeader }
    Password: array[1..12] of Char;  { +0x60 Password entries in TQwkHeader }
    ReplyNumber: array[1..8] of Char;  { +0x6C Reply number entries in TQwkHeader }
    BlockCount: array[1..6] of Char;  { +0x74 Block count entries in TQwkHeader }
    Active, AreaLow, AreaHigh: Byte;  { +0x7A Active, area low and area high in TQwkHeader }
    Reserved: array[1..3] of Char  { +0x7D Reserved space in TQwkHeader }
  end;

const
  QwkSpaces: array[1..12] of Char = '            ';

var
  QwkFlag: Boolean;  { QWK flag flag }
  QwkMessageCount: Word;  { QWK message count in QWKMAIL }
  QwkScanMode: Char;  { QWK scan mode in QWKMAIL }
  QwkCutoff: LongInt;  { QWK cutoff in QWKMAIL }

procedure MakeControlDat(PacketID: TQwkPacketID);
function longtomsbin(RecordNumber: Integer): LongInt;
function MakeMessagesDat: Boolean;
procedure ImportReplies;
procedure UploadReplies(PacketID: TQwkPacketID);
procedure ArchivePacket;
procedure DownloadQwk(PacketID: TQwkPacketID);

implementation

uses CRT, VARS, LANGTEXT, SUBS1, WINTTT5, CONFMENU, GENSUBS, TITLEPG,
  TERMIO, MAINCORE, DIRTTT5, ARCLIST, PROTOCOL, CALLOG, MSGBASE, SYSAVAIL, MSGREAD;

{ Build control dat using main.cnf and xfer.cnf. }
procedure MakeControlDat(PacketID: TQwkPacketID);
var
  Control: Text;  { File opened using Setup.Temp_Dir }
  Unused: Word;
  Stamp: String;  { Stamp for MakeControlDat }
  ConferenceCount: Integer;  { Conference count for MakeControlDat }
begin
  ConferenceMenu:=nil;
  ConferenceMenuCursor:=ConferenceMenu;
  ConferenceCount:=0;
  LoadConfMenu(Setup.Conf_Dir+'main.cnf',ConferenceCount,ConferenceMenuCursor);
  LoadConfMenu(Setup.Conf_Dir+'xfer.cnf',ConferenceCount,ConferenceMenuCursor);
  LoadConfMenu(Setup.Conf_Dir+'gfile.cnf',ConferenceCount,ConferenceMenuCursor);
  LoadConfMenu(Setup.Conf_Dir+'private.cnf',ConferenceCount,ConferenceMenuCursor);

  Assign(Control,Setup.Temp_Dir+'control.dat');
  Rewrite(Control);
  Writeln(Control,Setup.LongName);
  Writeln(Control,Setup.BBSCity+', '+Setup.BBSState);
  Writeln(Control,Setup.TeleNumber);
  Writeln(Control,RegisteredSysop);
  Writeln(Control,RegistrationNumber+','+Setup.Acronym);
  Stamp:=Copy(datestr(now),1,2)+'-'+
    Copy(datestr(now),4,2)+'-19'+
    Copy(datestr(now),7,2);
  Stamp:=Stamp+','+timestr24(now);
  Writeln(Control,Stamp);
  Writeln(Control,UpString(CurrentUser.Handle));
  Writeln(Control);
  Writeln(Control,'0');
  Writeln(Control,'0');
  Writeln(Control,ConferenceCount-1);
  ConferenceMenuCursor:=ConferenceMenu;
  while ConferenceMenuCursor<>nil do begin
    Writeln(Control,ConferenceMenuCursor^.MenuIndex);
    Writeln(Control,ConferenceMenuCursor^.Name);
    ConferenceMenuCursor:=ConferenceMenuCursor^.Next
  end;
  Writeln(Control,'WELCOME.OFF');
  Writeln(Control,'NEWS.OFF');
  Writeln(Control,'BYE.OFF');
  TextClose(Control);
  close(Control);

  Assign(Control,Setup.Temp_Dir+'door.id');
  Rewrite(Control);
  Writeln(Control,'DOOR = CelMail');
  Writeln(Control,'VERSION = 2.0');
  Writeln(Control,'SYSTEM = Celerity v','2.04');
  Writeln(Control,'RECEIPT');
  TextClose(Control);
  close(Control)
end;

{ Update Value and Bits during longtomsbin. }
function longtomsbin(RecordNumber: Integer): LongInt;
var
  HighWord: ^Word;  { Pointer to high word storage }
  HighByte: ^Byte;  { Pointer to high byte storage }
  SignBit, Exponent: Word;  { Sign bit and exponent for longtomsbin }
  Bits: ^LongInt;  { Pointer to bits storage }
  Value: Single;  { Value for longtomsbin }
begin
  Value:=RecordNumber;
  Bits:=@Value;
  HighWord:=@Value;
  Inc(Word(HighWord),2);
  HighByte:=@Value;
  Inc(Word(HighByte));
  Inc(Word(HighByte));
  Inc(Word(HighByte));
  SignBit:=HighByte^ shr 7;
  Exponent:=((HighWord^ shr 7)-127+129) and $FF;
  HighWord^:=(HighWord^ and $7F) or (SignBit shl 7) or (Exponent shl 8);
  longtomsbin:=Bits^
end;

{ Build messages dat using messages.dat. }
function MakeMessagesDat: Boolean;
type
  QwkBlock = array[1..128] of Char;
  QwkIndexEntry = packed record
    RecordNumber: LongInt;  { +0x00 Record number in QwkIndexEntry }
    Conference: Byte  { +0x04 Conference in QwkIndexEntry }
  end;
var
  Packet: File;  { File opened using Setup.Temp_Dir }
  Header: TQwkHeader;  { Header for MakeMessagesDat }
  Banner: QwkBlock;  { Data written to Packet }
  IndexFile: File of QwkIndexEntry;  { File of QwkIndexEntry records }
  Unused: Word;
  BannerText: String[128];  { Banner text for MakeMessagesDat }
  RecordNumber, HeaderRecord: Word;  { Record number and header record for MakeMessagesDat }
  UnusedLong: LongInt;  { Reserved storage }
  I: Integer;

{ Build QWK header and update Status. }
procedure MakeQwkHeader(var Header: TQwkHeader; Message: MsgIndexRec;
  Conference: Word);
var
  Line: String[80];  { Line for MakeQwkHeader }
  I: Integer;
begin
  with Header do begin
    if Message.Personal then Status:='*'
    else Status:=' ';
    Line:=Copy(strlong(Message.MsgRefId)+blankline,1,7);
    for I:=1 to 7 do MsgNumber[I]:=Line[I];
    Line:=datestr(Message.When);
    for I:=1 to 8 do DateText[I]:=Line[I];
    Line:=timestr24(Message.When);
    for I:=1 to 5 do TimeText[I]:=Line[I];
    Line:=Copy(UpString(Message.LeftTo)+blankline,1,25);
    for I:=1 to 25 do Recipient[I]:=Line[I];
    Line:=Copy(UpString(Message.Author)+blankline,1,25);
    for I:=1 to 25 do Sender[I]:=Line[I];
    Line:=Copy(Message.Title+blankline,1,25);
    for I:=1 to 25 do Subject[I]:=Line[I];
    Password:='            ';
    ReplyNumber:='        ';
    Line:=strword(((Message.Size+127) div 128)+1)+'      ';
    for I:=1 to 6 do BlockCount[I]:=Line[I];
    Active:=225;
    AreaLow:=Lo(Conference);
    AreaHigh:=Hi(Conference);
    Reserved:='   '
  end
end;

{ Add QWK message and update Error. }
procedure AddQwkMessage(var Message: MsgIndexRec; Conference: Word);
var
  Block: QwkBlock;  { Data written to Packet }
  Column: Word;  { Index into Block }
  Buffer: array[1..1024] of Char;  { Data read from Source }
  IndexEntry: QwkIndexEntry;  { Data written to IndexFile }
  Position, Remaining, UnusedPosition, Requested: LongInt;  { Position, remaining, unused position and requested for AddQwkMessage }
  Count: Integer;  { Count for AddQwkMessage }
  Source: File;  { File opened using CurrentBase.DataPath }
  DataHeader: MsgDataHeader;  { Data read from Source }
  Error: Byte;  { Error from ResetFile }
  StartOfLine, SkipLine: Boolean;  { Start of line and skip line flag for AddQwkMessage }
begin
  if Message.Size<1 then Exit;
  Assign(Source,CurrentBase.DataPath);
  repeat
    close(Source);
    Error:=ResetFile(Source,1,2)
  until (Error in [0,2]) or hungupon;
  if Error=0 then begin
    Column:=1;
    FillChar(Block,128,0);
    if (Message.Offset+9>FileSize(Source)) or (Message.Offset<0) then begin
      close(Source);
      Writeln('Error!',Message.Offset);
      Exit
    end;
    Seek(Source,Message.Offset);
    BlockRead(Source,DataHeader,9);
    Remaining:=DataHeader.Size;
    if (Remaining<0) or (Message.Offset+Remaining>FileSize(Source)) or
       (Message.Size<>DataHeader.Size) then begin
      close(Source);
      Exit
    end;
    MakeQwkHeader(Header,Message,Conference);
    Inc(RecordNumber);
    HeaderRecord:=RecordNumber;
    Seek(Packet,HeaderRecord);
    BlockWrite(Packet,Header,1);
    IndexEntry.RecordNumber:=longtomsbin(RecordNumber+1);
    IndexEntry.Conference:=Lo(Conference);
    Write(IndexFile,IndexEntry);
    StartOfLine:=True;
    SkipLine:=False;
    repeat
      if Remaining>1024 then begin
        Requested:=1024;
        Remaining:=Remaining-1024
      end else begin
        Requested:=Remaining;
        Remaining:=0
      end;
      BlockRead(Source,Buffer,Requested,Count);
      for Position:=1 to Count do begin
        if Column>128 then begin
          Inc(RecordNumber);
          Seek(Packet,RecordNumber);
          BlockWrite(Packet,Block,1);
          FillChar(Block,128,0);
          Column:=1
        end;
        if SkipLine then begin
          Dec(Column);
          if Buffer[Position]=#13 then SkipLine:=False
        end else if (Buffer[Position]=#1) and StartOfLine then begin
          SkipLine:=True;
          Dec(Column)
        end else if Buffer[Position]=#13 then begin
          Block[Column]:=#227;
          StartOfLine:=True;
          SkipLine:=False
        end else if Buffer[Position]=#10 then Dec(Column)
        else if Buffer[Position-1]='|' then begin
          Dec(Column);
          Dec(Column)
        end else begin
          Block[Column]:=Buffer[Position];
          StartOfLine:=False
        end;
        Inc(Column)
      end
    until (Remaining=0) or UserBreak or hungupon;
    Dec(Column);
    if Column>=128 then begin
      Inc(RecordNumber);
      Seek(Packet,RecordNumber);
      BlockWrite(Packet,Block,1)
    end else if Column>0 then begin
      Inc(Column);
      Block[Column]:=#227;
      for Position:=Column to 128 do Block[Position]:=#0;
      Inc(RecordNumber);
      Seek(Packet,RecordNumber);
      BlockWrite(Packet,Block,1)
    end;
    while RecordNumber-HeaderRecord+1<((Message.Size+127) div 128)+1 do begin
      Inc(RecordNumber);
      FillChar(Block,128,0);
      Seek(Packet,RecordNumber);
      BlockWrite(Packet,Block,1)
    end;
    Seek(Packet,HeaderRecord);
    BlockWrite(Packet,Header,1)
  end else Writeln('File Busy: ',CurrentBase.DataPath);
  close(Source);
  Inc(QwkMessageCount)
end;

{ Scan QWK area and update Limit. }
procedure ScanQwkArea(Conference: Word; var Area: ConferenceMenuLink; PersonalOnly: Boolean);
var
  Position, Probe, Limit, NewStart, Start: LongInt;  { Position, probe, limit, new start and start for ScanQwkArea }
  Error: Integer;  { Error from ReadIndex }
  NextKnown, Found: Boolean;  { Next known and found flag for ScanQwkArea }
  AreaNumber: String;  { Area number from StrInt }
  Count: Integer;  { Count for ScanQwkArea }
  Message: MsgIndexRec;  { Working MsgIndexRec record }
  Scan: QscanSlots;  { Scan for ScanQwkArea }
begin
  if not ReadBase(CurrentBase,Area^.AreaPath) then Exit;
  Limit:=NumMsgs(CurrentBase.IndexPath);
  Start:=CurrentBase.CurMsgRefID;
  case QwkScanMode of
    'N': begin
      Scan.UserID:=CurrentUser.UserID;
      Start:=FindScanRec(Scan,QscanRecNo,CurrentBase.QscanPath)+1
    end;
    '%': begin
      Probe:=Limit-(CurrentBase.CurrentMsgCount div 8)-1;
      Found:=False;
      NextKnown:=False;
      while not Found and (Probe<Limit) and not xpressed do
        if (ReadIndex(Probe,Message,CurrentBase.IndexPath)=0) and not Message.Deleted then Found:=True
        else Inc(Probe);
      if Found then Start:=Message.MsgRefId else Start:=-1
    end;
    'D': begin
      Probe:=Limit-1;
      Found:=False;
      NextKnown:=False;
      Error:=ReadIndex(Probe,Message,CurrentBase.IndexPath);
      NewStart:=Message.MsgRefId+1;
      while (Probe>=0) and not Found and not xpressed do
        if ReadIndex(Probe,Message,CurrentBase.IndexPath)=0 then begin
          if (Message.When<=QwkCutoff) and not Message.Deleted then Found:=True
          else begin
            NewStart:=Message.MsgRefId;
            NextKnown:=True;
            Dec(Probe)
          end
        end else Dec(Probe);
      if Found then Start:=NewStart else Start:=0
    end
  end;
  Position:=FindRefId(Start,0,CurrentBase.IndexPath);
  Write(Txt1(3452,Area^.Name));
  if (Position=-1) or (Position=-2) or (Position>Limit) then begin
    Write(Txt(3451));
    Write(Txt(3454));
    Exit
  end;
  if Position=-3 then Position:=0;
  clearbreak;
  Count:=0;
  AreaNumber:=StrInt(Conference);
  while Length(AreaNumber)<3 do AreaNumber:='0'+AreaNumber;
  Assign(IndexFile,Setup.Temp_Dir+AreaNumber+'.NDX');
  Rewrite(IndexFile);
  repeat
    if ReadIndex(Position,Message,CurrentBase.IndexPath)>=0 then
      if (Message.Personal and match(Message.LeftTo,CurrentUser.Handle)) or
         (not Message.Personal and not PersonalOnly) then begin
        AddQwkMessage(Message,Conference);
        Area^.LastReadPosition:=Message.MsgRefId;
        AreaNumber:='';
        for Probe:=1 to Length(StrInt(Count)) do AreaNumber:=AreaNumber+#8;
        Inc(Count);
        Write(Txt2(3453,AreaNumber,StrInt(Count)))
      end;
    Inc(Position)
  until (Position>=Limit) or hungupon or xpressed;
  Write(Txt(3454));
  close(IndexFile)
end;

begin
  MakeMessagesDat:=True;
  Assign(Packet,Setup.Temp_Dir+'messages.dat');
  Rewrite(Packet,128);
  RecordNumber:=0;
  BannerText:='Produced by Qmail...Copyright (c) 1987 by Sparkware.  All Rights Reserved       (For full compatibility)';
  BannerText:=Copy(BannerText+blankline,1,128);
  for I:=1 to 128 do Banner[I]:=BannerText[I];
  Seek(Packet,RecordNumber);
  BlockWrite(Packet,Banner,1);
  ConferenceMenuCursor:=ConferenceMenu;
  while ConferenceMenuCursor<>nil do begin
    if ConferenceMenuCursor^.TrackingMode<>0 then
      ScanQwkArea(ConferenceMenuCursor^.MenuIndex,ConferenceMenuCursor,
        ConferenceMenuCursor^.TrackingMode=3);
    ConferenceMenuCursor:=ConferenceMenuCursor^.Next;
    if xpressed then begin
      MakeMessagesDat:=False;
      close(Packet);
      Exit
    end
  end;
  close(Packet)
end;

{ Import replies using mail.idx and mail.Idx. }
procedure ImportReplies;
type ReplyBlock = array[1..128] of Char;
var
  BodyFile, SizeFile: File;  { Binary file handle for ImportReplies }
  Packet: File of ReplyBlock;  { File opened using Setup.Temp_Dir }
  Block: ReplyBlock;  { Data read from Packet }
  Body: array[1..1024] of Char;  { Data written to BodyFile }
  Conference, UnusedWord, I, RecordIndex, BodyIndex, Error, Records: Integer;  { Conference through records for ImportReplies }
  BodyLength, MessagePosition: LongInt;  { Body length and message position for ImportReplies }
  HeaderText, UnusedString: String;  { Header text and unused string for ImportReplies }
  Message: MsgIndexRec;  { Working MsgIndexRec record }
  Found: Boolean;  { Indicates a matching entry }
  ConferenceHigh, ConferenceLow: Byte;  { Conference high and conference low for ImportReplies }
  BodyPath: TQwkPacketID;  { Body path for ImportReplies }
  Status: SystemCallsRec;  { Working SystemCallsRec record }
  History: SystemHistoryRec;  { Working SystemHistoryRec record }
  Posted: Word;  { Posted for ImportReplies }
  ReplyType: Char;  { Reply type for ImportReplies }
begin
  Posted:=0;
  Assign(Packet,Setup.Temp_Dir+Setup.Acronym+'.MSG');
  repeat
    close(Packet);
    Error:=ResetFile(File(Packet),128,2)
  until Byte(Error) in [0,2];
  if Error=2 then begin
    close(Packet);
    Writeln('Error.  Your .msg file should be named ',Setup.Acronym+'.MSG.');
    Exit
  end;
  Read(Packet,Block);
  while not Eof(Packet) do begin
    Read(Packet,Block);
    HeaderText:='';
    for I:=1 to 128 do HeaderText:=HeaderText+Block[I];
    Conference:=valu(trim(Copy(HeaderText,2,7)));
    ConferenceLow:=Ord(HeaderText[124]);
    ConferenceHigh:=Ord(HeaderText[125]);
    Records:=valu(trim(Copy(HeaderText,117,6)));
    BodyPath:=Setup.Node_Dir+'msgtmp';
    if exist(BodyPath) then killfile(BodyPath);
    Assign(BodyFile,BodyPath);
    Rewrite(BodyFile,128);
    close(BodyFile);
    repeat
      close(BodyFile);
      Error:=ResetFile(BodyFile,1,2)
    until (Byte(Error) in [0,2]) or hungupon;
    BodyIndex:=1;
    BodyLength:=0;
    for RecordIndex:=2 to Records do begin
      FillChar(Block,128,0);
      Read(Packet,Block);
      if IOResult=0 then
        for I:=1 to 128 do begin
          if BodyIndex>=1024 then begin
            BlockWrite(BodyFile,Body,BodyIndex);
            BodyIndex:=1;
            BodyLength:=BodyIndex
          end;
          if Block[I]<>#227 then begin
            Body[BodyIndex]:=Block[I];
            Inc(BodyIndex)
          end else begin
            Body[BodyIndex]:=#13;
            Inc(BodyIndex);
            Body[BodyIndex]:=#10;
            Inc(BodyIndex);
            BodyLength:=BodyIndex-1
          end
        end
    end;
    if BodyLength=0 then BodyLength:=BodyIndex;
    if BodyIndex>1 then BlockWrite(BodyFile,Body,BodyLength);
    close(BodyFile);
    FillChar(Message,768,0);
    Writeln;
    Message.Author:=OnlineName;
    Message.LeftTo:=capitalize(trim(Copy(HeaderText,22,25)));
    Message.Title:=trim(Copy(HeaderText,72,25));
    Message.AuthorNote:=CurrentUser.Note;
    Message.When:=now;
    Message.Anon:=False;
    Message.TimesRead:=0;
    Assign(SizeFile,BodyPath);
    repeat
      close(SizeFile);
      Error:=ResetFile(SizeFile,1,2)
    until (Byte(Error) in [0,2]) or hungupon;
    Message.Size:=FileSize(SizeFile);
    close(SizeFile);
    ReplyType:=HeaderText[1];
    case ReplyType of
      '+','*': begin
        Writeln('Posting QWK Mail: ',Message.Title);
        MessagePosition:=-1;
        WriteIndex(MessagePosition,Message,Setup.Mail_Dir+'mail.idx');
        SaveMsg(Message,MessagePosition,BodyPath,Setup.Mail_Dir+'mail.idx');
        WriteIndex(MessagePosition,Message,Setup.Mail_Dir+'mail.Idx');
        ReadHistory(History);
        Inc(History.Email);
        WriteHistory(History)
      end;
      '~','`': begin
        Writeln('Posting QWK Feedback: ',Message.Title);
        MessagePosition:=-1;
        Message.LeftTo:=RegisteredSysop;
        WriteIndex(MessagePosition,Message,Setup.Mail_Dir+'mail.idx');
        SaveMsg(Message,MessagePosition,BodyPath,Setup.Mail_Dir+'mail.idx');
        WriteIndex(MessagePosition,Message,Setup.Mail_Dir+'mail.Idx');
        ReadHistory(History);
        Inc(History.Email);
        WriteHistory(History)
      end
      else begin
        ConferenceMenuCursor:=ConferenceMenu;
        CurrentAreaPath:='';
        Found:=False;
        while (ConferenceMenuCursor<>nil) and not Found do begin
          if ConferenceMenuCursor^.MenuIndex=Conference then begin
            if not ConferenceMenuCursor^.Accessible then begin
              Write(Txt1(2405,CurrentConfEntry.Name));
              Found:=True
            end;
            CurrentAreaPath:=ConferenceMenuCursor^.AreaPath;
            Found:=True
          end;
          ConferenceMenuCursor:=ConferenceMenuCursor^.Next
        end;
        if CurrentAreaPath='' then Writeln('Error.  CurrentBaseFile is blank.')
        else if not ReadBase(CurrentBase,CurrentAreaPath) then Write(Txt($1288))
        else begin
          Writeln('Posting QWK message: ',Message.Title);
          WriteSystemLog(19,3,Message.Title);
          MessagePosition:=-1;
          WriteIndex(MessagePosition,Message,CurrentBase.IndexPath);
          Message.MsgRefId:=NextMsgId(CurrentBase,CurrentAreaPath);
          Message.Origin:=Message.MsgRefId;
          Message.Parent:=-1;
          Message.NextSibling:=-1;
          Message.Child:=-1;
          SaveMsg(Message,MessagePosition,BodyPath,CurrentBase.DataPath);
          WriteIndex(MessagePosition,Message,CurrentBase.IndexPath);
          IncMsgCount(CurrentBase,CurrentAreaPath);
          Inc(Posted)
        end
      end
    end
  end;
  if ReadStatus(Status,Setup.BBSNode) then begin
    Status.TotalMessages:=Status.TotalMessages+Posted;
    WriteStatus(Status,Setup.BBSNode)
  end;
  if ReadStatus(Status,0) then begin
    Status.TotalMessages:=Status.TotalMessages+Posted;
    WriteStatus(Status,0)
  end;
  CurrentUser.Posts_all:=CurrentUser.Posts_all+Posted;
  ReadHistory(History);
  History.Posts:=History.Posts+Posted;
  WriteHistory(History)
end;

{ Access main.cnf and xfer.cnf. }
procedure UploadReplies(PacketID: TQwkPacketID);
var
  Unused: array[1..108] of Byte;
  DirectoryResult, UnusedWord: Integer;  { Directory result and unused word for UploadReplies }
  ReplyName: String;  { Reply name from Display_Directory }
  ConferenceCount: Integer;  { Conference count for UploadReplies }
begin
  ansicls;
  killfiles(Setup.Temp_Dir);
  Write(#16'Do you wish to upload a packet?  ');
  if not GetYN(True) then Exit;
  LoadConfMenu(Setup.Conf_Dir+'main.cnf',ConferenceCount,ConferenceMenuCursor);
  LoadConfMenu(Setup.Conf_Dir+'xfer.cnf',ConferenceCount,ConferenceMenuCursor);
  LoadConfMenu(Setup.Conf_Dir+'gfile.cnf',ConferenceCount,ConferenceMenuCursor);
  LoadConfMenu(Setup.Conf_Dir+'private.cnf',ConferenceCount,ConferenceMenuCursor);
  if LocalCall then begin
    ReplyName:=Display_Directory(Setup.Temp_Dir+'*.rep',DirectoryResult);
    if ReplyName='' then Exit;
    ExtractZip('*.msg',ReplyName,Setup.Temp_Dir);
    ImportReplies;
    killfiles(Setup.Temp_Dir);
    FreeConfMenu
  end else begin
    if UploadFile('?',Setup.Temp_Dir,Setup.Acronym+'.REP') then begin
      ExtractZip('*.msg',Setup.Temp_Dir+Setup.Acronym+'.REP',Setup.Temp_Dir);
      WriteSystemLog(19,2,'');
      if exist(Setup.Temp_Dir+Setup.Acronym+'.MSG') then begin
        ImportReplies;
        FreeConfMenu
      end
    end;
    killfiles(Setup.Temp_Dir)
  end
end;

{ Update PacketName during ArchivePacket. }
procedure ArchivePacket;
var
  PacketName: String[80];  { Packet name for ArchivePacket }
  Unused: array[1..16] of Byte;
begin
  Write(Txt(3456));
  SaveScreen(1);
  PacketName:=Setup.Temp_Dir+Setup.Acronym+'.qwk ';
  SaveScreen(1);
  swapexecute(Setup.PKZip_Path,' '+PacketName+' '+Setup.Main_Dir+'*.off '+
    Setup.Main_Dir+'blt*.* '+Setup.Temp_Dir+'door.id -ex',0);
  swapexecute(Setup.PKZip_Path,' '+PacketName+' '+Setup.Temp_Dir+'control.dat '+
    Setup.Temp_Dir+'messages.dat -ex',0);
  swapexecute(Setup.PKZip_Path,' '+PacketName+' '+Setup.Temp_Dir+'*.ndx -ex',0);
  RestoreScreen(1);
  DisposeScreen(1);
  RestoreScreen(1);
  DisposeScreen(1)
end;

{ Update QwkFlag and QwkMessageCount during DownloadQwk. }
procedure DownloadQwk(PacketID: TQwkPacketID);
var
  Unused: Byte;
  Cancelled: Boolean;  { Cancelled flag for DownloadQwk }
begin
  if CurrentUser.Level<Setup.QwkAccessLvl then Exit;
  setnodestatus(11);
  QwkFlag:=False;
  QwkMessageCount:=0;
  killfiles(Setup.Temp_Dir);
  Write(Txt(3460));
  writestr(Txt(3464)+'*');
  QwkCutoff:=PreviousLogon;
  case UpCase(LastInput[1]) of
    'Q': Exit;
    'D': begin
      QwkCutoff:=GetScanDate(QwkCutoff);
      QwkScanMode:='D'
    end;
    '%': QwkScanMode:='%'
    else QwkScanMode:='N'
  end;
  Write(Txt(3466));
  AbortOutput:=True;
  MakeControlDat(PacketID);
  if not MakeMessagesDat then Exit;
  ArchivePacket;
  WriteSystemLog(19,1,'');
  QwkPending:=False;
  if LocalCall then begin
    Write(Txt2(3468,Setup.Temp_Dir,Setup.Acronym+'.QWK'));
    UpdateNewscan;
    FreeConfMenu
  end else begin
    Cancelled:=False;
    if not DownloadFile('?',Setup.Temp_Dir,Setup.Acronym+'.QWK') then
      if UpCase(LastInput[1])<>'Q' then
        repeat
          Delay(1000);
          AbortOutput:=True;
          clearbreak;
          writestr(Txt(3470)+'*');
          if (UpString(LastInput)='ABORT') or (UpCase(LastInput[1])='Q') then Cancelled:=True;
          if hungupon then Cancelled:=True
        until DownloadFile('?',Setup.Temp_Dir,Setup.Acronym+'.QWK') or (Cancelled=True);
    if not Cancelled then begin
      UpdateNewscan;
      FreeConfMenu
    end
  end
end;

begin
end.
