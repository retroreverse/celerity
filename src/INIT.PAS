{ Startup checks and session initialization. }
{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit INIT;

interface

uses Crt, Dos, Records, Vars, TitlePg, GenSubs, Subs1, UserRet, Modem, LangText, TermIO, BackScrl,
     ConfigRT, ArtGal, MainCore, SysAvail, Callog;

type
  TextName = String[80];
  ConfigMessage = String[128];

var
  InitIndex: Integer;  { Init index in INIT }
  Direct: Text absolute DirectOut;  { Direct in INIT }
  NumberStrings: MessageParameters absolute VARS.Params;  { Number strings in INIT }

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

{ Check version expiry using resettimeout. }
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

{ Parse hotkey and update KeyName. }
procedure ParseHotkey(KeyName: String; var KeyCode: Word);
var
  Modifier, FunctionNumber, ScanCode: Byte;  { Modifier, function number and scan code for ParseHotkey }
  Code: packed record
    ScanCode, Extended: Byte  { +0x00 Scan code and extended in INIT }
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
    ScanCode:=FunctionNumber+58;
    case Modifier of
      1: ScanCode:=ScanCode+45;
      2: ScanCode:=ScanCode+35;
      3: ScanCode:=ScanCode+25
    end
  end
  else if KeyName='HOME' then
    case Modifier of
      0,3: ScanCode:=71;
      1: ScanCode:=$FF;
      2: ScanCode:=119
    end
  else if KeyName='END' then
    case Modifier of
      0,3: ScanCode:=79;
      1: ScanCode:=$FF;
      2: ScanCode:=117
    end
  else if KeyName='INS' then
    case Modifier of
      0,3: ScanCode:=82;
      1,2: ScanCode:=$FF
    end
  else if KeyName='DEL' then
    case Modifier of
      0,3: ScanCode:=83;
      1,2: ScanCode:=$FF
    end
  else if KeyName='PGUP' then
    case Modifier of
      0,3: ScanCode:=73;
      1: ScanCode:=$FF;
      2: ScanCode:=132
    end
  else if KeyName='PGDN' then
    case Modifier of
      0,3: ScanCode:=81;
      1: ScanCode:=$FF;
      2: ScanCode:=118
    end
  else if KeyName='PSCR' then
    case Modifier of
      0,1,3: ScanCode:=$FF;
      2: ScanCode:=114
    end
  else if KeyName='->' then
    case Modifier of
      0,3: ScanCode:=77;
      1: ScanCode:=$FF;
      2: ScanCode:=116
    end
  else if KeyName='<-' then
    case Modifier of
      0,3: ScanCode:=75;
      1: ScanCode:=$FF;
      2: ScanCode:=115
    end
  else if KeyName='UP' then
    case Modifier of
      0,3: ScanCode:=72;
      1,2: ScanCode:=$FF
    end
  else if KeyName='DN' then
    case Modifier of
      0,3: ScanCode:=80;
      1,2: ScanCode:=$FF
    end
  else if (KeyName[1] in ['0'..'9']) then
    case Modifier of
      0,2,3: ScanCode:=$FF;
      1: if KeyName[1]='0' then ScanCode:=129
         else ScanCode:=valu(KeyName)+119
    end
  else if KeyName='EQU' then
    case Modifier of
      0,2,3: ScanCode:=$FF;
      1: ScanCode:=131
    end
  else if KeyName='MIN' then
    case Modifier of
      0,2,3: ScanCode:=$FF;
      1: ScanCode:=130
    end
  else if KeyName='BRK' then
    case Modifier of
      0,1,3: ScanCode:=$FF;
      2: ScanCode:=0
    end
  else if (KeyName[1] in ['A'..'Z']) and (Modifier=1) then
    case KeyName[1] of
      'Q': ScanCode:=16;
      'W': ScanCode:=17;
      'E': ScanCode:=18;
      'R': ScanCode:=19;
      'T': ScanCode:=20;
      'Y': ScanCode:=21;
      'U': ScanCode:=22;
      'I': ScanCode:=23;
      'O': ScanCode:=24;
      'P': ScanCode:=25;
      'A': ScanCode:=30;
      'S': ScanCode:=31;
      'D': ScanCode:=32;
      'F': ScanCode:=33;
      'G': ScanCode:=34;
      'H': ScanCode:=35;
      'J': ScanCode:=36;
      'K': ScanCode:=37;
      'L': ScanCode:=38;
      'Z': ScanCode:=44;
      'X': ScanCode:=45;
      'C': ScanCode:=46;
      'V': ScanCode:=47;
      'B': ScanCode:=48;
      'N': ScanCode:=49;
      'M': ScanCode:=50
    end;
  Code.Extended:=1;
  Code.ScanCode:=ScanCode
end;

{ Load hotkeys using SYSTEM.KBD. }
procedure LoadHotkeys;
type
  HotkeyEntry = packed record
      ScanCode: Byte;  { +0x00 Scan code in HotkeyEntry }
      Description: String[20];  { +0x01 Description in HotkeyEntry }
      Command: String[60];  { +0x16 Command being processed }
      Key: String[5]  { +0x53 Key in HotkeyEntry }
    end;
var
  Reserved: Word;  { Reserved storage }
  F: Text;  { File opened using Setup.Main_Dir }
  Line: String;  { Line for LoadHotkeys }
  KeyCode: Word;  { Code of the selected key }
  Entries: array[1..50] of HotkeyEntry absolute ScrollKeys;  { Entries table for LoadHotkeys }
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

{ Validate configuration and update Errors. }
procedure ValidateConfiguration;
var
  Errors, LevelIndex: Integer;  { Errors and level index for ValidateConfiguration }
  ValidTimes: Boolean;  { Valid times flag for ValidateConfiguration }

  { Return the result of UpString. }
  function NormalizePath(Path: String): String;
  begin
    if Path[Length(Path)]<>'\' then Path:=Path+'\';
    NormalizePath:=UpString(Path)
  end;

  { Update Errors for ValidateConfiguration. }
  procedure ReportError(Message: ConfigMessage);
  begin
    if Errors=0 then WriteLn(Usr,'Configuration Errors:');
    Errors:=Errors+1;
    WriteLn(Usr,Errors,'. ',Message)
  end;

  { Check directory and update Path. }
  procedure CheckDirectory(Path, Description: TextName);
  var
    Found: SearchRec;  { Working SearchRec record }
    ErrorCode: Integer;  { Error code for CheckDirectory }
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

  { Check range using ReportError. }
  procedure CheckRange(Value, Minimum, Maximum: Integer; Description: TextName);
  begin
    if (Value<Minimum) or (Value>Maximum) then
      ReportError('Bad '+Description+' value: '+strint(Value))
  end;

  { Check name using ReportError. }
  procedure CheckName(Description, Value: String);
  begin
    if Length(Value)<3 then begin
      ReportError(Description+' must be at least 3 characters.');
      Exit
    end
  end;

  { Call LocateProgram for ValidateConfiguration. }
  procedure LocateArchivers;

    { Update Path for LocateArchivers. }
    procedure LocateProgram(Name: String; var Path: String);
    var
      Found: String;  { Found from FSearch }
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

{ Load quote formats using Quote.fmt. }
procedure LoadQuoteFormats;
var
  F: Text;  { File opened using Setup.Display_Dir }
  FieldIndex, FormatIndex: Word;  { Field index and format index for LoadQuoteFormats }
  Line: String[128];  { Line for LoadQuoteFormats }
  Fields: array[1..3,1..3] of String[80] absolute QuoteFormats;  { Fields table for LoadQuoteFormats }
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

{ Initialize user file and update ErrorCode. }
procedure InitializeUserFile;
var
  Header: UserRec;  { Data written to UFile }
  ErrorCode, Reserved: Integer;  { Error code and reserved for InitializeUserFile }
  PendingKey: Char;  { Pending key for InitializeUserFile }
  ReservedName: String[30];  { Reserved storage }
  StartMinute: Integer;  { Start minute for InitializeUserFile }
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

{ Open direct output and update Stream.Handle. }
function OpenDirectOutput(var Stream: TextRec): Integer;
begin
  Stream.Handle:=1;
  Stream.Mode:=fmInOut;
  Stream.BufEnd:=0;
  Stream.BufPos:=0;
  OpenDirectOutput:=0
end;

{ Close direct output and update Stream.Handle. }
function CloseDirectOutput(var Stream: TextRec): Integer;
begin
  Stream.Handle:=0;
  Stream.Mode:=fmClosed;
  Stream.BufEnd:=0;
  Stream.BufPos:=0;
  CloseDirectOutput:=0
end;

{ Evaluate IgnoreTextIO for INIT. }
function IgnoreTextIO(var Stream: TextRec): Integer;
begin
  IgnoreTextIO:=0
end;

{ Initialize files using xferlist.kau and Nodelist.nod. }
procedure InitializeFiles(UpgradeFiles: Boolean);
var
  Reserved, I: Integer;  { Reserved storage }
  CommandInterpreter: String;  { Command interpreter from GetEnv }
  ReservedStreams: array[1..512] of Byte;  { Reserved storage }
  NetworkLog: File;  { File opened using Setup.Node_Dir }
  ReservedStatus: Word;  { Reserved storage }
  Status: SystemCallsRec;  { Working SystemCallsRec record }

  { Clear file and update F.Handle. }
  procedure ClearFile(var Stream);
  var F: Dos.FileRec absolute Stream;  { F for ClearFile }
  begin
    F.Handle:=0;
    F.Name[0]:=#0
  end;

  { Prepare system log and update Setup.Node_Dir. }
  procedure PrepareSystemLog;

    { Call Truncate for PrepareSystemLog. }
    procedure TrimSystemLog;
    var
      Count, I: Integer;  { Count and i for TrimSystemLog }
      Entry: LogRec;  { Data read from SystemLogFile }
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

  { Prepare top ten using topten.dat. }
  procedure PrepareTopTen;
  var
    F: File of TopTenRec;  { File opened using Setup.Data_Dir }
    Entry: TopTenRec;  { Data written to F }
    Category, Place: Byte;  { Category and place for PrepareTopTen }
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

{ Evaluate StartupCheck for INIT. }
function StartupCheck: Boolean;
begin
  StartupCheck:=True
end;

{ Write startup banner. }
procedure WriteStartupBanner;
begin
  WriteLn(Usr,#13#13#13);
  WriteLn(Usr,'Celerity BBS v','2.04','  ','05/17/96');
  WriteLn(Usr,'Copyright 1990, 1992, 1994 Brendon Woirhaye & David Hicks');
  WriteLn(Usr,'All Rights Reserved.');
  WriteLn(Usr)
end;

{ Set up the file name for subsequent I/O. }
procedure AssignName(var Stream: Text; NewName: TextName);
begin
  with TextRec(Stream) do begin
    Move(NewName[1],Name,Length(NewName));
    Name[Length(NewName)]:=#0
  end
end;

{ Install text streams and update StartupVideoSegment. }
procedure InstallTextStreams(Mode: Byte);
var
  Reg: Registers;  { Reg for InstallTextStreams }
  Reserved: Word;  { Reserved storage }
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
