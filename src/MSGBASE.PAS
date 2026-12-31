{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit MSGBASE;
{Message-base storage and indexing.}

interface

uses Records, EditTyp, Vars;

type
  QscanSlots = record
    UserID: LongInt;  { +0x00 Numeric account identifier }
    LastRead: array[0..9] of LongInt;  { Last read entries in QscanSlots }
    ScanMe: array[0..9] of Byte;  { Scan me entries in QscanSlots }
    LastScan: LongInt;  { Last scan in QscanSlots }
  end;

type
  MessageBytePtr = ^Char;
  MessageByteAddress = record
    Offset, Segment: Word;  { +0x00 Offset and segment in MessageByteAddress }
  end;

  PathLinkPtr = ^PathLink;
  PathLink = record
    Path: EditorPath;  { +0x00 Path in PathLink }
    Next: PathLinkPtr;  { Next in PathLink }
  end;

var
  MsgPathReserved: array[1..80] of Byte;  { Message path reserved table }
  CurrentConferenceFile: String[79];  { Current conference file in MSGBASE }
  CurrentConfEntry: ConferenceRec;  { Working ConferenceRec record }
  CurrentAreaPath: String[79];  { Current area path in MSGBASE }
  CurrentBase: MsgBaseRec;  { Working MsgBaseRec record }
  QscanRecNo: LongInt;  { Qscan record no in MSGBASE }
  ScanPrevMsg, ScanCurrentMsg: LongInt;  { Scan previous message and scan current message }
  IndexPathStack, DataPathStack: PathLinkPtr;  { Index path stack and data path stack }
  MessageMenuActive: Boolean;  { Message menu active flag }


procedure PushPath(Path: EditorPath; IndexList: Boolean);
function PopPath(IndexList: Boolean): EditorPath;
function PathStackEmpty(IndexList: Boolean): Boolean;
function NumMsgs(Path: EditorPath): LongInt;
function NumConfItems(Path: EditorPath): LongInt;
procedure SaveMsgBuffer(var Entry: MsgIndexRec; Position: LongInt; Buffer: MessageBytePtr; Path: EditorPath);
procedure SaveMsg(var Index: MsgIndexRec; Position: LongInt; TextFile, DataFile: EditorPath);
procedure WriteIndex(var Position: LongInt; Index: MsgIndexRec; IndexFile: EditorPath);
function ReadIndex(Position: LongInt; var Index: MsgIndexRec; IndexFile: EditorPath): Integer;
procedure ReadMsgBuffer(Offset, Bytes: LongInt; var Buffer: MessageBytePtr; Path: EditorPath);
procedure LoadMsg(Offset, Size: LongInt; DataFile: EditorPath; var M: MessageBuffer; Load: Boolean);
procedure GarbleChar(var Ch: Char);
procedure ShowMsgText(Index: MsgIndexRec; Path: EditorPath; ShowControlLines: Boolean);
procedure ShowDesc(Size, Offset: LongInt; Path: EditorPath; Indent, FirstLine: Byte; var Lines: Byte);
function GetDescLine(Size, Offset: LongInt; Path: EditorPath; RequestedLine: Byte): String;
procedure CopyMsgData(Bytes: LongInt; var Offset: LongInt; SourcePath, DestPath: EditorPath);
procedure StripKludges(Path: String);
procedure ExportText(Bytes, Offset: LongInt; DataPath, TextPath: EditorPath; StripControlLines: Boolean);
function MsgBytes(M: MessageBuffer): LongInt;
procedure MsgToBuffer(var Bytes: LongInt; M: MessageBuffer; var Buffer: MessageBytePtr);
function NextMsgId(var Base: MsgBaseRec; Path: EditorPath): LongInt;
function FindRefId(RefId, Start: LongInt; Path: EditorPath): LongInt;
function ReadBase(var Base: MsgBaseRec; Path: EditorPath): Boolean;
function WriteBase(var Base: MsgBaseRec; Path: EditorPath): Boolean;
function ReadConfItem(var Entry: ConferenceRec; Index: Integer; Path: EditorPath): Integer;
function WriteConfItem(var Entry: ConferenceRec; Index: Integer; Path: EditorPath): Integer;
function NewScanRec(var Scan: QscanSlots; var RecNo: LongInt; Path: EditorPath): LongInt;
function FindScanRec(var Scan: QscanSlots; var RecNo: LongInt; Path: EditorPath): LongInt;
procedure SetLastRead(Position, LastRead, RecNo: LongInt; Path: EditorPath);
procedure WriteScanRec(Scan: QscanSlots; RecNo: LongInt; Path: EditorPath);
function FindInText(Path, Needle: String; Offset, Bytes: LongInt): Boolean;

implementation

uses GENSUBS, SUBS1, TASKER, Crt, Dos, TERMIO, MAINCORE;

{ Push path and update DataPathStack. }
procedure PushPath(Path: EditorPath; IndexList: Boolean);
var
  Item: PathLinkPtr;  { Item for PushPath }
begin
  New(Item);
  Item^.Path := Path;
  if IndexList then begin
    Item^.Next := IndexPathStack;
    IndexPathStack := Item
  end else begin
    Item^.Next := DataPathStack;
    DataPathStack := Item
  end
end;

{ Pop path and update Item. }
function PopPath(IndexList: Boolean): EditorPath;
var
  Item: PathLinkPtr;  { Item for PopPath }
begin
  if IndexList then begin
    PopPath := IndexPathStack^.Path;
    Item := IndexPathStack;
    IndexPathStack := IndexPathStack^.Next
  end else begin
    PopPath := DataPathStack^.Path;
    Item := DataPathStack;
    DataPathStack := DataPathStack^.Next
  end;
  Dispose(Item)
end;

{ Evaluate PathStackEmpty using IndexList and IndexPathStack. }
function PathStackEmpty(IndexList: Boolean): Boolean;
begin
  PathStackEmpty := False;
  if IndexList then begin
    if IndexPathStack = nil then PathStackEmpty := True
  end else
    if DataPathStack = nil then PathStackEmpty := True
end;

{ Count messages in the current base. }
function NumMsgs(Path: EditorPath): LongInt;
var
  F: File of MsgIndexRec;  { File opened using Path }
  Error: Word;  { Error from ResetFile }
  Reserved: LongInt;  { Reserved storage }
begin
  if not exist(Path) then
    NumMsgs := 0
  else begin
    Assign(F, Path);
    Error := ResetFile(File(F), SizeOf(MsgIndexRec), 2);
    if Error <> 0 then repeat
      close(F);
      if Setup.SoundEffects then Sound(400);
      TimeSlice;
      Delay(100);
      Error := ResetFile(File(F), SizeOf(MsgIndexRec), 2);
      NoSound
    until hungupon or (Lo(Error) in [0, 2]);
    if Error <> 0 then NumMsgs := 0
    else NumMsgs := FileSize(F);
    close(F)
  end
end;

{ Return the result of FileSize. }
function NumConfItems(Path: EditorPath): LongInt;
var
  F: File of ConferenceRec;  { File opened using Path }
  Error: Word;  { Error from ResetFile }
  Reserved: LongInt;  { Reserved storage }
begin
  if not exist(Path) then
    NumConfItems := 0
  else begin
    Assign(F, Path);
    Error := ResetFile(File(F), SizeOf(ConferenceRec), 2);
    if Error = 5 then repeat
      close(F);
      TimeSlice;
      Delay(100);
      Error := ResetFile(File(F), SizeOf(ConferenceRec), 2)
    until hungupon or (Lo(Error) in [0, 2]);
    if Error <> 0 then NumConfItems := 0
    else NumConfItems := FileSize(F);
    close(F)
  end
end;

{ Save message buffer and update Error. }
procedure SaveMsgBuffer(var Entry: MsgIndexRec; Position: LongInt; Buffer: MessageBytePtr; Path: EditorPath);
var
  F: File;  { File opened using Path }
  Start: LongInt;  { Record position for F }
  Header: MsgDataHeader;  { Data written to F }
  Error: Integer;  { Error from ResetFile }
begin
  Assign(F, Path);
  Error := ResetFile(F, 1, 2);
  if Error <> 0 then repeat
    close(F);
    TimeSlice;
    Delay(100);
    Error := ResetFile(F, 1, 2)
  until hungupon or (Lo(Error) in [0, 2]);
  case Error of
    0: begin
      Start := FileSize(F);
      Seek(F, Start);
      Entry.Offset := Start;
      Header.IndexOffset := Position;
      Header.Size := Entry.Size;
      Header.CompType := 0;
      BlockWrite(F, Header, 9);
      BlockWrite(F, Buffer^, Entry.Size)
    end;
    2: begin
      Error := ResetFile(F, 1, 18);
      Rewrite(F, 1);
      close(F);
      Error := ResetFile(F, 1, 18);
      Start := FileSize(F);
      Seek(F, Start);
      Entry.Offset := Start;
      Header.IndexOffset := Position;
      Header.Size := Entry.Size;
      Header.CompType := 0;
      BlockWrite(F, Header, 9);
      BlockWrite(F, Buffer^, Entry.Size)
    end
    else WriteLn('Error #', Error, ' writing to ', Path, '.  Please report to author.')
  end;
  close(F)
end;

{ Save message and update Error. }
procedure SaveMsg(var Index: MsgIndexRec; Position: LongInt; TextFile, DataFile: EditorPath);
var
  Source, Dest: File;  { Binary file handle for SaveMsg }
  Header: MsgDataHeader;  { Data written to Dest }
  Error: Integer;  { Error from ResetFile }
  ReadCount: Word;  { Read count for SaveMsg }
  Buffer: array[1..1024] of Byte;  { Data read from Source }
  Remaining, Start, ReadSize: LongInt;  { Remaining, start and read size for SaveMsg }
begin
  if not exist(TextFile) then Exit;
  Assign(Dest, DataFile);
  if not exist(DataFile) then begin
    Rewrite(Dest, 1);
    close(Dest)
  end;
  Error := ResetFile(Dest, 1, 18);
  if Error = 5 then repeat
    close(Dest);
    TimeSlice;
    Delay(100);
    Error := ResetFile(Dest, 1, 18)
  until hungupon or (Lo(Error) in [0, 2]);
  case Error of
    0, 2: begin
      if Error = 0 then begin
        Start := FileSize(Dest);
        Seek(Dest, Start);
        Index.Offset := Start
      end else begin
        close(Dest);
        Rewrite(Dest, 1);
        close(Dest);
        Error := ResetFile(Dest, 1, 18);
        Start := FileSize(Dest);
        Seek(Dest, Start);
        Index.Offset := Start
      end;
      Assign(Source, TextFile);
      Error := ResetFile(Source, 1, 34);
      if Error <> 0 then begin
        WriteLn('Source file locked: ', TextFile);
        close(Source);
        close(Dest);
        Exit
      end;
      Remaining := FileSize(Source);
      Index.Size := Remaining;
      Header.IndexOffset := Position;
      Header.Size := Remaining;
      Header.CompType := 0;
      BlockWrite(Dest, Header, 9);
      repeat
        if Remaining > SizeOf(Buffer) then begin
          ReadSize := SizeOf(Buffer);
          Remaining := Remaining - SizeOf(Buffer)
        end else begin
          ReadSize := Remaining;
          Remaining := 0
        end;
        BlockRead(Source, Buffer, ReadSize, ReadCount);
        BlockWrite(Dest, Buffer, ReadCount)
      until Remaining = 0
    end;
    5: WriteLn('File Busy: ', DataFile)
    else WriteLn('Error #', Error, ' writing to ', DataFile, '.  Please report to author.')
  end;
  close(Dest);
  close(Source)
end;

{ Write index and update Reserved. }
procedure WriteIndex(var Position: LongInt; Index: MsgIndexRec; IndexFile: EditorPath);
var
  F: File of MsgIndexRec;  { File opened using IndexFile }
  Error: Byte;  { Error from ResetFile }
  Reserved: Integer;  { Reserved storage }
begin
  Reserved := 0;
  Assign(F, IndexFile);
  if not exist(IndexFile) then begin
    Rewrite(F);
    close(F)
  end;
  Error := ResetFile(File(F), SizeOf(MsgIndexRec), 2);
  if Error <> 0 then repeat
    close(F);
    TimeSlice;
    Delay(100);
    Error := ResetFile(File(F), SizeOf(MsgIndexRec), 2)
  until hungupon or (Error in [0, 2]);
  case Error of
    0: begin
      if Position = -1 then Position := FileSize(F);
      Seek(F, Position);
      Write(F, Index)
    end;
    5: WriteLn('File Busy: ', IndexFile);
    2: begin
      close(F);
      Rewrite(F)
    end
    else WriteLn('Error #', Error, ' opening ', IndexFile, '.  Please report to author.')
  end;
  close(F)
end;

{ Read index and update Error. }
function ReadIndex(Position: LongInt; var Index: MsgIndexRec; IndexFile: EditorPath): Integer;
var
  F: File of MsgIndexRec;  { File opened using IndexFile }
  Entry: MsgIndexRec;  { Data read from F }
  Error: Byte;  { Error from ResetFile }
  Count: LongInt;  { Count from FileSize }
begin
  if not exist(IndexFile) then ReadIndex := -2
  else begin
    Assign(F, IndexFile);
    Error := ResetFile(File(F), SizeOf(MsgIndexRec), 2);
    if Error = 5 then repeat
      close(F);
      TimeSlice;
      Delay(100);
      Error := ResetFile(File(F), SizeOf(MsgIndexRec), 2)
    until hungupon or (Error in [0, 2]);
    if Error <> 0 then ReadIndex := -2
    else begin
      Count := FileSize(F);
      if (Position < Count) and (Position >= 0) then begin
        Seek(F, Position);
        Read(F, Entry);
        if not Entry.Deleted then begin
          ReadIndex := 0;
          Index := Entry
        end else begin
          ReadIndex := -1;
          Index := Entry
        end
      end else ReadIndex := -2
    end;
    close(F)
  end
end;

{ Read message buffer and update Error. }
procedure ReadMsgBuffer(Offset, Bytes: LongInt; var Buffer: MessageBytePtr; Path: EditorPath);
var
  F: File;  { File opened using Path }
  Header: MsgDataHeader;  { Data read from F }
  Error: Byte;  { Error from ResetFile }
begin
  Assign(F, Path);
  Error := ResetFile(F, 1, 2);
  if Error = 5 then repeat
    close(F);
    TimeSlice;
    Delay(100);
    Error := ResetFile(F, 1, 2)
  until hungupon or (Error in [0, 2]);
  if Error = 0 then begin
    Seek(F, Offset);
    BlockRead(F, Header, 9);
    BlockRead(F, Buffer^, Bytes)
  end else WriteLn('File Busy: ', Path);
  close(F)
end;

{ Load message and update Position. }
procedure LoadMsg(Offset, Size: LongInt; DataFile: EditorPath; var M: MessageBuffer; Load: Boolean);
var
  Position, SplitAt, Column, Width: Word;  { Position, split at, column and width for LoadMsg }
  Cursor: MessageBytePtr;  { Cursor for LoadMsg }
  Line: LongString;  { Line for LoadMsg }
  Buffer: MessageBytePtr;  { Buffer for LoadMsg }
  Wrapped: Boolean;  { Wrapped flag for LoadMsg }
begin
  GetMem(Buffer, Size + 1000);
  Position := 1;
  FillChar(M, SizeOf(M), 0);
  M.NumLines := 0;
  Column := 1;
  Line := '';
  ReadMsgBuffer(Offset, Size, Buffer, DataFile);
  Cursor := Buffer;
  Width := 79 - Length(QuoteFormats[Byte(Load)].Prefix);
  Wrapped := False;
  repeat
    if Cursor^ = #13 then begin
      if not Wrapped or (Column >= 30) then begin
        Wrapped := False;
        if Line[1] <> #1 then begin
          Inc(M.NumLines);
          M.Text[M.NumLines] := Line
        end;
        Line := '';
        Column := 1
      end else Line := Line + ' ';
      Wrapped := False
    end;
    if Column > Width then
      if Line[1] = #1 then Line := #1
      else case Line[1] of
        #27, '|': ;
        else begin
          SplitAt := Column;
          while not (Line[SplitAt] in [' ', '-', '.']) and (Width - 20 < SplitAt) do
            Dec(SplitAt);
          Inc(M.NumLines);
          M.Text[M.NumLines] := Copy(Line, 1, SplitAt);
          Line := Copy(Line, SplitAt + 1, Column + 1 - SplitAt);
          Column := Length(Line);
          Wrapped := True
        end
      end;
    if (Cursor^ <> #13) and (Cursor^ <> #10) then begin
      Line := Line + Cursor^;
      Inc(Column)
    end;
    Inc(MessageByteAddress(Cursor).Offset);
    Inc(Position)
  until (Position > Size) or hungupon or (M.NumLines >= 99);
  if Line <> '' then begin
    Inc(M.NumLines);
    M.Text[M.NumLines] := Line
  end;
  FreeMem(Buffer, Size + 1000)
end;

{ Handle GarbleChar using Random and UpCase. }
procedure GarbleChar(var Ch: Char);
begin
  if (Ch >= '2') or (Ch <= '{') then
    case Random(6) of
      0..2: ;
      3: Ch := UpCase(Ch);
      4: Ch := lowcasechar(Ch);
      5: case Ch of
        'a': case Random(8) of
          0: Ch := #166;
          1: Ch := #131;
          2: Ch := #132;
          3: Ch := #133;
          4: Ch := #160;
          5: Ch := #134;
          6: Ch := #145;
          7: Ch := #224;
        end;
        'A': case Random(3) of
          0: Ch := #142;
          1: Ch := #143;
          2: Ch := #146;
        end;
        'B': Ch := #225;
        'o': case Random(11) of
          0: Ch := #236;
          1: Ch := #248;
          2: Ch := #167;
          3: Ch := #147;
          4: Ch := #148;
          5: Ch := #149;
          6: Ch := #162;
          7: Ch := #153;
          8..10: Ch := #48;
        end;
        'O': Ch := #48;
        's': Ch := #122;
        'S': Ch := #90;
        'd', 'D': Ch := #235;
        '0': case Random(3) of
          0: Ch := #79;
          1: Ch := #233;
          2: Ch := #237;
        end;
        'u', 'U': case Random(6) of
          0: Ch := #230;
          1: Ch := #150;
          2: Ch := #129;
          3: Ch := #151;
          4: Ch := #163;
          5: Ch := #154;
        end;
        'e': case Random(4) of
          0: Ch := #136;
          1: Ch := #137;
          2: Ch := #138;
          3: Ch := #130;
        end;
        'E': case Random(3) of
          0: Ch := #238;
          1: Ch := #144;
          2: Ch := #228;
        end;
        'N': Ch := #165;
        'n': case Random(2) of
          0: Ch := #164;
          1: Ch := #252;
        end;
        'C': case Random(2) of
          0: Ch := #75;
          1: Ch := #128;
        end;
        'c': case Random(3) of
          0: Ch := #107;
          1: Ch := #135;
          2: Ch := #155;
        end;
        'i', 'I': case Random(5) of
          0: Ch := #49;
          1: Ch := #141;
          2: Ch := #140;
          3: Ch := #139;
          4: Ch := #161;
        end;
        '2': Ch := #253;
        'L', '$': Ch := #156;
        'M': Ch := #234;
        'g': Ch := #231;
        'y', 'Y': case Random(2) of
          0: Ch := #152;
          1: Ch := #157;
        end;
        'f', 'F': Ch := #159;
        '?': Ch := #168;
        '!': Ch := #173;
        '.': case Random(2) of
          0: Ch := #249;
          1: Ch := #250;
        end;
        'G': Ch := #226;
      end
    end
end;

{ Show message text and update Suppress. }
procedure ShowMsgText(Index: MsgIndexRec; Path: EditorPath; ShowControlLines: Boolean);
var
  I, DivideAt, ReadCount: Word;  { I, divide at and read count for ShowMsgText }
  Buffer: array[1..1024] of Char;  { Data read from F }
  Remaining, ReadSize: LongInt;  { Remaining and read size for ShowMsgText }
  F: File;  { File opened using Path }
  Header: MsgDataHeader;  { Data read from F }
  Error: Byte;  { Error from ResetFile }
  Distort: Boolean;  { Distort flag for ShowMsgText }
  Ch: Char;
  Suppress, FirstChar: Boolean;  { Suppress and first character flag for ShowMsgText }
begin
  Suppress := False;
  FirstChar := True;
  Distort := LineNoise;
  I := 0;
  DivideAt := 0;
  if Index.Size > 0 then begin
    Assign(F, Path);
    Error := ResetFile(F, 1, 2);
    if Error = 5 then repeat
      close(F);
      TimeSlice;
      Delay(100);
      Error := ResetFile(F, 1, 2)
    until hungupon or (Error in [0, 2]);
    if Error = 0 then begin
      if Index.Offset + 9 > FileSize(F) then begin
        WriteLn('Error Reading Message');
        close(F);
        Exit
      end;
      Seek(F, Index.Offset);
      BlockRead(F, Header, 9);
      Remaining := Header.Size;
      if Index.Offset + Remaining > FileSize(F) then begin
        WriteLn('Error Reading Message: Overflow');
        close(F);
        Exit
      end;
      if Remaining < 0 then begin
        WriteLn('Error Reading Message: Size ', Remaining);
        close(F);
        Exit
      end;
      repeat
        if Remaining > SizeOf(Buffer) then begin
          ReadSize := SizeOf(Buffer);
          Remaining := Remaining - SizeOf(Buffer)
        end else begin
          ReadSize := Remaining;
          Remaining := 0
        end;
        BlockRead(F, Buffer, ReadSize, ReadCount);
        for I := 1 to ReadCount do begin
          if FirstChar and (Buffer[I] = #1) then begin
            Suppress := True;
            if ShowControlLines then Suppress := False;
            FirstChar := False
          end;
          if Buffer[I] = #13 then begin
            if not Suppress then WriteLn else Suppress := False;
            FirstChar := True
          end else if not Suppress then
            if Distort then begin
              Ch := Buffer[I];
              GarbleChar(Ch);
              Write(Ch)
            end else Write(Buffer[I])
        end
      until (Remaining = 0) or UserBreak or hungupon or (IOResult <> 0)
    end else WriteLn('File Busy: ', Path);
    close(F)
  end
end;

{ Show description and update LineNumber. }
procedure ShowDesc(Size, Offset: LongInt; Path: EditorPath; Indent, FirstLine: Byte; var Lines: Byte);
var
  I, Reserved: Word;  { I and reserved for ShowDesc }
  ReadCount: Word;  { Read count for ShowDesc }
  Buffer: array[1..1024] of Char;  { Data read from F }
  F: File;  { File opened using Path }
  Header: MsgDataHeader;  { Data read from F }
  Error: Byte;  { Error from ResetFile }
  Remaining, ReadSize: LongInt;  { Remaining and read size for ShowDesc }
  OutputEnabled: Boolean;  { Output enabled flag for ShowDesc }
  LineNumber: Byte;  { Line number for ShowDesc }
begin
  LineNumber := 0;
  OutputEnabled := FirstLine = 0;
  I := 0;
  Reserved := 0;

  if Size > 0 then begin
    Assign(F, Path);
    Error := ResetFile(F, 1, 2);
    if Error = 5 then repeat
      close(F);
      TimeSlice;
      Delay(100);
      Error := ResetFile(F, 1, 2)
    until hungupon or (Error in [0, 2]);
    if Error = 0 then begin
      if Offset + 9 > FileSize(F) then begin
        Write('> Invalid Description < Of');
        close(F);
        Lines := 1;
        Exit
      end;
      Seek(F, Offset);
      BlockRead(F, Header, 9);
      Remaining := Header.Size;
      if (Offset + Remaining > FileSize(F)) or (Remaining < 0) then begin
        Write('> Invalid Description < OfS');
        close(F);
        Lines := 1;
        Exit
      end;
      repeat
        if Remaining > SizeOf(Buffer) then begin
          ReadSize := SizeOf(Buffer);
          Remaining := Remaining - SizeOf(Buffer)
        end else begin
          ReadSize := Remaining;
          Remaining := 0
        end;
        BlockRead(F, Buffer, ReadSize, ReadCount);
        for I := 1 to ReadCount do begin
          if Buffer[I] = #13 then begin
            Inc(LineNumber);
            if LineNumber >= FirstLine then OutputEnabled := True;
            if OutputEnabled then begin
              WriteLn;
              sendrepeat(' ', Indent)
            end
          end else if OutputEnabled then Write(Buffer[I])
        end
      until Remaining = 0
    end else WriteLn('File Busy: ', Path);
    close(F)
  end;
  Lines := LineNumber + 1
end;

{ Retrieve description line and update LineNumber. }
function GetDescLine(Size, Offset: LongInt; Path: EditorPath; RequestedLine: Byte): String;
var
  I, Reserved: Word;  { I and reserved for GetDescLine }
  ReadCount: Word;  { Read count for GetDescLine }
  Buffer: array[1..1024] of Char;  { Data read from F }
  F: File;  { File opened using Path }
  Header: MsgDataHeader;  { Data read from F }
  Error: Byte;  { Error from ResetFile }
  Remaining, ReadSize: LongInt;  { Remaining and read size for GetDescLine }
  ReservedFlag: Boolean;  { Reserved storage }
  LineNumber: Byte;  { Line number for GetDescLine }
  Line: String;  { Line for GetDescLine }
begin
  LineNumber := 1;
  I := 0;
  Reserved := 0;
  Line := '';

  if Size > 0 then begin
    Assign(F, Path);
    Error := ResetFile(F, 1, 2);
    if Error = 5 then repeat
      close(F);
      TimeSlice;
      Delay(100);
      Error := ResetFile(F, 1, 2)
    until hungupon or (Error in [0, 2]);
    if Error = 0 then begin
      if Offset + 9 > FileSize(F) then begin
        Write('> Invalid Description < Of');
        close(F);
        Exit
      end;
      Seek(F, Offset);
      BlockRead(F, Header, 9);
      Remaining := Header.Size;
      if (Offset + Remaining > FileSize(F)) or (Remaining < 0) then begin
        Write('> Invalid Description < OfS');
        close(F);
        Exit
      end;
      repeat
        if Remaining > SizeOf(Buffer) then begin
          ReadSize := SizeOf(Buffer);
          Remaining := Remaining - SizeOf(Buffer)
        end else begin
          ReadSize := Remaining;
          Remaining := 0
        end;
        BlockRead(F, Buffer, ReadSize, ReadCount);
        for I := 1 to ReadCount do begin
          Line := Line + Buffer[I];
          if (Buffer[I] = #13) or ((Remaining = 0) and (I = ReadCount)) then begin
            Inc(LineNumber);
            if LineNumber > RequestedLine then begin
              GetDescLine := Line;
              close(F);
              Exit
            end;
            Line := ''
          end
        end
      until Remaining = 0
    end else WriteLn('File Busy: ', Path);
    close(F)
  end;
  GetDescLine := 'Unknown'
end;

{ Copy message data and update Entry.Size. }
procedure CopyMsgData(Bytes: LongInt; var Offset: LongInt; SourcePath, DestPath: EditorPath);
var
  Buffer: MessageBytePtr;  { Buffer for CopyMsgData }
  Entry: MsgIndexRec;  { Working MsgIndexRec record }
  Position: LongInt;  { Position for CopyMsgData }
begin
  GetMem(Buffer, Bytes);
  ReadMsgBuffer(Offset, Bytes, Buffer, SourcePath);
  Entry.Size := Bytes;
  SaveMsgBuffer(Entry, Position, Buffer, DestPath);
  Offset := Entry.Offset;
  FreeMem(Buffer, Bytes)
end;

{ Strip kludges and update Lines. }
procedure StripKludges(Path: String);
var
  Source, Dest: Text;  { Text stream for StripKludges }
  Line: String;  { Line for StripKludges }
  Lines: Integer;  { Lines for StripKludges }
  Directory, Stem, Ext: String;  { Directory, stem and extension for StripKludges }
begin
  FSplit(Path, Directory, Stem, Ext);
  killfile(Directory + Stem + '.tm$');
  Assign(Source, Path);
  Rename(Source, Directory + Stem + '.tm$');
  Assign(Source, Directory + Stem + '.tm$');
  Reset(Source);
  if IOResult <> 0 then begin
    TextClose(Source);
    close(Source)
  end else begin
    Assign(Dest, Path);
    Rewrite(Dest);
    if IOResult <> 0 then begin
      TextClose(Source);
      TextClose(Dest);
      close(Source);
      close(Dest);
      killfile(Directory + Stem + '.tm$')
    end else begin
      Lines := 0;
      repeat
        ReadLn(Source, Line);
        if Line[1] <> #1 then WriteLn(Dest, Line);
        Inc(Lines)
      until Eof(Source);
      TextClose(Dest);
      TextClose(Source);
      close(Dest);
      close(Source);
      killfile(Directory + Stem + '.tm$')
    end
  end
end;

{ Export text and update Error. }
procedure ExportText(Bytes, Offset: LongInt; DataPath, TextPath: EditorPath; StripControlLines: Boolean);
var
  Reserved: LongInt;  { Reserved storage }
  Count: Word;  { Count for ExportText }
  Remaining: LongInt;  { Remaining for ExportText }
  Error: Word;  { Error from ResetFile }
  Dest, Source: File;  { Binary file handle for ExportText }
  ReservedWord: Word;  { Reserved storage }
  Buffer: array[1..4096] of Byte;  { Data read from Source }
begin
  if Bytes <> 0 then begin
    Assign(Dest, TextPath);
    Rewrite(Dest, 1);
    Assign(Source, DataPath);
    Error := ResetFile(Source, 1, 2);
    Seek(Source, Offset + 9);
    Remaining := Bytes;
    repeat
      BlockRead(Source, Buffer, SizeOf(Buffer), Count);
      if Count > Remaining then begin
        BlockWrite(Dest, Buffer, Remaining);
        Remaining := 0
      end else begin
        BlockWrite(Dest, Buffer, Count);
        Remaining := Remaining - Count
      end
    until (Count = 0) or (Remaining <= 0) or hungupon;
    close(Dest);
    close(Source);
    if StripControlLines then StripKludges(TextPath)
  end
end;

{ Return Bytes. }
function MsgBytes(M: MessageBuffer): LongInt;
var
  I: Byte;
  Bytes: LongInt;  { Bytes for MsgBytes }
begin
  Bytes := 0;
  for I := 1 to Byte(M.NumLines) do Bytes := Bytes + Length(M.Text[I]) + 1;
  MsgBytes := Bytes
end;

{ Update Cursor and Line during MsgToBuffer. }
procedure MsgToBuffer(var Bytes: LongInt; M: MessageBuffer; var Buffer: MessageBytePtr);
var
  I, J: Word;
  Cursor: MessageBytePtr;  { Cursor for MsgToBuffer }
  Line: LongString;  { Line for MsgToBuffer }
begin
  Cursor := Buffer;
  for I := 1 to Word(M.NumLines) do begin
    Line := M.Text[I];
    for J := 1 to Length(Line) do begin
      Cursor^ := Line[J];
      Inc(MessageByteAddress(Cursor).Offset)
    end;
    Cursor^ := #13;
    Inc(MessageByteAddress(Cursor).Offset)
  end
end;

{ Return Base.CurMsgRefID. }
function NextMsgId(var Base: MsgBaseRec; Path: EditorPath): LongInt;
var
  F: File of MsgBaseRec;  { File opened using Path }
  Error: Byte;  { Error from ResetFile }
begin
  Assign(F, Path);
  Error := ResetFile(File(F), SizeOf(MsgBaseRec), 18);
  if Error <> 0 then NextMsgId := 0
  else begin
    Inc(Base.CurMsgRefID);
    NextMsgId := Base.CurMsgRefID;
    Seek(F, 0);
    Write(F, Base)
  end;
  close(F)
end;

{ Find ref ID and update Highest. }
function FindRefId(RefId, Start: LongInt; Path: EditorPath): LongInt;
var
  F: File of MsgIndexRec;  { File opened using Path }
  Entry: MsgIndexRec;  { Data read from F }
  Found: Boolean;  { Indicates a matching entry }
  Error: Byte;  { Error from ResetFile }
  Position, Count, Highest: LongInt;  { Position, count and highest for FindRefId }
begin
  Highest := 0;
  Assign(F, Path);
  Error := ResetFile(File(F), SizeOf(MsgIndexRec), 2);
  if Error = 5 then repeat
    close(F);
    TimeSlice;
    Delay(100);
    Error := ResetFile(File(F), SizeOf(MsgIndexRec), 2)
  until hungupon or (Error in [0, 2]);
  if Error <> 0 then begin
    FindRefId := -1;
    Exit
  end else begin
    {$I+}
    Count := FileSize(F);
    {$I-}
    Position := Start;
    Found := False;
    if (Position < 0) or (Position >= Count) then begin
      FindRefId := -1;
      close(F);
      Exit
    end;
    while (Position < Count) and not Found do begin
      {$I+}
      Seek(F, Position);
      Read(F, Entry);
      {$I-}
      if not Entry.Deleted and (Entry.MsgRefId > Highest) then Highest := Entry.MsgRefId;
      if (RefId = 0) and not Entry.Deleted then Found := True
      else if (Entry.MsgRefId = RefId) and not Entry.Deleted then Found := True
      else Inc(Position)
    end
  end;
  close(F);
  if Found then FindRefId := Position
  else if RefId > Highest then FindRefId := -2
  else FindRefId := -3
end;

{ Read base and update Error. }
function ReadBase(var Base: MsgBaseRec; Path: EditorPath): Boolean;
var
  F: File of MsgBaseRec;  { File opened using Path }
  Error: Word;  { Error from ResetFile }
  Directory, Stem, Ext: String;  { Directory, stem and extension for ReadBase }
begin
  if not exist(Path) then ReadBase := False
  else begin
    Assign(F, Path);
    Error := ResetFile(File(F), SizeOf(MsgBaseRec), 2);
    if Error = 5 then repeat
      close(F);
      TimeSlice;
      Delay(100);
      Error := ResetFile(File(F), SizeOf(MsgBaseRec), 2)
    until hungupon or (Lo(Error) in [0, 2]);
    if Error <> 0 then ReadBase := False
    else begin
      Seek(F, 0);
      Read(F, Base);
      CurAreaName := Base.Name;
      ReadBase := True;
      FSplit(Base.DataPath, Directory, Stem, Ext);
      Base.IndexPath := Directory + Stem + '.IDX';
      Base.DataPath := Directory + Stem + '.DAT';
      Base.QscanPath := Directory + Stem + '.QSN'
    end;
    close(F)
  end
end;

{ Write base and update Error. }
function WriteBase(var Base: MsgBaseRec; Path: EditorPath): Boolean;
var
  F: File of MsgBaseRec;  { File opened using Path }
  Error: Byte;  { Error from ResetFile }
begin
  Assign(F, Path);
  Error := ResetFile(File(F), SizeOf(MsgBaseRec), 18);
  if Error = 5 then repeat
    close(F);
    TimeSlice;
    Delay(100);
    Error := ResetFile(File(F), SizeOf(MsgBaseRec), 18)
  until hungupon or (Error in [0, 2]);
  if Error <> 0 then begin
    if Error = 2 then begin
      Rewrite(F);
      Write(F, Base);
      WriteBase := True
    end else WriteBase := False
  end else begin
    Seek(F, 0);
    Write(F, Base);
    WriteBase := True
  end;
  close(F)
end;

{ Read conference item and update Error. }
function ReadConfItem(var Entry: ConferenceRec; Index: Integer; Path: EditorPath): Integer;
var
  F: File of ConferenceRec;  { File opened using Path }
  Error: Byte;  { Error from ResetFile }
begin
  if not exist(Path) then ReadConfItem := -2
  else begin
    Assign(F, Path);
    Error := ResetFile(File(F), SizeOf(ConferenceRec), 2);
    if Error = 5 then repeat
      close(F);
      TimeSlice;
      Delay(100);
      Error := ResetFile(File(F), SizeOf(ConferenceRec), 2)
    until hungupon or (Error in [0, 2]);
    if Error <> 0 then begin
      case Error of
        5: ReadConfItem := -1
        else ReadConfItem := -2
      end
    end else begin
      Seek(F, Index);
      Read(F, Entry);
      ReadConfItem := 0
    end;
    close(F)
  end
end;

{ Write conference item and update Error. }
function WriteConfItem(var Entry: ConferenceRec; Index: Integer; Path: EditorPath): Integer;
var
  F: File of ConferenceRec;  { File opened using Path }
  Error: Byte;  { Error from ResetFile }
begin
  Assign(F, Path);
  Error := ResetFile(File(F), SizeOf(ConferenceRec), 18);
  if Error = 5 then repeat
    close(F);
    TimeSlice;
    Delay(100);
    Error := ResetFile(File(F), SizeOf(ConferenceRec), 18)
  until hungupon or (Error in [0, 2]);
  if Error <> 0 then begin
    case Error of
      2: begin
        Rewrite(F);
        Entry.Index := 0;
        Write(F, Entry);
        WriteConfItem := 0
      end;
      5: WriteConfItem := -1
      else WriteConfItem := -2
    end
  end else begin
    if Index = -1 then Index := FileSize(F);
    Seek(F, Index);
    Entry.Index := Index;
    Write(F, Entry);
    WriteConfItem := 0
  end;
  close(F)
end;

{ Update Scan.LastScan and Scan.UserID during NewScanRec. }
function NewScanRec(var Scan: QscanSlots; var RecNo: LongInt; Path: EditorPath): LongInt;
var
  F: File of QscanSlots;  { File opened using Path }
  Reserved: QscanSlots;  { Reserved storage }
  I, Position: LongInt;  { I and position for NewScanRec }
  Error: Word;  { Error from ResetFile }
begin
  FillChar(Scan, SizeOf(Scan), 0);
  Scan.LastScan := now;
  Scan.UserID := CurrentUser.UserID;
  for I := 0 to 9 do Scan.ScanMe[I] := 2;
  Assign(F, Path);
  Error := ResetFile(File(F), SizeOf(QscanSlots), 18);
  case Error of
    0: begin
      Position := FileSize(F);
      Seek(F, Position);
      Write(F, Scan);
      NewScanRec := 0;
      RecNo := Position
    end;
    5: NewScanRec := -1
    else begin
      Error := ResetFile(File(F), SizeOf(QscanSlots), 18);
      Rewrite(F);
      close(F);
      Error := ResetFile(File(F), SizeOf(QscanSlots), 18);
      Position := FileSize(F);
      Seek(F, Position);
      Write(F, Scan);
      NewScanRec := 0;
      RecNo := Position
    end
  end;
  close(F)
end;

{ Find scan record and update Error. }
function FindScanRec(var Scan: QscanSlots; var RecNo: LongInt; Path: EditorPath): LongInt;
var
  F: File of QscanSlots;  { File opened using Path }
  Entry: QscanSlots;  { Data read from F }
  Position, Count: LongInt;  { Position and count for FindScanRec }
  Reserved: LongInt;  { Reserved storage }
  Error: Word;  { Error from ResetFile }
  Found: Boolean;  { Indicates a matching entry }
begin
  if not exist(Path) then begin
    FindScanRec := -1;
    Assign(F, Path);
    Error := ResetFile(File(F), SizeOf(QscanSlots), 18);
    Rewrite(F);
    close(F)
  end else begin
    Assign(F, Path);
    Error := ResetFile(File(F), SizeOf(QscanSlots), 2);
    if Error <> 0 then begin
      if Error <> 5 then FindScanRec := -1
      else FindScanRec := -2
    end else begin
      Count := FileSize(F);
      Found := False;
      Position := 0;
      while (Position < Count) and not Found do begin
        Seek(F, Position);
        Read(F, Entry);
        if Entry.UserID = Scan.UserID then begin
          Found := True;
          Scan := Entry
        end else Inc(Position)
      end;
      if Found then begin
        FindScanRec := Scan.LastRead[CurrentUser.Dummy2];
        RecNo := Position
      end else FindScanRec := -1
    end;
    close(F)
  end
end;

{ Set last read and update Error. }
procedure SetLastRead(Position, LastRead, RecNo: LongInt; Path: EditorPath);
var
  F: File of QscanSlots;  { File opened using Path }
  Scan: QscanSlots;  { Data read from F }
  Error: Word;  { Error from ResetFile }
begin
  Assign(F, Path);
  Error := ResetFile(File(F), SizeOf(QscanSlots), 34);
  if Error = 0 then begin
    Seek(F, RecNo);
    if IOResult = 0 then begin
      Read(F, Scan);
      if Scan.LastRead[CurrentUser.Dummy2] < LastRead then begin
        Scan.LastRead[CurrentUser.Dummy2] := LastRead;
        Seek(F, RecNo);
        Write(F, Scan)
      end
    end
  end;
  close(F)
end;

{ Write scan record and update Error. }
procedure WriteScanRec(Scan: QscanSlots; RecNo: LongInt; Path: EditorPath);
var
  F: File of QscanSlots;  { File opened using Path }
  Reserved: QscanSlots;  { Reserved storage }
  Error: Word;  { Error from ResetFile }
begin
  Assign(F, Path);
  Error := ResetFile(File(F), SizeOf(QscanSlots), 34);
  if Error = 0 then begin
    Seek(F, RecNo);
    Write(F, Scan)
  end;
  close(F)
end;

{ Update Needle and Bytes during FindInText. }
function FindInText(Path, Needle: String; Offset, Bytes: LongInt): Boolean;
var
  Buffer, Cursor: MessageBytePtr;  { Buffer and cursor for FindInText }
  Position: LongInt;  { Position for FindInText }
  Line, ShortText: String;  { Line and short text for FindInText }
  Found: Boolean;  { Indicates a matching entry }
begin
  Found := False;
  FindInText := False;
  Needle := UpString(Needle);
  if Bytes < 1 then Exit;
  if Bytes > 2048 then Bytes := 2048;
  GetMem(Buffer, Bytes);
  ReadMsgBuffer(Offset, Bytes, Buffer, Path);
  if Bytes < 255 then begin
    Move(Buffer^, Line, Bytes);
    ShortText := '-';
    ShortText[1] := Line[0];
    Line[0] := Chr(Bytes);
    ShortText := ShortText + Copy(Line, 1, Bytes - 1);
    FindInText := Pos(Needle, UpString(ShortText)) > 0;
    FreeMem(Buffer, Bytes);
    Exit
  end;
  Cursor := Buffer;
  Position := 1;
  Line := '';
  repeat
    if Cursor^ = #13 then begin
      if Pos(Needle, UpString(Line)) > 0 then Found := True;
      Line := ''
    end;
    if (Cursor^ <> #13) and (Cursor^ <> #10) then Line := Line + Cursor^;
    Inc(MessageByteAddress(Cursor).Offset);
    Inc(Position)
  until (Position > Bytes) or hungupon or Found;
  if Pos(Needle, UpString(Line)) > 0 then Found := True;
  FreeMem(Buffer, Bytes);
  FindInText := Found
end;

begin
end.
