{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit ANSIEDIT;

interface

uses EditTyp;

function ansireedit(var M: MessageBuffer; Offset, Size: LongInt;
  Title, Addressee: String; Width: Byte): Boolean;

implementation

uses Crt, MODEM, GENSUBS, TERMIO, LANGTEXT, VARS, SUBS1, MAINCORE, MSGBASE, WINDOWS;

function ansireedit(var M: MessageBuffer; Offset, Size: LongInt;
  Title, Addressee: String; Width: Byte): Boolean;
type
  LinePtr = ^LongString;
var
  TopLine, CurLine, CX, CY, ScreenSize, Lines, RightMargin,
    SavedX, SavedY, TopScreen, EditorStatus: Integer;
  InsertMode, Done, AnsiMode: Boolean;
  LineNo: Integer;
  SavedEditorFlag: Boolean;

function CurX: Integer;
begin
  CurX := WhereX
end;

function CurY: Integer;
begin
  CurY := WhereY - TopScreen + 1
end;

procedure writevt52(S: LongString);
var
  I: Integer;
begin
  if not Carrier then Exit;
  for I := 1 to Length(S) do SendChar(S[I])
end;

procedure MoveTo(X, Y: Integer);
begin
  Y := Y + TopScreen - 1;
  ansigotoxy(X, Y)
end;

procedure savecsr;
begin
  if AnsiMode then Write(DirectOut, #27'[s')
  else begin
    SavedX := CurX;
    SavedY := CurY
  end
end;

procedure restorecsr;
begin
  if AnsiMode then Write(DirectOut, #27'[u')
  else MoveTo(SavedX, SavedY)
end;

procedure cmove(Code: Char; Count, DX, DY: Integer);
var
  I: Integer;
begin
  if Count < 1 then Exit;
  if AnsiMode then begin
    Write(DirectOut, #27'[');
    if Count <> 1 then Write(DirectOut, StrInt(Count));
    Write(DirectOut, Code)
  end else
    for I := 1 to Count do begin
      writevt52(#27 + Code);
      GotoXY(WhereX + DX, WhereY + DY)
    end
end;

procedure cup(N: Integer);
begin
  cmove('A', N, 36, -2)
end;

procedure cdn(N: Integer);
begin
  cmove('B', N, 0, 1)
end;

procedure clf(N: Integer);
var
  ReservedCount: Integer;
begin
  cmove('D', N, -1, 0)
end;

procedure crg(N: Integer);
begin
  cmove('C', N, 1, 0)
end;

procedure checkspaces;
var
  Line: LinePtr;
begin
  Line := Addr(M.Text[CurLine]);
  while Line^[Length(Line^)] = ' ' do Line^[0] := Pred(Line^[0])
end;

procedure checkcx;
var
  Limit: Integer;
begin
  Limit := Length(M.Text[CurLine]) + 1;
  if CX > Limit then CX := Limit
end;

procedure computecy;
begin
  CY := CurLine - TopLine + 1
end;

procedure updatecpos;
begin
  computecy;
  MoveTo(CX, CY)
end;

procedure insertabove;
var
  I: Integer;
begin
  if M.NumLines = MaxMessageSize then Exit;
  for I := M.NumLines downto CurLine do M.Text[I + 1] := M.Text[I];
  M.Text[CurLine] := '';
  M.NumLines := M.NumLines + 1
end;

procedure deletethis;
var
  I: Integer;
begin
  if M.NumLines = 1 then begin
    M.Text[1] := '';
    Exit
  end;
  for I := CurLine + 1 to M.NumLines do M.Text[I - 1] := M.Text[I];
  M.Text[M.NumLines] := '';
  Dec(M.NumLines);
  checkcx
end;

procedure DrawEditorTitle;
var
  Reserved: array[1..260] of Byte;
begin
  MoveTo(1, -2);
  Write(Txt($523))
end;

procedure fullrefresh;
var
  I, LineNo: Integer;
begin
  ansicls;
  if TopLine < 1 then TopLine := 1;
  computecy;
  DrawEditorTitle;
  MoveTo(1, 1);
  for I := 1 to Lines do begin
    LineNo := I + TopLine - 1;
    if LineNo <= M.NumLines then begin
      Write(M.Text[LineNo]);
      if I <> Lines then WriteLn
    end
  end;
  updatecpos
end;

procedure repos(ForceRefresh: Boolean);
var
  OldCurrent, OldTop: Integer;
begin
  checkspaces;
  OldCurrent := CurLine;
  OldTop := TopLine;
  if CurLine < 1 then CurLine := 1;
  if CurLine > M.NumLines then CurLine := M.NumLines;
  if TopLine > CurLine then TopLine := CurLine;
  if TopLine + Lines < CurLine then TopLine := CurLine - Lines;
  if TopLine < 1 then TopLine := 1;
  checkcx;
  computecy;
  if (OldCurrent = CurLine) and (OldTop = TopLine) and not ForceRefresh then
    updatecpos
  else fullrefresh
end;

procedure partrefresh;
var
  I, LineNo: Integer;
begin
  if TopLine < 1 then repos(True)
  else begin
    MoveTo(1, CY);
    for I := CY to Lines - 3 do begin
      LineNo := I + TopLine - 1;
      if LineNo <= M.NumLines then Write(M.Text[LineNo]);
      ansiclreol;
      if I <> Lines then WriteLn
    end;
    updatecpos
  end
end;

procedure PageUp;
begin
  checkspaces;
  if CurLine = 1 then Exit;
  CurLine := CurLine - Lines + 4;
  TopLine := TopLine - Lines + 4;
  repos(True)
end;

procedure pagedn;
begin
  checkspaces;
  if CurLine = M.NumLines then Exit;
  CurLine := CurLine + Lines - 4;
  TopLine := TopLine + Lines - 4;
  repos(True)
end;

procedure toggleins;
begin
  InsertMode := not InsertMode
end;

procedure scrolldown;
begin
  TopLine := CurLine - Lines + 2;
  repos(True)
end;

procedure ScrollUp;
begin
  if TopLine < 1 then begin
    Inc(TopLine);
    MoveTo(1, Lines);
    computecy;
    WriteLn
  end else begin
    TopLine := CurLine - 10;
    fullrefresh
  end
end;

procedure updatetoeol;
var
  Reserved: Word;
begin
  savecsr;
  Write(Copy(M.Text[CurLine], CX, 255));
  ansiclreol;
  restorecsr
end;

procedure DownLine;
var
  PastEnd: Boolean;
  LastColumn: Integer;
begin
  checkspaces;
  if CurLine = MaxMessageSize then Exit;
  Inc(CurLine);
  if CurLine > M.NumLines then M.NumLines := CurLine;
  LastColumn := Length(M.Text[CurLine]);
  PastEnd := CX > LastColumn;
  if PastEnd then CX := LastColumn + 1;
  Inc(CY);
  if CY <= Lines then begin
    if PastEnd then updatecpos else cdn(1)
  end else ScrollUp
end;

procedure beginline;
begin
  if CX = 1 then Exit;
  CX := 1;
  updatecpos
end;

{0988}
procedure LoadText;
var
  FileName: String;
  SourceFile: Text;
  Reserved: Word;
begin
  Exit;
  Write(Txt($517));
  ReadLn(FileName);
  Assign(SourceFile, FileName);
  Reset(SourceFile);
  {$I+}
  if IOResult <> 0 then begin
    Write(Txt($518));
    Exit
  end;
  if M.NumLines < MaxMessageSize then
    repeat
      Inc(M.NumLines);
      ReadLn(SourceFile, M.Text[M.NumLines])
    until Eof(SourceFile) or (M.NumLines = MaxMessageSize);
  close(SourceFile);
  MoveTo(1, 20)
end;
{$I-}

{$I+}
procedure QuoteMessage(Mode: Byte); forward;

{0E0F}
procedure LetterKey(Key: Char);
var
  Line: LinePtr;
  Wrapped: LongString;
  I, OldX, ClearLine: Integer;
  Ch, Command: Char;
  Inserted, NeedsScroll, CommandDone, Confirmed: Boolean;

{0A97}
procedure scrollwwrap;
begin
  if TopLine > 0 then begin
    ScrollUp;
    Exit
  end;
  Dec(CY);
  MoveTo(PipeLength(M.Text[CurLine - 1]) + 1, CY);
  ansiclreol;
  WriteLn;
  Write(M.Text[CurLine]);
  Dec(TopLine);
  CX := CurX;
  partrefresh
end;

  {0B65}
  procedure WrapFollowingLine(LineNo: Integer);
  var
    WordToMove, Line: LongString;
    BreakColumn, I: Integer;
  begin
    if LineNo = MaxMessageSize then Exit else
      if LineNo = M.NumLines then Inc(M.NumLines);
    Line := M.Text[LineNo];
    WordToMove := '';
    BreakColumn := Length(Line);
    repeat Dec(BreakColumn) until Line[BreakColumn] = ' ';
    for I := BreakColumn to Length(Line) do WordToMove := WordToMove + Line[I];
    Delete(Line, BreakColumn, Length(Line) - BreakColumn + 1);
    M.Text[LineNo] := Line;
    for I := 1 to M.NumLines do begin
      if (Length(M.Text[LineNo + 1]) = 0) and (I < M.NumLines) then Inc(I);
      if Length(M.Text[LineNo + I]) + 1 + Length(WordToMove) >= RightMargin then
        WrapFollowingLine(LineNo + I)
    end;
    for I := 1 to Length(WordToMove) do
      if WordToMove[I] = ' ' then Delete(WordToMove, I, 1);
    if WordToMove[BreakColumn] <> ' ' then WordToMove := WordToMove + ' ';
    if M.Text[LineNo + 1] = ' ' then Delete(M.Text[LineNo + 1], 1, 1);
    Insert(WordToMove, M.Text[LineNo + 1], 1);
    fullrefresh
  end;
begin
  Line := Addr(M.Text[CurLine]);
  if Length(Line^) >= RightMargin then begin
    if CurLine = MaxMessageSize then Exit;
    if CX <= Length(Line^) then begin
      WrapFollowingLine(CurLine);
      Exit
    end;
    Line^ := Line^ + Key;
    Wrapped := '';
    CX := Length(Line^);
    repeat
      Ch := Line^[CX];
      if Ch <> ' ' then Insert(Ch, Wrapped, 1);
      Dec(CX)
    until (Ch = ' ') or (CX < 1);
    if CX < 1 then begin
      CX := Length(Line^) - 1;
      Wrapped := Key
    end;
    Line^[0] := Chr(CX);
    checkspaces;
    Inc(CurLine);
    if CurLine > M.NumLines then M.NumLines := CurLine;
    Inserted := M.Text[CurLine] <> '';
    if Inserted then insertabove;
    M.Text[CurLine] := Wrapped;
    Inc(CY);
    OldX := CX;
    CX := Length(Wrapped) + 1;
    NeedsScroll := CY > Lines;
    if NeedsScroll then scrollwwrap
    else begin
      if Length(Wrapped) > 0 then begin
        MoveTo(OldX + 1, CY - 1);
        for I := 1 to PipeLength(Wrapped) do Write(' ')
      end;
      if Inserted and (M.NumLines > CurLine) then partrefresh
      else begin
        MoveTo(1, CY);
        Write(M.Text[CurLine])
      end
    end;
    Exit
  end;
  if InsertMode then Insert(Key, Line^, CX)
  else begin
    while Length(Line^) < CX do Line^ := Line^ + ' ';
    Line^[CX] := Key
  end;
  if Key = #27 then Write(DirectOut, Key) else Write(Key);
  if (Key = '/') and (Length(M.Text[CurLine]) = 1) then begin
    M.Text[CurLine] := '';
    Write(#8);
    partrefresh;
    CommandDone := False;
    repeat
      ansigotoxy(1, Lines);
      Write(Txt($515));
      Command := getinputchar;
      if Command in ['A'..'Z', 'a'..'z'] then Command := UpCase(Command);
      case Command of
        'A': begin
          M.NumLines := 0;
          Done := True;
          CommandDone := True
        end;
        'C': begin
          CommandDone := True;
          partrefresh
        end;
        'H': begin
          Write(Txt($524));
          CommandDone := True
        end;
        'Q': begin
          QuoteMessage(valu(Key));
          CommandDone := True
        end;
        'R': begin
          Write(Txt($516));
          Confirmed := GetYN(False);
          if Confirmed then begin
            for ClearLine := 1 to Lines do M.Text[ClearLine] := '';
            M.NumLines := 1;
            CurLine := 1;
            fullrefresh
          end;
          CommandDone := True
        end;
        'S': begin
          if Width = 79 then deletethis;
          Done := True;
          ansireedit := True;
          CommandDone := True;
          Exit
        end;
        'U': begin
          LoadText;
          CommandDone := True
        end;
        '?': begin
          ansigotoxy(1, Lines + 1);
          Write(Txt($514));
          CommandDone := False
        end
      end
    until CommandDone or hungupon;
    fullrefresh;
    Dec(CX)
  end;
  Inc(CX);
  if InsertMode and (CX <= Length(Line^)) then updatetoeol
end;

{$I-}

{1420}
procedure Back;
begin
  if CX = 1 then begin
    if CurLine = 1 then Exit;
    checkspaces;
    Dec(CurLine);
    Dec(CY);
    CX := Length(M.Text[CurLine]) + 1;
    if CY < 1 then scrolldown else updatecpos
  end else begin
    Dec(CX);
    clf(1)
  end
end;

{1497}
procedure fowrd;
begin
  if CX > Length(M.Text[CurLine]) then begin
    if CurLine = MaxMessageSize then Exit;
    checkspaces;
    CurLine := CurLine + 1;
    if CurLine > M.NumLines then M.NumLines := CurLine;
    Inc(CY);
    CX := 1;
    if CY > Lines then ScrollUp else updatecpos
  end else begin
    Inc(CX);
    crg(1)
  end
end;

{1545}
procedure del;
begin
  if Length(M.Text[CurLine]) = 0 then begin
    deletethis;
    partrefresh;
    Exit
  end;
  Delete(M.Text[CurLine], CX, 1);
  {$I+}
  if CX > Length(M.Text[CurLine]) then Write(' '#8)
  else updatetoeol
end;

{15F0}
procedure bkspace;
begin
  if Length(M.Text[CurLine]) = 0 then begin
    if CurLine = 1 then Exit;
    checkspaces;
    deletethis;
    Dec(CurLine);
    Dec(CY);
    CX := Length(M.Text[CurLine]) + 1;
    updatecpos;
    if CY < 1 then scrolldown else partrefresh
  end else begin
    if CX = 1 then Exit;
    Dec(CX);
    Write(#8);
    del
  end
end;

{16AF}
procedure endline;
var
  LastColumn: Integer;
begin
  LastColumn := Length(M.Text[CurLine]) + 1;
  if CX = LastColumn then Exit;
  CX := LastColumn;
  updatecpos
end;

{16F2}
procedure UpLine;
var
  PastEnd: Boolean;
  LastColumn: Integer;
begin
  checkspaces;
  if CurLine = 1 then Exit;
  Dec(CurLine);
  LastColumn := Length(M.Text[CurLine]);
  PastEnd := CX > LastColumn;
  if PastEnd then CX := LastColumn + 1;
  Dec(CY);
  if CY > 0 then begin
    if PastEnd then updatecpos else cup(1)
  end else scrolldown;
  partrefresh
end;

{178A}
procedure crlf;
begin
  beginline;
  DownLine
end;

{17A1}
function conword: Boolean;
var
  Line: LinePtr;
begin
  Line := Addr(M.Text[CurLine]);
  conword := False;
  if (CX > Length(Line^)) or (CX = 0) then Exit;
  conword := True;
  if CX = 1 then Exit;
  if (Line^[CX - 1] = ' ') and (Line^[CX] <> ' ') then Exit;
  conword := False
end;

{1828}
procedure WordLeft;
begin
  repeat
    Dec(CX);
    if CX < 1 then begin
      if CurLine = 1 then begin
        CX := 1;
        repos(False);
        Exit
      end;
      checkspaces;
      CX := Length(M.Text[CurLine])
    end
  until conword;
  if CX = 0 then CX := 1;
  if CY < 1 then repos(True) else updatecpos
end;

{18B9}
procedure WordRight;
begin
  repeat
    Inc(CX);
    if CX > Length(M.Text[CurLine]) then begin
      if CurLine = M.NumLines then begin
        repos(False);
        Exit
      end;
      checkspaces;
      Inc(CurLine);
      Inc(CY);
      CX := 1
    end
  until conword;
  if CY > Lines then repos(True) else updatecpos
end;

{194E}
procedure worddel;
var
  Line: LinePtr;
  LastColumn: Byte;
  StartColumn, Count: Integer;
begin
  Line := Addr(M.Text[CurLine]);
  LastColumn := Length(Line^);
  if CX > LastColumn then Exit;
  StartColumn := CX;
  repeat
    Inc(CX)
  until conword or (CX > LastColumn);
  Count := CX - StartColumn;
  Delete(Line^, StartColumn, Count);
  CX := StartColumn;
  updatetoeol
end;

{19E7}
procedure deleteline;
begin
  if CurLine > 1 then deletethis;
  partrefresh
end;

{1A06}
procedure insertline;
begin
  if M.NumLines >= MaxMessageSize then Exit;
  insertabove;
  checkcx;
  partrefresh
end;

{1A36}
procedure help;
var
  Reserved: Word;
begin
  Write(Txt($524));
  {$I-}
  fullrefresh
end;

{1A6A}
procedure breakline;
begin
  if (M.NumLines >= MaxMessageSize) or (CY = Lines) or
     (CX = 1) or (CX > Length(M.Text[CurLine])) then Exit;
  insertabove;
  M.Text[CurLine] := Copy(M.Text[CurLine + 1], 1, CX - 1);
  Delete(M.Text[CurLine + 1], 1, CX - 1);
  partrefresh
end;

{1B47}
procedure JoinLines;
var
  Column: Integer;
begin
  if CurLine = M.NumLines then Exit;
  if Length(M.Text[CurLine]) + Length(M.Text[CurLine + 1]) > RightMargin then Exit;
  M.Text[CurLine] := M.Text[CurLine] + M.Text[CurLine + 1];
  Column := CX;
  Inc(CurLine);
  deletethis;
  Dec(CurLine);
  CX := Column;
  partrefresh
end;

{1C38}
procedure CenterLine;
var
  Spaces: String[81];
begin
  FillChar(Spaces[1], 80, ' ');
  Delete(LastInput, 1, 1);
  while (Length(LastInput) > 0) and (LastInput[1] = ' ') do Delete(LastInput, 1, 1);
  if Length(LastInput) = 0 then Exit;
  Spaces[0] := Chr((Width - Length(LastInput)) shr 1);
  LastInput := Spaces + LastInput;
  insertline
end;

{1CC8}
procedure userescape;
var
  Key: Char;
begin
  repeat
    Key := getinputchar;
    case Key of
      'A': UpLine;
      'B': DownLine;
      'C': fowrd;
      'D': Back
    end
  until (Key <> '[') or hungupon
end;

{1D20}
procedure deleteeol;
begin
  ansiclreol;
  M.Text[CurLine][0] := Chr(CX - 1)
end;

{$I+}
{1D58}
procedure QuoteMessage;
var
  Quoted, Source: MessageBuffer;
  I, First, Last: Byte;
  Preview: LongString;
  DisplayWidth, Count: Word;
  Reserved: array[1..4] of Byte;
begin
  if (Size < 0) or (Offset = 0) then begin
    WriteLn(Txt($525));
    Exit
  end;
  if (Mode < 1) or (Mode > 3) then Mode := 1;
  LoadMsg(Size, Offset, Title, Quoted, Boolean(Mode));
  DisplayWidth := 80;
  if Quoted.NumLines = 0 then begin
    WriteLn(Txt($525));
    Exit
  end;
  Source := Quoted;
  ansicls;
  if CurLine = 0 then Inc(CurLine);
  for I := 1 to Byte(Source.NumLines) do begin
    Preview := Copy(StrInt(I) + blankline, 1, 2) + '>|2' + Source.Text[I];
    if PipeLength(Preview) >= DisplayWidth then Count := DisplayWidth - 1
    else Count := Length(Preview);
    WriteLn(Copy(Preview, 1, Count))
  end;
  Write(Txt($527));
  writestr(Txt($528) + '*');
  First := valu(LastInput);
  if (First < 1) or (First > Source.NumLines) then begin
    fullrefresh;
    Exit
  end;
  writestr(Txt($529) + '*');
  Last := valu(LastInput);
  if Last > Source.NumLines then Last := Source.NumLines;
  if Last = 0 then Last := First;
  if Last - First > 16 then Last := First + 16;
  if Length(QuoteFormats[Mode].Header) <> 0 then begin
    M.NumLines := CurLine;
    Preview := QuoteFormats[Mode].Header;
    if Pos('%1', Preview) > 0 then begin
      Preview := Copy(QuoteFormats[Mode].Header, 1, Pos('%1', QuoteFormats[Mode].Header) - 1);
      Preview := Preview + Addressee + Copy(QuoteFormats[Mode].Header,
        Pos('%1', QuoteFormats[Mode].Header) + 2,
        Length(QuoteFormats[Mode].Header) - Pos('%1', QuoteFormats[Mode].Header) + 2)
    end;
    M.Text[CurLine] := Preview;
    WriteLn(M.Text[CurLine]);
    M.NumLines := CurLine;
    Inc(CurLine)
  end;
  for I := First to Last do begin
    Preview := QuoteFormats[Mode].Prefix;
    if Pos('%2', Preview) > 0 then begin
      Preview := Copy(QuoteFormats[Mode].Prefix, 1, Pos('%2', QuoteFormats[Mode].Prefix) - 1);
      Preview := Preview + Addressee[1];
      if Pos(' ', Addressee) > 0 then Preview := Preview + Addressee[Pos(' ', Addressee) + 1]
      else Preview := Preview + Addressee[2];
      Preview := Preview + Copy(QuoteFormats[Mode].Prefix,
        Pos('%2', QuoteFormats[Mode].Prefix) + 2,
        Length(QuoteFormats[Mode].Prefix) - Pos('%2', QuoteFormats[Mode].Prefix) + 2)
    end;
    M.Text[CurLine] := Preview + Copy(Source.Text[I], 1, Length(Source.Text[I]));
    WriteLn(M.Text[CurLine]);
    M.NumLines := CurLine;
    Inc(CurLine)
  end;
  if Length(QuoteFormats[Mode].Footer) <> 0 then begin
    M.NumLines := CurLine;
    M.Text[CurLine] := QuoteFormats[Mode].Footer;
    WriteLn(M.Text[CurLine])
  end;
  beginline;
  DownLine
end;

{2540}
procedure Tab;
var
  NextColumn, Count, I: Integer;
begin
  NextColumn := ((CX + 8) and 248) + 1;
  Count := NextColumn - CX;
  if (Count + Length(M.Text[CurLine]) >= Width) or (NextColumn >= Width) then Exit;
  for I := 1 to Count do Insert(' ', M.Text[CurLine], CX);
  updatetoeol;
  CX := CX + Count;
  updatecpos
end;

{2624}
procedure macrocmds;
var
  Reserved1: Integer;
  Key: Char;
  I: Integer;
  Reserved2: array[1..4] of Byte;
begin
  clearbreak;
  AbortOutput := True;
  MoveTo(36, -1);
  writestr(Txt($52B) + 'MacroCmd:');
  clearbreak;
  AbortOutput := True;
  MoveTo(36, -1);
  Write('               ');
  if Length(LastInput) = 0 then begin
    updatecpos;
    Exit
  end;
  Key := UpCase(LastInput[1]);
  updatecpos;
  for I := 1 to Length(CurrentUser.Macro[valu(Key)]) do
    LetterKey(CurrentUser.Macro[valu(Key)][I])
end;

{2BDA}
procedure Commands;
var
  Reserved: Integer;
  Command: Char;
  I: Integer;

  {273B}
  function youaresure: Boolean;
  var
    Reserved: array[1..2] of Byte;
  begin
    youaresure := False;
    MoveTo(36, -1);
    writestr(Txt($52D) + 'Abort?');
    MoveTo(44, -1);
    Write('               ');
    youaresure := yes;
    clearbreak;
    AbortOutput := True
  end;

  {27E2}
  procedure ChangeStatus;
  begin
    MoveTo(36, -1);
    writestr(Txt($52F) + 'Choose Stat:');
    MoveTo(36, -1);
    Write('                      ');
    EditorStatus := valu(LastInput);
    clearbreak;
    AbortOutput := True;
    fullrefresh
  end;

  {2878}
  procedure savemes;
  begin
    Done := True;
    ansireedit := True
  end;

  {2891}
  procedure abortmes;
  begin
    if youaresure then begin
      M.NumLines := 0;
      Done := True
    end
  end;

  {2A5F}
  procedure formattext;
  var
    DestLine, SourceLine, Column: Integer;
    TextLine, WordText, Source: LongString;
    Ch: Char;

    {28C8}
    procedure putword;
    var
      I: Integer;
      AllSpaces: Boolean;
    begin
      AllSpaces := True;
      for I := 1 to Length(WordText) do
        if WordText[I] <> ' ' then AllSpaces := False;
      if AllSpaces then Exit;
      while WordText[Length(WordText)] = ' ' do WordText[0] := Pred(WordText[0]);
      if Length(WordText) = 0 then Exit;
      if Length(WordText) + Length(TextLine) > RightMargin then begin
        M.Text[DestLine] := TextLine;
        Inc(DestLine);
        while (WordText[1] = ' ') and (Length(WordText) > 0) do Delete(WordText, 1, 1);
        TextLine := WordText
      end else TextLine := TextLine + WordText;
      case WordText[Length(WordText)] of
        '!', '.', '?': WordText := '  '
      else
        WordText := ' '
      end
    end;

  begin
    SourceLine := CurLine;
    DestLine := SourceLine;
    Column := 1;
    TextLine := '';
    WordText := '';
    Source := M.Text[SourceLine];
    while True do begin
      if Length(Source) = 0 then begin
        putword;
        M.Text[DestLine] := TextLine;
        partrefresh;
        checkcx;
        updatecpos;
        Exit
      end;
      if Column > Length(Source) then begin
        Inc(SourceLine);
        if SourceLine > M.NumLines then Source := ''
        else begin
          Source := M.Text[SourceLine];
          M.Text[SourceLine] := ''
        end;
        Column := 0;
        Ch := ' '
      end else Ch := Source[Column];
      Inc(Column);
      if Ch = ' ' then putword
      else WordText := WordText + Ch
    end
  end;

begin
  clearbreak;
  AbortOutput := True;
  MoveTo(44, -1);
  for I := 1 to 35 do Write(' ');
  MoveTo(36, -1);
  writestr(Txt($531) + 'FSE Cmd:');
  clearbreak;
  AbortOutput := True;
  MoveTo(36, -1);
  Write('          ');
  if Length(LastInput) = 0 then begin
    updatecpos;
    Exit
  end;
  Command := UpCase(LastInput[1]);
  case Command of
    'S': savemes;
    'C': ChangeStatus;
    'A': abortmes;
    'V': toggleins;
    'F': formattext;
    'M': macrocmds;
    'H', '?': help
  end;
  DrawEditorTitle;
  updatecpos
end;

{2D0C}
procedure ProcessKey;
var
  Key, ReservedKey: Char;
  Extended: Boolean;
  ScanCode: Char;
begin
  ChatOutputMarker := $0A48;
  clearbreak;
  AbortOutput := True;
  Extended := False;
  Key := getinputchar;
  if not LiteralInput then begin
    if Extended then begin
      case ScanCode of
        'G': beginline;
        'O': endline;
        'I': PageUp;
        'Q': pagedn;
        'R': toggleins;
        'S': del;
        'H': UpLine;
        'P': DownLine;
        'K': Back;
        'M': fowrd
      end
    end else
      case Key of
        #27: userescape;
        #19: Back;
        #4: fowrd;
        #5: UpLine;
        #24: DownLine;
        #18: PageUp;
        #3: pagedn;
        #1: WordLeft;
        #6: WordRight;
        #8: bkspace;
        #13: crlf;
        #22: toggleins;
        #21: help;
        #11: Commands;
        #7: del;
        #20: worddel;
        #17: begin
          QuoteMessage(0);
          fullrefresh
        end;
        #23: endline;
        #12: fullrefresh;
        #25: deleteline;
        #14: insertline;
        #9: Tab;
        #2: breakline;
        #16: deleteeol;
        #10: JoinLines;
        #26: ;
        #15: CenterLine
      else
        LetterKey(Key)
      end
  end else
    case Key of
      #26: begin
        LiteralInput := not LiteralInput;
        fullrefresh
      end
    else
      LetterKey(Key)
    end;
  flushrepeat
end;

begin
  EditorStatus := 1;
  clearbreak;
  LiteralInput := False;
  AbortOutput := True;
  ansireedit := False;
  for LineNo := M.NumLines + 1 to MaxMessageSize do M.Text[LineNo] := '';
  ScreenSize := CurrentUser.DisplayLen;
  FullScreen := False;
  Winds[0].Y2 := ScreenSize;
  WholeScreen;
  ansicls;
  AnsiMode := TerminalEmulation > 3;
  SavedEditorFlag := bitset(CurrentUser.TermCharacter, 3);
  if SavedEditorFlag then CurrentUser.TermCharacter := setbitl(CurrentUser.TermCharacter, 3, False);
  Lines := ScreenSize - 3;
  TopScreen := ScreenSize - Lines + 1;
  InsertMode := True;
  RightMargin := Width - 1;
  Done := False;
  CX := 1;
  CurLine := M.NumLines;
  DownLine;
  TopLine := 2 - Lines;
  computecy;
  updatecpos;
  if M.NumLines > 0 then fullrefresh
  else begin
    ansicls;
    M.NumLines := 1;
    fullrefresh
  end;
  repeat
    ProcessKey
  until Done or hungupon;
  if (Length(CurrentUser.Signature) <> 0) and (Width = 79) and not M.Anon then begin
    Inc(M.NumLines);
    M.Text[M.NumLines] := CurrentUser.Signature
  end;
  MoveTo(1, Lines);
  ansiclreol;
  if SavedEditorFlag then CurrentUser.TermCharacter := setbitl(CurrentUser.TermCharacter, 3, True);
  Winds[0].Y2 := ScreenColumns;
  ansicls;
  Bottom;
  BottomLine
end;

end.
