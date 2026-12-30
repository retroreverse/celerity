{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit INIT;

interface

uses Crt, Dos, Records, Vars, TitlePg, GenSubs, Subs1, UserRet, Modem, LangText, TermIO, BackScrl,
     ConfigRT, ArtGal, MainCore, SysAvail, Callog;

type
  TextName = String[80];
  ConfigMessage = String[128];

var
  InitIndex: Integer;
  Direct: Text absolute DirectOut;
  NumberStrings: MessageParameters absolute VARS.Params;

procedure CheckVersionExpiry;
procedure ParseHotkey(KeyName: String; var KeyCode: Word);
procedure LoadHotkeys;
procedure ValidateConfiguration;
procedure LoadQuoteFormats;
procedure InitializeUserFile;
procedure InitializeFiles(UpgradeFiles: Boolean);
function StartupCheck: Boolean;
procedure WriteStartupBanner;
function OpenDirectOutput(var Stream: TextRec): Integer;
function CloseDirectOutput(var Stream: TextRec): Integer;
function IgnoreTextIO(var Stream: TextRec): Integer;
procedure AssignName(var Stream: Text; NewName: TextName);
procedure InstallTextStreams(Mode: Byte);

implementation

{Registration and user administration overlays precede setup initialization.}
uses MSGBASE, NEWUSER, DIALDIR, ONELINER, DOORS, USEREDIT, MAINMENU, NUV,
     USERXFER, NEWS, NODECHAT, DIRLIST, FILEUTIL, FILELIST, VOTING,
     MSGREAD, LANGSEL, CONFMENU, CONFIGUR, QWKMAIL, EPOCHINI, OVRGAP02, OVRGAP03, OVRGAP04, OVRGAP05, OVRGAP06,
     INIT16, TOP10,
     FILEXFER, CONFEDIT, MENUCMD, ERRMSGS, EMPTY10, FILENET, EMPTY08;

procedure CheckVersionExpiry;
begin
  resettimeout;
  if daystoexpire < 0 then begin
    WriteLn(Output,'This version of '+systemname+' has expired.  Upgrade to a new version.');
    Halt(100)
  end else begin
    resettimeout;
    if daystoexpire < 10 then
      WriteLn(Usr,'Please upgrade to a new copy within the next week.')
  end
end;

procedure ParseHotkey(KeyName: String; var KeyCode: Word);
var
  Modifier, FunctionNumber, ScanCode: Byte;
  Code: packed record
    ScanCode, Extended: Byte
  end absolute KeyCode;
begin
  KeyName:=UpString(KeyName);
  ScanCode:=$FF;
  case KeyName[1] of
    'A': Modifier:=1;
    '^': Modifier:=2;
    'S': Modifier:=3
  else
    Modifier:=0
  end;
  if Modifier>0 then KeyName:=Copy(KeyName,2,Length(KeyName)-1);
  if KeyName[1]='F' then begin
    FunctionNumber:=valu(Copy(KeyName,2,Length(KeyName)-1));
    ScanCode:=FunctionNumber+$3A;
    case Modifier of
      1: ScanCode:=ScanCode+$2D;
      2: ScanCode:=ScanCode+$23;
      3: ScanCode:=ScanCode+$19
    end
  end
  else if KeyName='HOME' then
    case Modifier of
      0,3: ScanCode:=$47;
      1: ScanCode:=$FF;
      2: ScanCode:=$77
    end
  else if KeyName='END' then
    case Modifier of
      0,3: ScanCode:=$4F;
      1: ScanCode:=$FF;
      2: ScanCode:=$75
    end
  else if KeyName='INS' then
    case Modifier of
      0,3: ScanCode:=$52;
      1,2: ScanCode:=$FF
    end
  else if KeyName='DEL' then
    case Modifier of
      0,3: ScanCode:=$53;
      1,2: ScanCode:=$FF
    end
  else if KeyName='PGUP' then
    case Modifier of
      0,3: ScanCode:=$49;
      1: ScanCode:=$FF;
      2: ScanCode:=$84
    end
  else if KeyName='PGDN' then
    case Modifier of
      0,3: ScanCode:=$51;
      1: ScanCode:=$FF;
      2: ScanCode:=$76
    end
  else if KeyName='PSCR' then
    case Modifier of
      0,1,3: ScanCode:=$FF;
      2: ScanCode:=$72
    end
  else if KeyName='->' then
    case Modifier of
      0,3: ScanCode:=$4D;
      1: ScanCode:=$FF;
      2: ScanCode:=$74
    end
  else if KeyName='<-' then
    case Modifier of
      0,3: ScanCode:=$4B;
      1: ScanCode:=$FF;
      2: ScanCode:=$73
    end
  else if KeyName='UP' then
    case Modifier of
      0,3: ScanCode:=$48;
      1,2: ScanCode:=$FF
    end
  else if KeyName='DN' then
    case Modifier of
      0,3: ScanCode:=$50;
      1,2: ScanCode:=$FF
    end
  else if (KeyName[1] in ['0'..'9']) then
    case Modifier of
      0,2,3: ScanCode:=$FF;
      1: if KeyName[1]='0' then ScanCode:=$81
         else ScanCode:=valu(KeyName)+$77
    end
  else if KeyName='EQU' then
    case Modifier of
      0,2,3: ScanCode:=$FF;
      1: ScanCode:=$83
    end
  else if KeyName='MIN' then
    case Modifier of
      0,2,3: ScanCode:=$FF;
      1: ScanCode:=$82
    end
  else if KeyName='BRK' then
    case Modifier of
      0,1,3: ScanCode:=$FF;
      2: ScanCode:=$00
    end
  else if (KeyName[1] in ['A'..'Z']) and (Modifier=1) then
    case KeyName[1] of
      'Q': ScanCode:=$10;
      'W': ScanCode:=$11;
      'E': ScanCode:=$12;
      'R': ScanCode:=$13;
      'T': ScanCode:=$14;
      'Y': ScanCode:=$15;
      'U': ScanCode:=$16;
      'I': ScanCode:=$17;
      'O': ScanCode:=$18;
      'P': ScanCode:=$19;
      'A': ScanCode:=$1E;
      'S': ScanCode:=$1F;
      'D': ScanCode:=$20;
      'F': ScanCode:=$21;
      'G': ScanCode:=$22;
      'H': ScanCode:=$23;
      'J': ScanCode:=$24;
      'K': ScanCode:=$25;
      'L': ScanCode:=$26;
      'Z': ScanCode:=$2C;
      'X': ScanCode:=$2D;
      'C': ScanCode:=$2E;
      'V': ScanCode:=$2F;
      'B': ScanCode:=$30;
      'N': ScanCode:=$31;
      'M': ScanCode:=$32
    end;
  Code.Extended:=1;
  Code.ScanCode:=ScanCode
end;

procedure LoadHotkeys;
type
  HotkeyEntry = packed record
      ScanCode: Byte;
      Description: String[20];
      Command: String[60];
      Key: String[5]
    end;
var
  Reserved: Word;
  F: Text;
  Line: String;
  KeyCode: Word;
  Entries: array[1..50] of HotkeyEntry absolute ScrollKeys;
begin
  FillChar(ScrollKeys[1],50*SizeOf(ScrollKeyRec),0);
  ScrollKeyCount:=0;
  WriteLn(Usr,'Loading SYSTEM.KBD...');
  Assign(F,Setup.Main_Dir+'SYSTEM.KBD');
  Reset(F);
  if IOResult=2 then begin
    WriteLn(Usr,'Rewriting SYSTEM.KBD.');
    Rewrite(F);
    WriteLn(F,';  Please reference the SYSTEM.KBD in main package for format details.');
    WriteLn(F,';');
    WriteLn(F,'F1,Split Chat,#1');
    WriteLn(F,'AF1,Line Chat,#3');
    WriteLn(F,'F3,Kick User,#34');
    WriteLn(F,'F5,Sysop Tools,#35');
    WriteLn(F,'F8,Lock User Time,#11');
    WriteLn(F,'AF8,Set time to 0,#12');
    WriteLn(F,'F9,Decrease Time,#14');
    WriteLn(F,'F10,Increase Time,#13');
    WriteLn(F,'AF9,Decrease Time x10,#16');
    WriteLn(F,'AF10,Increase Time x10,#15');
    WriteLn(F,'AA,Toggle Chat Availability,#5');
    WriteLn(F,'AB,Toggle Status Bar,#17');
    WriteLn(F,'AD,Drop to DOS,#39');
    WriteLn(F,'AE,Toggle Text Capture,#9');
    WriteLn(F,'AF,Toggle Snoop Capture,#10');
    WriteLn(F,'AG,Toggle Geek Speak,#33');
    WriteLn(F,'AH,Show Help Screen,#38');
    WriteLn(F,'AI,Toggle Modem Input,#6');
    WriteLn(F,'AJ,Toggle Kludge Display,#21');
    WriteLn(F,'AK,Set user time to 0,#12');
    WriteLn(F,'AL,Toggle Language Display,#32');
    WriteLn(F,'AO,Toggle Modem Output,#7');
    WriteLn(F,'AR,Reserve System,#37');
    WriteLn(F,'AS,Toggle Temp Sysop,#35');
    WriteLn(F,'AV,Auto-Validate User,#45');
    WriteLn(F,'Up,Scrollback Up,#42');
    WriteLn(F,'Dn,Scrollback Down,#43');
    WriteLn(F,'->,Exit Scrollback,#44');
    WriteLn(F,'<-,Exit Scrollback,#44');
    WriteLn(F,'^Pscr,Toggle Printer Echo,#8');
    WriteLn(F,'^Brk,Break Out,#40');
    TextClose(F);
    close(F);
    Reset(F)
  end;
  repeat
    ReadLn(F,Line);
    if (Line<>'') and (Line[1]<>';') and (Line[1]<>' ') then begin
      Inc(ScrollKeyCount);
      with Entries[ScrollKeyCount] do begin
        ParseHotkey(Copy(Line,1,Pos(',',Line)-1),KeyCode);
        ScanCode:=Lo(KeyCode);
        Key:=Copy(Line,1,Pos(',',Line)-1);
        Delete(Line,1,Pos(',',Line));
        Description:=Copy(Line,1,Pos(',',Line)-1);
        Delete(Line,1,Pos(',',Line));
        if Pos(',',Line)>0 then begin
          Command:=Copy(Line,1,Pos(',',Line)-1);
          Delete(Line,1,Pos(',',Line))
        end else Command:=Line;
        if Line<>Command then Command:=Command+' '+Line
      end
    end
  until (ScrollKeyCount>49) or Eof(F);
  TextClose(F);
  close(F)
end;

procedure ValidateConfiguration;
var
  Errors, LevelIndex: Integer;
  ValidTimes: Boolean;

  function NormalizePath(Path: String): String;
  begin
    if Path[Length(Path)]<>'\' then Path:=Path+'\';
    NormalizePath:=UpString(Path)
  end;

  procedure ReportError(Message: ConfigMessage);
  begin
    if Errors=0 then WriteLn(Usr,'Configuration Errors:');
    Errors:=Errors+1;
    WriteLn(Usr,Errors,'. ',Message)
  end;

  procedure CheckDirectory(Path, Description: TextName);
  var
    Found: SearchRec;
    ErrorCode: Integer;
  begin
    if Path[Length(Path)]='\' then Path:=Copy(Path,1,Length(Path)-1);
    FindFirst(Path,AnyFile,Found);
    if DosError<>0 then begin
      WriteLn(Output,'Directory ',Description,' at ',Path,' not found.');
      ErrorCode:=IOResult;
      MkDir(Path);
      ErrorCode:=IOResult;
      if ErrorCode<>0 then begin
        WriteLn(Output,'  Error creating directory - please create manually.');
        WriteLn(Output,'  Note: When running under a non-DOS environment,');
        WriteLn(Output,'        all directories may need to be created manually.')
      end
    end
  end;

  procedure CheckRange(Value, Minimum, Maximum: Integer; Description: TextName);
  begin
    if (Value<Minimum) or (Value>Maximum) then
      ReportError('Bad '+Description+' value: '+strint(Value))
  end;

  procedure CheckName(Description, Value: String);
  begin
    if Length(Value)<3 then begin
      ReportError(Description+' must be at least 3 characters.');
      Exit
    end
  end;

  procedure LocateArchivers;

    procedure LocateProgram(Name: String; var Path: String);
    var
      Found: String;
    begin
      if Path='' then Exit;
      if exist(Path) then Exit;
      Write(Output,Name,' not found at ',Path,'  Searching...');
      Found:=FSearch(Name,GetEnv('PATH'));
      if Found='' then Found:=FSearch(Name,Setup.Main_Dir);
      if Found='' then WriteLn(Output,' Not Found.  Please locate.')
      else begin
        Path:=Found;
        WriteLn(Output,'  Located.')
      end
    end;

  begin
    LocateProgram('pkzip.exe',Setup.PKZip_Path);
    LocateProgram('pkunzip.exe',Setup.PKUnzip_Path);
    LocateProgram('arj.exe',Setup.Arj_Path);
    LocateProgram('lha.exe',Setup.Lha_Path);
    LocateProgram('Zoo.exe',Setup.Zoo_Path);
    LocateProgram('dizclean.exe',Setup.DDD_Path);
    LocateProgram('Pak.exe',Setup.Pak_Path);
    LocateProgram('PkPak.exe',Setup.Pak_Path);
    LocateProgram('arc.exe',Setup.Arc_Path);
    LocateProgram('Arc.exe',Setup.Unarc_Path);
    LocateProgram('PkXArc.exe',Setup.Unarc_Path)
  end;

begin
  Errors:=0;
  Setup.Main_Dir:=NormalizePath(Setup.Main_Dir);
  Setup.Temp_Dir:=NormalizePath(Setup.Temp_Dir);
  Setup.Node_Dir:=NormalizePath(Setup.Node_Dir);
  Setup.Multi_Dir:=NormalizePath(Setup.Multi_Dir);
  Setup.Conf_Dir:=NormalizePath(Setup.Conf_Dir);
  Setup.Data_Dir:=NormalizePath(Setup.Data_Dir);
  Setup.Display_Dir:=NormalizePath(Setup.Display_Dir);
  Setup.CelNet_Dir:=NormalizePath(Setup.CelNet_Dir);
  Setup.Door_Dir:=NormalizePath(Setup.Door_Dir);
  Setup.Audio_Dir:=NormalizePath(Setup.Audio_Dir);
  Setup.Art_Dir:=NormalizePath(Setup.Art_Dir);
  Setup.Language_Dir:=NormalizePath(Setup.Language_Dir);
  Setup.NUU_Dir:=NormalizePath(Setup.NUU_Dir);
  Setup.Mail_Dir:=NormalizePath(Setup.Mail_Dir);
  Setup.Swap_Dir:=NormalizePath(Setup.Swap_Dir);
  Setup.Buffer_Dir:=NormalizePath(Setup.Buffer_Dir);
  Setup.Archive_Dir:=NormalizePath(Setup.Archive_Dir);

  CheckName('Long BBS Name',Setup.LongName);
  CheckName('Short BBS Name',Setup.ShortName);
  CheckName('BBS Acronym',Setup.Acronym);
  CheckDirectory(Setup.Art_Dir,'Path to Art Galleries');
  CheckDirectory(Setup.Language_Dir,'Path to language files');
  CheckDirectory(Setup.Mail_Dir,'Path to email, email file attaches, and notices');
  CheckDirectory(Setup.Conf_Dir,'Path to conferences');
  CheckDirectory(Setup.Data_Dir,'Path to BBS data files');
  CheckDirectory(Setup.Display_Dir,'Path to display text files');
  CheckDirectory(Setup.Door_Dir,'Path to doors and door batch files');
  CheckDirectory(Setup.CelNet_Dir,'Path to CelerityNet Network files');
  CheckDirectory(Setup.Node_Dir,'Path to Node-specific files');
  CheckDirectory(Setup.Multi_Dir,'Path to multinode semaphore files');
  CheckDirectory(Setup.NUU_Dir,'Path to new user applications');
  CheckDirectory(Setup.Audio_Dir,'Path to multimedia/sound files');
  CheckDirectory(Setup.Main_Dir,'Path to main BBS files (users)');
  CheckDirectory(Setup.Archive_Dir,'Path to temporary archive storage');
  CheckDirectory(Setup.Buffer_Dir,'Path to slow files buffer storage');
  CheckDirectory(Setup.Swap_Dir,'Path to temporary swap files');
  CheckDirectory(Setup.Temp_Dir,'Path to temporary upload workspace');

  LocateArchivers;
  if Setup.ExternalChatCall then CheckDirectory(Setup.Audio_Dir,'Path to audio files');
  if Setup.RequireUpload then CheckDirectory(Setup.NUU_Dir,'Path to new user validation uploads');
  CheckRange(Setup.UseCom,0,8,'COM: port');
  CheckRange(Setup.MinTimeout,1,MaxInt,'input time out');
  CheckRange(Setup.SysopLevel,1,100,'Co-Sysop Level');
  ValidTimes:=True;
  for LevelIndex:=1 to 10 do
    if ValidTimes and (Setup.UserTime[LevelIndex]<1) then begin
      ValidTimes:=False;
      ReportError('Time per day has non-positive entries')
    end;
  if Errors>0 then Halt(100);
  InitializeOneLiners;
  InitDialDir(Setup.Conf_Dir+'BBSList.LST');
  InitializeArt(Setup.Conf_Dir+'gallery.art');
  killfiles(Setup.Buffer_Dir);
  LoadSetup
end;

procedure LoadQuoteFormats;
var
  F: Text;
  FieldIndex, FormatIndex: Word;
  Line: String[128];
  Fields: array[1..3,1..3] of String[80] absolute QuoteFormats;
begin
  QuoteFormats[1].Header:='';
  QuoteFormats[1].Prefix:='|2->|1';
  QuoteFormats[1].Footer:='|2-- End of Quote --';
  QuoteFormats[2].Header:='|2---Quoted by %1';
  QuoteFormats[2].Prefix:='|2%2>|1';
  QuoteFormats[2].Footer:='|2-- End of Quote --';
  QuoteFormats[3].Header:='|2- %1 is rumoured to have said...';
  QuoteFormats[3].Prefix:='|2"|1';
  QuoteFormats[3].Footer:='|2-- That is all that was written --';
  Assign(F,Setup.Display_Dir+'Quote.fmt');
  Reset(F);
  if IOResult<>0 then close(F)
  else begin
    FieldIndex:=0;
    FormatIndex:=1;
    repeat
      Inc(FieldIndex);
      if FieldIndex>3 then begin
        FieldIndex:=1;
        Inc(FormatIndex)
      end;
      ReadLn(F,Line);
      Fields[FormatIndex,FieldIndex]:=Line
    until Eof(F) or ((FormatIndex=3) and (FieldIndex=3));
    TextClose(F);
    close(F)
  end
end;

procedure InitializeUserFile;
var
  Header: UserRec;
  ErrorCode, Reserved: Integer;
  PendingKey: Char;
  ReservedName: String[30];
  StartMinute: Integer;
begin
  Assign(UFile,Setup.Main_Dir+'USERS');
  ErrorCode:=ResetFile(File(UFile),SizeOf(UserRec),2);
  if ErrorCode=4 then Halt;
  if ErrorCode<>0 then begin
    WriteLn(Usr,'User file error #',ErrorCode,' encountered!');
    WriteLn(Usr);
    WriteLn(Usr,'  Possible Problems with ',Setup.Main_Dir,'USERS');
    WriteLn(Usr,'   '+#254+' If you are running multiple nodes, you may have a sharing violation.');
    WriteLn(Usr,'   '+#254+' You may not have enough FILES in your CONFIG.SYS.');
    WriteLn(Usr,'   '+#254+' You are setting up a new system and have yet to create USERS.');
    if KeyPressed then PendingKey:=ReadKey;
    Write(Usr,'Initialize a new user file?  ');
    StartMinute:=timer;
    repeat until KeyPressed or (StartMinute+2<timer);
    if not KeyPressed then Halt(51);
    if UpCase(ReadKey)<>'Y' then Halt(51);
    Rewrite(UFile);
    if IOResult<>0 then begin
      WriteLn(Usr,'Unable to create!');
      Halt(51)
    end;
    FillChar(Header,SizeOf(Header),0);
    Header.RealName:='2.04';
    Seek(UFile,0);
    Write(UFile,Header)
  end;
  Seek(UFile,0);
  Read(UFile,Header);
  close(UFile)
end;

function OpenDirectOutput(var Stream: TextRec): Integer;
begin
  Stream.Handle:=1;
  Stream.Mode:=fmInOut;
  Stream.BufEnd:=0;
  Stream.BufPos:=0;
  OpenDirectOutput:=0
end;

function CloseDirectOutput(var Stream: TextRec): Integer;
begin
  Stream.Handle:=0;
  Stream.Mode:=fmClosed;
  Stream.BufEnd:=0;
  Stream.BufPos:=0;
  CloseDirectOutput:=0
end;

function IgnoreTextIO(var Stream: TextRec): Integer;
begin
  IgnoreTextIO:=0
end;

procedure InitializeFiles(UpgradeFiles: Boolean);
var
  Reserved, I: Integer;
  CommandInterpreter: String;
  ReservedStreams: array[1..512] of Byte;
  NetworkLog: File;
  ReservedStatus: Word;
  Status: SystemCallsRec;

  procedure ClearFile(var Stream);
  var F: Dos.FileRec absolute Stream;
  begin
    F.Handle:=0;
    F.Name[0]:=#0
  end;

  procedure PrepareSystemLog;

    procedure TrimSystemLog;
    var
      Count, I: Integer;
      Entry: LogRec;
    begin
      Write(Usr,'Auto-deleting System Log - please stand by ... ');
      Reset(SystemLogFile);
      Count:=FileSize(SystemLogFile) div 2;
      for I:=1 to Count do begin
        Seek(SystemLogFile,I+Count-1);
        Read(SystemLogFile,Entry);
        Seek(SystemLogFile,I-1);
        Write(SystemLogFile,Entry)
      end;
      Seek(SystemLogFile,Count-1);
      Truncate(SystemLogFile);
      close(SystemLogFile);
      WriteLn(Usr,'Done.')
    end;

  begin
    if Setup.Node_Dir[Length(Setup.Node_Dir)]<>'\' then Setup.Node_Dir:=Setup.Node_Dir+'\';
    Assign(SystemLogFile,Setup.Data_Dir+'Syslog.'+strint(Setup.BBSNode));
    Reset(SystemLogFile);
    if IOResult<>0 then begin
      Rewrite(SystemLogFile);
      if IOResult<>0 then begin
        WriteLn(Usr,'Unable to create '+Setup.Data_Dir+'syslog.'+strint(Setup.BBSNode));
        Halt
      end
    end;
    close(SystemLogFile);
    if FileSize(SystemLogFile)>1000 then TrimSystemLog
  end;

  procedure PrepareTopTen;
  var
    F: File of TopTenRec;
    Entry: TopTenRec;
    Category, Place: Byte;
  begin
    if not exist(Setup.Data_Dir+'topten.dat') then begin
      Assign(F,Setup.Data_Dir+'topten.dat');
      Rewrite(F);
      Entry.Name:='Nobody';
      Entry.KUp:=0;
      Entry.KDn:=0;
      Entry.NumUp:=0;
      Entry.NumDn:=0;
      Entry.Posts:=0;
      Entry.Code:=1;
      for Category:=1 to 6 do begin
        Entry.Code:=Category;
        for Place:=1 to 10 do Write(F,Entry)
      end;
      close(F)
    end
  end;

begin
  InitSpare1:=False;
  DszLogPath:=GetEnv('DSZLOG');
  if DszLogPath='' then begin
    WriteLn(Usr,'DSZ Log not set.');
    WriteLn(Usr,'Please add  "SET DSZLOG=C:\DSZ.LOG" to your AUTOEXEC.BAT.');
    WriteLn(Usr);
    Halt
  end;
  CommandInterpreter:=GetEnv('COMSPEC');
  if CommandInterpreter='' then begin
    WriteLn(Usr,'COMSPEC not set.');
    WriteLn(Usr,'Please add  "SET COMSPEC=c:\command.com" (or other appropriate path pointing to');
    WriteLn(Usr,'your DOS command interpreter) to your AUTOEXEC.BAT.');
    WriteLn(Usr);
    Halt
  end;
  TextRec(Output).OpenFunc:=@OpenDirectOutput;
  TextRec(Output).CloseFunc:=@CloseDirectOutput;
  TextRec(Output).FlushFunc:=@writechars;
  TextRec(Output).InOutFunc:=@writechars;
  TextRec(Input).InOutFunc:=@directinchars;
  TextRec(Input).OpenFunc:=@IgnoreTextIO;
  TextRec(Input).CloseFunc:=@IgnoreTextIO;
  TextRec(Input).FlushFunc:=@IgnoreTextIO;
  killfile(Setup.Node_Dir+'xferlist.kau');
  killfile(Setup.Multi_Dir+'notenote.'+strint(Setup.BBSNode));
  LoadQuoteFormats;
  LoadHotkeys;
  if not exist(Setup.Multi_Dir+'Nodelist.nod') then initnodelist;
  if ReadStatus(Status,Setup.BBSNode) then ;
  ScreenOut:=Status.ScreenOutput;
  Assign(NetworkLog,Setup.Node_Dir+'network.log');
  Reset(NetworkLog);
  if FileSize(NetworkLog)>150000 then Rewrite(NetworkLog);
  close(NetworkLog);
  FillChar(CurrentUser,SizeOf(CurrentUser),0);
  IOCode:=0;
  OutputLineCount:=0;
  OnlineName:='';
  ChainedInput:='';
  ChatPartner:='';
  InitSpare2:=False;
  UNum:=-1;
  StartupUserNumber:=-2;
  UserBreak:=False;
  InitSpare3:=False;
  InitSpare4:=False;
  AbortOutput:=False;
  LineEditorInput:=False;
  PreserveLeadingSpaces:=False;
  CheckSysopPw:=False;
  Online:=False;
  LocalCall:=True;
  ChatMode:=False;
  TextTrap:=False;
  PrinterEcho:=False;
  Snoop:=False;
  SnoopedChars:=0;
  PrinterChars:=0;
  TrappedChars:=0;
  PendingScrollChars:=0;
  InScrollback:=False;
  FillChar(CurrentUser,SizeOf(CurrentUser),0);
  LogonReset:=False;
  RemoteLineFeeds:=True;
  LastRemoteColor:=0;
  InputLimit:=80;
  StatusBaud:=BaudRate(Setup.LockedDTERate);
  ArqConnect:=False;
  TimeLock:=False;
  InGetStr:=False;
  ModemInLock:=False;
  ModemOutLock:=False;
  TempSysop:=False;
  SysopNext:=False;
  ForceHangup:=False;
  InitSpare5:=False;
  SessionEnded:=False;
  InitSpare6:=False;
  InitSpare7:=False;
  InitSpare8:=False;
  PadWithDots:=False;
  RegularLevel:=0;
  RegularXferLevel:=0;
  IsAuthor:=False;
  if Setup.UseCom<>0 then SetBaud(BaudRate(Setup.LockedDTERate));
  for I:=1 to 6 do ClearFile(StartupFiles[I]);
  PrepareTopTen;
  InitializeUserFile;
  PrepareSystemLog;
  QuietXfer:=False;
  SkipNewscan:=False;
  BackDoor:=False
end;

function StartupCheck: Boolean;
begin
  StartupCheck:=True
end;

procedure WriteStartupBanner;
begin
  WriteLn(Usr,#13#13#13);
  WriteLn(Usr,'Celerity BBS v','2.04','  ','05/17/96');
  WriteLn(Usr,'Copyright 1990, 1992, 1994 Brendon Woirhaye & David Hicks');
  WriteLn(Usr,'All Rights Reserved.');
  WriteLn(Usr)
end;

procedure AssignName(var Stream: Text; NewName: TextName);
begin
  with TextRec(Stream) do begin
    Move(NewName[1],Name,Length(NewName));
    Name[Length(NewName)]:=#0
  end
end;

procedure InstallTextStreams(Mode: Byte);
var
  Reg: Registers;
  Reserved: Word;
begin
  Reg.AH:=$0F;
  Intr($10,Reg);
  if Reg.AL=7 then StartupVideoSegment:=$B000
  else StartupVideoSegment:=$B800;
  TextRec(Input).Mode:=fmInput;
  Move(Output,Usr,SizeOf(Text));
  Move(Output,Direct,SizeOf(Text));
  Move(Input,DirectIn,SizeOf(Text));
  with TextRec(Direct) do begin
    OpenFunc:=@OpenDirectOutput;
    CloseFunc:=@CloseDirectOutput;
    FlushFunc:=@directoutchars;
    InOutFunc:=@directoutchars;
    BufPtr:=@Buffer
  end;
  with TextRec(DirectIn) do begin
    Mode:=fmInput;
    InOutFunc:=@readcharfunc;
    OpenFunc:=@IgnoreTextIO;
    FlushFunc:=@IgnoreTextIO;
    CloseFunc:=@IgnoreTextIO;
    BufPtr:=@Buffer
  end;
  TextRec(Usr).BufPtr:=@TextRec(Usr).Buffer;
  AssignName(Usr,'USR');
  AssignName(Direct,'DIRECT');
  AssignName(DirectIn,'DIRECT-IN');
  AssignName(Output,'OUTPUT');
  AssignName(Input,'INPUT')
end;

begin
  InstallTextStreams(1);
  SentBytes:=0;
  ReceivedBytes:=0;
  CheckBreak:=False;
  CheckEOF:=False;
  NodeTimeout:=1500;
  for InitIndex:=0 to 9 do NumberStrings[InitIndex]:=strint(InitIndex);
  for InitIndex:=0 to 9 do AccessInputs[InitIndex]:=0;
  ClearTextCache;
  ScrollCapture:=True;
  PendingLines:=0;
  FillChar(ScreenLines[1],20*SizeOf(ScreenLine),0)
end.
