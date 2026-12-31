{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit WINDOWS;
{Adapted from TCS 1.50 WINDOWS.PAS.}

interface

uses Crt, Overlay, Records, Vars, InitOvr, SYSAVAIL, TITLEPG, GENSUBS;

type
  WindowRec = record
    X1, Y1, X2, Y2, CX, CY, Color: Byte  { +0x00 X1 through color in WindowRec }
  end;

var
  Winds: array [0..3] of WindowRec;  { Working array [0..3] of WindowRec record }
  SavedMode: Word;  { Saved mode in WINDOWS }
  Split, InUse: Integer;  { Split and in use }
  TopActive: Boolean;  { Top active flag }

procedure ResetWindows;
procedure InitWind(N, NX1, NY1, NX2, NY2, NColor: Byte);
procedure InitWinds;
procedure GetCoor;
procedure UseWind(N: Byte);
procedure WholeScreen;
procedure Bottom;
procedure Top;
procedure SelectAuxWindow;
procedure SelectMainWindow;
procedure SetOutLock(B: Boolean);
procedure BottomLine;

implementation

{ Reset windows and update CheckBreak. }
procedure ResetWindows;
begin
  CheckBreak:=False;
  SavedMode:=LastMode;
  ScreenColumns:=Lo(WindMax)+1;
  ScreenRows:=Hi(WindMax)+1;
  GotoXY(1,ScreenRows);
  TextBackground(0);
  TextColor(15);
  TopActive:=False
end;

{ Initialize wind and update color. }
procedure initwind (n,nx1,ny1,nx2,ny2,ncolor:byte);
begin
  with winds[n] do begin
    x1:=nx1;
    y1:=ny1;
    x2:=nx2;
    y2:=ny2;
    cx:=1;
    cy:=1;
    color:=ncolor
  end
end;

{ Initialize winds and update SplitMode. }
procedure InitWinds;
begin
  ResetWindows;
  InitWind(0,1,1,ScreenColumns,ScreenRows,3);
  InitWind(1,1,ScreenRows-1,ScreenColumns,ScreenRows-1,Setup.SysopToolColor);
  InitWind(2,1,1,ScreenColumns,ScreenRows-1,15);
  InitWind(3,1,ScreenRows,ScreenColumns,ScreenRows,Setup.StatLineColor);
  SplitMode:=False;
  Split:=0;
  InUse:=0;
  Bottom
end;

{ Retrieve coor and update color. }
procedure getcoor;
begin
  with winds[inuse] do begin
    cx:=wherex;
    cy:=wherey;
    if cy<1 then cy:=1;
    if cy>(y2-y1)+1 then cy:=(y2-y1)+1;
    color:=TextAttr
  end
end;

{ Update inuse during usewind. }
procedure usewind (n:byte);
begin
  getcoor;
  inuse:=n;
  with winds[n] do begin
    window (x1,y1,x2,y2);
    if cy>y2 then cy:=y2-1;
    gotoxy (cx,cy);
    TextAttr:=color
  end
end;

{ Call usewind from wholescreen. }
procedure wholescreen;
begin
  usewind (0)
end;

{ Call usewind from bottom. }
procedure bottom;
begin
  usewind (2)
end;

{ Update TopActive during top. }
procedure top;
begin
  usewind (1);
  TopActive:=True
end;

{ Select aux window using UseWind. }
procedure SelectAuxWindow;
begin
  UseWind(4)
end;

{ Select main window using UseWind. }
procedure SelectMainWindow;
begin
  UseWind(2)
end;

{ Set outlock and update modemoutlock. }
procedure setoutlock (b:boolean);
begin
  modemoutlock:=b;
  if inuse=2 then usewind (2)
end;

{ Update RestoreMainWindow and OldWindow during BottomLine. }
procedure BottomLine;
var
  Baud: String;  { Serial connection speed }
  SavedAttr, OldWindow, Row: Byte;  { Saved attribute, old window and row for BottomLine }
  Megabytes: Real;  { Megabytes for BottomLine }
begin
  if TimeLock then settimeleft(LockedTime)
  else if SubLock then settimeleft(SubLockedTime);
  if RestoreMainWindow then begin
    WholeScreen;
    SelectMainWindow;
    RestoreMainWindow:=False
  end;
  if InUse=0 then Exit;
  if OnlineName='' then Exit;
  if StatusView=0 then Exit;
  OldWindow:=InUse;
  UseWind(3);
  Row:=1;
  TextColor(15);
  TextBackground(1);
  TextColor(Setup.StatLineColor and $F);
  TextBackground(Setup.StatLineColor shr 4);
  TextAttr:=Setup.StatLineColor;
  GotoXY(1,1);
  ClrEol;
  case StatusView of
    1: begin
      Write(Usr,OnlineName,' (',CurrentUser.RealName,')   Level ',CurrentUser.Level);
      Write(Usr,'  Points ',CurrentUser.udpoints)
    end;
    2: begin
      Megabytes:=CurrentUser.UpBytes_All/1024;
      Write(Usr,'Uploaded ',Megabytes:2:1,' megs    Downloaded ');
      Megabytes:=CurrentUser.DnBytes_All/1024;
      Write(Usr,Megabytes:2:1,' megs   Has ',CurrentUser.udpoints,' points')
    end;
    3: begin
      if ChatMode then begin
        Write(Usr,'CHAT');
        Write(Usr,' (',ChatPartner,')')
      end else begin
        Str(StatusBaud,Baud);
        if LocalCall then Baud:='[Local]'
        else Baud:='['+Baud+']';
        Write(Usr,Baud,'  ');
        Write(Usr,'Chat: ',SysopAvailStr,'  Toggles [');
        if TimeLock then Write(Usr,'TimeLock ');
        if SubLock then Write(Usr,'SubLock ');
        if ModemInLock then Write(Usr,'InLock ');
        if ModemOutLock then Write(Usr,'OutLock ');
        if TempSysop then Write(Usr,'TempSysop ');
        if TextTrap then Write(Usr,'Cap ');
        if PrinterEcho then Write(Usr,'Prn ');
        if Snoop then Write(Usr,'Snp ');
        if SysopNext then Write(Usr,'Sysop Next ');
        Write(Usr,' ]')
      end
    end;
    4: begin
      Write(Usr,'Heap Memory: ',MemAvail,'  Largest: ',MaxAvail,'  Overlay Buffer: ',OvrGetBuf);
      if OvrFlag1 then Write(Usr,' EMS');
      if OvrFlag2 then Write(Usr,' XMS')
    end;
    5: ;
  end;
  ClrEol;
  GotoXY(63,Row);
  Write(Usr,'[',TimeLeft,'/',timeontoday,'] ');
  GotoXY(72,Row);
  Write(Usr,timestr(now));
  if TempSysop then begin
    GotoXY(70,Row);
    Write(Usr,'*')
  end;
  UseWind(OldWindow)
end;

begin
end.
