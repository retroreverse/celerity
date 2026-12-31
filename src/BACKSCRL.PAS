{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit BACKSCRL;
{Celerity's disk-backed version of the TCS backscroll buffer.}

interface

uses Crt, Records, Vars, WinTTT5, SUBS1, WINDOWS, TITLEPG, GENSUBS;

type
  ScreenLine = array[1..160] of Byte;

var
  InScrollback: Boolean;  { In scrollback flag }
  ScrollOffset: LongInt;  { Scroll offset in BACKSCRL }
  ScreenLines: array[1..20] of ScreenLine;  { Screen lines table }
  PendingLines: Byte;  { Pending lines in BACKSCRL }
  BackScrlPad: Byte;  { Back scrl pad in BACKSCRL }
  SavedX, SavedY: Byte;  { Saved x and saved y }

procedure CaptureScrollLine;
procedure CaptureFullScreen;
procedure FlushScrollback;
procedure StartScrollback;
procedure DrawScrollback;
procedure EndScrollback;
procedure ScrollBackward;
procedure ScrollForward;

implementation

{ Update VideoLine and PendingLines during CaptureScrollLine. }
procedure CaptureScrollLine;
var
  VideoLine: ^ScreenLine;  { Pointer to video line storage }
  Line: ScreenLine;  { Line for CaptureScrollLine }
  Row: Byte;  { Row for CaptureScrollLine }
  F: File;  { File opened using Setup.Multi_Dir }
  Unused, Written: Word;  { Reserved storage }
begin
  Exit;
  VideoLine:=Ptr($B800,0);
  Move(VideoLine^,Line,SizeOf(Line));
  Inc(PendingLines);
  ScreenLines[PendingLines]:=Line;
  if PendingLines>=20 then begin
    Assign(F,Setup.Multi_Dir+'scrollb.'+strint(Setup.BBSNode));
    Reset(F,1);
    if IOResult<>0 then Rewrite(F,1);
    Seek(F,FileSize(F));
    BlockWrite(F,ScreenLines[1],SizeOf(Line),Written);
    close(F);
    PendingLines:=0
  end
end;

{ Update Row and VideoLine during CaptureFullScreen. }
procedure CaptureFullScreen;
var
  VideoLine: ^ScreenLine;  { Pointer to video line storage }
  Line: ScreenLine;  { Line for CaptureFullScreen }
  Row: Byte;
  F: File;  { File opened using Setup.Multi_Dir }
  Written: Word;  { Written for CaptureFullScreen }
begin
  Exit;
  for Row:=0 to Hi(WindMax) do begin
    VideoLine:=Ptr($B800,Row*SizeOf(Line));
    Move(VideoLine^,Line,SizeOf(Line));
    Inc(PendingLines);
    ScreenLines[PendingLines]:=Line;
    if PendingLines>=20 then begin
      Assign(F,Setup.Multi_Dir+'scrollb.'+strint(Setup.BBSNode));
      Reset(F,1);
      if IOResult<>0 then Rewrite(F,1);
      Seek(F,FileSize(F));
      BlockWrite(F,ScreenLines[1],SizeOf(Line)*20);
      close(F);
      PendingLines:=0
    end
  end
end;

{ Update Err and PendingScrollChars during FlushScrollback. }
procedure FlushScrollback;
var
  F: File;  { File opened using Setup.Multi_Dir }
  Err: Word;  { Error from ResetFile }
begin
  if PendingScrollChars=0 then Exit;
  Assign(F,Setup.Multi_Dir+'scroll.'+strint(Setup.BBSNode));
  Err:=ResetFile(F,1,2);
  if Err=5 then repeat
    close(F);
    Err:=ResetFile(F,1,2)
  until (Err<>5) or hungupon;
  if Err<>0 then Rewrite(F,1)
  else Seek(F,FileSize(F));
  BlockWrite(F,PendingScroll,PendingScrollChars);
  close(F);
  PendingScrollChars:=0
end;

{ Start scrollback and update ScreenOut. }
procedure StartScrollback;
var
  F: File;  { File opened using Setup.Multi_Dir }
  Err: Word;  { Error from ResetFile }
begin
  FlushScrollback;
  ScreenOut:=False;
  SaveScreen(2);
  WholeScreen;
  ClrScr;
  InScrollback:=True;
  Assign(F,Setup.Multi_Dir+'scroll.'+strint(Setup.BBSNode));
  Err:=ResetFile(F,1,2);
  if Err=5 then repeat
    close(F);
    Err:=ResetFile(F,1,2)
  until Err<>7;
  ScrollOffset:=FileSize(F);
  close(F)
end;

{ Draw scrollback and update ScrollOffset. }
procedure DrawScrollback;
var
  F: File;  { File opened using Setup.Multi_Dir }
  Count, I: Integer;  { Count and i for DrawScrollback }
  Buffer: array[1..256] of Char;  { Data read from F }
  SavedAttr: Word;  { Text attributes to restore }
  HotKeys: String;  { Hot keys for DrawScrollback }
begin
  if ScreenOut then StartScrollback;
  TextColor(7);
  TextBackground(0);
  Assign(F,Setup.Multi_Dir+'scroll.'+strint(Setup.BBSNode));
  Count:=ResetFile(F,1,2);
  if Count=5 then repeat
    close(F);
    Count:=ResetFile(F,1,2)
  until Count<>7;
  if FileSize(F)-256<ScrollOffset then ScrollOffset:=FileSize(F)-512;
  if ScrollOffset=-1 then ScrollOffset:=FileSize(F)-512;
  if ScrollOffset<0 then ScrollOffset:=0;
  Seek(F,ScrollOffset);
  ClrScr;
  I:=0;
  BlockRead(F,Buffer,SizeOf(Buffer),Count);
  while (WinTTT5.WhereY<=Hi(WindMax)) and (Count>0) do begin
    Inc(I);
    Write(Usr,Buffer[I]);
    if I>=Count then begin
      BlockRead(F,Buffer,SizeOf(Buffer),Count);
      I:=0
    end
  end;
  close(F);
  HotKeys:='';
  for I:=1 to ScrollKeyCount do with ScrollKeys[I] do
    if Command='#44' then
      case Key[1] of
        '^': HotKeys:=HotKeys+'  Control-'+Copy(Key,2,Length(Key)-1);
        'A': HotKeys:=HotKeys+'  Alt-'+Copy(Key,2,Length(Key)-1);
        'S': HotKeys:=HotKeys+'  Shift-'+Copy(Key,2,Length(Key)-1);
        else HotKeys:=HotKeys+'  '+Key
      end;
  SavedX:=WinTTT5.WhereX;
  SavedY:=WinTTT5.WhereY;
  TextBackground(1);
  TextColor(15);
  WinTTT5.GotoXY(1,25);
  Write(Usr,'    Exit Scrollback Buffer with: '+HotKeys);
  ClrEol;
  WinTTT5.GotoXY(1,1);
  ClrEol
end;

{ Update InScrollback and ScreenOut during EndScrollback. }
procedure EndScrollback;
begin
  if not InScrollback then Exit;
  InScrollback:=False;
  ScreenOut:=True;
  RestoreScreen(2);
  DisposeScreen(2)
end;

{ Scroll backward and update ScrollOffset. }
procedure ScrollBackward;
begin
  ScrollOffset:=ScrollOffset-256;
  if ScrollOffset<0 then ScrollOffset:=0;
  DrawScrollback
end;

{ Scroll forward and update ScrollOffset. }
procedure ScrollForward;
var
  F: File;  { Binary file handle for ScrollForward }
  Count, Err: Word;  { Count and error for ScrollForward }
  Filename: String;  { Filename for ScrollForward }
begin
  ScrollOffset:=ScrollOffset+256;
  DrawScrollback
end;

begin
end.
