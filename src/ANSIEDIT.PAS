{ ANSI text editing and cursor movement. }
{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit ANSIEDIT;

interface

uses EditTyp;

function ansireedit(var M: MessageBuffer; Offset, Size: LongInt;
  Title, Addressee: String; Width: Byte): Boolean;

implementation

uses Crt, MODEM, GENSUBS, TERMIO, LANGTEXT, VARS, SUBS1, MAINCORE, MSGBASE, WINDOWS;

{ Edit the supplied text with ANSI cursor positioning. }
function ansireedit(var M: MessageBuffer; Offset, Size: LongInt;
  Title, Addressee: String; Width: Byte): Boolean;
type
  LinePtr = ^LongString;
var
  TopLine, CurLine, CX, CY, ScreenSize, Lines, RightMargin,  { Top line, current line, cx, cy, screen size, lines and right margin for ansireedit }
    SavedX, SavedY, TopScreen, EditorStatus: Integer;  { Saved x, saved y, top screen and editor status for ansireedit }
  InsertMode, Done, AnsiMode: Boolean;  { Insert mode, done and ANSI mode flag for ansireedit }
  LineNo: Integer;  { Index into Text }
  SavedEditorFlag: Boolean;  { Saved editor flag from bitset }

{ Return the horizontal cursor position. }
function CurX: Integer;
begin
  CurX := WhereX
end;

{ Return the vertical cursor position. }
function CurY: Integer;
begin
  CurY := WhereY - TopScreen + 1
end;

{ Handle writevt52 using Carrier and SendChar. }
procedure writevt52(S: LongString);
var
  I: Integer;
begin
  if not Carrier then Exit;
  for I := 1 to Length(S) do SendChar(S[I])
end;

{ Call ansigotoxy for ansireedit. }
procedure MoveTo(X, Y: Integer);
begin
  Y := Y + TopScreen - 1;
  ansigotoxy(X, Y)
end;

{ Save csr and update SavedX. }
procedure savecsr;
begin
  if AnsiMode then Write(DirectOut, #27'[s')
  else begin
    SavedX := CurX;
    SavedY := CurY
  end
end;

{ Restore the saved cursor position. }
procedure restorecsr;
begin
  if AnsiMode then Write(DirectOut, #27'[u')
  else MoveTo(SavedX, SavedY)
end;

{ Call writevt52 for ansireedit. }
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

{ Move the editing cursor up. }
procedure cup(N: Integer);
begin
  cmove('A', N, 36, -2)
end;

{ Move the editing cursor down. }
procedure cdn(N: Integer);
begin
  cmove('B', N, 0, 1)
end;

{ Move the editing cursor left. }
procedure clf(N: Integer);
var
  ReservedCount: Integer;  { Reserved storage }
begin
  cmove('D', N, -1, 0)
end;

{ Move the editing cursor right. }
procedure crg(N: Integer);
begin
  cmove('C', N, 1, 0)
end;

{ Check spaces and update Line. }
procedure checkspaces;
var
  Line: LinePtr;  { Line from Addr }
begin
  Line := Addr(M.Text[CurLine]);
  while Line^[Length(Line^)] = ' ' do Line^[0] := Pred(Line^[0])
end;

{ Update Limit for ansireedit. }
procedure checkcx;
var
  Limit: Integer;  { Limit for checkcx }
begin
  Limit := Length(M.Text[CurLine]) + 1;
  if CX > Limit then CX := Limit
end;

{ Handle computecy using CurLine and TopLine. }
procedure computecy;
begin
  CY := CurLine - TopLine + 1
end;

{ Update cpos using computecy. }
procedure updatecpos;
begin
  computecy;
  MoveTo(CX, CY)
end;

{ Insert above and update M.NumLines. }
procedure insertabove;
var
  I: Integer;
begin
  if M.NumLines = MaxMessageSize then Exit;
  for I := M.NumLines downto CurLine do M.Text[I + 1] := M.Text[I];
  M.Text[CurLine] := '';
  M.NumLines := M.NumLines + 1
end;

{ Delete this using checkcx. }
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

{ Draw editor title using MoveTo. }
procedure DrawEditorTitle;
var
  Reserved: array[1..260] of Byte;  { Reserved storage }
begin
  MoveTo(1, -2);
  Write(Txt(1315))
end;

{ Update TopLine and LineNo for ansireedit. }
procedure fullrefresh;
var
  I, LineNo: Integer;  { I and line no for fullrefresh }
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

{ Update OldCurrent and OldTop for ansireedit. }
procedure repos(ForceRefresh: Boolean);
var
  OldCurrent, OldTop: Integer;  { Old current and old top for repos }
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

{ Update LineNo for ansireedit. }
procedure partrefresh;
var
  I, LineNo: Integer;  { I and line no for partrefresh }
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

{ Scroll to the previous page. }
procedure PageUp;
begin
  checkspaces;
  if CurLine = 1 then Exit;
  CurLine := CurLine - Lines + 4;
  TopLine := TopLine - Lines + 4;
  repos(True)
end;

{ Update CurLine and TopLine for ansireedit. }
procedure pagedn;
begin
  checkspaces;
  if CurLine = M.NumLines then Exit;
  CurLine := CurLine + Lines - 4;
  TopLine := TopLine + Lines - 4;
  repos(True)
end;

{ Update InsertMode for ansireedit. }
procedure toggleins;
begin
  InsertMode := not InsertMode
end;

{ Update TopLine for ansireedit. }
procedure scrolldown;
begin
  TopLine := CurLine - Lines + 2;
  repos(True)
end;

{ Update TopLine for ansireedit. }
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

{ Update toeol using savecsr. }
procedure updatetoeol;
var
  Reserved: Word;  { Reserved storage }
begin
  savecsr;
  Write(Copy(M.Text[CurLine], CX, 255));
  ansiclreol;
  restorecsr
end;

{ Update M.NumLines and LastColumn for ansireedit. }
procedure DownLine;
var
  PastEnd: Boolean;  { Past end flag for DownLine }
  LastColumn: Integer;  { Last column for DownLine }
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

{ Move to the start of the line. }
procedure beginline;
begin
  if CX = 1 then Exit;
  CX := 1;
  updatecpos
end;

{0988}
{ Load text using MoveTo. }
procedure LoadText;
var
  FileName: String;  { File name for LoadText }
  SourceFile: Text;  { File opened using FileName }
  Reserved: Word;  { Reserved storage }
begin
  Exit;
  Write(Txt(1303));
  ReadLn(FileName);
  Assign(SourceFile, FileName);
  Reset(SourceFile);
  {$I+}
  if IOResult <> 0 then begin
    Write(Txt(1304));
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
{ Update Line and Wrapped for ansireedit. }
procedure LetterKey(Key: Char);
var
  Line: LinePtr;  { Line from Addr }
  Wrapped: LongString;  { Wrapped for LetterKey }
  I, OldX, ClearLine: Integer;  { I, old x and clear line for LetterKey }
  Ch, Command: Char;  { Character and command for LetterKey }
  Inserted, NeedsScroll, CommandDone, Confirmed: Boolean;  { Inserted, needs scroll, command done and confirmed flag for LetterKey }

{0A97}
{ Call ScrollUp and MoveTo for LetterKey. }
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
  { Update Line and WordToMove for LetterKey. }
  procedure WrapFollowingLine(LineNo: Integer);
  var
    WordToMove, Line: LongString;  { Word to move and line for WrapFollowingLine }
    BreakColumn, I: Integer;  { Break column and i for WrapFollowingLine }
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
      Write(Txt(1301));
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
          Write(Txt(1316));
          CommandDone := True
        end;
        'Q': begin
          QuoteMessage(valu(Key));
          CommandDone := True
        end;
        'R': begin
          Write(Txt(1302));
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
          Write(Txt(1300));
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
{ Call checkspaces and clf for ansireedit. }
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
{ Update CurLine and M.NumLines for ansireedit. }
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
{ Call deletethis and partrefresh for ansireedit. }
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
{ Back up one character. }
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
{ Update LastColumn for ansireedit. }
procedure endline;
var
  LastColumn: Integer;  { Last column for endline }
begin
  LastColumn := Length(M.Text[CurLine]) + 1;
  if CX = LastColumn then Exit;
  CX := LastColumn;
  updatecpos
end;

{16F2}
{ Update LastColumn and PastEnd for ansireedit. }
procedure UpLine;
var
  PastEnd: Boolean;  { Past end flag for UpLine }
  LastColumn: Integer;  { Last column for UpLine }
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
{ Emit a carriage return and line feed. }
procedure crlf;
begin
  beginline;
  DownLine
end;

{17A1}
{ Update Line for ansireedit. }
function conword: Boolean;
var
  Line: LinePtr;  { Line from Addr }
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
{ Move to the preceding word. }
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
{ Advance to the next word. }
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
{ Update Line and LastColumn for ansireedit. }
procedure worddel;
var
  Line: LinePtr;  { Line from Addr }
  LastColumn: Byte;  { Last column for worddel }
  StartColumn, Count: Integer;  { Start column and count for worddel }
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
{ Delete line using partrefresh. }
procedure deleteline;
begin
  if CurLine > 1 then deletethis;
  partrefresh
end;

{1A06}
{ Insert line using insertabove. }
procedure insertline;
begin
  if M.NumLines >= MaxMessageSize then Exit;
  insertabove;
  checkcx;
  partrefresh
end;

{1A36}
{ Call fullrefresh for ansireedit. }
procedure help;
var
  Reserved: Word;  { Reserved storage }
begin
  Write(Txt(1316));
  {$I-}
  fullrefresh
end;

{1A6A}
{ Split the current line at the cursor. }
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
{ Update Column for ansireedit. }
procedure JoinLines;
var
  Column: Integer;  { Column for JoinLines }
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
{ Update LastInput for ansireedit. }
procedure CenterLine;
var
  Spaces: String[81];  { Spaces for CenterLine }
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
{ Update Key for ansireedit. }
procedure userescape;
var
  Key: Char;  { Key for userescape }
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
{ Delete eol using ansiclreol. }
procedure deleteeol;
begin
  ansiclreol;
  M.Text[CurLine][0] := Chr(CX - 1)
end;

{$I+}
{1D58}
{ Update Mode and DisplayWidth for ansireedit. }
procedure QuoteMessage;
var
  Quoted, Source: MessageBuffer;  { Quoted and source for QuoteMessage }
  I, First, Last: Byte;  { I, first and last for QuoteMessage }
  Preview: LongString;  { Preview for QuoteMessage }
  DisplayWidth, Count: Word;  { Display width and count for QuoteMessage }
  Reserved: array[1..4] of Byte;  { Reserved storage }
begin
  if (Size < 0) or (Offset = 0) then begin
    WriteLn(Txt(1317));
    Exit
  end;
  if (Mode < 1) or (Mode > 3) then Mode := 1;
  LoadMsg(Size, Offset, Title, Quoted, Boolean(Mode));
  DisplayWidth := 80;
  if Quoted.NumLines = 0 then begin
    WriteLn(Txt(1317));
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
  Write(Txt(1319));
  writestr(Txt(1320) + '*');
  First := valu(LastInput);
  if (First < 1) or (First > Source.NumLines) then begin
    fullrefresh;
    Exit
  end;
  writestr(Txt(1321) + '*');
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
{ Update NextColumn for ansireedit. }
procedure Tab;
var
  NextColumn, Count, I: Integer;  { Next column, count and i for Tab }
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
{ Update AbortOutput and Key for ansireedit. }
procedure macrocmds;
var
  Reserved1: Integer;  { Reserved storage }
  Key: Char;  { Key for macrocmds }
  I: Integer;
  Reserved2: array[1..4] of Byte;  { Reserved storage }
begin
  clearbreak;
  AbortOutput := True;
  MoveTo(36, -1);
  writestr(Txt(1323) + 'MacroCmd:');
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
{ Update AbortOutput and Command for ansireedit. }
procedure Commands;
var
  Reserved: Integer;  { Reserved storage }
  Command: Char;  { Command being processed }
  I: Integer;

  {273B}
  { Update AbortOutput for Commands. }
  function youaresure: Boolean;
  var
    Reserved: array[1..2] of Byte;  { Reserved storage }
  begin
    youaresure := False;
    MoveTo(36, -1);
    writestr(Txt(1325) + 'Abort?');
    MoveTo(44, -1);
    Write('               ');
    youaresure := yes;
    clearbreak;
    AbortOutput := True
  end;

  {27E2}
  { Change status and update EditorStatus. }
  procedure ChangeStatus;
  begin
    MoveTo(36, -1);
    writestr(Txt(1327) + 'Choose Stat:');
    MoveTo(36, -1);
    Write('                      ');
    EditorStatus := valu(LastInput);
    clearbreak;
    AbortOutput := True;
    fullrefresh
  end;

  {2878}
  { Save mes and update ansireedit. }
  procedure savemes;
  begin
    Done := True;
    ansireedit := True
  end;

  {2891}
  { Update M.NumLines for Commands. }
  procedure abortmes;
  begin
    if youaresure then begin
      M.NumLines := 0;
      Done := True
    end
  end;

  {2A5F}
  { Format text and update SourceLine. }
  procedure formattext;
  var
    DestLine, SourceLine, Column: Integer;  { Dest line, source line and column for formattext }
    TextLine, WordText, Source: LongString;  { Text line, word text and source for formattext }
    Ch: Char;

    {28C8}
    { Update AllSpaces and TextLine for formattext. }
    procedure putword;
    var
      I: Integer;
      AllSpaces: Boolean;  { All spaces flag for putword }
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
  writestr(Txt(1329) + 'FSE Cmd:');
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
{ Process key and update ChatOutputMarker. }
procedure ProcessKey;
var
  Key, ReservedKey: Char;  { Key and reserved key for ProcessKey }
  Extended: Boolean;  { Extended flag for ProcessKey }
  ScanCode: Char;  { Scan code for ProcessKey }
begin
  ChatOutputMarker := 2632;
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
