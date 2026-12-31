{ Celerity startup and communications initialization. }
{$A+,B-,D-,E+,F+,G-,I-,L-,N+,O+,P-,Q-,R-,S-,T-,V-,X+}
{$M 65520,30000,600000}
program CELERITY;

uses
  OVERLAY, INITOVR, CRT, DOS, RECORDS, PRINTER,
  OBJECTS, DRIVERS, VARS, GENTYPES, CONFIGRT, BIOSINIT, GENSUBS, ACS, FASTTTT5,
  KEYTTT5, WINTTT5, CURSOR, TITLEPG, SYSAVAIL, WINDOWS, APMisc, DPMI, APPORT,
  APPORT2, TASKER, APUART, APTIMER, ERRTEXT, MODEM, MAINCORE, SUBS1,
  BACKSCRL, TERMIO, SYSLOG, MAILRET, USERRET, CALLOG, LANGTEXT, ABOUT,
  STRNTTT5, MENUTTT5, READTTT5, LISTTTT5, UTILLAUN, FSCHAT, CHATSTUF, SCRCHAT,
  CELMENU, OVRGAP07, FILEXIST, TVSTRM1, TVSTRM2, MSGBASE, ANSIEDIT, DIRTTT5, STATMENU,
  LINEEDIT, MODEMCMD, ARCLIST, XFERUTIL, PROTOCOL, FILEAREA, ARTGAL, DROPFILE,
  MSGIO, EMAIL, INFOSCR, INIT, NEWUSER, DIALDIR, ONELINER, DOORS,
  USEREDIT, MAINMENU, NUV, USERXFER, NEWS, NODECHAT, DIRLIST, FILEUTIL,
  FILELIST, VOTING, MSGREAD, CONFMENU, LANGSEL, CONFIGUR, QWKMAIL, EPOCHINI, OVRGAP02, OVRGAP03, OVRGAP04, OVRGAP05, OVRGAP06,
  INIT16, TOP10, FILEXFER, CONFEDIT, MENUCMD, ERRMSGS, EMPTY10, FILENET,
  EMPTY08, GETLOGIN, OVRGAP01, WAITCALL, FILEFND, EMPTY03, PULLTTT5, NESTTTT5, FLAGINIT,
  EXECSWAP;

{$O INFOSCR}
{$O ANSIEDIT}
{$O TVSTRM1}
{$O TVSTRM2}
{$O ERRTEXT}
{$O SYSAVAIL}
{$O CURSOR}
{$O ACS}
{$O GENSUBS}
{$O FASTTTT5}
{$O KEYTTT5}
{$O WINTTT5}
{$O TITLEPG}
{$O WINDOWS}
{$O APMISC}
{$O APPORT2}
{$O TASKER}
{$O APTIMER}
{$O SUBS1}
{$O BACKSCRL}
{$O SYSLOG}
{$O MAILRET}
{$O USERRET}
{$O CALLOG}
{$O ABOUT}
{$O STRNTTT5}
{$O MENUTTT5}
{$O READTTT5}
{$O LISTTTT5}
{$O UTILLAUN}
{$O FSCHAT}
{$O CHATSTUF}
{$O SCRCHAT}
{$O CELMENU}
{$O OVRGAP07}
{$O FILEXIST}
{$O MSGBASE}
{$O DIRTTT5}
{$O STATMENU}
{$O LINEEDIT}
{$O MODEMCMD}
{$O ARCLIST}
{$O XFERUTIL}
{$O PROTOCOL}
{$O ARTGAL}
{$O DROPFILE}
{$O MSGIO}
{$O EMAIL}
{$O NEWUSER}
{$O DIALDIR}
{$O ONELINER}
{$O DOORS}
{$O USEREDIT}
{$O MAINMENU}
{$O NUV}
{$O USERXFER}
{$O NEWS}
{$O NODECHAT}
{$O DIRLIST}
{$O FILEUTIL}
{$O FILELIST}
{$O VOTING}
{$O MSGREAD}
{$O CONFMENU}
{$O CONFIGUR}
{$O QWKMAIL}
{$O EPOCHINI}
{$O OVRGAP02}
{$O OVRGAP03}
{$O OVRGAP04}
{$O OVRGAP05}
{$O OVRGAP06}
{$O INIT16}
{$O TOP10}
{$O FILEXFER}
{$O CONFEDIT}
{$O MENUCMD}
{$O ERRMSGS}
{$O EMPTY10}
{$O FILENET}
{$O EMPTY08}
{$O INIT}
{$O GETLOGIN}
{$O OVRGAP01}
{$O WAITCALL}
{$O FILEFND}
{$O EMPTY03}
{$O PULLTTT5}
{$O NESTTTT5}
{$O FLAGINIT}
{$O LANGSEL}
{$O FILEAREA}

label WaitAgain, Restart, Done;

type
  SetupView = packed record
    Prefix: array[0..419] of Byte;  { +0x00 Prefix entries in SetupView }
    HangupOnExit: Boolean;  { +0x1A4 Hangup on exit flag in SetupView }
    Pad1: array[421..423] of Byte;  { +0x1A5 Reserved space in SetupView }
    LoginMode: Integer;  { +0x1A8 Login mode in SetupView }
    Pad2: array[426..4692] of Byte;  { +0x1AA Reserved space in SetupView }
    UseSysopMenu: Boolean;  { +0x1255 Use sysop menu flag in SetupView }
    Pad3: array[4694..7354] of Byte;  { +0x1256 Reserved space in SetupView }
    StartupError: Integer  { +0x1CBB Startup error in SetupView }
  end;
  RegistrationView = packed record
    Name: String[32];  { +0x00 Name in RegistrationView }
    Reserved: Byte;  { +0x21 Reserved space in RegistrationView }
    BBSName: String[32]  { +0x22 BBS name in RegistrationView }
  end;
  RegistrationCodeView = String[6];

var
  Timer: ^LongInt;  { Pointer to timer storage }
  StartLogin: Boolean;  { Start login flag }
  I: Word;  { I in CELERITY }
  ParamIndex: Integer;  { Param index in CELERITY }
  StartupMode: Word;  { Startup mode in CELERITY }
  Command: String[15];  { Command being processed }
  KeyField: String[4];  { Key field in CELERITY }
  Registration: RegistrationView absolute RegisteredSysop;  { Registration in CELERITY }
  SerialCode: RegistrationCodeView absolute RegistrationNumber;  { Serial code in CELERITY }
  Settings: SetupView absolute Setup;  { Settings in CELERITY }

{ Initialize serial port using SetParam. }
procedure InitComPort;
begin
  if Setup.UseCom = 0 then Exit;
  Writeln('Initing COM Port');
  SetParam(Setup.UseCom, BaudRate(Setup.LockedDTERate), False);
  SetTerminalReady(True)
end;

{ Read the system tick counter. }
function GetTicks: LongInt;
begin
  GetTicks := Round(Timer^)
end;

{ Update UserName and Timer during SpeedTest. }
procedure SpeedTest;
var
  Result, Pass: Integer;  { Result and pass for SpeedTest }
  StartTick, EndTick: LongInt;  { Start tick and end tick for SpeedTest }
  LookupName, UserName: String;  { Lookup name and user name for SpeedTest }
  FirstUserTicks, LastUserTicks, CountTicks, ShellTicks: LongInt;  { First user ticks, last user ticks, count ticks and shell ticks for SpeedTest }
  SpareTicks, OverlayTicks, TotalTicks: LongInt;  { Spare ticks, overlay ticks and total ticks for SpeedTest }
begin
  ansicls;
  Writeln('Celerity speed test.  This test will calculate various figures');
  Writeln('which reflect how well Celerity BBS performs on your platform.');
  Writeln;
  Writeln('Initializing...');
  UserName := '50';
  if LookupUser(UserName) <> 50 then
    Writeln('User Lookup will not be accurate: System has fewer than 50 users.');
  Timer := Ptr(0, $46C);
  writestr('Press [Enter] to begin:');
  ansicls;

  Write('Looking up user #1 ten times....');
  StartTick := GetTicks;
  for Pass := 1 to 10 do begin
    LookupName := '1';
    Result := LookupUser(LookupName)
  end;
  EndTick := GetTicks;
  FirstUserTicks := EndTick - StartTick;
  Writeln(FirstUserTicks, ' ticks.');

  Write('Looking up user ', UserName, ' ten times....');
  StartTick := GetTicks;
  for Pass := 1 to 10 do begin
    LookupName := UserName;
    Result := LookupUser(LookupName)
  end;
  EndTick := GetTicks;
  LastUserTicks := EndTick - StartTick;
  Writeln(LastUserTicks, ' ticks.');

  Write('Shell to DOS...');
  StartTick := GetTicks;
  swapexecute(GetEnv('COMSPEC'), ' /c dir celerity.exe', 0);
  EndTick := GetTicks;
  ShellTicks := EndTick - StartTick;
  Writeln(ShellTicks, ' ticks.');

  Write('CPU Count 100 times...');
  StartTick := GetTicks;
  for Pass := 1 to 100 do
    for Result := 1 to 30000 do begin
      Inc(CountTicks);
      Dec(CountTicks)
    end;
  EndTick := GetTicks;
  CountTicks := EndTick - StartTick;
  Writeln(CountTicks, ' ticks.');

  Write('Overlay Swap 500 times...');
  StartTick := GetTicks;
  for Pass := 1 to 500 do begin
    gensubsdummy;
    getlogindummy;
    Res07Stub;
    waitcalldummy;
    maincoredummy;
    configurdummy;
    protocoldummy;
    confeditdummy;
    fileareadummy;
    langtextdummy;
    fileutildummy;
    usereditdummy;
    filexferdummy
  end;
  EndTick := GetTicks;
  OverlayTicks := EndTick - StartTick;
  Writeln(OverlayTicks, ' ticks.');
  SpareTicks := 0;
  Writeln;
  TotalTicks := FirstUserTicks + LastUserTicks + CountTicks + ShellTicks + SpareTicks + OverlayTicks;
  Writeln('Total ticks for all tasks: ', TotalTicks);
  writeprompt
end;

{ Run celerity using SETUP.DAT and Celerity.key. }
procedure RunCelerity(CheckConfiguration: Boolean);
var
  Started: Boolean;  { Started flag for RunCelerity }
  KeyFile: File;  { File opened using Setup.Node_Dir }
  Count: Word;  { Count for RunCelerity }
begin
  ActivityFlag := False;
  Randomize;
  NextMenu := 0;
  CheckBreak := False;
  if not FileFound('SETUP.DAT') then begin
    Write(Usr, 'SETUP.DAT not found.  Please run CELSETUP.EXE.');
    Writeln;
    Writeln;
    Halt(4)
  end else readsetup;
  if Settings.StartupError <> 0 then begin
    Writeln(Usr, 'ERROR.  This version of Celerity only works with standard serial UART');
    Writeln(Usr, 'interfaces.  Change the Serial Type in the serial port setup.');
    Writeln;
    Halt(4)
  end;
  FillChar(KeyBuffer, SizeOf(KeyBuffer), 0);
  Assign(KeyFile, Setup.Node_Dir + 'Celerity.key');
  Reset(KeyFile, 1);
  if IOResult = 0 then begin
    Seek(KeyFile, 256);
    BlockRead(KeyFile, KeyBuffer, 256, Count)
  end;
  close(KeyFile);
  SelectLanguageAndMenu(-1, -1);
  StartupFlag := False;
  CheckVersionExpiry;
  if CheckConfiguration then ValidateConfiguration;
  InitComPort;
  InitializeFiles(True);
  Started := StartupCheck;
  LoadMenus(MenuHead)
end;

begin
  SwapExec := ExecWithSwap;
  SwapInit := InitExecSwap;
  SwapDone := ShutdownExecSwap;
  StartupMode := LastMode;
  I := 0;
  WriteStartupBanner;
  if ParamCount > 0 then
    for ParamIndex := 1 to ParamCount do
      if UpString(ParamStr(ParamIndex)) = 'NOVERIFY' then I := 1;
  RunCelerity(I = 0);
  Command := UpString(ParamStr(1));
  if Command = 'DOOR' then LocalCommand := True
  else LocalCommand := False;
  if (Command = 'EXIT') and not Carrier then goto Done;

  KeyField := DecodeBitStream(KeyBuffer, 1, 6, 4);
  Move(KeyField, DateLicensed, 4);
  KeyField := DecodeBitStream(KeyBuffer, 1, 7, 1);
  Registration.Name := DecodeBitStream(KeyBuffer, 1, 1, Ord(KeyField[1]));
  KeyField := DecodeBitStream(KeyBuffer, 33, 6, 4);
  Move(KeyField, DateValidTo, 4);
  KeyField := DecodeBitStream(KeyBuffer, 65, 6, 4);
  Move(KeyField, DateExpires, 4);
  KeyField := DecodeBitStream(KeyBuffer, 9, 7, 1);
  Registration.BBSName := DecodeBitStream(KeyBuffer, 1, 2, Ord(KeyField[1]));
  SerialCode := DecodeBitStream(KeyBuffer, 1, 0, 6);
  KeyField := DecodeBitStream(KeyBuffer, 17, 7, 1);
  if KeyField = #0 then EvaluationKey := True
  else EvaluationKey := False;
  if Setup.Sysop_Name <> Registration.Name then Setup.Sysop_Name := Registration.Name;

Restart:
  SysopScan := False;
  if (Length(Registration.Name) <> 0) and not checkkey($FF) then KeyFailure := True;
  if (FileFound(Setup.Node_Dir + 'Celerity.key') and not checkkey($FF)) or
     ((Length(Registration.Name) <> 0) and not checkkey($FF)) then begin
    Writeln('ERROR.  Validation key has been corrupted.');
    Halt(4)
  end;

WaitAgain:
  StartLogin := False;
  if Command = 'VERIFY' then begin
    SetOffHook(False);
    Writeln(Usr, 'Registered To: ', Registration.Name);
    Writeln(Usr, 'BBS Name     : ', Registration.BBSName);
    Writeln(Usr, 'Serial #     : ', SerialCode);
    Writeln(Usr, 'Date Licensed: ', datestr(DateLicensed));
    Writeln(Usr, 'Date Valid To: ', datestr(DateValidTo));
    Writeln(Usr, 'Date Expires : ', datestr(DateExpires));
    Writeln(Usr, 'Valid Key    : ', checkkey($FF));
    Writeln(Usr, Setup.CheckSum);
    Writeln(Usr, RegistrationChecksum);
    Writeln(Usr, checksumexe(Setup.Filter));
    Writeln(Usr, Setup.Filter);
    Writeln(Usr, EvaluationKey);
    Write(TxtUsr(25));
    Halt(4)
  end else if Command = 'SPEED' then begin
    SpeedTest;
    Halt(4)
  end else if Command = 'LOAD' then CmdLineLogon
  else if Command = 'LINK' then begin
    StartLogin := GoOnline(ParamStr(2), ParamStr(3));
    if not Carrier then goto Done
  end else if Carrier then StartLogin := GoOnline('0', '0')
  else StartLogin := not WaitForCall;
  setscreen(11);
  if StartLogin then DoLogon;
  if not hungupon then StartLogin := True;
  if StartLogin then begin
    case Settings.LoginMode of
      0: if Settings.UseSysopMenu then LocalMenu else MainPrompt;
      1: EnterConf(Setup.Conf_Dir + 'xfer.Cnf');
      2: if issysop(14) then MainPrompt
         else EnterConf(Setup.Conf_Dir + 'xfer.Cnf');
      3: LocalMenu
    end;
    TextColor(8);
    if not SessionEnded and Settings.HangupOnExit then HangupModem;
    if UNum > 0 then begin
      UpdateUserStats(True);
      SendNodeNote('', '!|1' + OnlineName + ' logged off.')
    end;
    setnodestatus(2);
    changedir(Setup.Node_Dir);
    ClrScr;
    if SysopNext then begin
      TextMode(LastMode);
      DirectVideo := systype in [0, 2];
      TextColor(15);
      Write(TxtUsr(20));
      for I := 1 to 20 do begin
        Sound(10 * I);
        slicedelay(100);
        NoSound
      end;
      SetTerminalReady(False);
      Write(TxtUsr(25));
      Halt(4)
    end
  end;
  if not StartLogin and (Command = '') then goto WaitAgain;
  if not (False or (Command <> '') or True) then goto Restart;
  setnodestatus(1);
  TextMode(LastMode);
  DirectVideo := systype in [0, 2];
  Write(TxtUsr(25));
Done:
end.
