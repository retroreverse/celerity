{ Idle screen and incoming calls. }
{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit WAITCALL;

interface

type Str15 = String[15];


function WaitForCall: Boolean;
function GoOnline(ConnectStr, StatusStr: Str15): Boolean;
procedure waitcalldummy;

implementation

uses Dos, APPORT, APPORT2, APUART, Records, Vars, TASKER, TITLEPG, GENSUBS, MODEM, MODEMCMD,
     SUBS1, CURSOR, FASTTTT5, KEYTTT5, CRT, WINTTT5, SYSAVAIL, CONFIGRT, USERRET,
     UTILLAUN, TERMIO, LANGTEXT, TOP10, ABOUT, MAILRET, INITOVR, XFERUTIL, MENUCMD,
     FILENET, INIT, GenTypes;

type
  Str24 = String[24];
  Str30 = String[30];
  Str80 = String[80];
  Str128 = String[128];

  TSeg = record
    X, Y, Color: Integer;  { +0x00 X, y and color in TSeg }
    Ch: Char;  { Character in TSeg }
  end;

  TPanel = record
    Keys: array[1..4] of Str24;  { +0x00 Keys entries in TPanel }
    Descs: array[1..4] of Str24;  { Descs entries in TPanel }
    B1, B2: Byte;  { B1 and b2 in TPanel }
  end;

  {Setup bytes the WFC screen reads that RECORDS.SetupType does not name.}
  TSetupView = record
    Pad1: array[0..421] of Byte;  { +0x00 Reserved space in TSetupView }
    WFCMode: Byte;  { Wfc mode in TSetupView }
    Pad2: array[423..1156] of Byte;  { Reserved space in TSetupView }
    Rates: array[1..22] of Str15;  { Rates entries in TSetupView }
  end;

  TRegView = record
    Name: String[33];  { +0x00 Name in TRegView }
    BBS: String[33];  { BBS in TRegView }
  end;

var
  SetupView: TSetupView absolute Setup;  { Setup view in WAITCALL }
  RegView: TRegView absolute RegisteredSysop;  { Reg view in WAITCALL }
  KbdFlags: Word absolute 64:23;  { Kbd flags in WAITCALL }

{ Run the idle screen and check for incoming calls. }
function WaitForCall: Boolean;
var
  Seg: array[1..30] of TSeg;  { Seg table for WaitForCall }
  Dir: Integer;  { Directory for WaitForCall }
  Colors: array[1..4] of Byte;  { Colors table for WaitForCall }
  Len: Byte;  { Length for WaitForCall }
  SparkSeg: array[1..20] of TSeg;  { Spark seg table for WaitForCall }
  SparkCount: Integer;  { Spark count for WaitForCall }
  Wander, RingFlag: Boolean;  { Wander and ring flag flag for WaitForCall }
  Refresh: Integer;  { Refresh for WaitForCall }
  ScreenSaved, CapsSave, ScrollSave, NumSave: Boolean;  { Screen saved, caps save, scroll save and number save flag for WaitForCall }
  Panels: array[1..5] of TPanel;  { Panels table for WaitForCall }
  RingShown: Boolean;  { Ring shown flag for WaitForCall }
  Cnt: Integer;
  MeterMax, MeterPos, MeterColor: Byte;  { Meter maximum, meter position and meter color for WaitForCall }
  Buf: array[1..4096] of Char;  { Buffer table for WaitForCall }
  ScrollTick: Byte;  { Scroll tick for WaitForCall }
  T1, T2, T3, T4, NextTime: LongInt;  { T1, t2, t3, t4 and next time for WaitForCall }
  Ticks: Integer;  { Ticks for WaitForCall }
  Unused1586: Integer;  { Reserved storage }
  ColorPhase, KeyPhase, PanelPhase: Byte;  { Color phase, key phase and panel phase for WaitForCall }
  Pct: Integer;  { Pct for WaitForCall }
  RegName: String[30];  { Reg name for WaitForCall }
  CreditPos: Integer;  { Credit position for WaitForCall }
  Key: Char;  { Key for WaitForCall }
  I, N: Integer;

  { Move worms and update Wander. }
  procedure MoveWorms;
  var
    Turn, I: Integer;  { Turn and i for MoveWorms }
    S: String;

    { Move back. }
    procedure MoveBack(var V: Integer; Horiz: Boolean);
    begin
      V := V - 1;
      if Horiz then begin
        if V < 1 then V := 80;
      end else
        if V < 1 then V := 25;
    end;

    { Move fwd. }
    procedure MoveFwd(var V: Integer; Horiz: Boolean);
    begin
      V := V + 1;
      if Horiz then begin
        if V > 80 then V := 1;
      end else
        if V > 25 then V := 1;
    end;

    { Update Turn and Dir for MoveWorms. }
    procedure Steer(var Pos, Target: TSeg; var Dir: Integer; Chase: Boolean);
    var
      DX, DY, Dist, R: Integer;  { Dx, dy, dist and r for Steer }
    begin
      Randomize;
      R := Random(200) + 1;
      if R <= 5 then Turn := -2
      else if R >= 195 then Turn := 2
      else if R <= 20 then Turn := -1
      else if R >= 180 then Turn := 1
      else if R = 100 then Turn := 4
      else Turn := 0;
      if Wander then Turn := 1;
      Dir := Dir + Turn;
      if Dir < 1 then Dir := Dir + 8;
      if Dir > 8 then Dir := Dir - 8;
      if Target.X <> -1 then begin
        DX := (40 - Pos.X) - (40 - Target.X);
        DY := (13 - Pos.Y) - (13 - Target.Y);
        if DX > 40 then DX := DX - 80;
        if DY > 13 then DY := DY - 25;
        if DX < -40 then DX := DX + 80;
        if DY < -13 then DY := DY + 25;
        Dist := Abs(DX) + Abs(DY);
        if (Dist < 20) and (Random(7) > 0) then begin
          Wander := False;
          R := Random(Abs(DY) + Dist);
          if Abs(DX) > R then begin
            if ((DX < 0) and Chase) or ((DX > 1) and not Chase) then
              MoveBack(Pos.X, True)
            else
              MoveFwd(Pos.X, True);
          end else if Abs(DY) + Abs(DX) > R then begin
            if ((DY < 0) and Chase) or ((DY > 0) and not Chase) then
              MoveBack(Pos.Y, False)
            else
              MoveFwd(Pos.Y, False);
          end else begin
            if ((DY < 0) and Chase) or ((DY > 1) and not Chase) then
              MoveBack(Pos.Y, False)
            else
              MoveFwd(Pos.Y, False);
            if ((DX < 0) and Chase) or ((DX > 1) and not Chase) then
              MoveBack(Pos.X, True)
            else
              MoveFwd(Pos.X, True);
          end;
          Exit;
        end;
      end;
      case Dir of
        1: begin MoveBack(Pos.X, True); MoveBack(Pos.Y, False); end;
        2: MoveBack(Pos.Y, False);
        3: begin MoveFwd(Pos.X, True); MoveBack(Pos.Y, False); end;
        4: MoveFwd(Pos.X, True);
        5: begin MoveFwd(Pos.X, True); MoveFwd(Pos.Y, False); end;
        6: MoveFwd(Pos.Y, False);
        7: begin MoveBack(Pos.X, True); MoveFwd(Pos.Y, False); end;
        8: MoveBack(Pos.X, True);
      end;
    end;

  begin
    if Random(1000) = 0 then Wander := True;
    if Wander then
      if Random(Len * 3) = 0 then Wander := False;
    WriteAT(Seg[1].X, Seg[1].Y, 0, 0, ' ');
    for I := 1 to Len do begin
      Seg[I].X := Seg[I + 1].X;
      Seg[I].Y := Seg[I + 1].Y;
      WriteAT(Seg[I].X, Seg[I].Y, Seg[I].Color, 0, Seg[I].Ch);
    end;
    Steer(Seg[Len + 1], SparkSeg[1], Dir, True);
    WriteAT(Seg[Len + 1].X, Seg[Len + 1].Y, 15, 0, #1);
    if (Random(3000) = 0) and (Len < 29) and (SparkSeg[1].X = -1) then begin
      SparkSeg[1].X := Random(80) + 1;
      SparkSeg[1].Y := Random(25) + 1;
      SparkCount := 0;
      SparkSeg[1].Ch := #229;
      case Random(4) + 1 of
        1: SparkSeg[1].Color := 6;
        2: SparkSeg[1].Color := 7;
        3: SparkSeg[1].Color := 8;
        4: SparkSeg[1].Color := 15;
      end;
    end;
    if (Random(10000) = 0) and (Len < 29) and (SparkSeg[1].X = -1) then begin
      case Random(5) of
        0: S := 'XnoisiV';
        1: S := '!taCdliW';
        2: S := 'draoBCP';
        3: S := '2noivilbO';
        4: S := 'DSL';
      end;
      SparkCount := Length(S);
      SparkSeg[SparkCount + 1].X := Random(80) + 1;
      SparkSeg[SparkCount + 1].Y := Random(25) + 1;
      SparkSeg[SparkCount + 1].Color := Random(15) + 1;
      SparkSeg[SparkCount + 1].Ch := #2;
      for I := 1 to Length(S) do begin
        SparkSeg[I].Ch := S[I];
        SparkSeg[I].X := SparkSeg[SparkCount + 1].X;
        SparkSeg[I].Y := SparkSeg[SparkCount + 1].Y;
        SparkSeg[I].Color := SparkSeg[SparkCount + 1].Color;
      end;
    end;
    if (SparkSeg[1].X <> -1) and (Random(4) > 0) then begin
      WriteAT(SparkSeg[1].X, SparkSeg[1].Y, 0, 0, ' ');
      for I := 1 to SparkCount do begin
        SparkSeg[I].X := SparkSeg[I + 1].X;
        SparkSeg[I].Y := SparkSeg[I + 1].Y;
        WriteAT(SparkSeg[I].X, SparkSeg[I].Y, SparkSeg[I].Color, 0, SparkSeg[I].Ch);
      end;
      I := Random(8);
      Steer(SparkSeg[SparkCount + 1], Seg[Len + 1], I, False);
      WriteAT(SparkSeg[SparkCount + 1].X, SparkSeg[SparkCount + 1].Y,
        SparkSeg[SparkCount + 1].Color, 0, SparkSeg[SparkCount + 1].Ch);
    end;
    if (Seg[Len + 1].X = SparkSeg[1].X) and (Seg[Len + 1].Y = SparkSeg[1].Y) then begin
      for I := 1 to SparkCount do begin
        SparkSeg[I].X := SparkSeg[I + 1].X;
        SparkSeg[I].Y := SparkSeg[I + 1].Y;
        SparkSeg[I].Ch := SparkSeg[I + 1].Ch;
        WriteAT(SparkSeg[I].X, SparkSeg[I].Y, SparkSeg[I].Color, 0, SparkSeg[I].Ch);
      end;
      Dec(SparkCount);
      if SparkCount < 0 then begin
        SparkSeg[1].X := -1;
        if Len < Random(35) then begin
          Inc(Len);
          Seg[Len + 1].X := Seg[Len].X;
          Seg[Len + 1].Y := Seg[Len].Y;
          Seg[Len].Ch := #9;
          Seg[Len].Color := Colors[Random(3) + 1];
          WriteAT(Seg[Len].X, Seg[Len].Y, Seg[Len].Color, 0, Seg[Len].Ch);
        end;
      end;
    end;
  end;

  { Set caps and update KbdFlags. }
  procedure SetCaps(On: Boolean);
  begin
    if On then KbdFlags := KbdFlags or $40
    else KbdFlags := KbdFlags and $BF;
  end;

  { Set number and update KbdFlags. }
  procedure SetNum(On: Boolean);
  begin
    if On then KbdFlags := KbdFlags or $20
    else KbdFlags := KbdFlags and $DF;
  end;

  { Set scroll and update KbdFlags. }
  procedure SetScroll(On: Boolean);
  begin
    if On then KbdFlags := KbdFlags or $10
    else KbdFlags := KbdFlags and $EF;
  end;

  { Set color. }
  procedure SetColor(C: Byte);
  begin
    TextColor(C);
    if Setup.Monochrome and (C < 8) and (C > 0) then TextColor(C + 8);
  end;

  { Update Setup.BaseAddr for WaitForCall. }
  function Ringing: Boolean;
  var
    Base, Code: Integer;  { Base and code for Ringing }
  begin
    if Setup.UseCom = 0 then
      Ringing := False
    else begin
      if Setup.BaseAddr[1] <> '$' then Setup.BaseAddr := '$' + Setup.BaseAddr;
      Val(Setup.BaseAddr, Base, Base);
      Ringing := (Port[Base + 6] and $40) = $40;
    end;
  end;

  { Show ring and update RingShown. }
  procedure ShowRing;
  begin
    if Ringing then begin
      GotoXY(62, 23);
      TextColor(Setup.WFC_Text1);
      Write(Usr, '® Ring Detected ¯');
      RingShown := True;
    end else if RingShown then begin
      GotoXY(62, 23);
      TextColor(Setup.WFC_Text1);
      Write(Usr, 'Waiting for Call ');
      RingShown := False;
    end;
  end;

  { Reset timers and update Refresh. }
  procedure ResetTimers;
  begin
    Refresh := 1;
    ScreenSaved := False;
    Ticks := -1;
    T4 := now;
    T3 := now;
    T2 := now;
    T1 := now;
    NextTime := now + 600;
  end;

  { Access modem.log in WaitForCall. }
  procedure ReceiveCall;
  var
    Unused: LongInt;
    S: Str128;
    T: Text;  { File opened using Setup.Node_Dir }
    Line: Str80;  { Line from datestr }

    { Evaluate Contains using upstring. }
    function Contains(Sub: Str15; S: Str80): Boolean;
    begin
      Contains := Pos(upstring(Sub), upstring(S)) > 0;
    end;

  begin
    StatusBaud := 0;
    LocalCall := False;
    TextColor(15);
    Online := True;
    S := '';
    Delay(1000);
    Delay(Setup.ConnectDelay * 100);
    while NumChars > 0 do S := S + GetChar;
    Line := datestr(now) + ' ' + timestr(now) + '>' + S + '< ';
    S := upstring(S);
    ConnectText := S;
    ErrorCorrectingConnection := False;
    ConnV32bis := False;
    ConnV32 := False;
    ConnV42 := False;
    ConnV42bis := False;
    ConnREL := False;
    ConnMNP5 := False;
    ConnHST := False;
    ConnLAPM := False;
    ErrorCorrectingConnection := Contains('ARQ', S);
    if Contains('V32BIS', S) then ConnV32bis := True
    else ConnV32 := Contains('V32', S);
    if Contains('V42BIS', S) then ConnV42bis := True
    else ConnV42 := Contains('V42', S);
    ConnHST := Contains('HST', S);
    ConnREL := Contains('REL', S);
    ConnMNP5 := Contains('MNP 5', S);
    ConnLAPM := Contains('LAPM', S);
    if Contains(SetupView.Rates[22], S) then StatusBaud := 256000
    else if Contains(SetupView.Rates[21], S) then StatusBaud := 144000
    else if Contains(SetupView.Rates[20], S) then StatusBaud := 128000
    else if Contains(SetupView.Rates[19], S) then StatusBaud := 115200
    else if Contains(SetupView.Rates[18], S) then StatusBaud := 57600
    else if Contains(SetupView.Rates[17], S) then StatusBaud := 38400
    else if Contains(SetupView.Rates[16], S) then StatusBaud := 33600
    else if Contains(SetupView.Rates[15], S) then StatusBaud := 31200
    else if Contains(SetupView.Rates[14], S) then StatusBaud := 28800
    else if Contains(SetupView.Rates[13], S) then StatusBaud := 26400
    else if Contains(SetupView.Rates[12], S) then StatusBaud := 24000
    else if Contains(SetupView.Rates[11], S) then StatusBaud := 21600
    else if Contains(SetupView.Rates[10], S) then StatusBaud := 19200
    else if Contains(SetupView.Rates[9], S) then StatusBaud := 16800
    else if Contains(SetupView.Rates[8], S) then StatusBaud := 14400
    else if Contains(SetupView.Rates[7], S) then StatusBaud := 12000
    else if Contains(SetupView.Rates[6], S) then StatusBaud := 9600
    else if Contains(SetupView.Rates[5], S) then StatusBaud := 7200
    else if Contains(SetupView.Rates[4], S) then StatusBaud := 4800
    else if Contains(SetupView.Rates[3], S) then StatusBaud := 2400
    else if Contains(SetupView.Rates[2], S) then StatusBaud := 1200
    else if Contains(SetupView.Rates[1], S) or Contains('CONNECT', S) then StatusBaud := 300;
    ArqConnect := False;
    ConnectParams := strlong(StatusBaud);
    if ErrorCorrectingConnection then ConnectParams := ConnectParams + '/ARQ';
    if ConnLAPM then ConnectParams := ConnectParams + '/LAPM';
    if ConnHST then ConnectParams := ConnectParams + '/HST';
    if ConnV32bis then ConnectParams := ConnectParams + '/V32bis';
    if ConnV42bis then ConnectParams := ConnectParams + '/V42bis';
    if ConnV32 then ConnectParams := ConnectParams + '/V32';
    if ConnV42 then ConnectParams := ConnectParams + '/V42';
    if ConnREL then ConnectParams := ConnectParams + '/REL';
    if ConnMNP5 then ConnectParams := ConnectParams + '/MNP 5';
    Line := Line + ConnectParams;
    Assign(T, Setup.Node_Dir + 'modem.log');
    Append(T);
    if IOResult <> 0 then begin
      Rewrite(T);
      Writeln(T, '     ' + systemname + ' Modem Log');
    end;
    Writeln(T, datestr(now), '  ', timestr(now), '  ', ConnectParams);
    Writeln(T, S);
    Writeln(T);
    TextClose(T);
    close(T);
    if Contains('FAX', S) or Contains('+FCO', S) or Contains('+FCON', S) then Halt(127);
    if Setup.LockDTERate then
      ConnectBaud := BaudRate(Setup.LockedDTERate)
    else
      SetBaud(StatusBaud);
    NodeStatus.Username := '<Unknown>';
    NodeStatus.ChatAvail := True;
    NodeStatus.ChatRequest := 0;
    setnodestatus(3);
    ClrScr;
    CursorOn(CurrentConferenceName[13]);
  end;

  { Show title and exit and update DirectVideo. }
  procedure ShowTitleAndExit;

    { Center the supplied text within the available width. }
    procedure Center(S: String);
    var
      I: Byte;
    begin
      for I := 1 to (80 - Length(S)) shr 1 do Write(Usr, ' ');
      Writeln(Usr, S);
    end;

  begin
    TextMode(LastMode);
    DirectVideo := systype in [0, 2];
    TextBackground(0);
    ClrScr;
    TextColor(8);
    Writeln(Usr, 'ÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍ');
    TextColor(15);
    case Setup.systemtype of
      0: begin
           Center('Celerity 2.04 - 05/17/96');
           Center('Celerity. n. [L. CELERITAS, from CELER, swift, quick.]');
           Center('Rapidity of motion; swiftness; speed.');
         end;
      1: begin
           Center('CAE 2.04 - 05/17/96');
           Center('CAE. n. [Hacker Coloquial, from Catfur/Ascii Express, transfer system.]');
           Center('Pass/No Pass transfer only system');
         end;
      2: begin
           Center('CAE/TAC 2.04 - 05/17/96');
           Center('CAE. n. [Hacker Coloquial, from Catfur/Ascii Express, transfer system.]');
           Center('TAC, adj. [Hacker Coloquial, from Total Access Control]');
           Center('Transfer system with user accounts.');
         end;
      3: begin
           Center('Alacrity 2.04 - 05/17/96');
           Center('Alacrity. n. [L. ALACRITAS, from ALACER, lively.]');
           Center('Promptitude; facility.');
         end;
    end;
    TextColor(8);
    Writeln(Usr, 'ÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍ');
    ansicolor(8);
    setnodestatus(1);
    Write(Output, TxtUsr(25));
    Halt(4);
  end;

  { Access status.dat and HISTORY.DAT in WaitForCall. }
  procedure DailyMaintenance;
  var
    HF: file of SystemHistoryRec;  { File opened using Setup.Data_Dir }
    History: SystemHistoryRec;  { Data written to HF }
    Status: SystemCallsRec;  { Data written to SF }
    Err: Word;  { Error from ResetFile }
    I: Integer;
    Diff: LongInt;  { Diff from datepart }
    SF: file of SystemCallsRec;  { File opened using Setup.Main_Dir }
  begin
    Assign(SF, Setup.Main_Dir + 'status.dat');
    Err := ResetFile(File(SF), 140, 18);
    if Err = 2 then begin
      Rewrite(SF);
      Status.CallsToday := 0;
      Status.TotalCalls := 0;
      Status.CallsYesterday := 0;
      Status.TotalDaysUp := 0;
      Status.DateFirstOnline := now;
      for I := 0 to Setup.bbsnode do Write(SF, Status);
      close(SF);
      Exit;
    end;
    I := 0;
    if Err = 5 then
      repeat
        Inc(I);
        Delay(10);
        close(SF);
        Err := ResetFile(File(SF), 140, 18);
      until Err = 0;
    Seek(SF, 0);
    Read(SF, Status);
    Diff := datepart(now) - datepart(Status.TodaysDateTime);
    if (Copy(datestr(now), 4, 2) <> Copy(datestr(Status.TodaysDateTime), 4, 2))
      and (Diff > 0) then begin
      if Copy(datestr(Status.TodaysDateTime), 1, 2) <> Copy(datestr(now), 1, 2) then begin
        ClearTopTen(2);
        ClearTopTen(4);
        ClearTopTen(6);
      end;
      Assign(HF, Setup.Data_Dir + 'HISTORY.DAT');
      if not exist(Setup.Data_Dir + 'HISTORY.DAT') then
        Rewrite(HF)
      else
        repeat
          close(HF);
          Err := ResetFile(File(HF), 43, 2);
        until Err = 0;
      if Err = 0 then begin
        Seek(HF, FileSize(HF));
        History.calls := 0;
        History.posts := 0;
        History.feedback := 0;
        History.email := 0;
        History.newusers := 0;
        History.uploads := 0;
        History.downloads := 0;
        History.daynumber := Status.TotalDaysUp;
        History.date := datestr(now);
        History.netmaid := False;
        History.temp1 := 0;
        History.temp2 := 0;
        History.temp3 := 0;
        History.temp4 := 0;
        History.temp5 := 0;
        Write(HF, History);
        close(HF);
      end;
      Status.TodaysDateTime := now;
      Status.CallsYesterday := Status.CallsToday;
      Status.CallsToday := 0;
      Status.TodaysDateTime := now;
      Inc(Status.TotalDaysUp);
      Seek(SF, 0);
      Write(SF, Status);
    end;
    close(SF);
    if ReadStatus(Status, Setup.bbsnode) then begin
      Diff := datepart(now) - datepart(Status.TodaysDateTime);
      if (Copy(datestr(now), 4, 2) <> Copy(datestr(Status.TodaysDateTime), 4, 2))
        and (Diff > 0) then begin
        Status.TodaysDateTime := now;
        Status.CallsYesterday := Status.CallsToday;
        Status.CallsToday := 0;
        Status.TodaysDateTime := now;
        Inc(Status.TotalDaysUp);
        WriteStatus(Status, Setup.bbsnode);
      end;
    end;
  end;

  { Access Door.bat and main.bat in WaitForCall. }
  procedure DoTimedEvent;
  var
    tf: Text;  { File opened using Setup.Node_Dir }
  begin
    ClrScr;
    Writeln(Usr, 'Executing timed event: ', Setup.EventBatch);
    Writeln(Usr);
    Assign(tf, Setup.Node_Dir + 'Door.bat');
    Rewrite(tf);
    Writeln(tf, Setup.EventBatch);
    Writeln(tf, 'cd ' + Copy(Setup.Node_Dir, 1, Length(Setup.Node_Dir) - 1));
    Writeln(tf, 'main.bat');
    TextClose(tf);
    SetOffHook(False);
    Halt(3);
  end;

  { Access Door.bat and backup.bat in WaitForCall. }
  procedure DoAutoBackup;
  var
    tf: Text;  { File opened using Setup.Node_Dir }
  begin
    ClrScr;
    Writeln(Usr, 'Executing Auto-backup');
    Writeln(Usr);
    Assign(tf, Setup.Node_Dir + 'Door.bat');
    Rewrite(tf);
    Writeln(tf, 'call ' + Setup.Node_Dir + 'backup.bat');
    Writeln(tf, 'cd ' + Copy(Setup.Node_Dir, 1, Length(Setup.Node_Dir) - 1));
    TextClose(tf);
    SetOffHook(False);
    Halt(3);
  end;

  { Update ColorPhase for WaitForCall. }
  procedure RainbowWrite(S: Str128);
  var
    J, I: Integer;
  begin
    if Setup.Monochrome then begin
      for I := 1 to Length(S) do begin
        Inc(ColorPhase);
        case ColorPhase of
          1: SetColor(8);
          2: SetColor(7);
          3: begin
               SetColor(15);
               ColorPhase := 0;
             end;
        end;
        Write(Usr, S[I]);
      end;
    end else
      for I := 1 to Length(S) do begin
        ColorPhase := ColorPhase + 1;
        if ColorPhase > 15 then ColorPhase := 1;
        SetColor(ColorPhase);
        Write(Usr, S[I]);
      end;
  end;

  { Build credits and update BufPos. }
  procedure BuildCredits;
  var
    S: String;
    Unused: Integer;
    BufPos: Integer;  { Buffer position for BuildCredits }

    { Add text. }
    procedure AddText(S: String; Pad: Word);
    var
      I: Byte;
    begin
      for I := 1 to Length(S) do begin
        Inc(BufPos);
        Buf[BufPos] := S[I];
      end;
      if Pad > 0 then
        for I := 1 to Pad do begin
          Inc(BufPos);
          Buf[BufPos] := ' ';
        end;
    end;

  begin
    FillChar(Buf, 4096, ' ');
    BufPos := 0;
    AddText(' ', 400);
    AddText(systemname + ' has been brought to you by the following people:', 40);
    AddText('Author:  Brendon Woirhaye', 12);
    AddText('Co-Author:  Dave Hicks', 80);
    AddText('Additional code by Greg DeCicco, Robert Enquist, Robert Carrico  ', 80);
    AddText('Valued Assistance: Robert Enquist, Steve Rosin, Jim Carter, Adrian Kwong, Greg DeCicco', 80);
    AddText('Special Thanks To: ', 0);
    if RegisteredSysop <> '' then
      AddText(RegisteredSysop + ' of ' + RegView.BBS + ' and ', 0);
    AddText('All the other Celerity sysops, ', 0);
    AddText('and a host of thousands of users for suggestions, feedback, and ideas', 0);
    AddText(' which have gone into making Celerity as great as it is.   ', 90);
    AddText('Celerity BBS     Copyright 1990, 1992 by Brendon Woirhaye and Dave Hicks', 90);
    AddText('Technical Support BBS:     Terrapin Station     818-455-0065   ', 30);
    AddText('Any resemblence to lesser BBS software, living or dead, is purely coincidental', 120);
    AddText('Remember . . . ZIP ads are lame, lame, LAME!', 200);
    AddText(#0#0#0#0#0#0#0#0#0#0#0, 100);
    CreditPos := 1;
  end;

  { Scroll credits and update ScrollTick. }
  procedure ScrollCredits;
  var
    I: Word;
  begin
    Inc(ScrollTick);
    if ScrollTick < 2 then Exit;
    ScrollTick := 0;
    TextColor(2);
    GotoXY(3, 11);
    for I := CreditPos to CreditPos + 75 do
      if Buf[CreditPos + I] <> #0 then
        Write(Usr, Buf[CreditPos + I])
      else
        CreditPos := 0;
    Inc(CreditPos);
    if Buf[CreditPos] = #0 then CreditPos := 1;
    if Buf[CreditPos + 85] = #7 then CreditPos := 1;
    if CreditPos > 4011 then CreditPos := 1;
  end;

  { Draw meter and update MeterMax. }
  procedure DrawMeter;
  var
    I, N, J: Integer;
    R: Real;  { R for DrawMeter }
  begin
    GotoXY(2, 4);
    TextColor(Setup.WFC_Text2);
    Write(Usr, #16);
    TextColor(Setup.WFC_Text1);
    R := Pct;
    R := R * 0.76;
    N := Abs(Round(R));
    if N > 76 then N := 76;
    for I := 1 to 76 - N do Write(Usr, #178);
    for I := 1 to N do Write(Usr, #176);
    TextColor(Setup.WFC_Text2);
    MeterMax := 76 - N;
    MeterPos := 0;
    MeterColor := Setup.WFC_Text1;
    Write(Usr, #17);
  end;

  { Update MeterPos and MeterColor for WaitForCall. }
  procedure AnimateMeter;
  var
    I: Integer;
  begin
    if Refresh = 1 then begin
      GotoXY(3, 4);
      TextColor(MeterColor);
      Inc(MeterPos);
      Inc(MeterPos);
      Inc(MeterPos);
      if MeterPos > MeterMax then MeterPos := MeterMax;
      for I := 1 to MeterPos do Write(Usr, #178);
      if MeterPos >= MeterMax then begin
        MeterPos := 0;
        if MeterColor = Setup.WFC_Text1 then
          MeterColor := Setup.WFC_Border
        else
          MeterColor := Setup.WFC_Text1;
        for I := MeterMax to 75 do Write(Usr, #176);
      end;
      NoSound;
    end;
  end;

  { Update Start for WaitForCall. }
  procedure DoNetEvent;
  var
    Start: LongInt;  { Start for DoNetEvent }
  begin
    SetColor(7);
    repeat
      SetOffHook(True);
      ClrScr;
      Hangup;
      SetOffHook(False);
      Start := timer;
      ClrScr;
      while timer = Start do begin
        GotoXY(37, 11);
        SetColor(15);
        Write(Usr, '<');
        RainbowWrite('Pause');
        SetColor(15);
        Write(Usr, '>');
        slicedelay(50);
        GotoXY(32, 13);
        SetColor(7);
        Write(Usr, 'Attempting to Net');
        if keyhit then Exit;
      end;
    until not withintime(Setup.netbegin, Setup.netend);
    SetOffHook(False);
    Halt(0);
  end;

  { Update status using Caller.log. }
  procedure UpdateStatus;
  var
    Unused1: String[23];  { Reserved storage }
    Err, Mins: Integer;  { Error and mins for UpdateStatus }
    Unused2: LongInt;  { Reserved storage }
    Unused3: String;  { Reserved storage }
    F: file of CallerLogRec;  { File opened using Setup.Data_Dir }
    Rec: CallerLogRec;  { Data read from F }
  begin
    TextColor(Setup.WFC_Text1);
    Mins := timetill(Setup.EventTime);
    GotoXY(43, 18);
    if Mins <> 1440 then begin
      if Mins < 60 then begin
        if Refresh = 1 then Write(Usr, 'Batch Event in ', Mins, ' minutes.');
        if Mins = 0 then DoTimedEvent;
      end else
        if Refresh = 1 then Write(Usr, 'Batch Event At   ù ', Setup.EventTime);
    end else
      if Refresh = 1 then Write(Usr, 'Batch Event      ù Disabled');
    GotoXY(43, 17);
    Mins := timetill(Setup.BackTime);
    if Mins <> 1440 then begin
      if Mins < 60 then begin
        if Refresh = 1 then Write(Usr, 'Auto-backup in ', Mins, ' minutes.');
        if Mins < 2 then DoAutoBackup;
      end else
        if Refresh = 1 then Write(Usr, 'Auto-Backup At   ù ', Setup.BackTime);
    end else
      if Refresh = 1 then Write(Usr, 'Auto-Backup      ù Disabled');
    GotoXY(43, 16);
    Mins := timetill(Setup.netbegin);
    if (Mins <> 1440) and Setup.UseNet and not Setup.NetHost then begin
      if Refresh = 1 then ;
      if withintime(Setup.netbegin, Setup.netend) then DoNetEvent;
    end;
    if Refresh = 0 then Exit;
    if Carrier or keyhit then Exit;
    GotoXY(43, 21);
    TextColor(Setup.WFC_Text1);
    Write(Usr, 'Time and Date    ù ');
    Write(Usr, timestr(now));
    Write(Usr, ' ');
    Write(Usr, datestr(now));
    Assign(F, Setup.Data_Dir + 'Caller.log');
    Err := ResetFile(File(F), 76, 2);
    if Err <> 0 then
      close(F)
    else begin
      Seek(F, 0);
      Read(F, Rec);
      close(F);
    end;
    GotoXY(4, 13);
    Write(Usr, '                          ');
    GotoXY(4, 13);
    TextColor(Setup.WFC_Text1);
    Write(Usr, 'Last Call: ', Copy(Rec.UserName + blankline, 1, 25));
    GotoXY(4, 14);
    Write(Usr, '                          ');
    GotoXY(4, 14);
    if Rec.Speed > 0 then
      Write(Usr, 'Node #', Rec.NodeNumber, ' at ', Rec.Speed, 'bps.  ', timestr(Rec.TimeofCall))
    else
      Write(Usr, 'Node #', Rec.NodeNumber, ' Logged in locally.  ', timestr(Rec.TimeofCall));
    for Mins := WhereX to 39 do Write(Usr, ' ');
    GotoXY(1, 1);
  end;

  { Show chat status. }
  procedure ShowChatStatus;
  var
    Unused: Str15;
    S: Str15;
  begin
    S := SysopAvailStr;
    while Length(S) < 12 do S := S + ' ';
    if Refresh = 0 then Exit;
    GotoXY(43, 22);
    TextColor(Setup.WFC_Text1);
    Write(Usr, 'Chat Status      ù ');
    Write(Usr, S);
  end;

  { Write free space using Intr. }
  procedure WriteFreeSpace;
  var
    Regs: Registers;  { Regs for WriteFreeSpace }
    Drive: Integer;  { Drive for WriteFreeSpace }
    TempFree, CSize, Free, Total, X: Real;  { Temporary free, c size, free, total and x for WriteFreeSpace }
    I: Integer;

    { Evaluate ToReal for WriteFreeSpace. }
    function ToReal(W: Integer): Real;
    begin
      if W >= 0 then
        ToReal := W
      else
        ToReal := W + 65536.0;
    end;

  begin
    Free := 0;
    Total := 0;
    if Length(Setup.ScanDrives) < 10 then
      Setup.ScanDrives := Copy(Setup.ScanDrives + '           ', 1, 10);
    for I := 1 to 10 do
      if Setup.ScanDrives[I] in ['A'..'Z', 'a'..'z'] then begin
        Drive := Ord(UpCase(Setup.ScanDrives[I])) - 64;
        Regs.AH := $1C;
        Regs.DL := Drive;
        Intr($21, Regs);
        if Mem[Regs.DS:Regs.BX] = $F8 then begin
          Regs.AH := $36;
          Regs.DL := Drive;
          Intr($21, Regs);
          CSize := ToReal(Regs.AX) * ToReal(Regs.CX);
          X := ToReal(Regs.DX) * CSize / 1024;
          Total := X / 1000 + Total;
          TempFree := ToReal(Regs.BX) * CSize / 1024;
          Free := TempFree / 1000 + Free;
          Pct := Trunc(Free / Total * 100);
          TextColor(Setup.WFC_Text1);
          GotoXY(43, 20);
          Write(Usr, 'Free Storage     ù ');
          Write(Usr, streal(Free), ' megs (', Pct, '%) ');
        end;
      end;
  end;

  { Show BBS name. }
  procedure ShowBBSName;
  var
    S: String;
  begin
    TextColor(Setup.WFC_Text2);
    S := '® ' + Setup.shortname + ' ¯';
    GotoXY(40 - Length(S) shr 1, 2);
    Write(Usr, S);
  end;

  { Show reg number. }
  procedure ShowRegNum;
  begin
    GotoXY(64, 2);
    TextColor(Setup.WFC_Text1);
    Write(Usr, 'Serial: ');
    Write(Usr, RegistrationNumber);
  end;

  { Draw panel. }
  procedure DrawPanel(Items: TPanel; Col: Byte);
  var
    X, I: Byte;
  begin
    case Col of
      $FF: X := 3;
      254: X := 29;
      253: X := 55;
    else
      X := Col;
    end;
    if Refresh = 1 then
      for I := 1 to 4 do begin
        GotoXY(X, I + 5);
        TextColor(Setup.WFC_Panel1);
        Write(Usr, Items.Keys[I]);
        TextColor(Setup.WFC_Panel2);
        Write(Usr, Items.Descs[I], ' ');
      end;
  end;

  { Update OutA and OutB for WaitForCall. }
  procedure SplitPair(A, B: Str30; var OutA, OutB: Str30);
  var
    I: Byte;
  begin
    OutA := A;
    OutB := B;
    for I := Length(A) + Length(B) to 22 do OutA := OutA + '.';
  end;

  { Show stats using ReadHistory. }
  procedure ShowStats;
  var
    Avg: Real;  { Avg for ShowStats }
    A, B, C, D, I: Integer;
    Unused1: LongInt;  { Reserved storage }
    S: Str15;
    Unused2: String[31];  { Reserved storage }
    History: SystemHistoryRec;  { Working SystemHistoryRec record }
    Status: SystemCallsRec;  { Working SystemCallsRec record }
  begin
    ReadHistory(History);
    if ReadStatus(Status, 0) then ;
    CountUsers(A, B, C, D);
    S := strint(C) + '/' + strint(A) + '/' + strint(B) + '/' + strint(D) + '%';
    with Panels[1] do begin
      SplitPair('Today''s Calls', strint(History.calls), Keys[1], Descs[1]);
      SplitPair('Today''s Downloads', strint(History.downloads), Keys[2], Descs[2]);
      SplitPair('Today''s Uploads', strint(History.uploads), Keys[3], Descs[3]);
      SplitPair('Today''s Posts', strint(History.posts), Keys[4], Descs[4]);
      B1 := 3;
      B2 := 11;
    end;
    with Panels[2] do begin
      SplitPair('Days Online', commastr(strlong(Status.TotalDaysUp)), Keys[1], Descs[1]);
      SplitPair('System Calls', commastr(strlong(Status.TotalCalls)), Keys[2], Descs[2]);
      if Status.TotalDaysUp > 0 then begin
        Avg := Round(Status.TotalCalls * 10 / Status.TotalDaysUp) / 10;
        SplitPair('Average Calls/Day', streal(Avg), Keys[4], Descs[4]);
      end else
        SplitPair('Average Calls/Day', 'N/A', Keys[4], Descs[4]);
      B1 := 4;
      B2 := 12;
    end;
    if ReadStatus(Status, Setup.bbsnode) then ;
    SplitPair('19200kbps+ Calls', commastr(strlong(Status.Calls19200 + Status.Calls21600 +
      Status.Calls24000 + Status.Calls26400 + Status.Calls28800 + Status.CallsFiler +
      Status.CallsNetwork)), Panels[2].Keys[3], Panels[2].Descs[3]);
    with Panels[3] do begin
      SplitPair('BBS Node', strint(Setup.bbsnode), Keys[1], Descs[1]);
      SplitPair('Days Online', commastr(strlong(Status.TotalDaysUp)), Keys[2], Descs[2]);
      SplitPair('Node Calls', commastr(strlong(Status.TotalCalls)), Keys[3], Descs[3]);
      if Status.TotalDaysUp > 0 then begin
        Avg := Round(Status.TotalCalls * 10 / Status.TotalDaysUp) / 10;
        SplitPair('Average Calls/Day', streal(Avg), Keys[4], Descs[4]);
      end else
        SplitPair('Average Calls/Day', 'N/A', Keys[4], Descs[4]);
      B1 := 2;
      B2 := 10;
    end;
    with Panels[4] do begin
      if Length(Setup.ScanDrives) < 10 then
        Setup.ScanDrives := Copy(Setup.ScanDrives + '           ', 1, 10);
      for I := 1 to 4 do
        if Setup.ScanDrives[I] in ['A'..'Z', 'a'..'z'] then
          SplitPair('Drive ' + Setup.ScanDrives[I] + ':',
            commastr(strlong(drivefree(Setup.ScanDrives[I]) div 1024)) + 'K',
            Keys[I], Descs[I])
        else
          SplitPair('', '', Keys[I], Descs[I]);
      B1 := 5;
      B2 := 13;
    end;
    with Panels[5] do begin
      SplitPair('Messages Posted', strint(Status.TotalMessages), Keys[1], Descs[1]);
      SplitPair('New Sysop E-Mail', strint(getnummail(RegisteredSysop)), Keys[2], Descs[2]);
      SplitPair('Users', S, Keys[3], Descs[3]);
      SplitPair('Version Date', '05/17/96', Keys[4], Descs[4]);
      B1 := 7;
      B2 := 15;
    end;
  end;

  { Show nodes using nodelist.nod. }
  procedure ShowNodes;
  var
    I: Byte;
    F: file of NodeIDRec;  { File opened using Setup.Multi_Dir }
    Rec: NodeIDRec;  { Data read from F }
    S: String;
    Count: Byte;  { Count from FileSize }
  begin
    GotoXY(43, 13);
    TextColor(Setup.WFC_Text1);
    Write(Usr, 'Press Alt-H for Notes Screen    ');
    if EvaluationKey or (Setup.bbsnode = 0) then Exit;
    Assign(F, Setup.Multi_Dir + 'nodelist.nod');
    Reset(F);
    if IOResult <> 0 then begin
      close(F);
      Exit;
    end;
    Count := FileSize(F);
    if Count > 8 then Count := 8;
    for I := 1 to Count do begin
      Seek(F, I);
      Read(F, Rec);
      if Rec.Activity <> 0 then begin
        GotoXY(3, I + 15);
        TextColor(Setup.WFC_Text1);
        case Rec.Activity of
          0: S := 'Unknown ';
          1: S := 'Down    ';
          2: S := 'WFC     ';
          3: S := 'Login   ';
          4: S := 'Main    ';
          5: S := 'Message ';
          6: S := 'Xfer    ';
          7: S := 'Xfering ';
          8: S := 'M-Chat  ';
          9: S := 'S-Chat  ';
          10: S := 'New User';
          11: S := 'QWK     ';
          12: S := 'In Door ';
          13: S := 'Entering';
          14: S := 'D-Chat  ';
          15: S := 'Link    ';
          16: S := 'Network ';
          17: S := 'Sysop   ';
          18: S := 'FileMgmt';
          19: S := 'Editor  ';
          20: S := 'Confer  ';
          21: S := 'Email   ';
        end;
        if Rec.Activity > 3 then
          S := S + ' [' + Copy(Rec.Username + blankline, 1, 17) + ']'
        else
          S := S + '                     ';
        Write(Usr, strint(I) + ' ' + Copy(timestr(Rec.Update), 1, 5) + ' ');
        TextColor(Setup.WFC_Text2);
        Write(Usr, S);
      end;
    end;
    close(F);
  end;

  { Show help panel and update Setup.BaseAddr. }
  procedure ShowHelpPanel;
  var
    I: Byte;
    Base, Code: Integer;  { Base and code for ShowHelpPanel }
    Free: LongInt;  { Free from drivefree }
  begin
    for I := 16 to 23 do begin
      GotoXY(3, I);
      Write(Usr, '                                     ');
    end;
    case SetupView.WFCMode of
      1: begin
           GotoXY(43, 13);
           TextColor(Setup.WFC_Text1);
           Write(Usr, 'Press Alt-H for Multinode Screen');
           GotoXY(4, 16);
           Write(Usr, 'F1   Force Net Call');
           GotoXY(4, 17);
           Write(Usr, 'F2   Exit System');
           GotoXY(4, 18);
           Write(Usr, 'F3   Send Carrier');
           GotoXY(4, 19);
           Write(Usr, 'F4   Instant Login');
           GotoXY(4, 20);
           Write(Usr, 'F5   Online Tools');
           GotoXY(4, 21);
           Write(Usr, 'F8   Go Offhook');
           GotoXY(4, 22);
           Write(Usr, 'F9   Sysop Options');
           GotoXY(4, 23);
           Write(Usr, 'F10  Log On');
         end;
      0: begin
           GotoXY(43, 13);
           TextColor(Setup.WFC_Text1);
           Write(Usr, 'Press Alt-H for Help Screen     ');
           if Setup.BaseAddr[1] <> '$' then Setup.BaseAddr := '$' + Setup.BaseAddr;
           Val(Setup.BaseAddr, Base, Code);
           TextColor(Setup.WFC_Text1);
           GotoXY(4, 16);
           if Setup.UseCom <> 0 then begin
             Write(Usr, 'SIO Chip: ', UartTypeString[ClassifyUart(Base, True)]);
             if FifoStatus(Base) then Write(Output, ' [BUFFERED]');
           end;
           GotoXY(4, 17);
           if Setup.UseCom = 0 then
             Write(Usr, 'No modem driver in use')
           else
             Write(Usr, 'Using internal modem driver');
           Free := drivefree(Setup.CelNet_Dir);
           if Free < 5000000 then begin
             GotoXY(4, 18);
             TextColor(Setup.WFC_Text2);
             if Free < 2000000 then
               Write(Usr, 'Critical drive space on ', UpCase(Setup.CelNet_Dir[1]))
             else
               Write(Usr, 'Very low drive space on ', UpCase(Setup.CelNet_Dir[1]));
           end;
           Free := drivefree(Setup.Temp_Dir);
           if Free < 10000000 then begin
             GotoXY(4, 19);
             TextColor(Setup.WFC_Text2);
             if Free < 5000000 then
               Write(Usr, 'Critical drive space on ', UpCase(Setup.Temp_Dir[1]))
             else
               Write(Usr, 'Very low drive space on ', UpCase(Setup.Temp_Dir[1]));
           end;
           GotoXY(4, 20);
           TextColor(Setup.WFC_Text1);
           Write(Usr, 'OpEnv: ', OSName);
           GotoXY(4, 21);
           Write(Usr, OvrFinalSize, ' bytes in Overlay');
           if OvrFlag1 then Write(Usr, ' + EMS');
           if OvrFlag2 then Write(Usr, ' + XMS');
           RegName := RegisteredSysop;
           if (RegName = '') or (RegView.BBS = '') then begin
             TextColor(Setup.WFC_Text2);
             GotoXY(4, 22);
           end;
           if daystoexpire < 10 then begin
             TextColor(Setup.WFC_Text2);
             GotoXY(4, 22);
             Write(Usr, 'Celerity expires in ', daystoexpire, ' days.');
           end;
           if RegistrationNumber[2] = '0' then RegName := '<Unregistered>';
           GotoXY(4, 23);
           TextColor(Setup.WFC_Text1);
           Write(Usr, 'Registered to: ');
           Write(Usr, RegName);
         end;
      2: ShowNodes;
    end;
  end;

  { Draw the waiting screen from the embedded character data. }
  procedure DrawWFCScreen;
  var
    Unused: array[1..8] of Byte;
    S: String;
  begin
    setscreen(11);
    Window(1, 1, 80, 25);
    GotoXY(1, 1);
    CursorOff(CurrentConferenceName[13]);
    TextBackground(Setup.WFC_Back);
    TextColor(Setup.WFC_Border);
    BuildCredits;
    Write(Usr, 'ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÂÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÂÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿');
    Write(Usr, '³                ³                                           ³                 ³');
    Write(Usr, 'ÃÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÁÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÁÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ´');
    Write(Usr, '³                                                                              ³');
    Write(Usr, 'ÃÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄþ25%þÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄþ50%þÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄþ75%þÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ´');
    Write(Usr, '³                                                                              ³');
    Write(Usr, '³                                                                              ³');
    Write(Usr, '³                                                                              ³');
    Write(Usr, '³                                                                              ³');
    Write(Usr, 'ÃÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ´');
    Write(Usr, '³Ý                                                                            Þ³');
    Write(Usr, 'ÃÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÂÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ´');
    Write(Usr, '³                                      ³                                       ³');
    Write(Usr, '³                                      ³  Press Alt-A to Toggle Chat Status    ³');
    Write(Usr, 'ÃÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÅÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ´');
    Write(Usr, '³                                      ³                                       ³');
    Write(Usr, '³                                      ³                                       ³');
    Write(Usr, '³                                      ³                                       ³');
    Write(Usr, '³                                      ³                                       ³');
    Write(Usr, '³                                      ³                                       ³');
    Write(Usr, '³                                      ³                                       ³');
    Write(Usr, '³                                      ³                                       ³');
    Write(Usr, '³                                      ³                                       ³');
    Write(Usr, 'ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÁÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ');
    GotoXY(18, 5);
    TextColor(1);
    Write(Usr, 'þ   þ');
    GotoXY(38, 5);
    Write(Usr, 'þ   þ');
    GotoXY(58, 5);
    Write(Usr, 'þ   þ');
    TextColor(2);
    GotoXY(19, 5);
    Write(Usr, '25%');
    GotoXY(39, 5);
    Write(Usr, '50%');
    GotoXY(59, 5);
    Write(Usr, '75%');
    GotoXY(43, 23);
    TextColor(Setup.WFC_Text1);
    Write(Usr, 'Modem            ù ');
    Write(Usr, 'Waiting for Call');
    ShowBBSName;
    ShowChatStatus;
    ShowStats;
    ShowRegNum;
    UpdateStatus;
    WriteFreeSpace;
    DrawMeter;
    ShowHelpPanel;
    case systype of
      0: ;
      2: ;
    else
      begin
        TextColor(2);
        case systype of
          1: S := 'DesqView';
          3: S := 'Windows';
          4: S := 'OS/2';
        end;
        S := S + ' Optimizations In Effect - Animation Curtailed';
        GotoXY(40 - Length(S) shr 1, 11);
        Write(Usr, S);
      end;
    end;
  end;

  { Update YieldInterval and Ticks for WaitForCall. }
  function Waiting: Char;
  var
    Unused: Integer;
    Key: Char;  { Key for Waiting }
    KeyCode: Byte;  { Code of the selected key }
    Done: Boolean;  { Signals completion of the loop }
    Pad: array[1..140] of Byte;  { Reserved storage }

    { Update Idx and Key for Waiting. }
    function MouseKey(var Key: Char): Boolean;
    var
      Buttons, MX, MY, Idx: Integer;  { Buttons, mx, my and index for MouseKey }
    begin
      MouseKey := False;
      Exit;
      if Buttons > 0 then begin
        if Refresh = 0 then ResetTimers;
        if (MY > $15F) and (MY < $181) and (MX > $3F) then begin
          Idx := MX div 8;
          Idx := Idx - 7;
          case Idx of
            1: Key := #59;
            2: Key := #60;
            3: Key := #61;
            4: Key := #62;
            5: Key := #63;
            6: Key := #64;
            7: Key := #65;
            8: Key := #66;
            9: Key := #67;
            10: Key := #68;
            11: begin
                  ToggleSysopAvail;
                  ShowChatStatus;
                end;
            12: begin
                  Inc(SetupView.WFCMode);
                  if SetupView.WFCMode > 2 then SetupView.WFCMode := 0;
                  LoadSetup;
                  ShowHelpPanel;
                end;
            13: NextTime := now;
          end;
          if (Idx > 0) and (Idx < 11) then begin
            Key := Chr(Ord(Key) + 128);
            Done := True;
            MouseKey := True;
          end;
        end;
      end;
    end;

    { Handle key and update KeyCode. }
    procedure HandleKey(Key: Char; Local: Boolean);
    begin
      KeyCode := Ord(Key) - 128;
      case KeyCode of
        30: begin
               ToggleSysopAvail;
               if not Local then ShowChatStatus;
             end;
        35: begin
               Inc(SetupView.WFCMode);
               if SetupView.WFCMode > 2 then SetupView.WFCMode := 0;
               LoadSetup;
               ShowHelpPanel;
             end;
        31: NextTime := now;
        66: SetOffHook(False);
        63: begin
               SetOffHook(False);
               if not Setup.SecureConsole then ShowUtilityLauncher(CurrentUser);
               SetOffHook(True);
             end;
        $20, $68, $69, $6A, $6B, $6C, $6D, $6E, $6F, $70, $71,
        $3B, $3C, $3D, $3E, $3F, $40, $41, $42, $43, $44:
          begin
            Done := True;
            Waiting := Key;
          end;
      end;
      if Setup.SecureConsole and (Ord(Key) - $80 <> $44) then begin
        Waiting := #0;
        Done := False;
      end;
    end;

    { Validate the input before accepting it. }
    function CheckInput(Local: Boolean): Boolean;
    var
      Unused: array[1..8] of Byte;
    begin
      if keyhit then begin
        Key := bioskey;
        if Refresh = 0 then ResetTimers;
        HandleKey(Key, Local);
      end;
      if Setup.NumRings = 0 then RingFlag := Ringing;
      ShowRing;
      Done := Done or RingFlag or Carrier;
      CheckInput := Done;
    end;

    { Save keys and update CapsSave. }
    procedure SaveKeys;
    begin
      CapsSave := CapsOn;
      ScrollSave := ScrollOn;
      NumSave := NumOn;
      SetCaps(False);
      SetScroll(True);
      SetNum(True);
    end;

    { Update PanelPhase and KeyPhase for Waiting. }
    procedure Tick;
    var
      I: Byte;
      S: Str15;
    begin
      if now > T1 then begin
        UpdateStatus;
        T1 := now + 10;
      end;
      if (now > T2) and (SetupView.WFCMode = 2) and (Refresh <> 0) then begin
        ShowNodes;
        T2 := now + 3;
      end;
      if now > T3 then begin
        SetOffHook(True);
        DailyMaintenance;
        ShowChatStatus;
        while NumChars > 0 do S := S + GetChar;
        T3 := now + 240;
      end;
      if now > T4 then begin
        S := '12345';
        Inc(PanelPhase);
        case PanelPhase of
          0: S := '12345';
          1: S := '23451';
          2: S := '34512';
          3: S := '45123';
          4: S := '51234';
          5: PanelPhase := 0;
        end;
        if systype in [0, 2] then
          for I := 55 downto 29 do begin
            DrawPanel(Panels[valu(S[2])], I);
            DrawPanel(Panels[valu(S[1])], I - 25);
          end
        else begin
          DrawPanel(Panels[valu(S[2])], 29);
          DrawPanel(Panels[valu(S[1])], 4);
        end;
        DrawPanel(Panels[valu(S[3])], 55);
        T4 := now + 15;
      end;
      if (Ticks mod 5 = 0) and Setup.KeyFlash and (systype in [0, 2]) then begin
        Inc(KeyPhase);
        if KeyPhase > 2 then KeyPhase := 0;
        case KeyPhase of
          0: begin
               SetNum(True);
               SetCaps(False);
               SetScroll(False);
             end;
          1: begin
               SetNum(False);
               SetCaps(True);
               SetScroll(False);
             end;
          2: begin
               SetNum(False);
               SetCaps(False);
               SetScroll(True);
             end;
        end;
      end;
      Inc(Ticks);
      if Refresh = 0 then MoveWorms;
      if now > NextTime then begin
        if Setup.ScreenSaver and not ScreenSaved then begin
          ScreenSaved := True;
          ClrScr;
          Refresh := 0;
          SparkSeg[1].X := -1;
          SparkSeg[1].Y := 0;
          Randomize;
          Dir := Random(8) + 1;
          for I := 1 to 3 do Colors[I] := 7;
          for I := 1 to 3 do
            if Random(5) = 0 then Colors[I] := Random(15) + 1;
          Len := 6;
          for I := 0 to Len do begin
            Seg[I + 1].X := I + 30;
            Seg[I + 1].Y := 20;
            Seg[I + 1].Ch := #9;
            Seg[I + 1].Color := Colors[Random(3) + 1];
          end;
        end;
        NextTime := now + 600;
      end;
      GotoXY(3, 2);
      if (systype in [0, 2]) and (Refresh = 1) then begin
        RainbowWrite(systemname + ' v' + '2.04');
        ScrollCredits;
        if Ticks mod 2 = 0 then AnimateMeter;
      end else
        if (Ticks mod 10 = 0) and (Refresh = 1) then
          RainbowWrite(systemname + ' v' + '2.04');
    end;

    { Wait ticks and update Start. }
    procedure WaitTicks;
    var
      Start, Now, Count: LongInt;  { Start, now and count for WaitTicks }
      P: ^LongInt;  { Pointer to p storage }
    begin
      P := Ptr($0000, $046C);
      Start := Round(P^);
      Count := 0;
      repeat
        Inc(Count);
        Now := Round(P^);
        TimeSlice;
      until (Start + 3 < Now) or (Now + 182 < Start) or (Count > 30000);
    end;

  begin
    YieldInterval := 2;
    if Setup.KeyFlash then SaveKeys;
    DailyMaintenance;
    Waiting := #0;
    Done := False;
    TextColor(15);
    SetColor(15);
    CursorOff(CurrentConferenceName[13]);
    ResetTimers;
    DrawWFCScreen;
    GotoXY(62, 23);
    Write(Usr, 'Initializing     ');
    setupmodem;
    SetOffHook(True);
    GotoXY(62, 23);
    Write(Usr, 'Waiting for Call ');
    Ticks := 0;
    Refresh := 1;
    repeat
      if (Ticks = -1) and (Refresh = 1) then DrawWFCScreen;
      ForceHangup := False;
      Tick;
      if CheckInput(False) then Done := True;
      if CheckInput(False) then Done := True;
      if MouseKey(Key) then HandleKey(Key, False);
      Unused := 0;
      WaitTicks;
    until Done;
    YieldInterval := 5;
  end;

begin
  DirectVideo := systype in [0, 2];
  ScreenSaved := False;
  if Setup.uart16550 then EnableFIFO(True);
  TextBackground(Setup.WFC_Back);
  InstantLogon := False;
  LocalLogin := False;
  SetRequestToSend(True);
  RingFlag := False;
  WaitForCall := False;
  Unused1586 := 99;
  PanelPhase := 0;
  SetBaud(BaudRate(Setup.LockedDTERate));
  LocalCall := False;
  ClrScr;
  NodeStatus.Username := '<Unknown>';
  NodeStatus.ChatAvail := True;
  NodeStatus.ChatRequest := 0;
  setnodestatus(2);
  killfile(Setup.Multi_Dir + 'scroll.' + strint(Setup.bbsnode));
  repeat
    YieldInterval := 2;
    while NumChars > 0 do Key := GetChar;
    if not RingFlag then Key := Waiting;
    if Setup.KeyFlash then begin
      SetNum(NumSave);
      SetCaps(CapsSave);
      SetScroll(ScrollSave);
    end;
    if RingFlag then begin
      YieldInterval := 5;
      while NumChars > 0 do Key := GetChar;
      RingFlag := False;
      Cnt := 0;
      while Ringing and (Cnt < 1500) do begin
        Delay(1);
        Inc(Cnt);
      end;
      if Cnt > 1500 then begin
        DeactivatePort(P, True);
        Delay(500);
        ActivatePort(P, True);
      end;
      GotoXY(62, 23);
      TextColor(Setup.WFC_Text1);
      Write(Usr, 'Answering Call   ');
      SetTerminalReady(True);
      SetRequestToSend(True);
      Delay(200);
      sendmodemstr('ATA|', True);
      Cnt := 0;
      if KeyPressed then Key := ReadKey;
      while not Carrier and (Cnt <= 304) and not KeyPressed do begin
        GotoXY(3, 4);
        TextColor(Setup.WFC_Text2);
        N := Cnt div 4;
        for I := 1 to 76 - N do Write(Usr, #178);
        for I := 1 to N do Write(Usr, #176);
        TimeSlice;
        Delay(200);
        if Ringing and (Setup.NumRings = 0) and (Cnt > 60) then begin
          GotoXY(62, 23);
          TextColor(Setup.WFC_Text1);
          Write(Usr, 'Re-Answering...  ');
          sendmodemstr('ATA|', True);
          Cnt := 0;
          GotoXY(1, 1);
        end;
        Inc(Cnt);
      end;
      if KeyPressed then begin
        Key := ReadKey;
        if Key = #27 then begin
          ClrScr;
          Halt;
        end;
      end;
      if Cnt < 300 then ReceiveCall;
      if Carrier then Break;
    end;
    if Carrier then begin
      YieldInterval := 5;
      ReceiveCall;
      if Carrier then Break;
    end;
    CursorOn(CurrentConferenceName[13]);
    NextTime := now + 600;
    if Setup.SecureConsole and (Ord(Key) - $80 <> $44) then
      Writeln(Output, 'Secure Console!')
    else
      case Ord(Key) - 128 of
        32: begin
               SetOffHook(False);
               CursorOn(CurrentConferenceName[13]);
               execcomcom;
               CursorOff(CurrentConferenceName[13]);
               SetOffHook(True);
             end;
        59: NextTime := now;
        60: begin
               GotoXY(62, 23);
               Write(Usr, 'Exiting         ');
               ShowTitleAndExit;
             end;
        61: begin
               GotoXY(62, 23);
               Write(Usr, 'Carrier On       ');
               RingFlag := True;
               sendmodemstr('ATA|', True);
             end;
        62: begin
               if Setup.OffHookSysop then SetOffHook(False);
               ScreenOut := True;
               ModemInLock := True;
               ModemOutLock := True;
               LocalCall := True;
               Online := False;
               CursorOn(CurrentConferenceName[13]);
               ConnectParams := '[Local]';
               StatusBaud := 0;
               LocalLogin := True;
               InstantLogon := True;
               Break;
             end;
        63: begin
               SetOffHook(False);
               ShowUtilityLauncher(CurrentUser);
               SetOffHook(True);
             end;
        64: begin
               ClrScr;
               Halt(124);
             end;
        65: begin
               ClrScr;
               Halt(125);
             end;
        66: SetOffHook(False);
        67: begin
               ClrScr;
               ScreenOut := True;
               SetOffHook(False);
               UNum := 1;
               ReadURec;
               setscreen(10);
               StatusView := 0;
               CurrentUser.RemainingTimeCredit := 999;
               TerminalEmulation := 4;
               settimeleft(Integer(CurrentUser.RemainingTimeCredit));
               SysopLoginName := CurrentUser.Handle;
               SysopFlagsEnabled := True;
               mainsysopcommands;
               SetOffHook(True);
               InstantLogon := False;
               LocalLogin := False;
               LocalCall := False;
               RingFlag := False;
               WaitForCall := False;
               UNum := 0;
               NodeStatus.Username := '<Unknown>';
               NodeStatus.ChatAvail := True;
               NodeStatus.ChatRequest := 0;
               setnodestatus(2);
               ClrScr;
             end;
        68: begin
               if Setup.OffHookSysop then SetOffHook(False);
               LocalLogin := Setup.autologin;
               InstantLogon := False;
               ScreenOut := True;
               ModemInLock := True;
               ModemOutLock := True;
               LocalCall := True;
               Online := False;
               CursorOn(CurrentConferenceName[13]);
               ConnectParams := '[Local]';
               StatusBaud := 0;
               Break;
             end;
        104: begin
               ClrScr;
               CallSession('TEST');
             end;
        105: begin
               ClrScr;
               SetOffHook(False);
               SetOffHook(True);
             end;
        $6A, $6C, $6D, $6E, $6F, $70: ;
        113: begin
               if Setup.OffHookSysop then SetOffHook(False);
               ScreenOut := True;
               ModemInLock := True;
               ModemOutLock := True;
               LocalCall := True;
               Online := False;
               CursorOn(CurrentConferenceName[13]);
               ConnectParams := '[Local]';
               StatusBaud := 0;
               LocalLogin := True;
               InstantLogon := False;
               Break;
             end;
      end;
  until False;
  TextColor(15);
  Window(1, 1, 80, Hi(WindMax));
  ClrScr;
end;

{ Return Carrier after calling setnodestatus. }
function GoOnline(ConnectStr, StatusStr: Str15): Boolean;
begin
  TextColor(15);
  TextBackground(0);
  GoOnline := False;
  LocalCall := False;
  Online := False;
  ArqConnect := False;
  if valu(StatusStr) > 0 then
    StatusBaud := longvalu(StatusStr);
  if valu(ConnectStr) > 0 then
    ConnectBaud := longvalu(ConnectStr)
  else
    ConnectBaud := BaudRate(Setup.LockedDTERate);
  if Carrier then begin
    NodeStatus.Username := '<Unknown>';
    NodeStatus.ChatAvail := True;
    NodeStatus.ChatRequest := 0;
    setnodestatus(3);
    SetBaud(ConnectBaud);
    ConnectParams := 'N,8';
    ConnectParams := strlong(StatusBaud) + ',' + ConnectParams + ',1';
    Online := True;
    ClrScr;
    Writeln(Usr, 'User connected at ' + ConnectParams + '.');
    GoOnline := Carrier;
  end;
end;

{ Provide a placeholder entry point for WAITCALL. }
procedure waitcalldummy;
var I: Integer;
begin
  I := 0;
end;

begin
  Online := False;
end.
