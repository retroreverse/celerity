{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit TERMIO;
{Local and remote terminal output.}

interface

uses Crt, Dos, Vars, BACKSCRL, MODEM, GenTypes;

type TerminalSequence = String[128];

procedure movexy(X, Y: Byte);
procedure ansicls;

procedure sendrepeat(Ch: Char; Count: Byte);

procedure ansigotoxy(X, Y: Byte);
procedure flushrepeat;

procedure ansiclreol;
procedure ansicolor(Color: Word);

function IsAnsi: Boolean;
function IsAvatar: Boolean;
function IsVT100: Boolean;
function IsVT52: Boolean;
procedure flushtrap;
procedure flushprinter;
procedure flushsnoop;
procedure writeusr(Ch: Char);
procedure writeusrstr(S: String);
procedure emitchar(Ch: Char);
procedure sendmodemseq(S: String);
procedure conceal(Visible: Boolean);
procedure setblink(Blinking: Boolean);
procedure gotox(X: Byte);
procedure gotoy(Y: Byte);
procedure sendansi(Sequence: TerminalSequence);
procedure resetcapture;
procedure pushkey(Ch: Char);
function popkey(var Ch: Char): Boolean;
procedure addcapture(Ch: Char);
procedure parsecapture;
procedure clearregion(FirstX, FirstY, LastX, LastY: Integer);
procedure ansicommand(Command: Char);
procedure ansiparse(Ch: Char);
procedure beepbeep;
procedure writecon(Ch: Char);
procedure directoutchar(Ch: Char);
function directoutchars(var Stream: TextRec): Integer;
function colorok: Boolean;
procedure ansifore(Foreground: Byte);

var
  TermReserved: array[1..33] of Byte;  { Term reserved table }
  ScreenMode: Char;  { Screen mode in TERMIO }
  RepeatCount: Integer;  { Repeat count in TERMIO }
  RepeatChar: Char;  { Repeat character in TERMIO }
  TermPad1: Byte;  { Term pad1 in TERMIO }
  HoldRepeat: Boolean;  { Hold repeat flag }
  TerminalState: packed record
    Keys: array[1..10] of Char;  { +0x00 Keys entries in TERMIO }
    KeyCount: Byte;  { +0x0A Key count in TERMIO }
    ReservedAfterKeys: Byte;  { +0x0B Reserved space in TERMIO }
    CaptureNames: array[1..5] of String[5];  { +0x0C Capture names entries in TERMIO }
    CaptureValues: array[1..5] of Integer;  { +0x2A Capture values entries in TERMIO }
    CaptureFlags: array[1..5] of Boolean;  { +0x34 Capture flags entries in TERMIO }
    CaptureSlot: Byte;  { +0x39 Capture slot in TERMIO }
    CaptureActive: Byte;  { +0x3A Capture active in TERMIO }
  end;
  TerminalBell: procedure;

const
  IgnoreAnsiMode: Boolean = True;
  AnsiColumns: Word = 80;
  AnsiRows: Word = 25;
  InverseVideo: Boolean = False;
  Highlight: Boolean = False;
  SavedCursorX: Byte = 1;
  SavedCursorY: Byte = 1;
  SavedAnsiX: Byte = 1;
  SavedAnsiY: Byte = 1;
  RenditionPalette: array[0..7] of Byte = (30,34,32,36,31,35,33,37);
  ForegroundPalette: array[0..7] of Byte = (30,34,32,36,31,35,33,37);
  AnsiPalette: array[0..7] of Byte = (30,34,32,36,31,35,33,37);
implementation

uses Cursor, FastTTT5, Subs1, Printer, GenSubs, TitlePg;


{ Update TrappedChars during flushtrap. }
procedure flushtrap;
var F: file;  { File opened using Setup.Multi_Dir }
    Result: Word;  { Result from ResetFile }
begin
  if TrappedChars=0 then Exit;
  Assign(F,Setup.Multi_Dir+'node'+StrInt(Setup.BbsNode)+'.CAP');
  Result:=ResetFile(F,1,18);
  if Result=5 then
    repeat
      close(F);
      Result:=ResetFile(F,1,18)
    until (Result<>5) or hungupon;
  if Result<>0 then Rewrite(F) else Seek(F,FileSize(F));
  BlockWrite(F,TrapBuffer,TrappedChars);
  close(F);
  TrappedChars:=0
end;

{ Update PrinterChars during flushprinter. }
procedure flushprinter;
var I: Integer;
begin
  if PrinterChars=0 then Exit;
  for I:=1 to PrinterChars do Write(Lst,PrinterBuffer[I]);
  PrinterChars:=0
end;

{ Update SnoopedChars during flushsnoop. }
procedure flushsnoop;
var F: file;  { File opened using Setup.Multi_Dir }
    Result: Word;  { Result from ResetFile }
begin
  if SnoopedChars=0 then Exit;
  Assign(F,Setup.Multi_Dir+'snoop.'+StrInt(Setup.BbsNode));
  Result:=ResetFile(F,1,18);
  if Result=5 then
    repeat
      close(F);
      Result:=ResetFile(F,1,18)
    until (Result<>5) or hungupon;
  if Result<>0 then Rewrite(F) else Seek(F,FileSize(F));
  BlockWrite(F,SnoopBuffer,SnoopedChars);
  close(F);
  SnoopedChars:=0
end;

{ Write user and update TrappedChars. }
procedure writeusr(Ch: Char);
begin
  Write(Usr,Ch);
  if TextTrap then begin
    Inc(TrappedChars);
    TrapBuffer[TrappedChars]:=Ch;
    if (Ch=#8) and (TrappedChars>2) then TrappedChars:=TrappedChars-2;
    if TrappedChars>=1024 then flushtrap
  end;
  if PrinterEcho then begin
    Inc(PrinterChars);
    PrinterBuffer[PrinterChars]:=Ch;
    if (Ch=#8) and (PrinterChars>2) then PrinterChars:=PrinterChars-2;
    if PrinterChars>=512 then flushprinter
  end;
  if ScrollCapture then begin
    Inc(PendingScrollChars);
    PendingScroll[PendingScrollChars]:=Ch;
    if Integer(PendingScrollChars)>=1024 then FlushScrollback
  end
end;

{ Write usrstr. }
procedure writeusrstr(S: String);
var I: Word;
begin
  for I:=1 to Length(S) do writeusr(S[I])
end;

{ Output one terminal character. }
procedure emitchar(Ch: Char);
begin
  if ScreenOut then writeusr(Ch);
  if Online and not ModemOutLock then SendChar(Ch)
end;

{ Send modemseq. }
procedure sendmodemseq(S: String);
var I: Word;
begin
  if Online and not ModemOutLock then
    for I:=1 to Length(S) do
      if (S[I]<>#10) or RemoteLineFeeds then SendChar(S[I])
end;

{ Test whether TerminalEmulation = 4. }
function IsAnsi: Boolean;
begin
  IsAnsi:=TerminalEmulation=4
end;

{ Test whether TerminalEmulation = 5. }
function IsAvatar: Boolean;
begin
  IsAvatar:=TerminalEmulation=5
end;

{ Test whether TerminalEmulation = 3. }
function IsVT100: Boolean;
begin
  IsVT100:=TerminalEmulation=3
end;

{ Test whether TerminalEmulation = 1. }
function IsVT52: Boolean;
begin
  IsVT52:=TerminalEmulation=1
end;

{ Update Sequence during conceal. }
procedure conceal(Visible: Boolean);
var Sequence: String;  { Sequence for conceal }
    I: Byte;
begin
  if IsAnsi or IsAvatar or IsVT100 or IsVT52 then begin
    Sequence:=#27'[';
    if Visible then Sequence:=Sequence+'0m'
    else Sequence:=Sequence+'8m';
    if Online then
      for I:=1 to Length(Sequence) do SendChar(Sequence[I])
  end;
  if Visible then CursorOn(ScreenMode) else CursorOff(ScreenMode)
end;

{ Set blink using ansicolor. }
procedure setblink(Blinking: Boolean);
begin
  if Blinking then TextAttr:=TextAttr or $80
  else TextAttr:=TextAttr xor $80;
  ansicolor(TextAttr)
end;

{ Update Sequence and OutputLineCount during ansigotoxy. }
procedure ansigotoxy(X, Y: Byte);
var Sequence: String;  { Sequence for ansigotoxy }
    I: Byte;
begin
  flushrepeat;
  if IsAvatar then begin
    Sequence:=#22#8+Chr(Y)+Chr(X);
    if Online then
      for I:=1 to Length(Sequence) do SendAnsiChar(Sequence[I]);
    if Y<=Hi(WindMax)+1 then GotoXY(X,Y)
    else GotoXY(X,Hi(WindMax)+1)
  end else if IsAnsi then begin
    Sequence:=#27'['+StrInt(Y)+';'+StrInt(X)+'f';
    if Online then
      for I:=1 to Length(Sequence) do SendChar(Sequence[I]);
    if Y<=Hi(WindMax)+1 then GotoXY(X,Y)
    else GotoXY(X,Hi(WindMax)+1)
  end else if IsVT52 then begin
    Sequence:=#27'Y'+Chr(Y+31)+Chr(X+31);
    if Online then
      for I:=1 to Length(Sequence) do SendChar(Sequence[I]);
    if Y<=Hi(WindMax)+1 then GotoXY(X,Y)
    else GotoXY(X,Hi(WindMax)+1)
  end;
  OutputLineCount:=Y
end;

{ Update Sequence during gotox. }
procedure gotox(X: Byte);
var Sequence: String;  { Sequence for gotox }
    I: Byte;
    Y: Byte;
begin
  flushrepeat;
  Y:=WhereY;
  if IsAvatar then begin
    Sequence:=#22#8+Chr(Y)+Chr(X);
    if Online then
      for I:=1 to Length(Sequence) do SendAnsiChar(Sequence[I]);
    if Y<=Hi(WindMax)+1 then GotoXY(X,Y)
    else GotoXY(X,Hi(WindMax)+1)
  end else if IsAnsi then begin
    Sequence:=#27'['+StrInt(Y)+';'+StrInt(X)+'f';
    if Online then
      for I:=1 to Length(Sequence) do SendChar(Sequence[I]);
    if Y<=Hi(WindMax)+1 then GotoXY(X,Y)
    else GotoXY(X,Hi(WindMax)+1)
  end
end;

{ Update Sequence during gotoy. }
procedure gotoy(Y: Byte);
var Sequence: String;  { Sequence for gotoy }
    I: Byte;
    X: Byte;
begin
  flushrepeat;
  X:=WhereX;
  if IsAvatar then begin
    Sequence:=#22#8+Chr(Y)+Chr(X);
    if Online then
      for I:=1 to Length(Sequence) do SendAnsiChar(Sequence[I]);
    if Y<=Hi(WindMax)+1 then GotoXY(X,Y)
    else GotoXY(X,Hi(WindMax)+1)
  end else if IsAnsi then begin
    Sequence:=#27'['+StrInt(Y)+';'+StrInt(X)+'f';
    if Online then
      for I:=1 to Length(Sequence) do SendChar(Sequence[I]);
    if Y<=Hi(WindMax)+1 then GotoXY(X,Y)
    else GotoXY(X,Hi(WindMax)+1)
  end
end;

{ Position the terminal cursor. }
procedure movexy(X, Y: Byte);
begin
  ansigotoxy(X,Y)
end;

{ Send ANSI. }
procedure sendansi(Sequence: TerminalSequence);
var I: Integer;
begin
  if ModemOutLock then Exit;
  if Sequence[2]=#234 then Delete(Sequence,1,1);
  if Online then
    for I:=1 to Length(Sequence) do SendAnsiChar(Sequence[I])
end;

{ Clear to the end of the line using ANSI. }
procedure ansiclreol;
begin
  flushrepeat;
  if Online and not ModemOutLock then
    case TerminalEmulation of
      5: begin
        SendAnsiChar(#22);
        SendAnsiChar(#7)
      end;
      4: begin
        SendAnsiChar(#27);
        SendAnsiChar('[');
        SendAnsiChar('K')
      end;
      3: begin
        SendAnsiChar(#27);
        SendAnsiChar('[');
        SendAnsiChar('0');
        SendAnsiChar('K')
      end;
      1,2: sendansi(#27'K');
      0: ;
    end;
  if ScreenOut then ClrEol
end;

{ Clear the terminal with an ANSI escape sequence. }
procedure ansicls;
var SavedColor: Byte;  { Saved color for ansicls }
begin
  flushrepeat;
  CaptureFullScreen;
  if ScreenOut then ClrScr;
  OutputLineCount:=InitialLineCount;
  SavedColor:=Lo(LastRemoteColor);
  if Online then begin
    case TerminalEmulation of
      5: SendAnsiChar(#12);
      4: begin SendChar(#27); SendChar('['); SendChar('2'); SendChar('J') end;
      3: begin SendChar(#27); SendChar('['); SendChar('0'); SendChar('J') end;
      2,1: begin SendChar(#27); SendChar('['); SendChar('2'); SendChar('J') end;
      0: SendChar(#12)
    end;
    LastRemoteColor:=0;
    if colorok then ansicolor(SavedColor);
    conceal(True)
  end
end;

{ Send repeat and update RepeatChar. }
procedure sendrepeat(Ch: Char; Count: Byte);
var I: Byte;
begin
  if Count>=1 then
    if Count<4 then
      for I:=1 to Count do Write(Ch)
    else if IsAvatar then begin
      flushrepeat;
      RepeatChar:=Ch;
      RepeatCount:=Count;
      flushrepeat
    end else
      for I:=1 to Count do Write(Ch)
end;

{ Update RepeatChar and RepeatCount during flushrepeat. }
procedure flushrepeat;
var I: Integer;
begin
  if (TerminalEmulation=5) and (RepeatCount<>0) and not HoldRepeat then begin
    if RepeatCount=1 then begin
      if RepeatOn then SendChar(RepeatChar)
      else if Setup.CelerityAnsi then ansiparse(RepeatChar)
      else writecon(RepeatChar)
    end else if RepeatCount>1 then
      if (RepeatCount>3) and Online then begin
        SendChar(#25);
        SendChar(RepeatChar);
        SendChar(Chr(RepeatCount));
        writeusrstr(Replicate(Lo(RepeatCount),RepeatChar))
      end else
        for I:=1 to RepeatCount do
          if RepeatOn then SendChar(RepeatChar)
          else if Setup.CelerityAnsi then ansiparse(RepeatChar)
          else writecon(RepeatChar);
    RepeatChar:=#0;
    RepeatCount:=0
  end
end;

{ Reset capture and update TerminalState.KeyCount. }
procedure resetcapture;
var I: Byte;
begin
  TerminalState.KeyCount:=0;
  TerminalState.CaptureSlot:=1;
  for I:=1 to 5 do begin
    TerminalState.CaptureNames[I]:='';
    TerminalState.CaptureFlags[I]:=False
  end;
  TerminalState.CaptureActive:=0
end;

{ Advance the counter for pushkey. }
procedure pushkey(Ch: Char);
begin
  if TerminalState.KeyCount<10 then begin
    Inc(TerminalState.KeyCount);
    TerminalState.Keys[TerminalState.KeyCount]:=Ch
  end
end;

{ Decrease the counter for popkey. }
function popkey(var Ch: Char): Boolean;
begin
  if TerminalState.KeyCount>0 then begin
    Ch:=TerminalState.Keys[1];
    popkey:=True;
    Dec(TerminalState.KeyCount);
    Move(TerminalState.Keys[2],TerminalState.Keys[1],TerminalState.KeyCount)
  end else popkey:=False
end;

{ Add capture. }
procedure addcapture(Ch: Char);
begin
  TerminalState.CaptureNames[TerminalState.CaptureSlot]:=TerminalState.CaptureNames[TerminalState.CaptureSlot]+Ch
end;

{ Use Val for parsecapture. }
procedure parsecapture;
var I, Code: Integer;  { I and code for parsecapture }
begin
  for I:=1 to 5 do begin
    Val(TerminalState.CaptureNames[I],TerminalState.CaptureValues[I],Code);
    if Code<>0 then begin
      TerminalState.CaptureValues[I]:=1;
      TerminalState.CaptureFlags[I]:=True
    end
  end
end;

{ Clear region and update SavedX. }
procedure clearregion(FirstX, FirstY, LastX, LastY: Integer);
var Row, Reserved, SavedX, SavedY: Integer;  { Row, reserved, saved x and saved y for clearregion }

  { Clear row using ansigotoxy. }
  procedure ClearRow(First, Last: Integer);
  var I: Integer;
  begin
    ansigotoxy(First,WhereY);
    if Last=AnsiColumns then ansiclreol
    else for I:=First to Last do emitchar(' ')
  end;

begin
  SavedX:=WhereX;
  SavedY:=WhereY;
  ansigotoxy(FirstX,FirstY);
  if FirstY=LastY then ClearRow(FirstX,LastX)
  else begin
    ClearRow(FirstX,AnsiColumns);
    if FirstY+1<=LastY-1 then
      for Row:=FirstY+1 to LastY-1 do begin
        ansigotoxy(1,Row);
        ClearRow(1,AnsiColumns)
      end;
    ansigotoxy(1,LastY);
    ClearRow(1,LastX)
  end;
  ansigotoxy(SavedX,SavedY)
end;

{ Update HoldRepeat and Step during ansicommand. }
procedure ansicommand(Command: Char);
var I, Foreground, Background, Step: Byte;  { I, foreground, background and step for ansicommand }
    Sequence: String;  { Sequence for ansicommand }

  { Call SendChar for ansicommand. }
  procedure ForwardSequence;
  begin
    if Online and not ModemOutLock then begin
      SendChar(#27);
      while popkey(Command) do
        if Command<>#27 then SendChar(Command)
    end
  end;

begin
  HoldRepeat:=True;
  parsecapture;
  case Command of
    'f','H': ansigotoxy(TerminalState.CaptureValues[2],TerminalState.CaptureValues[1]);
    'A': begin
      GotoXY(WhereX,WhereY-TerminalState.CaptureValues[1]);
      if Online then
        case TerminalEmulation of
          3,4: ForwardSequence;
          5: for Step:=1 to Lo(TerminalState.CaptureValues[1]) do begin
            SendChar(#22);
            SendChar(#3)
          end
        end;
      OutputLineCount:=OutputLineCount-Word(TerminalState.CaptureValues[1])
    end;
    'B': begin
      GotoXY(WhereX,WhereY+TerminalState.CaptureValues[1]);
      if Online then
        case TerminalEmulation of
          3,4: ForwardSequence;
          5: for Step:=1 to Lo(TerminalState.CaptureValues[1]) do begin
            SendChar(#22);
            SendChar(#4)
          end
        end;
      OutputLineCount:=OutputLineCount+Word(TerminalState.CaptureValues[1])
    end;
    'C': begin
      GotoXY(WhereX+TerminalState.CaptureValues[1],WhereY);
      if Online then
        case TerminalEmulation of
          3,4: ForwardSequence;
          5: for Step:=1 to Lo(TerminalState.CaptureValues[1]) do begin
            SendChar(#22);
            SendChar(#6)
          end
        end;
    end;
    'D': begin
      GotoXY(WhereX-TerminalState.CaptureValues[1],WhereY);
      if Online then
        case TerminalEmulation of
          3,4: ForwardSequence;
          5: for Step:=1 to Lo(TerminalState.CaptureValues[1]) do begin
            SendChar(#22);
            SendChar(#5)
          end
        end;
    end;
    'J': case TerminalState.CaptureValues[1] of
      0: clearregion(WhereX,WhereY,AnsiColumns,AnsiRows);
      1: clearregion(1,1,WhereX,WhereY);
      2: ansicls
    end;
    'K': begin
      if TerminalState.CaptureFlags[1] then TerminalState.CaptureValues[1]:=0;
      case TerminalState.CaptureValues[1] of
        0: ansiclreol;
        1: clearregion(1,WhereY,WhereX,WhereY);
        2: clearregion(1,WhereY,AnsiColumns,WhereY)
      end
    end;
    'l','h': if not IgnoreAnsiMode then begin
      case TerminalState.CaptureValues[1] of
        0: setscreen(0);
        1: setscreen(1);
        2: setscreen(2);
        3: setscreen(3)
      end;
      case TerminalState.CaptureValues[1] of
        0,1: AnsiColumns:=40;
        2,3: AnsiColumns:=80
      end
    end;
    'm': if colorok then
      for I:=1 to TerminalState.CaptureSlot do begin
        if InverseVideo then TextAttr:=(TextAttr shl 4) or (TextAttr shr 4);
        Foreground:=TextAttr and $0F;
        Background:=TextAttr and $F0;
        case TerminalState.CaptureValues[I] of
          0: begin TextAttr:=7; InverseVideo:=False; Highlight:=False end;
          1: Highlight:=True;
          4: Highlight:=True;
          5: TextAttr:=TextAttr or $80;
          7: InverseVideo:=True;
          8: TextAttr:=0;
          27: InverseVideo:=False;
          30: TextAttr:=Background or 0;
          31: TextAttr:=Background or 4;
          32: TextAttr:=Background or 2;
          33: TextAttr:=Background or 6;
          34: TextAttr:=Background or 1;
          35: TextAttr:=Background or 5;
          36: TextAttr:=Background or 3;
          37: TextAttr:=Background or 7;
          40: TextAttr:=Foreground;
          41: TextAttr:=Foreground or $40;
          42: TextAttr:=Foreground or $20;
          43: TextAttr:=Foreground or $60;
          44: TextAttr:=Foreground or $10;
          45: TextAttr:=Foreground or $50;
          46: TextAttr:=Foreground or $30;
          47: TextAttr:=Foreground or $70
        end;
        if InverseVideo then TextAttr:=(TextAttr shl 4) or (TextAttr shr 4);
        if Highlight then TextAttr:=TextAttr or 8;
        if not ModemOutLock then
          if Online then
            case TerminalEmulation of
              0,1,3: ;
              2,4: begin
                Sequence:=#27'[0';
                Foreground:=TextAttr and 7;
                if Foreground<>7 then Sequence:=Sequence+';'+StrInt(RenditionPalette[Foreground]);
                Background:=(TextAttr shr 4) and 7;
                if Background<>0 then Sequence:=Sequence+';'+StrInt(RenditionPalette[Background]+10);
                if (TextAttr and 8)=8 then Sequence:=Sequence+';1';
                if (TextAttr and $80)=$80 then Sequence:=Sequence+';5';
                sendmodemseq(Sequence+'m')
              end;
              5: begin
                SendChar(#22);
                SendChar(#1);
                SendChar(Chr(TextAttr and $7F));
                if (TextAttr and $7F)<>TextAttr then begin
                  SendChar(#22);
                  SendChar(#2)
                end
              end
            end
      end;
    's': begin
      SavedCursorX:=WhereX;
      SavedCursorY:=WhereY;
      ForwardSequence
    end;
    'u': begin
      GotoXY(SavedCursorX,SavedCursorY);
      OutputLineCount:=SavedCursorY;
      ForwardSequence
    end;
    else while popkey(Command) do
      case Command of
        #12: ansicls;
        #7: TerminalBell;
        else emitchar(Command)
      end
  end;
  HoldRepeat:=False
end;

{ Update TerminalState.CaptureActive and TerminalState.KeyCount during ansiparse. }
procedure ansiparse(Ch: Char);
label FlushSequence;
begin
  pushkey(Ch);
  case TerminalState.CaptureActive of
    0: begin
      if Ch=#27 then TerminalState.CaptureActive:=1
      else case Ch of
        #12: ansicls;
        #7: TerminalBell;
        else emitchar(Ch)
      end;
      TerminalState.KeyCount:=0
    end;
    1: if Ch='[' then TerminalState.CaptureActive:=2 else goto FlushSequence;
    4,2,3: begin
      if (Ch>='0') and (Ch<='9') then begin
        addcapture(Ch);
        TerminalState.CaptureActive:=4
      end else if Ch='=' then begin
      end else if Ch=';' then begin
        if TerminalState.CaptureActive=3 then goto FlushSequence
        else begin
          TerminalState.CaptureActive:=3;
          Inc(TerminalState.CaptureSlot);
          if TerminalState.CaptureSlot>5 then goto FlushSequence
        end
      end else begin
        ansicommand(Ch);
        resetcapture
      end
    end
  end;
  Exit;
FlushSequence:
  while popkey(Ch) do emitchar(Ch);
  resetcapture
end;

{ Sound two terminal bells. }
procedure beepbeep;
begin
  if Setup.SoundEffects then Sound(200);
  SendAnsiChar(#7);
  Delay(200);
  NoSound
end;

{ Write con using Intr. }
procedure writecon(Ch: Char);
var R: Registers;  { R for writecon }
begin
  if Ch=#10 then writeusr(Ch)
  else begin
    R.DL:=Ord(Ch);
    R.AH:=2;
    Intr($21,R)
  end;
  SendChar(Ch)
end;

{ Write one character directly to the output device. }
procedure directoutchar(Ch: Char);
var SavedChar: Char;  { Saved character for directoutchar }
begin
  if TerminalEmulation=5 then begin
    if Ch=RepeatChar then Inc(RepeatCount)
    else begin
      flushrepeat;
      RepeatChar:=Ch;
      RepeatCount:=1
    end
  end else if RepeatOn then SendChar(Ch)
  else if Setup.CelerityAnsi then ansiparse(Ch)
  else writecon(Ch)
end;

{ Update Stream.BufEnd and Stream.BufPos during directoutchars. }
function directoutchars(var Stream: TextRec): Integer;
var I: Word;
    Work: array[1..6] of Byte;  { Work table for directoutchars }
begin
  for I:=Stream.BufEnd to Stream.BufPos-1 do directoutchar(Stream.BufPtr^[I]);
  directoutchars:=0;
  Stream.BufEnd:=0;
  Stream.BufPos:=0
end;

{ Evaluate colorok using CurrentUser and UseColor. }
function colorok: Boolean;
begin
  colorok:=CurrentUser.UseColor and
    ((TerminalEmulation=2) or (TerminalEmulation=5) or (TerminalEmulation=4))
end;

{ Update Color and LastRemoteColor during ansifore. }
procedure ansifore(Foreground: Byte);
var Index: Integer;  { Index into ForegroundPalette }
    I: Byte;
    Color: Byte;  { Color for ansifore }
    Sequence: String[15];  { Sequence for ansifore }
begin
  if not colorok then TextColor(7)
  else begin
    TextColor(Foreground);
    Color:=TextAttr;
    if (Color=LastRemoteColor) or UserBreak then Exit;
    LastRemoteColor:=Color;
    if not Online or ModemOutLock then Exit;
    case TerminalEmulation of
      0: ;
      1: ;
      2: ;
      3,4: begin
        Sequence:=#27'[0';
        Index:=Color and 7;
        if Index<>7 then Sequence:=Sequence+';'+StrInt(ForegroundPalette[Index]);
        Index:=(Color shr 4) and 7;
        if Index<>0 then Sequence:=Sequence+';'+StrInt(ForegroundPalette[Index]+10);
        if (Color and 8)=8 then Sequence:=Sequence+';1';
        if (Color and $80)=$80 then Sequence:=Sequence+';5';
        Sequence:=Sequence+'m';
        for I:=1 to Length(Sequence) do SendChar(Sequence[I])
      end;
      5: begin
        SendChar(#22);
        SendChar(#1);
        SendChar(Chr(Color))
      end
    end
  end
end;

{ Update LastRemoteColor and Sequence during ansicolor. }
procedure ansicolor(Color: Word);
var Index: Integer;  { Index into AnsiPalette }
    I: Byte;
    Reserved: Byte;  { Reserved storage }
    Sequence: String[15];  { Sequence for ansicolor }
begin
  if not colorok then TextColor(7)
  else begin
    if Color=0 then begin end else TextAttr:=Lo(Color);
    
    if (Color=0) or (Color=LastRemoteColor) or UserBreak then Exit;
    LastRemoteColor:=Color;
    if not Online or ModemOutLock then Exit;
    case TerminalEmulation of
      0: ;
      1: ;
      2: ;
      3,4: begin
        Sequence:=#27'[0';
        Index:=Color and 7;
        if Index<>7 then Sequence:=Sequence+';'+StrInt(AnsiPalette[Index]);
        Index:=(Color shr 4) and 7;
        if Index<>0 then Sequence:=Sequence+';'+StrInt(AnsiPalette[Index]+10);
        if (Color and 8)=8 then Sequence:=Sequence+';1';
        if (Color and $80)=$80 then Sequence:=Sequence+';5';
        Sequence:=Sequence+'m';
        for I:=1 to Length(Sequence) do SendChar(Sequence[I])
      end;
      5: begin
        SendChar(#22);
        SendChar(#1);
        SendChar(Chr(Color))
      end
    end
  end
end;

begin
  resetcapture;
  TerminalBell:=beepbeep;
  GetScreenMode(ScreenMode);
  HoldRepeat:=False
end.
