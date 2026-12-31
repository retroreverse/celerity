{ Login checks and caller setup. }
{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit GETLOGIN;

interface

uses Records;

var
  AnsiDetect, AvtDetect, TermDetect, RipDetect, NaplpsDetect: Boolean;  { ANSI detect, avt detect, term detect, rip detect and naplps detect flag }
  SavedUser: UserRec;  { Working UserRec record }
  ShellDone, ShellApply: Boolean;  { Shell done and shell apply flag }
  ShellUsed: array[1..5] of Boolean;  { Shell used table }
  LoggedIn: Boolean;  { Logged in flag }
  ShellPasswords: array[1..3] of String[30];  { Shell passwords table }

procedure RejectUser;
procedure Holidays;
procedure SysopNotices;
procedure LogCallType(Kind: Byte);
function NetLogin(S: String): Byte;
procedure VerifyUser;
procedure InitChatMail;
procedure LogonScreens;
procedure LogonUser;
procedure ShowTopInfo;
procedure TopOff;
function getunum: Boolean;
procedure SetShellTerm;
procedure ShowShell(Kind: Byte);
procedure getsystempassword(N: Byte);
procedure ShellEnter;
procedure matrixnewuser;
procedure matrixchat;
procedure matrixfeedback;
procedure matrixlogoff;
procedure matrixcheck;
function ShellLogon: Boolean;
function system1: Byte;
function system2: Byte;
procedure VaxDirectory(Kind: Byte);
function system3: Byte;
function LightBarShell: Byte;
function RunLogShell: Byte;
function LogonMenu: Byte;
procedure UnixCommand(Command: String);
function UnixShell: Byte;
procedure CheckLockout;
procedure CelNetLink;
procedure DetectTerm;
procedure CAELogon;
procedure PickAccount;
procedure getloginproc;
procedure RunCAE;
procedure WelcomeCaller;
procedure ResetLogon;
procedure CmdLineLogon;
procedure DoLogon;
procedure getlogindummy;

implementation

uses Crt, Dos, Vars, GENSUBS, EMAIL, LANGTEXT, MAINCORE, SUBS1, USERRET,
     CALLOG, NEWUSER, SYSAVAIL, FILENET, NODECHAT, TERMIO, TVSTRM1, STATMENU,
     NEWS, TOP10, ONELINER, VOTING, MENUCMD, MAILRET, DOORS, PROTOCOL,
     WINDOWS, LANGSEL, INIT, INIT16, MODEM, TITLEPG, TASKER, CHATSTUF, FSCHAT;

type
  LoginSettings = packed record
    Prefix: array[0..423] of Byte;  { +0x00 Prefix entries in LoginSettings }
    LoginMode: Integer;  { +0x1A8 Login mode in LoginSettings }
    Reserved: array[426..661] of Byte;  { +0x1AA Reserved space in LoginSettings }
    ShowConnectionNotice: Boolean;  { +0x296 Show connection notice flag in LoginSettings }
    PasswordPrefix: array[663..4960] of Byte;  { +0x297 Password prefix entries in LoginSettings }
    SysopLoginPassword: String[15];  { +0x1361 Sysop login password in LoginSettings }
    PasswordPad: array[4977..4982] of Byte;  { +0x1371 Password pad entries in LoginSettings }
    ShellPassword1, ShellPassword2, ShellPassword3: String[30];  { +0x1377 Shell password1, shell password2 and shell password3 in LoginSettings }
    RestrictedBaudPad: array[5076..5106] of Byte;  { +0x13D4 Restricted baud pad entries in LoginSettings }
    RestrictedBaudPassword: String[30];  { +0x13F3 Restricted baud password in LoginSettings }
    SpeedMaskPrefix: array[5138..7397] of Byte;  { +0x1412 Speed mask prefix entries in LoginSettings }
    LowSpeedMask, HighSpeedMask: Word  { +0x1CE6 Low speed mask and high speed mask in LoginSettings }
  end;

var
  LoginSetup: LoginSettings absolute Setup;  { Login setup in GETLOGIN }


{ Refuse the login attempt. }
procedure RejectUser;
var I: Byte;
begin
  DeleteUser(UNum);
  for I:=1 to 5 do DeleteInfAnswers(I,CurrentUser.Handle);
  WriteSystemLog(21,Abs(CurrentUser.Level),CurrentUser.Handle);
  if (CurrentUser.Level=-2) or (CurrentUser.Level=-3) then begin
    Write(Txt(1105));
    Write(Txt1(1107,Setup.ShellCom[Abs(CurrentUser.Level)]));
    Write(Txt1(1108,Setup.ShellCom[Abs(CurrentUser.Level)]));
    Write(Txt(3500))
  end;
  if CurrentUser.Level=-1 then Write(Txt(3502));
  if CurrentUser.Level=-4 then Write(Txt(1110));
  if CurrentUser.Level=-5 then begin
    Write(Txt(1115));
    Write(Txt1(1117,StrInt(CurrentUser.VoteYes)),Txt1(1118,StrInt(CurrentUser.VoteNo)));
    Write(Txt(1113));
    Write(Txt(3504))
  end
end;

{ Update CurrentUser.UDPoints during Holidays. }
procedure Holidays;
begin
  if Copy(datestr(now),1,5)='10/31' then begin
    writestr(Txt(1125)+'*');
    if UpString(Copy(LastInput,1,14))='TRICK OR TREAT' then begin
      Write(Txt(1126));
      CurrentUser.UDPoints:=CurrentUser.UDPoints+10;
      Write(Txt(1127))
    end else Write(Txt(1128));
    Delay(5000)
  end;
  if Copy(datestr(now),1,5)='12/25' then begin
    writestr(Txt(1130)+'*');
    CurrentUser.UDPoints:=CurrentUser.UDPoints+10;
    Write(Txt(1132));
    Delay(5000)
  end
end;

{ Access System.Not and system.not. }
procedure SysopNotices;
begin
  if issysop(3) and exist(Setup.Data_Dir+'System.Not') then begin
    Write(Txt(1150));
    printfile(Setup.Data_Dir+'System.Not');
    writestr(Txt(1151));
    if GetYN(True) then killfile(Setup.Data_Dir+'system.not')
  end;
  if exist(Setup.Data_Dir+'Error.log') then begin
    Write(Txt(1154));
    printfile(Setup.Data_Dir+'error.log');
    Write(Txt(1155));
    if GetYN(True) then killfile(Setup.Data_Dir+'error.log')
  end
end;

{ Log call type using CountCall. }
procedure LogCallType(Kind: Byte);
var Status: SystemCallsRec;  { Working SystemCallsRec record }
begin
  CountCall;
  if ReadStatus(Status,Setup.BBSNode) then begin
    case Kind of
      0: ;
      1: ;
      2: Inc(Status.CallsLink);
      3: ;
    end;
    Inc(Status.CallsToday);
    Inc(Status.TotalCalls);
    case StatusBaud of
      300: Inc(Status.Calls300);
      1200: Inc(Status.Calls1200);
      2400: Inc(Status.Calls2400);
      4800: Inc(Status.Calls4800);
      7200: Inc(Status.Calls7200);
      9600: Inc(Status.Calls9600);
      12000: Inc(Status.Calls12000);
      14400: Inc(Status.Calls14400);
      16800: Inc(Status.Calls16800);
      19200: Inc(Status.Calls19200);
      21600: Inc(Status.Calls21600);
      24000: Inc(Status.Calls24000);
      26400: Inc(Status.Calls26400);
      28800: Inc(Status.Calls28800);
      31200: Inc(Status.CallsFiler);
    else
      if StatusBaud=33600 then Inc(Status.CallsNetwork)
      else if StatusBaud=38400 then Inc(Status.Calls38400)
      else if StatusBaud=57600 then Inc(Status.Calls57600)
      else if StatusBaud=115000 then Inc(Status.Calls115k)
      else Inc(Status.CallsLocal)
    end;
    WriteStatus(Status,Setup.BBSNode)
  end else LogError('Could not read node status for node ',StrInt(Setup.BBSNode),'')
end;

{ Handle a network login. }
function NetLogin(S: String): Byte;
var Status: SystemCallsRec;  { Working SystemCallsRec record }
begin
  NetLogin:=0;
  if (Pos('NET',UpString(S))>0) and Setup.NetHost then begin
    LogCallType(1);
    disconnect(True);
    NetLogin:=1
  end else if ((S='New Net Buddy!') or (S='Net THIS Buddy!')) and (Setup.NetHost or Setup.NetHub) then begin
    LogCallType(1);
    disconnect(True);
    NetLogin:=1
  end else if S='#@DOFILES' then begin
    LogCallType(3);
    HostSession;
    NetLogin:=3;
    disconnect(True)
  end
end;

{ Access nodelist.nod. }
procedure VerifyUser;
var
  F: File of NodeIDRec;  { File opened using Setup.Multi_Dir }
  Rec: NodeIDRec;  { Data read from F }
  Found: Boolean;  { Indicates a matching entry }
  Err: Integer;  { Error from ResetFile }
  I: Word;
begin
  if withintime(Setup.TimeRestStart,Setup.TimeRestEnd) and (CurrentUser.Level<Setup.TimeRestLvl) then begin
    settimeleft(CurrentUser.RemainingTimeCredit);
    Write(Txt(1160));
    Write(Txt1(1163,Setup.TimeRestEnd));
    disconnect(False)
  end else begin
    if (Setup.BBSNode>0) and (Setup.Ext204.Unknown1=0) and not issysop(25) then begin
      Assign(F,Setup.Multi_Dir+'nodelist.nod');
      repeat
        close(F);
        Err:=ResetFile(File(F),40,2);
        if Err=2 then Rewrite(File(F),40)
      until (Err=0) or hungupon;
      Found:=False;
      for I:=0 to FileSize(F)-1 do begin
        Seek(F,I);
        Read(F,Rec);
        if (I<>Setup.BBSNode) and (CurrentUser.Handle=Rec.Username) and (Rec.Activity>2) then begin
          Write(Txt(1183));
          disconnect(False)
        end
      end;
      close(F)
    end;
    if CurrentUser.Level<0 then RejectUser;
    if CurrentUser.Level<Setup.LogonLvl then begin
      Write(Txt(1170));
      if Setup.NewUserVoting then ShowNuvStatus(CurrentUser.Handle);
      UNum:=0;
      ReadURec;
      disconnect(False)
    end else begin
      if Length(CurrentUser.RealName)<3 then CurrentUser.RealName:=GetRealName;
      if CurrentUser.BirthDate=0 then begin
        CurrentUser.BirthDate:=GetBirthDate;
        CurrentUser.UserSex:=GetGender
      end;
      CurrentUser.Age:=UserAge;
      if (Setup.StrictPhone and (Length(CurrentUser.PhoneNum)<>12)) or (CurrentUser.PhoneNum[1]=' ') then
        repeat
          writestr(Txt(1173)+'*');
          CurrentUser.PhoneNum:=LastInput
        until validphone(CurrentUser.PhoneNum) or hungupon;
      if (Copy(CurrentUser.Signature,1,2)='|1') and (CurrentUser.Signature[3] in ['0'..'9']) then
        CurrentUser.Signature:=CurrentUser.Handle;
      if CurrentUser.Color[8]=0 then CurrentUser.Color[8]:=Setup.Color8;
      if CurrentUser.Color[7]=0 then CurrentUser.Color[7]:=Setup.Color7;
      if CurrentUser.Color[6]=0 then CurrentUser.Color[6]:=Setup.Color6;
      if CurrentUser.Color[5]=0 then CurrentUser.Color[5]:=Setup.Color5;
      if CurrentUser.Color[4]=0 then CurrentUser.Color[4]:=Setup.Color4;
      if CurrentUser.Color[3]=0 then CurrentUser.Color[3]:=Setup.Color3;
      if CurrentUser.Color[2]=0 then CurrentUser.Color[2]:=Setup.Color2;
      if CurrentUser.Color[1]=0 then CurrentUser.Color[1]:=Setup.Color1;
      if CurrentUser.Password='HST' then begin
        Write(Txt(1175));
        repeat
          Write(Txt(1177))
        until getpassword or hungupon
      end;
      RequiredForms
    end
  end
end;

{ Initialize chat mail using Chat.dat. }
procedure InitChatMail;
var
  Mail: File of TChatMailbox;  { File opened using Setup.Multi_Dir }
  Entry: TChatMailbox;  { Data read from Mail }
  I: Byte;
begin
  Assign(Mail,Setup.Multi_Dir+'Chat.dat');
  Reset(Mail);
  Seek(Mail,Setup.BBSNode);
  Read(Mail,Entry);
  for I:=1 to 10 do Entry.Lines[I]:='';
  Entry.Count:=0;
  Seek(Mail,Setup.BBSNode);
  Write(Mail,Entry);
  close(Mail);
  killfile(Setup.Multi_Dir+'scroll.'+StrInt(Setup.BBSNode));
  killfile(Setup.Multi_Dir+'NodeMsg.'+StrInt(Setup.BBSNode));
  killfile(Setup.Multi_Dir+'NodeNote.'+StrInt(Setup.BBSNode));
  killfile(Setup.Multi_Dir+'Nodecmd.'+StrInt(Setup.BBSNode))
end;

{ Update Abort and Step during LogonScreens. }
procedure LogonScreens;
var
  Abort: Boolean;  { Set when the operation is interrupted }
  Entry, Step: Word;  { Entry and step for LogonScreens }

  { Show welcome using FindFirst. }
  procedure ShowWelcome;
  var
    Ext: String[3];  { Extension for ShowWelcome }
    Names: array[1..100] of String[12];  { Names table for ShowWelcome }
    SR: SearchRec;  { Working SearchRec record }
    Count: Byte;  { Index into Names }
  begin
    if TerminalEmulation>2 then Ext:='WEL'
    else if bitset(CurrentUser.TermCharacter,4) then Ext:='WAS'
    else Ext:='WTX';
    if SessionNaplps then Ext:='WNA';
    if SessionRIP then Ext:='WRP';
    FindFirst(Setup.Display_Dir+'*.'+Ext,$3F,SR);
    if (DosError=3) or (DosError=18) then
      Write(Usr,TxtUsr1(30,Ext))
    else begin
      Names[1]:=SR.Name;
      Count:=1;
      while (DosError<>3) and (DosError<>18) and (Count<100) do begin
        Inc(Count);
        FindNext(SR);
        Names[Count]:=SR.Name
      end;
      printfile(Setup.Display_Dir+Names[Random(Count)+1]);
      movexy(1,CurrentUser.DisplayLen-2)
    end
  end;

  { Show logon stats using ShowLoginStatistics. }
  procedure ShowLogonStats;
  begin
    if exist(Setup.Display_Dir+'lognstat') then ShowStatFile('lognstat')
    else ShowLoginStatistics
  end;

  { Check expiration and update Days. }
  procedure CheckExpiration;
  var
    Access: PAccess;  { Access for CheckExpiration }
    NewLevel, Days: Integer;  { New level and days for CheckExpiration }
  begin
    Days:=30;
    if now>CurrentUser.Expiration then begin
      if FindAccess(CurrentUser.Level,Access) then begin
        NewLevel:=Access^.Access30;
        Days:=Access^.Access32
      end else NewLevel:=Setup.SLevExpired;
      CurrentUser.Expiration:=now+Days*65535;
      Write(Txt(1180));
      if CurrentUser.Level<>NewLevel then
        Write(Txt2(1182,StrInt(NewLevel),StrInt(CurrentUser.Level)));
      CurrentUser.Level:=NewLevel;
      CurrentUser.UDLevel:=NewLevel;
      writeprompt;
      if CurrentUser.Level<Setup.LogonLvl then disconnect(False)
    end
  end;

  { Show news using ScanNews. }
  procedure ShowNews(Pause: Boolean);
  begin
    ScanNews(PreviousLogon,Setup.Conf_Dir+'news.bul',Pause)
  end;

  { Show top tens using ShowTopTen. }
  procedure ShowTopTens;
  begin
    if not Setup.UseTopTen or (CurrentUser.SkipTopTen and Setup.UserTopTenDisable) then Exit;
    ShowTopTen(1);
    ShowTopTen(2);
    writeprompt;
    ShowTopTen(3);
    ShowTopTen(5);
    if CurrentUser.DisplayLen<40 then begin
      writeprompt;
      ansicls
    end else Writeln;
    ShowTopTen(4);
    ShowTopTen(6);
    writeprompt
  end;

  { Show auto message using Auto.msg. }
  procedure ShowAutoMessage;
  begin
    if exist(Setup.Data_Dir+'Auto.msg') then begin
      Write(Txt(3510));
      printfile(Setup.Data_Dir+'Auto.msg');
      Write(Txt(3512))
    end
  end;

  { Show graffiti using GraffitiWall. }
  procedure ShowGraffiti;
  begin
    Write(Txt(3530));
    GraffitiWall;
    Write(Txt(3531))
  end;

  { Show ballot using voteonmandatory. }
  procedure ShowBallot;
  begin
    voteonmandatory(Setup.Conf_Dir+'ballot.vot')
  end;

  { Check voting using NuvMenu. }
  procedure CheckVoting;
  begin
    if (CurrentUser.Level>=Setup.ForceVote) and Setup.NewUserVoting and (CountUnvotedUsers>0) then
      NuvMenu
  end;

  { Check mail. }
  procedure CheckMail;
  var Count: Word;  { Count from GetNumMail }
  begin
    Count:=GetNumMail(CurrentUser.Handle);
    if (Count>0) and (Count<9999) and not Abort then emailmenu
  end;

  { Update NodeStatus.Username and NodeStatus.ChatAvail for LogonScreens. }
  procedure SetupNode;
  begin
    InitChatMail;
    NodeStatus.Username:=OnlineName;
    setnodestatus(4);
    if Setup.BBSNode>0 then begin
      ListNodes;
      NodeStatus.ChatAvail:=True;
      killfile(Setup.Node_Dir+Copy(Setup.Acronym+'___',1,3)+'_chat.nd'+StrInt(Setup.BBSNode));
      Write(Txt(1187))
    end
  end;

begin
  if not LocalCall or not InstantLogon then begin
    Abort:=False;
    for Step:=1 to 20 do
      for Entry:=1 to 20 do
        if (Setup.Sequence[Entry].Order=Step) and
           (not Abort or (Setup.Sequence[Entry].Options and 4<>4)) then
          with Setup.Sequence[Entry] do begin
            if hungupon then Exit;
            if Options and 2=2 then ansicls;
            case Entry of
              0: ;
              1: ShowWelcome;
              2: ShowLogonStats;
              3: CheckExpiration;
              4: ShowNews(True);
              5: ShowTopTens;
              6: ShowAutoMessage;
              7: ShowGraffiti;
              8: ShowBallot;
              9: CheckVoting;
              10: CheckMail;
              11: SetupNode;
              12..15: ;
              16..17: ExecuteExternal(Setup.Main_Dir+Name);
              18..20: showfile(Setup.Display_Dir+Name)
            end;
            if Options and 1=1 then begin
              UserBreak:=False;
              if NewDay then writeprompt
              else begin
                writestr(Txt(1190)+'*');
                Abort:=(UpCase(LastInput[1])='X') and not NewDay
              end
            end
          end
  end;
  ApplyUserNotices(CurrentUser);
  RestoreBatch
end;

{ Update NodeStatus.Username and Ovl16Flag during LogonUser. }
procedure LogonUser;
var
  I: Integer;
  Spare: String[9];  { Spare for LogonUser }
  Where: String[80];  { Where for LogonUser }
  Status: SystemCallsRec;  { Working SystemCallsRec record }

  { Evaluate Ratio using CurrentUser and UpBytes_All. }
  function Ratio: Integer;
  var R, D: LongInt;
  begin
    R:=CurrentUser.UpBytes_All;
    D:=CurrentUser.DnBytes_All div 100;
    if D>0 then R:=R div D else R:=100;
    if R>999 then R:=999;
    Ratio:=R
  end;

begin
  NodeStatus.Username:=OnlineName;
  setnodestatus(13);
  Ovl16Flag:=False;
  ReadURec;
  if (CurrentUser.UserID<1) or (CurrentUser.UserID>100000) then begin
    if ReadStatus(Status,0) then Status.TotalSystemIDs:=HighestUserID
    else Status.TotalSystemIDs:=-1;
    Inc(Status.TotalSystemIDs);
    WriteStatus(Status,0);
    Write(Txt2(700,strlong(CurrentUser.UserID),strlong(Status.TotalSystemIDs)));
    CurrentUser.UserID:=Status.TotalSystemIDs
  end;
  if Copy(datestr(CurrentUser.LastOn),1,2)<>Copy(datestr(now),1,2) then begin
    CurrentUser.Posts_Month:=CurrentUser.Posts_All;
    CurrentUser.Uploads_Month:=CurrentUser.Uploads_All;
    CurrentUser.Dnloads_Month:=CurrentUser.Dnloads_All;
    CurrentUser.UpBytes_Month:=CurrentUser.UpBytes_All;
    CurrentUser.DnBytes_Month:=CurrentUser.DnBytes_All
  end;
  SysopLoginName:=CurrentUser.Handle;
  TopActive:=False;
  NewDay:=False;
  if not Setup.UseTermDetect then TerminalEmulation:=CurrentUser.SavedTermEmul;
  if not LocalCall and (TerminalEmulation<>CurrentUser.SavedTermEmul) then begin
    Write(Txt(610));
    if GetYN(TerminalEmulation=0) then begin
      TerminalEmulation:=CurrentUser.SavedTermEmul;
      SessionRIP:=CurrentUser.RIP;
      SessionNaplps:=CurrentUser.Naplps;
      Write(Txt(620))
    end else Write(Txt(630))
  end;
  SysopFlagsEnabled:=False;
  if Length(LoginSetup.SysopLoginPassword)=0 then SysopFlagsEnabled:=True;
  if (CurrentUser.Level>=Setup.SysopLevel) and (Length(LoginSetup.SysopLoginPassword)>0) then begin
    CheckSysopPw:=True;
    writestr(Txt(1195)+'*');
    CheckSysopPw:=False;
    if UpString(LastInput)<>UpString(LoginSetup.SysopLoginPassword) then begin
      Write(Txt(1196));
      writeprompt
    end else SysopFlagsEnabled:=True
  end;
  VerifyUser;
  if hungupon then Exit;
  LoggedIn:=True;
  setnodestatus(13);
  setscreen(10);
  if LocalCall then StatusView:=0 else StatusView:=1;
  RestoreMainWindow:=True;
  BottomLine;
  if LocalCall then Where:=' [Local]' else Where:=' at '+ConnectParams;
  WriteSystemLog(0,1,OnlineName);
  ApplyAccess(CurrentUser);
  Holidays;
  PreviousLogon:=CurrentUser.LastOn;
  CurrentUser.LastOn:=now;
  SelectLanguageAndMenu(CurrentUser.LangSelect,CurrentUser.MenuSelect);
  settimeleft(CurrentUser.RemainingTimeCredit);
  NewScanDate:=PreviousLogon;
  if CurrentUser.Level>100 then CurrentUser.Level:=100;
  if ReadStatus(Status,0) then ;
  LoginStat1:=Status.TotalUps-CurrentUser.LastUps;
  LoginStat4:=Status.TotalMessages-CurrentUser.LastMessages;
  LoginStat2:=CurrentUser.CommPoints;
  LoginStat3:=CurrentUser.ValPoints;
  LoginStat5:=CurrentUser.Hack;
  CurrentUser.Hack:=0;
  CurrentUser.LastUps:=Status.TotalUps;
  CurrentUser.LastMessages:=Status.TotalMessages;
  CurrentUser.CommPoints:=0;
  CurrentUser.ValPoints:=0;
  IsAuthor:=False;
  StartupUserNumber:=UNum;
  CurrentUser.Hack:=0;
  Inc(CurrentUser.NumCalls);
  if timetillevent<TimeLeft-3 then begin
    Write(Txt(1192));
    writeprompt
  end;
  if CurrentUser.Level>=Setup.SysopLevel then SysopNotices;
  if not issysop(9) then begin
    Bottom;
    LogCallType(0);
    LogCaller(OnlineName);
    SendNodeNote('','!|1'+OnlineName+' logged into the BBS.')
  end;
  LogonScreens;
  WriteURec;
  if SysopIsAvail and CurrentUser.AutoChatCall then begin
    Write(Txt(1198));
    for I:=1 to 5 do
      if not keyhit then SoundEffect(1);
    ChatMode:=True
  end;
  if Setup.SystemType<>1 then begin
    if CurrentUser.UserPCR<1 then Vars.PostCallRatio:=valu(StrInt(Setup.XferPcr))
    else Vars.PostCallRatio:=CurrentUser.UserPCR;
    if CurrentUser.UserUDR<1 then Vars.UploadDownloadRatio:=valu(StrInt(Setup.UDRatio))
    else Vars.UploadDownloadRatio:=CurrentUser.UserUDR;
    if CurrentUser.UserGenR<1 then Vars.GeneralRatio:=valu(StrInt(Setup.GenRatio))
    else Vars.GeneralRatio:=CurrentUser.UserGenR
  end;
  ApplyAccess(CurrentUser);
  if CurrentUser.SpareLongs[16]=-2 then begin
    showfile(Setup.Display_Dir+'ratio.txt');
    Write('Your current upload/download ratio is ');
    Writeln(Ratio,'.');
    Writeln('Currently required upload/download ratio is ',Vars.UploadDownloadRatio,'.');
    if Vars.UploadDownloadRatio+5>Ratio then
      Writeln('Because your ratio is low, it is recommended that you reset.');
    repeat
      writestr('Please type "KEEP" or "RESET": *')
    until (UpString(LastInput)='KEEP') or (UpString(LastInput)='RESET') or hungupon;
    if UpString(LastInput)='RESET' then begin
      CurrentUser.SpareLongs[16]:=0;
      CurrentUser.SpareLongs[17]:=0
    end else if UpString(LastInput)='KEEP' then begin
      CurrentUser.SpareLongs[16]:=CurrentUser.UpBytes_All;
      CurrentUser.SpareLongs[17]:=CurrentUser.DnBytes_All
    end
  end;
  if CurrentUser.SpareLongs[16]=-1 then begin
    CurrentUser.SpareLongs[16]:=CurrentUser.UpBytes_All;
    CurrentUser.SpareLongs[17]:=CurrentUser.DnBytes_All
  end;
  SessionEnded:=False;
  setnodestatus(4)
end;

{ Show top info using Top. }
procedure ShowTopInfo;
begin
  if Setup.SecureConsole then Exit;
  Top;
  ClrScr;
  TextColor(Setup.SysopToolColor and 15);
  Write(Usr,'User Name : ',CurrentUser.Handle);
  Write(Usr,'   Password  : ',CurrentUser.Password);
  Write(Usr,'   Entered   : ');
  Bottom
end;

{ Update TopActive during TopOff. }
procedure TopOff;
begin
  TopActive:=False
end;

{ Retrieve unum and update LastRemoteColor. }
function getunum: Boolean;
var
  Name, Password: String[30];  { Name and password for getunum }
  Tries: Byte;  { Tries for getunum }
begin
  LastRemoteColor:=6;
  ansicolor(7);
  SavedUser:=CurrentUser;
  Tries:=0;
  getunum:=False;
  InputLimit:=50;
  case Setup.ShellType of
    0: writestr(Txt(3600)+'*');
    1: writestr(Txt(3602)+'*');
    2: writestr(Txt(3604)+'*');
    3: writestr(Txt(3606)+'*');
    4: writestr(Txt(3608)+'*');
    5,6: writestr(Txt(3610)+'*')
  end;
  Name:=LastInput;
  if NetLogin(LastInput)>0 then Exit;
  UNum:=LookupUser(Name);
  if (UNum<1) and (Name<>'') then
    if (Setup.ShellCom[4]='') or (Setup.ShellType=0) then begin
      CurrentUser:=SavedUser;
      DoNewUser;
      LogCallType(0);
      Exit
    end else begin
      case Setup.ShellType of
        0: Write(Txt(3612));
        1: Write(Txt(3614));
        2: Write(Txt(3616));
        3: Write(Txt(3618));
        4: Write(Txt(3620));
        5,6: Write(Txt(3622))
      end;
      CurrentUser:=SavedUser;
      Exit
    end;
  if Name='' then Exit;
  ReadURec;
  repeat
    Inc(Tries);
    ShowTopInfo;
    CheckSysopPw:=True;
    InputLimit:=50;
    case Setup.ShellType of
      0: writestr(Txt(3624)+'*');
      1: writestr(Txt(3626)+'*');
      2: writestr(Txt(3628)+'*');
      3: writestr(Txt(3630)+'*');
      4: writestr(Txt(3632)+'*');
      5,6: writestr(Txt(3634)+'*')
    end;
    CheckSysopPw:=False;
    Password:=LastInput;
    TopOff;
    if not match(Password,CurrentUser.Password) then begin
      Inc(LoginStat5);
      WriteSystemLog(0,1,CurrentUser.Handle);
      WriteSystemLog(0,2,Password);
      case Setup.ShellType of
        0: Write(Txt(3636));
        1: Write(Txt(3638));
        2: Write(Txt(3640));
        3: Write(Txt(3642));
        4: Write(Txt(3644));
        5,6: Write(Txt(3646))
      end;
    end
  until match(Password,CurrentUser.Password) or (Tries>2);
  if not match(Password,CurrentUser.Password) then begin
    Inc(CurrentUser.Hack);
    WriteURec;
    if LoginStat5>6 then HangupFile('Nicetry');
    UNum:=0;
    ReadURec;
    writeprompt
  end else begin
    if CurrentUser.Level<0 then RejectUser;
    if CurrentUser.Level>=Setup.LogonLvl then getunum:=True
    else begin
      Write(Txt(1170));
      if Setup.NewUserVoting then ShowNuvStatus(OnlineName);
      UNum:=0;
      ReadURec
    end
  end
end;

{ Set shell term and update ShellDone. }
procedure SetShellTerm;
begin
  writeprompt;
  ShellDone:=False;
  ShellApply:=False;
  CurrentUser.TermCharacter:=setbitl(CurrentUser.TermCharacter,1,True);
  CurrentUser.TermCharacter:=setbitl(CurrentUser.TermCharacter,4,True);
  CurrentUser.UseColor:=True
end;

{ Show shell and update MaxLen. }
procedure ShowShell(Kind: Byte);
var
  MaxLen, I, Count: Byte;  { Maximum length, i and count for ShowShell }

  { Show shell1 and update ChainedInput. }
  procedure ShowShell1;
  begin
    if exist(Setup.Display_Dir+'Shell.1') then
      printfile(Setup.Display_Dir+'Shell.1')
    else begin
    ChainedInput:='';
    Write(Txt(1205));
    Write(Txt5(3700,Setup.ShellCom[1],Setup.longname,Setup.shortname,'',''));
    if Length(Setup.ShellCom[2])>0 then
      Write(Txt2(3702,Setup.ShellCom[2],Setup.sys2name));
    if Length(Setup.ShellCom[3])>0 then
      Write(Txt2(3704,Setup.ShellCom[3],Setup.sys3name));
    if not Setup.private and (Length(Setup.ShellCom[4])>0) then
      Write(Txt1(3706,Setup.ShellCom[4]));
    if Length(Setup.ShellCom[5])>0 then
      Write(Txt1(3708,Setup.ShellCom[5]));
    if Length(Setup.ShellCom[6])>0 then
      Write(Txt1(3710,Setup.ShellCom[6]));
    if Length(Setup.ShellCom[7])>0 then
      Write(Txt1(3712,Setup.ShellCom[7]));
    if Length(Setup.ShellCom[8])>0 then
      Write(Txt1(3714,Setup.ShellCom[8]));
    if Length(Setup.ShellCom[9])>0 then
      Write(Txt1(3716,Setup.ShellCom[9]));
    Write(Txt(3718))
    end
  end;

  { Show shell2 and update ChainedInput. }
  procedure ShowShell2;
  var
    J: Byte;

    { List entry and update Size. }
    procedure ListEntry(S: SStr);
    var
      Size: LongInt;  { Size for ListEntry }
      Ch: Char;
      Tmp: SStr;
    begin
      S:=Copy(S+'        ',1,8);
      Size:=Ord(S[1])+Ord(S[2])*100+Ord(S[3])*1000;
      Write(UpString(S));
      Tmp:=StrInt(Ord(S[2]));
      Ch:=Tmp[2];
      case Ch of
        '1','3','5','7','8': Write(' EXE');
        '2','4','6': Write(' COM');
        '9','0': Write(' BAT')
      end;
      Write(Abs(Size):10);
      Tmp:='05/17/96';
      if Tmp[1]='0' then Tmp[1]:=' ';
      Write(Tmp:11);
      Writeln('11:2'+Copy(StrInt(Ord(S[3])*Ord(S[1])*Ord(S[2])),2,1)+'p':8)
    end;

  begin
    if exist(Setup.Display_Dir+'shell.2') then
      printfile(Setup.Display_Dir+'Shell.2')
    else begin
    ChainedInput:='';
    Write(' Volume in drive C is ');
    Write(UpString(systemname)+' '+Copy('2.04',1,1)+Copy('2.04',3,1)+Copy('2.04',4,1));
    Writeln(' Directory of  C:\BBS');
    Writeln;
    Writeln('.            <DIR>        2/02/90  11:03a');
    Writeln('..           <DIR>        2/02/90  11:03a');
    Count:=2;
    for J:=1 to 9 do
      if Length(Setup.ShellCom[J])>0 then begin
        ListEntry(Setup.ShellCom[J]);
        Inc(Count)
      end;
    Writeln('         ',Count,' File(s)   15446346 bytes free');
    Writeln
    end
  end;

begin
  WriteSystemLog(13,1,'');
  MaxLen:=0;
  for I:=1 to 9 do
    if Length(Setup.ShellCom[I])>MaxLen then MaxLen:=Length(Setup.ShellCom[I]);
  case Kind of
    1: ShowShell1;
    2: ShowShell2
  end
end;

{ Retrieve systempassword and update ShellDone. }
procedure getsystempassword(N: Byte);
var
  Unused: Byte;
begin
  WriteSystemLog(13,N+1,'');
  if Length(Setup.ShellCom[N])<1 then Exit;
  if (N=1) and (ShellPasswords[N]='') then begin
    ShellDone:=True;
    ShellUsed[1]:=True;
    Exit
  end;
  if N>1 then begin
    LogCallType(2);
    if not issysop(9) then
      case N of
        2: LogCaller('['+Setup.sys2name+' Link]');
        3: LogCaller('['+Setup.sys3name+' Link]')
      end;
    SendNodeNote('','!|1Someone used the login shell link.')
  end;
  if (ShellPasswords[N]='') and (N>1) then Halt(N+120);
  CheckSysopPw:=True;
  writestr(Txt(1212)+'*');
  CheckSysopPw:=False;
  if match(LastInput,ShellPasswords[N]) then
    if N=1 then begin
      ShellDone:=True;
      ShellUsed[1]:=True
    end else
      Halt(N+120)
end;

{ Update ShellDone and ShellApply during ShellEnter. }
procedure ShellEnter;
var
  Unused: Byte;
begin
  if Setup.ShellCom[9]='' then Exit;
  WriteSystemLog(13,10,'');
  ShellDone:=True;
  ShellApply:=True
end;

{ Update OnlineName during matrixnewuser. }
procedure matrixnewuser;
begin
  if Setup.ShellCom[4]='' then Exit;
  WriteSystemLog(13,5,'');
  if Setup.private then Exit;
  OnlineName:='';
  DoNewUser;
  SetShellTerm
end;

{ Update OnlineName and ChatPartner during matrixchat. }
procedure matrixchat;
begin
  if Setup.ShellCom[7]='' then Exit;
  WriteSystemLog(13,8,'');
  if not SysopIsAvail then begin
    Write(Txt(1215));
    SetShellTerm;
    Exit
  end;
  if OnlineName='' then begin
    writestr(Txt(1217)+':');
    OnlineName:=LastInput;
    WriteSystemLog(0,6,OnlineName)
  end;
  if OnlineName='' then Exit;
  writestr(Txt(1219)+'*');
  ChatPartner:=LastInput;
  if Length(ChatPartner)>0 then ChatMode:=True;
  WriteSystemLog(1,3,ChatPartner);
  summonbeep
end;

{ Update OnlineName during matrixfeedback. }
procedure matrixfeedback;
begin
  if Setup.ShellCom[6]='' then Exit;
  OnlineName:=CurrentUser.Handle;
  if OnlineName='' then begin
    writestr(Txt(1217)+'*');
    OnlineName:=LastInput;
    WriteSystemLog(0,6,OnlineName)
  end;
  if OnlineName='' then Exit;
  OnlineName:='Shell: '+OnlineName;
  WriteSystemLog(13,7,OnlineName);
  SysopFeedback
end;

{ End the login menu session. }
procedure matrixlogoff;
begin
  WriteSystemLog(13,9,'');
  disconnect(True)
end;


{ Update SavedUser and Name during matrixcheck. }
procedure matrixcheck;
var Name, Password: String[30];  { Name and password for matrixcheck }
begin
  SavedUser:=CurrentUser;
  InputLimit:=50;
  case Setup.ShellType of
    0: writestr(Txt(3600)+'*');
    1: writestr(Txt(3602)+'*');
    2: writestr(Txt(3604)+'*');
    3: writestr(Txt(3606)+'*');
    4: writestr(Txt(3608)+'*');
    5,6: writestr(Txt(3610)+'*')
  end;
  Name:=LastInput;
  WriteSystemLog(13,6,LastInput);
  UNum:=LookupUser(Name);
  if UNum<1 then begin
    case Setup.ShellType of
      0: Write(Txt(3612));
      1: Write(Txt(3614));
      2: Write(Txt(3616));
      3: Write(Txt(3618));
      4: Write(Txt(3620));
      5,6: Write(Txt(3622))
    end;
    CurrentUser:=SavedUser;
    SetShellTerm;
    Exit
  end;
  ReadURec;
  ShowTopInfo;
  CheckSysopPw:=True;
  case Setup.ShellType of
    0: writestr(Txt(3624)+'*');
    1: writestr(Txt(3626)+'*');
    2: writestr(Txt(3628)+'*');
    3: writestr(Txt(3630)+'*');
    4: writestr(Txt(3632)+'*');
    5,6: writestr(Txt(3634)+'*')
  end;
  TopOff;
  CheckSysopPw:=False;
  Password:=LastInput;
  if not match(Password,CurrentUser.Password) then begin
    case Setup.ShellType of
      0: Write(Txt(3636));
      1: Write(Txt(3638));
      2: Write(Txt(3640));
      3: Write(Txt(3642));
      4: Write(Txt(3644));
      5,6: Write(Txt(3646))
    end;
    UNum:=0;
    CurrentUser:=SavedUser;
    SetShellTerm;
    Exit
  end;
  if CurrentUser.Level<0 then RejectUser;
  if CurrentUser.Level>=Setup.LogonLvl then begin
    Write(Txt(1228));
    if Length(ShellPasswords[1])>1 then Write(Txt1(1231,ShellPasswords[1]));
    Write(Txt1(1230,Setup.ShellCom[1]))
  end else begin
    if CurrentUser.Level>-1 then Write(Txt(1170));
    if Setup.NewUserVoting then begin
      ShowNuvStatus(OnlineName);
      if CurrentUser.Level<0 then RejectUser;
      UNum:=0;
      ReadURec;
      Exit
    end;
    UNum:=0;
    ReadURec
  end;
  SetShellTerm
end;

{ Update ShellDone during ShellLogon. }
function ShellLogon: Boolean;
begin
  ShellLogon:=True;
  ShellDone:=True
end;

{ Update Attempts and Command during system1. }
function system1: Byte;
var
  Attempts: Byte;  { Attempts for system1 }
  Command: String[15];  { Command from UpString }
  Reserved: Word;  { Reserved storage }
begin
  Attempts:=0;
  system1:=0;
  repeat
    writestr(Txt1(3720,Setup.ShellPrompt)+'*');
    if NetLogin(LastInput)>0 then Exit;
    Inc(Attempts);
    Command:=UpString(LastInput);
    if Command<>'' then
      if (Command='?') or (Command='HELP') then ShowShell(1)
      else if Command=UpString(Setup.ShellCom[1]) then getsystempassword(1)
      else if Command=UpString(Setup.ShellCom[2]) then getsystempassword(2)
      else if Command=UpString(Setup.ShellCom[3]) then getsystempassword(3)
      else if Command=UpString(Setup.ShellCom[4]) then matrixnewuser
      else if Command=UpString(Setup.ShellCom[5]) then matrixcheck
      else if Command=UpString(Setup.ShellCom[6]) then matrixfeedback
      else if Command=UpString(Setup.ShellCom[7]) then matrixchat
      else if Command=UpString(Setup.ShellCom[8]) then matrixlogoff
      else if Command=UpString(Setup.ShellCom[9]) then ShellEnter
      else Write(Output)
  until (Attempts>9) or ShellDone or hungupon;
  Delay(500);
  if Attempts>9 then begin
    Write(Txt(1238));
    disconnect(True)
  end;
  if ShellDone then system1:=1;
  if ShellApply then system1:=2
end;

{ Update ShellDone and Attempts during system2. }
function system2: Byte;
var
  Attempts: Byte;  { Attempts for system2 }
  Command: String[15];  { Command from UpString }
begin
  system2:=0;
  ShellDone:=False;
  Attempts:=0;
  Write(Txt(1242));
  repeat
    writestr('C:\BBS>*');
    ansicolor(Setup.LightBarColor);
    if NetLogin(LastInput)>0 then Exit;
    if Length(LastInput)<1 then LastInput:='Moo!';
    Command:=UpString(LastInput);
    Inc(Attempts);
    if Length(Command)>0 then begin
      if (Command='DIR') or (Command='DIR /W') or (Command='DIR/W') then ShowShell(2);
      if Command=UpString(Setup.ShellCom[1]) then getsystempassword(1);
      if Command=UpString(Setup.ShellCom[2]) then getsystempassword(2);
      if Command=UpString(Setup.ShellCom[3]) then getsystempassword(3);
      if Command=UpString(Setup.ShellCom[4]) then matrixnewuser;
      if Command=UpString(Setup.ShellCom[5]) then matrixcheck;
      if Command=UpString(Setup.ShellCom[6]) then matrixfeedback;
      if Command=UpString(Setup.ShellCom[7]) then matrixchat;
      if Command=UpString(Setup.ShellCom[8]) then matrixlogoff;
      if Command=UpString(Setup.ShellCom[9]) then ShellEnter;
      if (Command='COMMAND') or (Command='COMMAND.COM') or (Command='VER') or (Command='VERSION') then begin
        Write(Txt(1242));
        Write(Txt1(1244,'2.04'));
        Write(Txt1(1246,RegisteredSysop));
        Write(Output)
      end;
      if Command='EXIT' then disconnect(False);
      if Command='CLS' then ansicls;
      if (Copy(Command,1,3)='DEL') or (Copy(Command,1,2)='CD') or
         (Copy(Command,1,2)='MD') or (Copy(Command,1,6)='FORMAT') then
        Write(Txt(1248))
    end else Write(Txt(1250))
  until (Attempts>=10) or ShellDone or hungupon;
  if Attempts>10 then begin
    Write(Txt(1238));
    disconnect(True)
  end;
  if ShellDone then system2:=1;
  if ShellApply then system2:=2
end;

{ Update Files and Blocks during VaxDirectory. }
procedure VaxDirectory(Kind: Byte);
var I, Files, Blocks: Word;  { I, files and blocks for VaxDirectory }

  { Update Size and Digits for VaxDirectory. }
  procedure VaxEntry(S: SStr);
  var
    Size: LongInt;  { Size for VaxEntry }
    Ch: Char;
    Digits: String[15];  { Digits from StrInt }
  begin
    Size:=Ord(S[1])+Ord(S[2])*100+Ord(S[3])*1000;
    Size:=Abs(Size);
    Digits:=StrInt(Ord(S[2]));
    Ch:=Digits[2];
    case Ch of
      '1','3','5','7','8','0': S:=S+'.EXE';
      '2','4','6','9': S:=S+'.COM'
    end;
    case Ord(S[1]) of
      0..30: S:=S+';0';
      31..60: S:=S+';1';
      61..100: S:=S+';2';
      101..255: S:=S+';3'
    end;
    case Kind of
      1: Write(Copy(UpString(S)+blankline,1,20));
      2: Write(Copy(UpString(S)+blankline,1,22),Txt(1252));
      3: Write(UpString(S));
      4: Write(Copy(UpString(S)+blankline,1,26),Size div 4096+1)
    end;
    Blocks:=Blocks+Size div 4096+1
  end;

begin
  Files:=0;
  Blocks:=0;
  Write(Txt(1254));
  for I:=1 to 9 do
    if Length(Setup.ShellCom[I])>0 then begin
      VaxEntry(Setup.ShellCom[I]);
      Inc(Files)
    end;
  Write(Output);
  if Kind=4 then Write('Total of ',Files,' files, ',Blocks,' blocks.')
  else Write('Total of  ',Files,' files.')
end;

{ Update ShellDone and Attempts during system3. }
function system3: Byte;
var
  Attempts: Byte;  { Attempts for system3 }
  Command, Reserved: String[15];  { Command and reserved for system3 }
begin
  system3:=0;
  ShellDone:=False;
  Attempts:=0;
  ansicls;
  Write(Txt(1256));
  Write(Txt(1258));
  repeat
    writestr('$ *');
    if NetLogin(LastInput)>0 then Exit;
    if Length(LastInput)<1 then LastInput:='Moo!';
    Command:=UpString(LastInput);
    Inc(Attempts);
    if Length(Command)>0 then begin
      if Command='DIR' then VaxDirectory(1);
      if Command='DIR /SEC' then VaxDirectory(2);
      if Command='DIR /ACL' then VaxDirectory(3);
      if Command='DIR /SIZ' then VaxDirectory(4);
      if Command='SHOW QUOTA' then Write(Txt(1260));
      if Command='RUN '+UpString(Setup.ShellCom[1]) then getsystempassword(1);
      if Command='RUN '+UpString(Setup.ShellCom[2]) then getsystempassword(2);
      if Command='RUN '+UpString(Setup.ShellCom[3]) then getsystempassword(3);
      if Command='RUN '+UpString(Setup.ShellCom[4]) then matrixnewuser;
      if Command='RUN '+UpString(Setup.ShellCom[5]) then matrixcheck;
      if Command='RUN '+UpString(Setup.ShellCom[6]) then matrixfeedback;
      if Command='RUN '+UpString(Setup.ShellCom[7]) then matrixchat;
      if Command='RUN '+UpString(Setup.ShellCom[8]) then matrixlogoff;
      if Command='RUN '+UpString(Setup.ShellCom[9]) then ShellEnter;
      if Command='LOGOUT' then disconnect(False);
      if Command='CLS' then ansicls;
      if (Copy(Command,1,3)='DEL') or (Copy(Command,1,2)='CD') or
         (Copy(Command,1,2)='MD') or (Copy(Command,1,6)='FORMAT') then
        Write(Txt(1262))
    end else Write(Txt(1264),#13' \',Command,'\')
  until (Attempts>=10) or ShellDone or hungupon;
  if Attempts>10 then begin
    Write(Txt(1238));
    disconnect(True)
  end;
  if ShellDone then system3:=1;
  if ShellApply then system3:=2
end;

{ Update Attempts and ShellDone during LightBarShell. }
function LightBarShell: Byte;
var
  Selected: Integer;  { Selected for LightBarShell }
  Ch: Char;
  NextSelection, Attempts: Integer;  { Next selection and attempts for LightBarShell }
  Choices: array[1..8] of record
    Name: String[30];  { +0x00 Name in GETLOGIN }
    Command: Byte  { Command being processed }
  end;
  Count, Foreground, Background: Byte;

  { Load choices and update Foreground. }
  procedure LoadChoices;
  var I: Byte;
  begin
    Foreground:=Setup.LightBarColor and 15;
    Background:=(Setup.LightBarColor shr 4) and 7;
    Count:=0;
    for I:=1 to 9 do
      if Length(Setup.ShellCom[I])>0 then begin
        Inc(Count);
        case I of
          1: Choices[Count].Name:='Enter '+Setup.ShortName;
          2: Choices[Count].Name:='Enter '+Setup.Sys2Name;
          3: Choices[Count].Name:='Enter '+Setup.Sys3Name;
          4: Choices[Count].Name:='Apply for Access';
          5: Choices[Count].Name:='Check system access';
          6: Choices[Count].Name:='Leave Feedback';
          7: Choices[Count].Name:='Call for a chat';
          8: Choices[Count].Name:='Log off shell';
          9: Choices[Count].Name:='Enter '+Setup.ShortName+' CAE'
        end;
        Choices[Count].Command:=I
      end
  end;

  { Translate the color selection to a display code. }
  function ColorCode(Color: Byte; IsBackground: Boolean): String;
  var S: String;
  begin
    if Color>7 then Color:=Color-8;
    case Color of
      0: S:='30m';
      1: S:='34m';
      2: S:='32m';
      3: S:='36m';
      4: S:='31m';
      5: S:='35m';
      6: S:='33m';
      7: S:='37m'
    end;
    if IsBackground then S[1]:=Chr(Ord(S[1])+1);
    ColorCode:=S
  end;

  { Write output for LightBarShell. }
  procedure BrightOn;
  begin
    Write(#27'[1;'+ColorCode(Foreground,False))
  end;

  { Write output for LightBarShell. }
  procedure BrightOff;
  begin
    Write(#27'[0;'+ColorCode(Foreground,False))
  end;

  { Draw bar using ansicls. }
  procedure DrawBar;
  var Reserved: array[1..4] of Byte;  { Reserved storage }
      I: Byte;

    { Draw choice using ansigotoxy. }
    procedure DrawChoice(N: Byte; S: String);
    begin
      ansigotoxy(26,N+5);
      BrightOff;
      Write('[');
      BrightOn;
      Write(N);
      BrightOff;
      Write('] ');
      BrightOff;
      Write(S)
    end;

  begin
    ansicls;
    if exist(Setup.Display_Dir+'shell.4') then
      printfile(Setup.Display_Dir+'shell.4');
    ansigotoxy(1,1);
    ansicolor(Setup.LightBarColor);
    Write(Txt(1270));
    Write(Output);
    for I:=1 to Count do DrawChoice(I,Choices[I].Name);
    Write(#27'[0m')
  end;

  { Apply the selection highlight. }
  procedure Highlight;
  begin
    ansigotoxy(30,Selected+5);
    Write(#27'[0;',ColorCode(Background,True));
    BrightOn;
    Write(Choices[Selected].Name)
  end;

  { Remove the selection highlight. }
  procedure Unhighlight;
  begin
    ansigotoxy(30,Selected+5);
    Write(#27'[0m');
    BrightOff;
    Write(Choices[Selected].Name)
  end;

  { Update EscapeKey and Attempts for LightBarShell. }
  procedure BarLoop;
  var EscapeKey: Boolean;  { Escape key flag for BarLoop }
      Key: ChatKey;  { Key for BarLoop }
  begin
    EscapeKey:=False;
    Attempts:=0;
    repeat
      if LocalCall then begin
        repeat
          Key.Extended:=False;
          Key.Code:=#255;
          bioschatkey(Key)
        until Key.Code<>#255;
        if Key.Code=#0 then bioschatkey(Key);
        if Key.Extended and SplitPending then begin
          if not UseSplitChat then SysopChat else FullScreenChat;
          SplitPending:=False
        end;
        Ch:=Key.Code;
        EscapeKey:=True
      end else Ch:=waitforchar;
      if (Ch=#27) and not LocalCall then begin
        EscapeKey:=True;
        repeat
          Ch:=waitforchar
        until (Ch<>'[') or hungupon
      end;
      Ch:=UpCase(Ch);
      case Ch of
        '1'..'8': begin
          NextSelection:=Ord(Ch)-Ord('0');
          if Count<NextSelection then NextSelection:=Selected;
          if NextSelection<>Selected then begin
            Unhighlight;
            Selected:=NextSelection;
            Highlight
          end
        end
      else if (Ch='A') or (Ch='D') or (Ch='K') or (Ch='H') then begin
        Unhighlight;
        if Selected=1 then Selected:=Count+1;
        Selected:=Selected-1;
        Highlight
      end else if (Ch='B') or (Ch='C') or (Ch='M') or (Ch='P') or (Ch='Z') or (Ch=#9) then begin
        Unhighlight;
        if Count=Selected then Selected:=0;
        Selected:=Selected+1;
        Highlight
      end else if Ch=#13 then begin
        ansicolor(Setup.Color1);
        ansicls;
        Inc(Attempts);
        case Choices[Selected].Command of
          1: getsystempassword(1);
          2: getsystempassword(2);
          3: getsystempassword(3);
          4: matrixnewuser;
          5: matrixcheck;
          6: matrixfeedback;
          7: matrixchat;
          8: matrixlogoff;
          9: ShellEnter
        end;
        if not hungupon and not ShellDone then begin
          DrawBar;
          Highlight
        end
      end
      end
    until (Attempts>10) or ShellDone or hungupon;
    if Attempts>10 then begin
      Write(Txt(1238));
      disconnect(True)
    end
  end;

begin
  Bottom;
  LightBarShell:=0;
  Attempts:=0;
  if AvtDetect or AnsiDetect or TermDetect or LocalCall then begin
    ShellDone:=False;
    LoadChoices;
    DrawBar;
    Selected:=1;
    Highlight;
    clearbreak;
    AbortOutput:=True;
    BarLoop;
    if hungupon then begin
      UNum:=0;
      ReadURec
    end;
    if ShellDone then LightBarShell:=1;
    if ShellApply then LightBarShell:=2
  end else LightBarShell:=system1;
  Write(#27'[0;',ColorCode(Background,False))
end;

{ Return DosError after calling swapexecute. }
function RunLogShell: Byte;
begin
  swapexecute(Setup.Main_Dir+'LogShell.Exe','',0);
  RunLogShell:=DosError
end;

{ Update Attempts and ShellDone during LogonMenu. }
function LogonMenu: Byte;
var
  Selected: Integer;  { Selected from valu }
  Ch: Char;
  I, Reserved, Attempts: Integer;  { I, reserved and attempts for LogonMenu }
  EscapeKey: Boolean;  { Escape key flag for LogonMenu }
  Key: ChatKey;  { Key for LogonMenu }
  Options: array[1..9] of Byte;  { Options table for LogonMenu }
  Count: Byte;  { Index into Options }

  { Write output for LogonMenu. }
  procedure ItemOff(N: Byte);
  begin
    case Options[N] of
      1: Write(Txt1(3722,StrInt(N)));
      2: Write(Txt1(3725,StrInt(N)));
      3: Write(Txt1(3728,StrInt(N)));
      4: Write(Txt1(3731,StrInt(N)));
      5: Write(Txt1(3734,StrInt(N)));
      6: Write(Txt1(3737,StrInt(N)));
      7: Write(Txt1(3740,StrInt(N)));
      8: Write(Txt1(3743,StrInt(N)));
      9: Write(Txt1(3746,StrInt(N)))
    end
  end;

  { Write output for LogonMenu. }
  procedure ItemOn(N: Byte);
  begin
    case Options[N] of
      1: Write(Txt1(3723,StrInt(N)));
      2: Write(Txt1(3726,StrInt(N)));
      3: Write(Txt1(3729,StrInt(N)));
      4: Write(Txt1(3732,StrInt(N)));
      5: Write(Txt1(3735,StrInt(N)));
      6: Write(Txt1(3738,StrInt(N)));
      7: Write(Txt1(3741,StrInt(N)));
      8: Write(Txt1(3744,StrInt(N)));
      9: Write(Txt1(3747,StrInt(N)))
    end
  end;

  { Enter ing. }
  procedure Entering(N: Byte);
  begin
    case Options[N] of
      1: Write(Txt1(3724,StrInt(N)));
      2: Write(Txt1(3727,StrInt(N)));
      3: Write(Txt1(3730,StrInt(N)));
      4: Write(Txt1(3733,StrInt(N)));
      5: Write(Txt1(3736,StrInt(N)));
      6: Write(Txt1(3739,StrInt(N)));
      7: Write(Txt1(3742,StrInt(N)));
      8: Write(Txt1(3745,StrInt(N)));
      9: Write(Txt1(3748,StrInt(N)))
    end
  end;

  { Process menu selections until exit. }
  procedure MenuLoop;
  var N: Byte;
  begin
    if exist(Setup.Display_Dir+'shell.5') then
      printfile(Setup.Display_Dir+'shell.5');
    Write(Txt(3721));
    for N:=1 to Count do ItemOff(N);
    ItemOn(Selected)
  end;

begin
  Bottom;
  LogonMenu:=0;
  Attempts:=0;
  ShellDone:=False;
  EscapeKey:=False;
  Selected:=1;
  clearbreak;
  AbortOutput:=True;
  Count:=0;
  for I:=1 to 9 do
    if Length(Setup.ShellCom[I])>0 then begin
      Inc(Count);
      Options[Count]:=I
    end;
  if AvtDetect or AnsiDetect or TermDetect or LocalCall then begin
    MenuLoop;
    repeat
      flushrepeat;
      while not charready do TimeSlice;
      if keyhit then begin
        bioschatkey(Key);
        Ch:=Key.Code;
        if Key.Extended then begin
          if SplitPending then begin
            if not UseSplitChat then SysopChat else FullScreenChat;
            SplitPending:=False
          end;
          if (Key.Code=#80) or (Key.Code=#77) then Ch:='Z';
          if (Key.Code=#72) or (Key.Code=#75) then Ch:='A'
        end
      end else begin
        Ch:=waitforchar;
        if (Ch=#27) and not LocalCall then begin
          EscapeKey:=True;
          repeat
            Ch:=waitforchar
          until (Ch<>'[') or hungupon
        end
      end;
      Ch:=UpCase(Ch);
      case Ch of
        'D','H','K': Ch:='A'
      end;
      if Ch in [#9,'B'..'C','M'] then Ch:='Z';
      case Ch of
        'A': begin
          ItemOff(Selected);
          Dec(Selected);
          if Selected<1 then Selected:=Count;
          ItemOn(Selected)
        end;
        'Z': begin
          ItemOff(Selected);
          Inc(Selected);
          if Count<Selected then Selected:=1;
          ItemOn(Selected)
        end;
        #13: begin
          ItemOff(Selected);
          Entering(Selected);
          case Options[Selected] of
            1: getsystempassword(1);
            2: getsystempassword(2);
            3: getsystempassword(3);
            4: matrixnewuser;
            5: matrixcheck;
            6: matrixfeedback;
            7: matrixchat;
            8: matrixlogoff;
            9: ShellEnter
          end;
          if not hungupon and not ShellDone then MenuLoop
        end;
        '1'..'8': begin
          ItemOff(Selected);
          Selected:=valu(Ch);
          Entering(Selected);
          Inc(Attempts);
          case Options[Selected] of
            1: getsystempassword(1);
            2: getsystempassword(2);
            3: getsystempassword(3);
            4: matrixnewuser;
            5: matrixcheck;
            6: matrixfeedback;
            7: matrixchat;
            8: matrixlogoff;
            9: ShellEnter
          end;
          if not hungupon and not ShellDone then MenuLoop
        end
      end
    until (Attempts>10) or ShellDone or hungupon;
    if Attempts>10 then begin
      Write(Txt(1238));
      disconnect(True)
    end;
    if hungupon then begin
      UNum:=0;
      ReadURec
    end;
    if ShellDone then LogonMenu:=1;
    if ShellApply then LogonMenu:=2
  end else LogonMenu:=system1
end;

{ Update Files and Blocks during UnixCommand. }
procedure UnixCommand(Command: String);
var
  I, Files, Blocks, TotalBytes: Word;  { I, files, blocks and total bytes for UnixCommand }
  ShowHidden, LongListing, Quota: Boolean;  { Show hidden, long listing and quota flag for UnixCommand }

  { Update Size and TotalBytes for UnixCommand. }
  procedure UnixList(Name: String; Display: Boolean);
  var
    Size: LongInt;  { Size for UnixList }
    Spare: String;  { Spare for UnixList }
    Empty: String[1];  { Empty for UnixList }
    Reserved: Word;  { Reserved storage }
  begin
    Size:=Ord(Name[1])+Ord(Name[2])*100+Ord(Name[3])*1000;
    Size:=Abs(Size);
    TotalBytes:=TotalBytes+Size;
    Empty:='';
    if Display then
      if LongListing then
        Write(Txt5(1050,Name,Copy(StrInt(Ord(Name[3])*Ord(Name[1])*Ord(Name[2])),2,1),
              strword(Size),'',''))
      else Write(Txt1(1051,Name));
    Blocks:=Blocks+Size div 1024+1
  end;

begin
  Files:=0;
  Blocks:=0;
  ShowHidden:=False;
  LongListing:=False;
  Quota:=False;
  if Pos('-l',Command)>0 then LongListing:=True;
  if Pos('-a',Command)>0 then ShowHidden:=True;
  if Pos('-q',Command)>0 then Quota:=True;
  if LongListing then begin
    for I:=1 to 9 do
      if Length(Setup.ShellCom[I])>0 then begin
        UnixList(Setup.ShellCom[I],False);
        Inc(Files)
      end;
    Write(Txt1(1052,StrInt(Blocks)))
  end;
  if ShowHidden then begin
    UnixList('.',True);
    UnixList('..',True);
    UnixList('.cshrc',True);
    UnixList('.login',True)
  end;
  for I:=1 to 9 do
    if Length(Setup.ShellCom[I])>0 then begin
      UnixList(Setup.ShellCom[I],True);
      Inc(Files)
    end;
  if not LongListing then Writeln
end;

{ Update ShellDone and Attempts during UnixShell. }
function UnixShell: Byte;
var
  Attempts: Byte;  { Attempts for UnixShell }
  Command, Reserved: String;  { Command and reserved for UnixShell }
begin
  UnixShell:=0;
  ShellDone:=False;
  Attempts:=0;
  ansicls;
  Writeln;
  Writeln;
  Writeln('Please wait...checking for disk quotas');
  Writeln;
  Writeln('(c)Copyright 1983-1993 Hewlett-Packard Co.,  All Rights Reserved.');
  Writeln('(c)Copyright 1979, 1980, 1983, 1985-1990 The Regents of the Univ. of California');
  Writeln('(c)Copyright 1980, 1984, 1986 Unix System Laboratories, Inc.');
  Writeln('(c)Copyright 1986-1992 Sun Microsystems, Inc.');
  Writeln('(c)Copyright 1985, 1986, 1988 Massachusetts Institute of Technology');
  Writeln('(c)Copyright 1986 Digital Equipment Corp.');
  Writeln('(c)Copyright 1990 Motorola, Inc.');
  Writeln('(c)Copyright 1990, 1991, 1992 Cornell University');
  Writeln('(c)Copyright 1988 Carnegie Mellon');
  Writeln;
  Writeln('                         RESTRICTED RIGHTS LEGEND');
  Writeln('Use, duplication, or disclosure by the U.S. Government is subject to');
  Writeln('restrictions as set forth in sub-paragraph (c)(1)(ii) of the Rights in ');
  Writeln('Technical Data and Computer Software clause in DFARS 252.227-7013.');
  Writeln('Rights for non-DOD U.S. Government Departments and Agencies are as set');
  Writeln('forth in FAR 52.227-19(c)(1,2).');
  Writeln;
  Writeln;
  Writeln('User Guest logged in');
  repeat
    writestr('$*');
    if NetLogin(LastInput)>0 then Exit;
    Command:=LastInput;
    Inc(Attempts);
    if Length(Command)>0 then
      if Copy(Command,1,2)='ls' then UnixCommand(Command)
      else if Copy(Command,1,3)='pwd' then Writeln('Current working directory is /usr/home/guest')
      else if Copy(Command,1,2)='cd' then Writeln('You are in a restriced shell and cannot change directories.')
      else if Copy(Command,1,4)='help' then begin
        Writeln;
        Writeln('You may execute one of the following commands: ');
        Writeln('  ls  (to see the contents of you''re directory)');
        Writeln('  pwd (to see what directory you are in)');
        Writeln;
        Writeln('You may also execute any command with an * by it.');
        Writeln('Since you are in a custom RSH shell you do not ');
        Writeln('as a guest have access to any other functions. ');
        Writeln
      end else if Command='logout' then begin
        Write(#13'Disconnected');
        disconnect(False)
      end else if Command='cls' then ansicls
      else if (Copy(Command,1,2)='md') or (Copy(Command,1,5)='mkdir') then
        Writeln('mkdir:  Failed to make directory; Permission denied')
      else if (Copy(Command,1,2)='rm') or (Copy(Command,1,5)='del') then
        Writeln('rm:  File not removed; Permission denied')
      else if Command=Setup.ShellCom[1] then getsystempassword(1)
      else if Command=Setup.ShellCom[2] then getsystempassword(2)
      else if Command=Setup.ShellCom[3] then getsystempassword(3)
      else if Command=Setup.ShellCom[4] then matrixnewuser
      else if Command=Setup.ShellCom[5] then matrixcheck
      else if Command=Setup.ShellCom[6] then matrixfeedback
      else if Command=Setup.ShellCom[7] then matrixchat
      else if Command=Setup.ShellCom[8] then matrixlogoff
      else if Command=Setup.ShellCom[9] then ShellEnter
      else Writeln(LastInput,': Command not found')
  until ShellDone or hungupon;
  if ShellDone then UnixShell:=1;
  if ShellApply then UnixShell:=2
end;

{ Check lockout and update CheckSysopPw. }
procedure CheckLockout;
begin
  if not Carrier or LocalCall then Exit;
  if baudallowed(StatusBaud,LoginSetup.LowSpeedMask,LoginSetup.HighSpeedMask) then Exit;
  if StatusBaud<>0 then Write(Txt1(1275,strlong(StatusBaud)))
  else Write(Txt(1277));
  Write(Output);
  if LoginSetup.RestrictedBaudPassword='' then begin
    matrixlogoff;
    Exit
  end;
  CheckSysopPw:=True;
  writestr(Txt(1279)+'*');
  Write(Output);
  CheckSysopPw:=False;
  if UpString(LastInput)=UpString(LoginSetup.RestrictedBaudPassword) then Write(Txt(1281))
  else begin
    Write(Txt(1282));
    matrixlogoff
  end
end;

{ Call swapexecute and disconnect from CelNetLink. }
procedure CelNetLink;
begin
  Writeln('This is CelerityNet!  Linking mailer...');
  swapexecute(Setup.Main_Dir+'celnet.exe',Setup.CelNet_Dir+'setup.dat SERVER',0);
  disconnect(True)
end;

{ Update TerminalEmulation and AnsiDetect during DetectTerm. }
procedure DetectTerm;
var
  Reserved: Word;  { Reserved storage }
  Reply, VisibleReply: String;  { Reply and visible reply for DetectTerm }
  Marker: Char;  { Marker for DetectTerm }
  I: Word;
  Done, LinkMailer: Boolean;  { Done and link mailer flag for DetectTerm }

  { Check response using SendChar. }
  procedure CheckResponse(S: LStr);
  var N: Byte;  { Index into S }
  begin
    for N:=1 to Length(S) do begin
      SendChar(S[N]);
      Delay(15)
    end
  end;

begin
  if LocalCall then begin
    CurrentUser.Color[3]:=Setup.Color3;
    CurrentUser.Color[1]:=Setup.Color1;
    CurrentUser.Color[2]:=Setup.Color4;
    CurrentUser.Color[4]:=Setup.Color2;
    CurrentUser.Color[5]:=Setup.Color5;
    CurrentUser.Color[6]:=Setup.Color6;
    CurrentUser.Color[7]:=Setup.Color7;
    CurrentUser.Color[8]:=Setup.Color8;
    TerminalEmulation:=4;
    TerminalEmulation:=5;
    AnsiDetect:=True
  end else begin
    TextColor(10);
    LastInput:=TxtUsr(400);
    TextColor(0);
    AnsiDetect:=False;
    AvtDetect:=False;
    TermDetect:=False;
    RipDetect:=False;
    LinkMailer:=False;
    NaplpsDetect:=False;
    Delay(Setup.ConnectDelay*100);
    CheckResponse(#27'[2J'#12);
    Delay(50);
    CheckResponse(#27'[30;40m');
    CheckResponse(#25#32#20);
    CheckResponse(#27'[6n');
    Done:=False;
    I:=0;
    Reply:='';
    repeat
      Inc(I);
      while NumChars>0 do Reply:=Reply+GetChar;
      Marker:=#0;
      if Pos('1;3R',Reply)>0 then AnsiDetect:=True;
      if Pos('1;4R',Reply)>0 then AnsiDetect:=True;
      if Pos('01;04R',Reply)>0 then AnsiDetect:=True;
      if Pos('2;4R',Reply)>0 then AnsiDetect:=True;
      if Pos('2;2R',Reply)>0 then AnsiDetect:=True;
      if Pos('4;1R',Reply)>0 then AnsiDetect:=True;
      if Pos('1;21R',Reply)>0 then AvtDetect:=True;
      if Pos('21;1R',Reply)>0 then AvtDetect:=True;
      if Pos(#27#27,Reply)>0 then Done:=True;
      if AnsiDetect or AvtDetect or TermDetect then Done:=True
    until Done or (I>30000) or hungupon;
    VisibleReply:='';
    for I:=1 to Length(Reply) do
      case Reply[I] of
        #27: VisibleReply:=VisibleReply+'[ESC]';
        #1..#26: VisibleReply:=VisibleReply+'[^'+Chr(Ord(Reply[I])+64)+']';
        #0: VisibleReply:=VisibleReply+'[NUL]'
      else VisibleReply:=VisibleReply+Reply[I]
      end;
    CheckResponse(#27'[!');
    Done:=False;
    I:=0;
    Reply:='';
    repeat
      Inc(I);
      while NumChars>0 do Reply:=Reply+GetChar;
      Marker:=#0;
      if Pos(#27#27,Reply)>0 then Done:=True;
      if Pos('RIPSCRIP',Reply)>0 then RipDetect:=True;
      if Pos('CELNET',Reply)>0 then LinkMailer:=True
    until Done or (I>30000) or hungupon;
    CheckResponse(#27'[37m');
    Write(DirectOut,#27'[2J');
    TextColor(10);
    TerminalEmulation:=4;
    LastRemoteColor:=6;
    ansicolor(7);
    SessionRIP:=RipDetect;
    TerminalEmulation:=0;
    if AnsiDetect then TerminalEmulation:=4;
    if AvtDetect then TerminalEmulation:=5;
    if TermDetect then TerminalEmulation:=3;
    if NaplpsDetect then SessionNaplps:=True;
    if RipDetect then printfile(Setup.Display_Dir+'RIPINTRO.RIP');
    ansicls;
    if AnsiDetect then Write('Terminal: ANSI');
    if AvtDetect then Write('Terminal: Avatar');
    if TermDetect then Write('Terminal: VT-100');
    if RipDetect then Write('Graphics: RIP');
    if NaplpsDetect then Write('Graphics: NAPLPS');
    Writeln;
    if LinkMailer then CelNetLink;
    SelectLanguageAndMenu(-1,-1)
  end
end;

{ Access CAEIntro.bbs and CAEINtro.bbs. }
procedure CAELogon;
var I: Integer;
begin
  ansicls;
  Write(#0#0#0);
  if Setup.UseTermDetect then DetectTerm;
  Write(Txt1(1290,Setup.LongName));
  WriteSystemLog(0,0,ConnectParams);
  CheckLockout;
  if exist(Setup.Display_Dir+'CAEIntro.bbs') then
    printfile(Setup.Display_Dir+'CAEINtro.bbs');
  Write(Output);
  if Length(Setup.ShellUploadPass)>0 then begin
    CheckSysopPw:=True;
    writestr(Txt(1221)+'*');
    CheckSysopPw:=False;
    if not match(Setup.ShellUploadPass,LastInput) then begin
      Write(Txt(1292));
      disconnect(False)
    end;
    ansicls
  end;
  writestr(Txt(1293)+'*');
  CurrentUser.RealName:=LastInput;
  writestr(Txt(1294)+'*');
  CurrentUser.PhoneNum:=LastInput;
  if (CurrentUser.RealName='') or (CurrentUser.PhoneNum='') then begin
    Write(Txt(1296));
    Delay(4000);
    disconnect(False);
    Exit
  end;
  WriteSystemLog(0,1,'CAE User '+CurrentUser.RealName);
  WriteSystemLog(0,7,CurrentUser.PhoneNum);
  CurrentUser.Handle:='CAE';
  UNum:=LookupUser(CurrentUser.Handle);
  if UNum=0 then begin
    CurrentUser.UDPoints:=10000;
    CurrentUser.KperDay:=65000;
    CurrentUser.Level:=20;
    CurrentUser.UDLevel:=20;
    CurrentUser.Handle:='CAE';
    CurrentUser.RealName:='CAE';
    CurrentUser.Password:=Chr(Random(64)+32)+Chr(Random(64)+32)+Chr(Random(64)+32)+
                          Chr(Random(64)+32)+Chr(Random(64)+32);
    UNum:=AddUser(CurrentUser);
    for I:=1 to 5 do CurrentUser.Exempt[I]:=True
  end;
  ReadURec;
  if match(CurrentUser.RealName,RegisteredSysop) then begin
    writestr(Txt(1195)+'*');
    if not match(LoginSetup.SysopLoginPassword,LastInput) then begin
      disconnect(False);
      Exit
    end else begin
      CurrentUser.Level:=100;
      CurrentUser.UDLevel:=100;
      Write(Txt(1298));
      CurrentUser.SysopFlags:=-1
    end
  end;
  if StatusBaud<4800 then CurrentUser.LastCPS:=StatusBaud div 10
  else CurrentUser.LastCPS:=StatusBaud div 8;
  CurrentUser.CPSTimes:=1;
  DailyDownloadLimit:=65000;
  CurrentUser.KToday:=0;
  CurrentUser.LastOn:=now-$109A0;
  PreviousLogon:=now-$109A0;
  CurrentUser.FileList[1]:=setbitl(CurrentUser.FileList[1],1,True);
  CurrentUser.FileList[1]:=setbitl(CurrentUser.FileList[1],2,True);
  CurrentUser.FileList[1]:=setbitl(CurrentUser.FileList[1],5,True);
  CurrentUser.FileList[1]:=setbitl(CurrentUser.FileList[1],9,True);
  CurrentUser.FileList[1]:=setbitl(CurrentUser.FileList[1],10,True);
  CurrentUser.FileList[1]:=566;
  CurrentUser.CurList:=1;
  I:=(CurrentUser.Level+9) div 10;
  if I<1 then I:=1;
  if I>10 then I:=10;
  if CurrentUser.TimePerDay=0 then CurrentUser.RemainingTimeCredit:=Setup.UserTime[I]
  else CurrentUser.RemainingTimeCredit:=CurrentUser.TimePerDay;
  settimeleft(CurrentUser.RemainingTimeCredit);
  OnlineName:=CurrentUser.Handle;
  CurrentUser.DefProto:='Z';
  ShellDone:=True;
  LogCallType(0);
  if not issysop(9) then LogCaller(OnlineName+' ('+CurrentUser.PhoneNum+')');
  SendNodeNote('','!|1'+OnlineName+' logged into the CAE.')
end;

{ Choose account and update Default. }
procedure PickAccount;
var
  Default: Word;  { Index into Accounts }
  I, Err: Integer;  { I and error for PickAccount }
  Accounts: array[1..9] of record
    Handle, RealName: String;  { +0x00 Handle and real name in GETLOGIN }
    Number: Integer  { Number in GETLOGIN }
  end;
  Count: Byte;
  F: File of UserRec;
  U: UserRec;
begin
  Count:=0;
  Default:=0;
  Assign(F,Setup.Main_Dir+'users');
  repeat
    close(F);
    Err:=ResetFile(File(F),SizeOf(UserRec),2)
  until (Err in [0,2]) or hungupon;
  for I:=1 to NumUsers-1 do begin
    Seek(F,I);
    Read(F,U);
    if flagset($1B,U.SysopFlags) and (Count<9) then begin
      Inc(Count);
      with Accounts[Count] do begin
        Handle:=U.Handle;
        RealName:=U.RealName;
        Number:=I
      end;
      if UpString(U.Handle)=UpString(RegisteredSysop) then Default:=Count
    end
  end;
  close(F);
  if Count=0 then begin
    Writeln(Usr,TxtUsr1(40,RegisteredSysop));
    UNum:=1;
    LogonUser
  end else begin
    if Default=0 then Default:=1;
    Writeln('Please select a local-enabled account from the list below:*');
    Writeln;
    for I:=1 to Count do begin
      if I=Default then Write('[') else Write(' ');
      Writeln(I,']  ',Accounts[I].Handle)
    end;
    Writeln;
    Writeln;
    writestr('Select:@');
    if (valu(LastInput)<1) or (valu(LastInput)>Count) then
      UNum:=Accounts[Default].Number
    else UNum:=Accounts[valu(LastInput)].Number;
    LogonUser
  end
end;

{ Run the caller login sequence. }
procedure getloginproc;
var Attempts: Byte;  { Attempts for getloginproc }
begin
  SavedUser:=CurrentUser;
  Attempts:=0;
  LastRemoteColor:=6;
  Write(Txt(76));
  if LocalCall then StatusView:=0 else StatusView:=1;
  if exist(Setup.Display_Dir+'prelogon.bbs') then
    printfile(Setup.Display_Dir+'Prelogon.BBS');
  if exist(Setup.Display_Dir+'changes.bbs') then
    printfile(Setup.Display_Dir+'Changes.bbs');
  if LocalLogin and LocalCall and not Carrier then PickAccount
  else repeat
    if getunum then LogonUser
    else begin
      Inc(Attempts);
      CurrentUser:=SavedUser;
      if Attempts>1 then Exit
    end
  until (Attempts>0) or (UNum>0) or hungupon
end;

{ Run cae using CAELogon. }
procedure RunCAE;
var Reserved: Word;  { Reserved storage }
begin
  CAELogon;
  EnterConf(Setup.Conf_Dir+'cae.cnf')
end;

{ Access PRESHELL.BBS. }
procedure WelcomeCaller;
var ShellResult, Attempts: Byte;  { Shell result and attempts for WelcomeCaller }
begin
  SelectLanguageAndMenu(-1,-1);
  if LocalCall then TerminalEmulation:=4;
  if not Carrier and not LocalCall then Exit;
  ansicls;
  Attempts:=0;
  CurrentUser.Color[3]:=Setup.Color3;
  CurrentUser.Color[1]:=Setup.Color1;
  CurrentUser.Color[2]:=Setup.Color2;
  CurrentUser.Color[4]:=Setup.Color4;
  CurrentUser.Color[5]:=Setup.Color5;
  CurrentUser.Color[6]:=Setup.Color6;
  CurrentUser.Color[7]:=Setup.Color7;
  CurrentUser.Color[8]:=Setup.Color8;
  if Length(Setup.LoginString)>0 then Write(Setup.LoginString)
  else begin
    Write(Txt(1025));
    Write(Txt(1284),ConnectParams);
    if LoginSetup.ShowConnectionNotice then Write(Txt(1287))
  end;
  WriteSystemLog(0,0,ConnectParams);
  if LocalLogin and LocalCall then getloginproc
  else begin
    CheckLockout;
    if hungupon then Exit;
    if (Setup.ShellType<7) and exist(Setup.Display_Dir+'PRESHELL.BBS') then begin
      printfile(Setup.Display_Dir+'PRESHELL.BBS');
      writeprompt;
      if NetLogin(LastInput)>0 then Exit
    end;
    if (Setup.ShellType<0) or (Setup.ShellType>7) then Setup.ShellType:=0;
    ShellDone:=False;
    ShellApply:=False;
    InitChatMail;
    repeat
      case Setup.ShellType of
        0: ShellResult:=Ord(ShellLogon);
        1: ShellResult:=system1;
        2: ShellResult:=system2;
        3: ShellResult:=system3;
        4: ShellResult:=UnixShell;
        5: ShellResult:=LightBarShell;
        6: ShellResult:=LogonMenu;
        7: ShellResult:=RunLogShell
      end;
      case ShellResult of
        1: getloginproc;
        2: begin
          RunCAE;
          SetShellTerm
        end
      else SetShellTerm
      end;
      Inc(Attempts);
      if Attempts>10 then disconnect(False)
    until hungupon or LoggedIn;
    InitChatMail;
    NodeStatus.Username:=OnlineName
  end
end;

{ Reset logon and update AnsiDetect. }
procedure ResetLogon;
var I: Byte;
begin
  AnsiDetect:=False;
  AvtDetect:=False;
  TermDetect:=False;
  RipDetect:=False;
  NaplpsDetect:=False;
  TextColor(15);
  SplitPending:=False;
  UnusedFlagA:=False;
  HotkeyFlag:=False;
  UnusedFlagB:=False;
  ClrScr;
  FillChar(CurrentUser,SizeOf(UserRec),0);
  CurrentUser.TermCharacter:=setbitl(CurrentUser.TermCharacter,1,True);
  CurrentUser.TermCharacter:=setbitl(CurrentUser.TermCharacter,4,True);
  CurrentUser.UseColor:=True;
  if LocalCall and Setup.UseEGA then CurrentUser.DisplayLen:=49
  else CurrentUser.DisplayLen:=24;
  LiteralInput:=False;
  RemoteLineFeeds:=True;
  LogonReset:=False;
  settimeleft(10);
  OnlineName:='';
  UNum:=0;
  CurrentUser.Level:=0;
  ShellDone:=False;
  for I:=1 to 5 do ShellUsed[I]:=False;
  LoggedIn:=False;
  ShellPasswords[1]:=LoginSetup.ShellPassword1;
  ShellPasswords[2]:=LoginSetup.ShellPassword2;
  ShellPasswords[3]:=LoginSetup.ShellPassword3;
  InputLimit:=50;
  Write(#0#0#0);
  if Setup.UseTermDetect then DetectTerm
  else begin
    TerminalEmulation:=4;
    AnsiDetect:=True;
    CurrentUser.UseColor:=True
  end
end;

{ Update LogonTime and LoginStat5 during DoLogon. }
procedure DoLogon;
var Reserved: Word;  { Reserved storage }
begin
  if timetillevent<5 then begin
    Write(Txt(2585));
    disconnect(True)
  end else begin
    LogonTime:=BiosTicks^;
    LoginStat5:=0;
    WholeScreen;
    if LocalCall and Setup.UseEGA then CurrentUser.DisplayLen:=49
    else CurrentUser.DisplayLen:=24;
    setscreen(10);
    TextColor(10);
    Write(Usr,TxtUsr1(1284,strlong(StatusBaud)),TxtUsr1(1285,strlong(ConnectBaud)));
    ResetLogon;
    case LoginSetup.LoginMode of
      0: WelcomeCaller;
      1: CAELogon;
      2: WelcomeCaller;
      3: WelcomeCaller
    end;
    SysopLoginName:=CurrentUser.Handle
  end
end;

{ Update LogonTime and ConnectBaud during CmdLineLogon. }
procedure CmdLineLogon;
var Reserved: String[15];  { Reserved storage }
begin
  setscreen(10);
  LogonTime:=BiosTicks^;
  ConnectBaud:=longvalu(ParamStr(2));
  StatusBaud:=ConnectBaud;
  ArqConnect:=False;
  Online:=StatusBaud<>0;
  LocalCall:=not Online;
  if Setup.UseTermDetect then DetectTerm
  else begin
    TerminalEmulation:=4;
    AnsiDetect:=True;
    CurrentUser.UseColor:=True
  end;
  if Online then SetBaud(ConnectBaud);
  UNum:=valu(ParamStr(3));
  ReadURec;
  if UpString(ParamStr(4))='INSTANT' then InstantLogon:=True;
  if (UNum<1) or (NumUsers<UNum) then UNum:=-1
  else begin
    PreviousLogon:=CurrentUser.LastOn;
    if hungupon then UNum:=-1 else LogonUser
  end
end;

{ Provide a placeholder entry point for GETLOGIN. }
procedure getlogindummy;
var
  Reserved: Word;  { Reserved storage }
begin
  Reserved := 0
end;

begin
  LanguagePath:=Setup.Language_Dir+'language'
end.
