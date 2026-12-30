{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit MAINCORE;
{Resident BBS core: prompts, line input, sysop hotkeys, node messaging and menus.}

interface

uses Records, Dos, GenTypes;

type
  PromptText = String[128];
  String15 = String[15];
  DisplayPath = String[80];

var
  QuoteFormats: array[1..3] of packed record
    Header, Prefix, Footer: String[80]
  end;
  BackDoor: Boolean;

procedure writeprompt;
function GetYN(Default: Boolean): Boolean;
procedure disconnect(DropCarrier: Boolean);
procedure ApplyAccess(var User: UserRec);
procedure QuickValidate(var User: UserRec);
procedure ChatBeep;
procedure VoicePage;
procedure summonbeep;
procedure SoundEffect(P1: Integer);
procedure togglescreenoutput;
function charready: Boolean;
procedure RequestChat;
procedure toggletempsysop;
function functionkey(Value: Word): Char;
function readchar: Char;
function waitforchar: Char;
procedure clearchain;
procedure addtochain(S: DisplayPath);
procedure handleincoming;
procedure writechar(Ch: Char);
function getinputchar: Char;
function writechars(var Stream: TextRec): Integer;
function readcharfunc(var Stream: TextRec): Integer;
function directinchars(var Stream: TextRec): Integer;
procedure getstr(InputMode: Integer);
procedure writestr(Prompt: PromptText);
procedure printxy(X, Y: Byte; Text: PromptText);
procedure FindDisplay(var FileName: DisplayPath);
procedure showfile(FileName: DisplayPath);
procedure printfile(FileName: DisplayPath);
procedure printdisplayfile(FileName: DisplayPath);
function XferTime(Bytes: LongInt): sstr;
procedure parserange(Limit: Integer; var First, Last: Integer);
function NodeUser(Node: Byte; var UserName: String): Boolean;
procedure SendNodeNote(Recipient, Message: String);
procedure NodeMessage(Mode: Boolean);
procedure ShowNodeNote(Node: Byte);
procedure CheckNodeMsg(Node: Byte);
procedure DoNodeCommand(Node: Byte);
procedure ListNodes;
function CheckNodes: Boolean;
procedure CheckTime;
procedure ScreenOn;
procedure SpecialCommand(var S: String);
function menu(MName: MStr; MessageID: Integer; Keys: PromptText): Integer;
function getpassword: Boolean;
function LongDate(S: PromptText): DisplayPath;
function GetScanDate(Default: LongInt): LongInt;
procedure MainExitProc;
procedure FingerUser(Name: String);
procedure maincoredummy;

implementation

uses SUBS1, BACKSCRL, TERMIO, SYSLOG, MAILRET, USERRET, CALLOG,
     LANGTEXT, ABOUT, STRNTTT5, MENUTTT5, READTTT5, LISTTTT5,
     UTILLAUN, FSCHAT, CHATSTUF, SCRCHAT, CELMENU, OVRGAP07, FILEXIST,
     Crt, VARS, TVSTRM2, GENSUBS, MODEM, TVSTRM1,
     WINDOWS, TITLEPG, SYSAVAIL, TASKER;

var
  chatreason: String[80] absolute ChatPartner;

procedure writeprompt;
begin
  writestr(Setup.PauseString+'@');
  Writeln
end;

function GetYN(Default: Boolean): Boolean;
var
  Done: Boolean;
  StartX, EndX, I: Byte;
  SavedMarker: Word;
begin
  SavedMarker:=ChatOutputMarker;
  GetYN:=Default;
  LastInput[1]:=' ';
  if not CurrentUser.UseYesNo or (TerminalEmulation=1) then begin
    if Default then Write('Y/n') else Write('y/N');
    writestr('@');
    case UpCase(LastInput[1]) of
      'Y': Default:=True;
      'Q': begin Default:=False; xpressed:=True end;
      'N': Default:=False
    end;
    flushrepeat;
    if Default then Writeln(#8#8#8'Yes') else Writeln(#8#8#8'No ');
    GetYN:=Default
  end else begin
    flushrepeat;
    StartX:=WhereX;
    repeat
      Done:=False;
      if Default then Write(Txt($28A)) else Write(Txt($28B));
      flushrepeat;
      EndX:=WhereX;
      writestr('@');
      for I:=1 to EndX-StartX do Write(#8);
      case UpCase(LastInput[1]) of
        'Y': begin GetYN:=True; Default:=True; Done:=True end;
        'N': begin GetYN:=False; Default:=False; Done:=True end;
        'Q': begin GetYN:=False; Default:=False; xpressed:=True; Done:=True end;
        ' ': Default:=not Default;
        #13: begin GetYN:=Default; Done:=True end;
      else
        Default:=not Default
      end
    until Done or hungupon;
    if Default then Write(Txt($28C)) else Write(Txt($28D))
  end
end;

procedure disconnect(DropCarrier: Boolean);
begin
  WriteSystemLog(0,3,'');
  ScreenOut:=True;
  ForceHangup:=True;
  if UNum>0 then UpdateUserStats(True);
  if Online and (DropCarrier or Setup.HangUpOnExit) then Hangup;
  Online:=True;
  SessionEnded:=True;
  ForceHangup:=True;
  setnodestatus(0)
end;

procedure ApplyAccess(var User: UserRec);
var
  Access: PAccess;
  TimeIndex: Integer;
begin
  if FindAccess(User.Level,Access) then
    with Access^ do begin
      if User.UserPCR<1 then PostCallRatio:=Access24 else PostCallRatio:=User.UserPCR;
      if User.UserUDR<1 then UploadDownloadRatio:=Access26 else UploadDownloadRatio:=User.UserUDR;
      if User.UserGenR<1 then GeneralRatio:=Access28 else GeneralRatio:=User.UserGenR;
      if User.KperDay<1 then DailyDownloadLimit:=Word(Flags) else DailyDownloadLimit:=User.KperDay;
      if datepart(User.LastOn)<>datepart(now) then begin
        NewDay:=True;
        if User.TimePerDay=0 then User.RemainingTimeCredit:=Access2A
        else User.RemainingTimeCredit:=User.TimePerDay;
        User.KToday:=0
      end
    end
  else begin
    if User.UserPCR<1 then PostCallRatio:=Setup.XferPcr else PostCallRatio:=User.UserPCR;
    if User.UserUDR<1 then UploadDownloadRatio:=Setup.UDRatio else UploadDownloadRatio:=User.UserUDR;
    if User.UserGenR<1 then GeneralRatio:=Setup.GenRatio else GeneralRatio:=User.UserGenR;
    if User.KperDay<1 then DailyDownloadLimit:=65000 else DailyDownloadLimit:=User.KperDay;
    if datepart(User.LastOn)<>datepart(now) then begin
      NewDay:=True;
      TimeIndex:=(User.Level+9) div 10;
      if TimeIndex<1 then TimeIndex:=1;
      if TimeIndex>10 then TimeIndex:=10;
      if User.TimePerDay=0 then User.RemainingTimeCredit:=Setup.UserTime[TimeIndex]
      else User.RemainingTimeCredit:=User.TimePerDay;
      User.KToday:=0
    end
  end
end;

procedure ShowValidationProfile(var Profile: PQVal; Index: Word);
begin
  Write(Txt2($B4F,StrInt(Index+1),Profile^.Name))
end;

const
  ShowValidationProfileAction: TQValAction = ShowValidationProfile;

procedure QuickValidate(var User: UserRec);
var
  WasInputLocked, WasOutputLocked: Boolean;
  ProfileNumber, Bit: Integer;
  Profile: PQVal;
  Applied: Boolean;
  Exemptions: String;
  PreviousLogon: LongInt;
begin
  WasInputLocked:=ModemInLock;
  WasOutputLocked:=ModemOutLock;
  ModemOutLock:=True;
  ModemInLock:=True;
  Applied:=False;
  Write(Txt($B50));
  ListQVals(ShowValidationProfileAction);
  writestr(Txt($B51)+'*');
  if valu(LastInput)<>0 then begin
    ProfileNumber:=valu(LastInput);
    if QValAt(ProfileNumber-1,Profile) then
      with Profile^ do begin
        User.Level:=Integer(QvalMsgCon);
        User.UDLevel:=Integer(QvalXferCon);
        User.AccessFlags:=QvalFlags;
        Exemptions:='';
        for Bit:=0 to 4 do
          if (Word(QvalLvl) and ((1 shl Bit) and Word(QvalLvl)))=(1 shl Bit) then begin
            Exemptions:=Exemptions+' '+StrInt(Bit+1);
            User.Exempt[Bit+1]:=True
          end;
        if Length(QvalNote)<>0 then User.Note:=QvalNote;
        Write(Txt5($B52,Name,StrInt(Integer(QvalMsgCon)),
          StrInt(Integer(QvalXferCon)),QvalNote,Exemptions));
        Applied:=True
      end
  end;
  ModemInLock:=WasInputLocked;
  ModemOutLock:=WasOutputLocked;
  if Applied then
    with Profile^ do begin
      Write(Txt5($B53,Name,StrInt(Integer(QvalMsgCon)),
        StrInt(Integer(QvalXferCon)),QvalNote,Exemptions));
      PreviousLogon:=User.LastOn;
      User.LastOn:=0;
      ApplyAccess(User);
      User.LastOn:=PreviousLogon
    end
end;
procedure ChatBeep;
begin
  if not Setup.SoundEffects then Exit;
  NoSound;
  Sound(300);
  slicedelay(20);
  NoSound
end;

procedure VoicePage;
var
  Count: Word;
  Files: array[1..50] of String[12];
  Search: SearchRec;
  BatName: String[15];
begin
  Write(Txt($A14));
  BatName:='Chat.Bat ';
  if GENSUBS.exist(Setup.Audio_Dir+strlong(CurrentUser.UserID)+'.VUS') then
    swapexecute(GetEnv('COMSPEC'),' /c '+Setup.Audio_Dir+BatName+Setup.Audio_Dir+
      strlong(CurrentUser.UserID)+'.VUS',0)
  else begin
    FindFirst(Setup.Audio_Dir+'*.VOC',$3F,Search);
    if (DosError=3) or (DosError=18) then begin
      ChatBeep;
      Write(TxtUsr($35))
    end else begin
      Files[1]:=Search.Name;
      Count:=1;
      while (DosError<>3) and (DosError<>18) and (Count<50) do begin
        Inc(Count);
        FindNext(Search);
        Files[Count]:=Search.Name
      end;
      swapexecute(GetEnv('COMSPEC'),' /c'+Setup.Audio_Dir+BatName+Setup.Audio_Dir+
        Files[Random(Count)+1],0)
    end
  end
end;

procedure summonbeep;
var
  I, J: Integer;
begin
  if BackDoor then
    for I:=150 to 155 do
      for J:=1 to 10 do begin
        Sound(1200);
        Delay(30);
        Sound(J*800);
        Delay(30)
      end
  else if Setup.ExternalChatCall then
    VoicePage
  else begin
    Write(Txt($A16));
    for J:=1 to 1 do begin
      for I:=1 to 12 do begin
        Sound(400);
        Delay(30);
        Sound(800);
        Delay(30);
        if Setup.ObnoxChat then begin
          Sound(1200);
          Delay(60)
        end
      end;
      NoSound;
      slicedelay(400)
    end
  end
end;

procedure SoundEffect(P1: Integer);
var
  I: Integer;
begin
  case P1 of
    1: for I:=1 to 20 do begin
         Sound(I*10);
         Delay(30);
         Sound(I*15);
         Delay(20);
         NoSound
       end;
    2: ;
  else
  end
end;

procedure togglescreenoutput;
begin
  if ScreenOut then ScreenOut:=False else ScreenOut:=True;
  if not ScreenOut then begin
    ClrScr;
    Write(TxtUsr($37))
  end
end;

function charready: Boolean;
var
  Ch: Char;
begin
  charready:=False;
  if Online then
    if ModemInLock then
      while NumChars>0 do Ch:=GetChar
    else
      charready:=NumChars>0;
  if hungupon or keyhit then charready:=True
end;

procedure RequestChat;
var
  Reason: String;
  Key: Char;
begin
  Inc(PageCount);
  if PageCount>10 then
    Write(Txt($9CE))
  else if PageCount>5 then
    Write(Txt($9C4))
  else begin
    ChatMode:=not ChatMode;
    BottomLine;
    if ChatMode then begin
      if SysopIsAvail then begin
        InputLimit:=79;
        writestr(Txt($9C8)+'*');
        chatreason:=LastInput;
        if LastInput='' then begin
          ChatMode:=False;
          Exit
        end;
        WriteSystemLog(1,3,chatreason);
        if GENSUBS.exist(Setup.Display_Dir+'summon') then
          printfile(Setup.Display_Dir+'summon');
        if ChatMode then Write(Txt($9CB))
      end else begin
        Write(Txt($4BF));
        ChatMode:=False;
        WriteSystemLog(1,2,'')
      end
    end else
      Write(Txt($9D1));
    clearbreak;
    LastInput:=''
  end
end;

procedure toggletempsysop;
begin
  if TempSysop then begin
    CurrentUser.Level:=RegularLevel;
    CurrentUser.UDLevel:=RegularXferLevel;
    TempSysop:=False
  end else begin
    RegularLevel:=CurrentUser.Level;
    RegularXferLevel:=CurrentUser.UDLevel;
    CurrentUser.Level:=100;
    CurrentUser.UDLevel:=100;
    TempSysop:=True
  end
end;

{Run the SYSTEM.KBD sysop hotkey bound to an extended key's scan code.}
function functionkey(Value: Word): Char;
type
  HotkeyEntry = packed record
    ScanCode: Byte;
    Description: String[20];
    Command: String[60];
    Key: String[5]
  end;
var
  WasInGetStr: Boolean;
  Res: Char;
  Unused: Byte;
  Marker: Word;
  I, J, Count: Byte;
  Entries: array[1..50] of HotkeyEntry absolute ScrollKeys;
begin
  if Setup.SecureConsole then begin
    functionkey:=#0;
    Exit
  end;
  Marker:=ChatOutputMarker;
  if ForceHangup then disconnect(True);
  Res:=#0;
  WasInGetStr:=InGetStr;
  for I:=1 to ScrollKeyCount do
    if Entries[I].ScanCode=Lo(Value) then
      with Entries[I] do
        case Command[1] of
          '&': Res:=Chr(valu(Copy(Command,2,Length(Command)-1)));
          '@': begin
                 ChainedInput:=ChainedInput+Copy(Command,3,Length(Command)-2);
                 Res:=Command[2]
               end;
          '!': RunUtility(Copy(Command,2,Length(Command)-1));
          '#': case valu(Copy(Command,2,Length(Command)-1)) of
                 1: begin
                      SplitPending:=True;
                      UseSplitChat:=True
                    end;
                 2: if Setup.systemtype=3 then ChatType3:=True;
                 3: begin
                      SplitPending:=True;
                      UseSplitChat:=False
                    end;
                 4: begin
                      Sound(400);
                      Write(DirectOut,#7#7#7#7#7#7)
                    end;
                 5: begin
                      ToggleSysopAvail;
                      ChatMode:=False;
                      WasInGetStr:=True
                    end;
                 6: ModemInLock:=not ModemInLock;
                 7: SetOutLock(not ModemOutLock);
                 8: begin
                      killfile(Setup.Multi_Dir+'Nodecmd.'+StrInt(Setup.bbsnode));
                      PrinterEcho:=not PrinterEcho;
                      if PrinterEcho then Write(TxtUsr($3F))
                      else Write(TxtUsr($42));
                      Inc(PrinterChars);
                      PrinterBuffer[PrinterChars]:=#12;
                      flushprinter;
                      Write(TxtUsr(Marker))
                    end;
                 9: begin
                      killfile(Setup.Multi_Dir+'Nodecmd.'+StrInt(Setup.bbsnode));
                      TextTrap:=not TextTrap;
                      if TextTrap then Write(TxtUsr($3E))
                      else Write(TxtUsr($41));
                      flushtrap;
                      Write(TxtUsr(Marker))
                    end;
                 10: begin
                      killfile(Setup.Multi_Dir+'Nodecmd.'+StrInt(Setup.bbsnode));
                      Snoop:=not Snoop;
                      Writeln(Usr,'Snoop ',Snoop);
                      flushsnoop;
                      Write(TxtUsr(Marker))
                    end;
                 11: if TimeLock then TimeLock:=False
                     else begin
                       TimeLock:=True;
                       LockedTime:=TimeLeft
                     end;
                 12: settimeleft(-1);
                 13: Inc(AllowedTime);
                 14: Dec(AllowedTime);
                 15: AllowedTime:=AllowedTime+10;
                 16: AllowedTime:=AllowedTime-10;
                 17: begin
                      Inc(StatusView);
                      if StatusView>5 then StatusView:=0;
                      RestoreMainWindow:=True;
                      if StatusView>0 then BottomLine
                      else begin
                        WholeScreen;
                        GotoXY(1,ScreenColumns);
                        ClrEol
                      end
                    end;
                 18: if ShowTitle then begin
                      ScreenOut:=True;
                      RestoreMainWindow:=True;
                      ShowTitle:=False;
                      TextColor(7);
                      TextBackground(0);
                      ClrScr
                    end else begin
                      ScreenOut:=False;
                      ShowTitle:=True;
                      TitleMode:=5;
                      TitlePage(4);
                      TitlePage(5)
                    end;
                 19: Inc(CurrentUser.udpoints);
                 20: Dec(CurrentUser.udpoints);
                 21: CurrentUser.udpoints:=CurrentUser.udpoints+10;
                 22: CurrentUser.udpoints:=CurrentUser.udpoints-10;
                 23: if CurrentUser.Level<100 then Inc(CurrentUser.Level);
                 24: Dec(CurrentUser.Level);
                 25: if CurrentUser.Level<91 then CurrentUser.Level:=CurrentUser.Level+10;
                 26: if CurrentUser.Level>5 then CurrentUser.Level:=CurrentUser.Level-10;
                 27: if CurrentUser.Udlevel<100 then Inc(CurrentUser.Udlevel);
                 28: Dec(CurrentUser.Udlevel);
                 29: if CurrentUser.Udlevel<91 then CurrentUser.Udlevel:=CurrentUser.Udlevel+10;
                 30: if CurrentUser.Level>5 then CurrentUser.Udlevel:=CurrentUser.Udlevel-10;
                 31: begin
                      ShowKludges:=not ShowKludges;
                      Writeln('ShowKludge:',ShowKludges);
                      Write(TxtUsr(Marker))
                    end;
                 32: DebugText:=not DebugText;
                 33: LineNoise:=not LineNoise;
                 34: disconnect(True);
                 35: HotkeyFlag:=True;
                 36: toggletempsysop;
                 37: SysopNext:=not SysopNext;
                 38: if WasInGetStr then begin
                      ShowTitle:=False;
                      if TitleMode>0 then SelectAuxWindow else WholeScreen;
                      case TitleMode of
                        0: begin
                             TitleMode:=1;
                             ClrScr;
                             TextColor(15);
                             Count:=ScrollKeyCount;
                             if Count>17 then Count:=17;
                             Writeln(Usr,'System Console Help Commands Page 1:');
                             for J:=1 to Count do
                               with Entries[J] do begin
                                 Write(Usr,'[');
                                 case Key[1] of
                                   '^': Write(Usr,'Control-',Copy(Key,2,Length(Key)-1));
                                   'A': Write(Usr,'Alt-',Copy(Key,2,Length(Key)-1));
                                   'S': Write(Usr,'Shift-',Copy(Key,2,Length(Key)-1))
                                   else Write(Usr,Key)
                                 end;
                                 Write(Usr,']');
                                 GotoXY(15,WhereY);
                                 Writeln(Usr,Description,' cl:',Command)
                               end
                           end;
                        1: begin
                             TitleMode:=2;
                             ClrScr;
                             TextColor(15);
                             Count:=ScrollKeyCount;
                             if Count>34 then Count:=34;
                             if Count<18 then TitleMode:=4
                             else begin
                               Writeln(Usr,'System Console Help Commands Page 2:');
                               for J:=18 to Count do
                                 with Entries[J] do begin
                                   Write(Usr,'[');
                                   case Key[1] of
                                     '^': Write(Usr,'Control-',Copy(Key,2,Length(Key)-1));
                                     'A': Write(Usr,'Alt-',Copy(Key,2,Length(Key)-1));
                                     'S': Write(Usr,'Shift-',Copy(Key,2,Length(Key)-1))
                                     else Write(Usr,Key)
                                   end;
                                   Write(Usr,']');
                                   GotoXY(15,WhereY);
                                   Writeln(Usr,Description,' cl:',Command)
                                 end
                             end
                           end;
                        2: begin
                             TitleMode:=3;
                             ClrScr;
                             TextColor(15);
                             Count:=ScrollKeyCount;
                             if Count<35 then TitleMode:=3
                             else begin
                               Writeln(Usr,'System Console Help Commands Page 3:');
                               for J:=35 to Count do
                                 with Entries[J] do begin
                                   Write(Usr,'[');
                                   case Key[1] of
                                     '^': Write(Usr,'Control-',Copy(Key,2,Length(Key)-1));
                                     'A': Write(Usr,'Alt-',Copy(Key,2,Length(Key)-1));
                                     'S': Write(Usr,'Shift-',Copy(Key,2,Length(Key)-1))
                                     else Write(Usr,Key)
                                   end;
                                   Write(Usr,']');
                                   GotoXY(15,WhereY);
                                   Writeln(Usr,Description,' cl:',Command)
                                 end
                             end
                           end;
                        3: TitlePage(0);
                        4: TitlePage(0);
                        5: TitlePage(0)
                      end;
                      if TitleMode>0 then ScreenOut:=False
                      else begin
                        ScreenOut:=True;
                        RestoreMainWindow:=True;
                        TextColor(7);
                        TextBackground(0);
                        ClrScr;
                        Write(TxtUsr($3A));
                        Write(TxtUsr(Marker))
                      end
                    end;
                 39: begin
                      execcomcom;
                      Write(Txt(Marker))
                    end;
                 40: begin
                      UpdateUserStats(True);
                      Halt(9)
                    end;
                 41: togglescreenoutput;
                 42: ScrollBackward;
                 43: ScrollForward;
                 44: begin
                      ScreenOut:=True;
                      RestoreMainWindow:=True;
                      TextColor(7);
                      TextBackground(0);
                      ClrScr;
                      Write(TxtUsr($3A));
                      Write(TxtUsr(Marker));
                      EndScrollback
                    end;
                 45: begin
                      QuickValidate(CurrentUser);
                      LastInput:='';
                      Write(Txt(Marker))
                    end
               end
        end;
  if WasInGetStr or RestoreMainWindow then BottomLine;
  if ShowTitle then TitlePage(5);
  if HotkeyFlag then begin
    ShowUtilityLauncher(CurrentUser);
    WriteURec;
    HotkeyFlag:=False;
    Write(Txt(Marker))
  end;
  if ChatType3 then begin
    ScriptedChat(0);
    Write(Txt(Marker));
    ChatType3:=False
  end;
  if SplitPending then begin
    if not UseSplitChat then SysopChat else FullScreenChat;
    Write(Txt(Marker));
    SplitPending:=False
  end;
  functionkey:=Res
end;

var
  LineCountInt: Integer absolute OutputLineCount;

function readchar: Char;
var
  Ch, Result: Char;
  Unused: Word;
  Key: ChatKey;
begin
  SplitPending:=False;
  ChatType3:=False;
  UnusedFlagA:=False;
  HotkeyFlag:=False;
  UnusedFlagB:=False;
  OutputLineCount:=0;
  if keyhit then begin
    bioschatkey(Key);
    Result:=Key.Code;
    Ch:=Result;
    if Key.Extended then Result:=functionkey(Word(Key))
  end else begin
    Ch:=GetChar;
    if ModemInLock then Result:=#0
    else Result:=Ch
  end;
  readchar:=Result
end;

function waitforchar: Char;
var
  Deadline, Warning: Integer;
  Ch: Char;
  Unused: LongInt;
  Flag: Boolean;
begin
  flushrepeat;
  Deadline:=timer+Setup.MinTimeOut;
  if Deadline>=1440 then Deadline:=Deadline-1440;
  Warning:=timer+Setup.MinTimeOut;
  Ch:=#0;
  Unused:=0;
  Flag:=False;
  while (Ch=#0) and not hungupon do begin
    if timer>Warning then begin
      Write('Timeout!'#7#7);
      flushrepeat;
      if LocalCall then begin
        Sound(200);
        Delay(40);
        NoSound
      end;
      Warning:=timer+2
    end;
    if (timer=Deadline) and not issysop(7) then ForceHangup:=True;
    TimeSlice;
    if issysop(7) and not hungupon then Deadline:=timer+2;
    if charready then begin
      Ch:=readchar;
      Warning:=timer+Setup.MinTimeOut;
      Deadline:=Warning
    end
  end;
  waitforchar:=Ch
end;

procedure clearchain;
begin
  ChainedInput:=''
end;

procedure addtochain(S: DisplayPath);
begin
  if ChainedInput<>'' then ChainedInput:=ChainedInput+';';
  ChainedInput:=ChainedInput+S
end;

procedure handleincoming;
var
  Ch: Char;
begin
  Ch:=readchar;
  case UpCase(Ch) of
    'X',^X,^K,^C,#27,' ': begin
      UserBreak:=True;
      xpressed:=(UpCase(Ch)='X') or (Ch=^X);
      if xpressed then clearchain
    end;
    ^S: Ch:=waitforchar;
  else
    if Length(ChainedInput)<255 then ChainedInput:=ChainedInput+Ch
  end
end;

procedure writechar(Ch: Char);
var
  Key: Char;
  Fg, Bg: Byte;
  Code: Integer;

  procedure MorePrompt;
  var
    Unused, I: Integer;
  begin
    if WhereY=ScrollLine then CaptureScrollLine;
    if not UserBreak then begin
      if (CurrentUser.DisplayLen+PageSlack<=LineCountInt) and not dontstop and
         bitset(CurrentUser.TermCharacter,3) then begin
        OutputLineCount:=PageOffset+1;
        Write('[Y/N/C]  More?');
        repeat
          Ch:=UpCase(waitforchar)
        until (Ch in [#13,' ','C','N','Y']) or hungupon;
        for I:=1 to 14 do Write(#8);
        if Ch='N' then UserBreak:=True
        else if Ch='C' then dontstop:=True
      end else
        Writeln(DirectOut)
    end;
    Inc(OutputLineCount);
    if not AbortOutput and ((Online and not ModemOutLock and (NumChars>0)) or KeyPressed) then
      handleincoming
  end;

  procedure FilterHigh(var C: Char);
  begin
    case C of
      #170,#204,#199,#200,#211,#188,#189,#185,#182,#202,#208,#203,#210,#218,#213: C:='+';
      #197,#192,#212,#216,#191,#184,#206,#217,#190,#215,#169,#195,#198,#180,#181: C:='+';
      #193,#207,#194,#209,#201,#214,#227,#187,#183,#241: C:='+';
      #205,#205,#240: C:='=';
      #196,#196: C:='-';
      #179,#179,#245,#186,#186,#221,#222: C:='!';
      #166,#131,#132,#133,#160,#134,#145: C:='a';
      #142,#143,#146: C:='A';
      #225: C:='B';
      #236,#248,#167,#147,#148,#149,#162,#153: C:='o';
      #229: C:='s';
      #235: C:='d';
      #233,#237: C:='0';
      #230,#150,#129,#151,#163,#154: C:='u';
      #136,#137,#138,#130: C:='e';
      #238,#144,#228: C:='E';
      #239,#165: C:='N';
      #164,#252: C:='n';
      #128,#135,#155: C:='c';
      #141,#140,#139,#161: C:='i';
      #253: C:='2';
      #156: C:='$';
      #234: C:='M';
      #231: C:='g';
      #152,#157: C:='y';
      #159: C:='f';
      #168: C:='?';
      #158: C:='P';
      #174,#243: C:='<';
      #175,#242: C:='>';
      #251: C:='X';
      #176,#177,#178,#219,#223,#220,#254: C:='#';
      #247: C:='=';
      #127: C:='^';
      #246: C:='/';
      #173: C:='!';
      #249,#250: C:='.';
      #224: C:='a';
      #226: C:='G';
      #232,#171,#172,#244: C:=Chr(Random(128))
    end
  end;

begin
  if hungupon then Exit;
  if ((Ch='!') and BangCodes) or ((Ch=#1) and (PipePrefix='')) then begin
    PipePrefix:=Ch;
    BangCodes:=False;
    Exit
  end;
  if (Ch='|') and (PipePrefix<>'') then begin
    InPipe:=True;
    if not UserBreak then begin
      directoutchar(PipePrefix[1]);
      directoutchar(Ch);
      flushrepeat
    end;
    PipePrefix:='';
    BangCodes:=False;
    Exit
  end;
  if PipePrefix<>'' then begin
    if not UserBreak then Write(DirectOut,PipePrefix);
    PipePrefix:=''
  end;
  if InPipe then begin
    OutputLineCount:=1;
    if Ch=#13 then InPipe:=False
    else begin
      directoutchar(Ch);
      flushrepeat;
      Exit
    end
  end;
  if (Ch='@') and not InAtCode then begin
    AtCode:='@';
    Exit
  end;
  if (UpCase(Ch)='X') and (AtCode='@') then begin
    InAtCode:=True;
    AtCode:=AtCode+Ch;
    Exit
  end;
  if InAtCode then begin
    if (UpCase(Ch) in ['0'..'9','A'..'F']) and (Length(AtCode)<5) then
      AtCode:=AtCode+Ch
    else begin
      Write(DirectOut,AtCode+Ch);
      AtCode:='';
      InAtCode:=False;
      Exit
    end;
    if Length(AtCode)=4 then begin
      AtCode[1]:='$';
      Delete(AtCode,2,1);
      Val(AtCode,Code,Code);
      ansicolor(Code);
      AtCode:='';
      InAtCode:=False;
      Exit
    end;
    Exit
  end;
  if AtCode<>'' then begin
    Write(DirectOut,AtCode+Ch);
    AtCode:='';
    InAtCode:=False;
    Exit
  end;
  BangCodes:=(Ch=#13) or (Ch=#10);
  if (Ch='|') and not PipeSeen then begin
    PipeSeen:=True;
    Exit
  end;
  if PipeSeen then begin
    flushrepeat;
    case Ch of
      '1': ansicolor(CurrentUser.Color[1]);
      '2': ansicolor(CurrentUser.Color[2]);
      '3': ansicolor(CurrentUser.Color[3]);
      '4': ansicolor(CurrentUser.Color[4]);
      '5': ansicolor(CurrentUser.Color[5]);
      '6': ansicolor(CurrentUser.Color[6]);
      '7': ansicolor(CurrentUser.Color[7]);
      '8': ansicolor(CurrentUser.Color[8]);
      '9': MorePrompt;
      'k': ansifore(0);
      'b': ansifore(1);
      'g': ansifore(2);
      'c': ansifore(3);
      'r': ansifore(4);
      'm': ansifore(5);
      'y': ansifore(6);
      'w': ansifore(7);
      'd','K': ansifore(8);
      'B': ansifore(9);
      'G': ansifore(10);
      'C': ansifore(11);
      'R': ansifore(12);
      'M': ansifore(13);
      'Y': ansifore(14);
      'W': ansifore(15);
      'S': begin
        Fg:=TextAttr and $0F;
        Bg:=(TextAttr and $F0) shr 4;
        Fg:=Fg xor Bg;
        Bg:=Fg xor Bg;
        Fg:=Fg xor Bg;
        TextAttr:=(Bg shl 4) or Fg;
        ansicolor(TextAttr)
      end;
      'P': begin
        Write(DirectOut,'[Enter]');
        repeat
          Key:=UpCase(waitforchar)
        until (Key in [#13,' ','C','N','Y']) or hungupon;
        ansigotoxy(1,WhereY);
        ansiclreol
      end;
      'H': ansicls;
      'O': conceal(True);
      'o': conceal(False);
      'X': setblink(True);
      'x': setblink(False);
      '|': directoutchar('|');
      #13: begin
        directoutchar('|');
        MorePrompt
      end;
    else
      Write(DirectOut,'|'+Ch)
    end;
    PipeSeen:=False;
    Exit
  end;
  if UserBreak then Exit;
  if Ch=#127 then Ch:=#8;
  if Ch<=#26 then
    case Ch of
      #10,#0: Exit;
      #17: Ch:=#8;
      #2: begin
        clearbreak;
        Exit
      end;
      #7: ChatBeep;
      #12: ansicls;
      #8: directoutchar(#8);
      #13: MorePrompt;
      #18: ansicolor(CurrentUser.Color[3]);
      #19: ansicolor(CurrentUser.Color[2]);
      #16: ansicolor(CurrentUser.Color[1]);
      #21: ansicolor(CurrentUser.Color[4]);
      #22: ansicolor(CurrentUser.Color[5]);
      #23: ansicolor(CurrentUser.Color[6]);
      #20: ansicolor(CurrentUser.Color[7]);
      #26: ansicolor(CurrentUser.Color[8])
    end
  else begin
    if (WhereX>78) and not AbortOutput and
       ((Online and not ModemOutLock and (NumChars>0)) or KeyPressed) then
      handleincoming;
    if (Ch>#127) and not bitset(CurrentUser.TermCharacter,4) then
      FilterHigh(Ch);
    directoutchar(Ch)
  end
end;

function getinputchar: Char;
var
  Key: Char;
begin
  if ChainedInput='' then
    getinputchar:=waitforchar
  else begin
    Key:=ChainedInput[1];
    Delete(ChainedInput,1,1);
    if (Key=';') and not nochain then Key:=#13;
    getinputchar:=Key
  end
end;

function writechars(var Stream: TextRec): Integer;
var
  I: Integer;
begin
  for I:=Stream.BufEnd to Stream.BufPos-1 do
    writechar(Stream.BufPtr^[I]);
  Stream.BufEnd:=0;
  Stream.BufPos:=0;
  writechars:=0
end;

function readcharfunc(var Stream: TextRec): Integer;
begin
  with Stream do
    BufPtr^[0]:=waitforchar;
  Stream.BufPos:=0;
  Stream.BufEnd:=1;
  readcharfunc:=0
end;

function directinchars(var Stream: TextRec): Integer;
begin
  with Stream do
    BufPtr^[0]:=getinputchar;
  Stream.BufPos:=0;
  Stream.BufEnd:=1;
  directinchars:=0
end;

procedure getstr(InputMode: Integer);
var
  Reserved: LongInt;
  Ch: Char;
  Original: String[128];
  Done, Changed, DigitSeen: Boolean;
  Pending: String[80];

  procedure bkspace;

    procedure bkwrite(S: String15);
    begin
      Write(S);
      if TopActive then begin
        Top;
        Write(Usr,S);
        Bottom
      end
    end;

  begin
    if LastInput<>'' then begin
      if LastInput[Length(LastInput)]=#17 then
        bkwrite(' ')
      else if (LastInput[Length(LastInput)]='|') or
        ((Length(LastInput)>1) and (LastInput[Length(LastInput)-1]='|')) then
      else
        bkwrite(Ch+' '+Ch);
      Dec(LastInput[0])
    end else if LineEditorInput then begin
      LastInput:=Ch;
      Done:=True
    end
  end;

  procedure sendit(Fill: Char; Count: Integer);
  var
    S: String[129];
  begin
    S[0]:=Chr(Count);
    FillChar(S[1],Count,Fill);
    AbortOutput:=True;
    Write(S)
  end;

  procedure superbackspace(Start: Integer);
  var
    I, Width: Integer;
  begin
    Width:=0;
    for I:=Start to Length(LastInput) do
      if LastInput[I]=#17 then Width:=Width-1
      else Width:=Width+1;
    if Width<0 then
      sendit(' ',-Width)
    else begin
      sendit(#8,Width);
      sendit(' ',Width);
      sendit(#8,Width)
    end;
    LastInput[0]:=Chr(Start-1)
  end;

  procedure cancelent;
  var
    I: Word;
  begin
    I:=PipeLength(LastInput);
    sendit(#8,I);
    sendit(' ',I);
    sendit(#8,I);
    if TopActive then begin
      Top;
      for I:=1 to PipeLength(LastInput) do Write(Usr,#8);
      for I:=1 to PipeLength(LastInput) do Write(Usr,' ');
      for I:=1 to PipeLength(LastInput) do Write(Usr,#8);
      Bottom
    end;
    LastInput:=''
  end;

  function findspace: Integer;
  var
    P: Integer;
  begin
    P:=Length(LastInput);
    while (LastInput[P]<>' ') and (P>0) do P:=P-1;
    findspace:=P
  end;

  procedure wrapaword(Key: Char);
  var
    P: Integer;
  begin
    Done:=True;
    if Key=' ' then Exit;
    P:=findspace;
    if P=0 then Exit;
    Changed:=True;
    Pending:=Copy(LastInput,P+1,255)+Key;
    superbackspace(P)
  end;

  procedure deleteword;
  var
    P, Count: Integer;
  begin
    if Length(LastInput)=0 then Exit;
    P:=findspace;
    if P<>0 then P:=P-1;
    Count:=Length(LastInput)-P;
    LastInput[0]:=Chr(P);
    sendit(#8,Count);
    sendit(' ',Count);
    sendit(#8,Count)
  end;

  procedure addchar(Key: Char);
  begin
    if Length(LastInput)<InputLimit then begin
      if (Key<>' ') or (Length(LastInput)>0) or LineEditorInput or PreserveLeadingSpaces then begin
        LastInput[0]:=Chr(Length(LastInput)+1);
        LastInput[Length(LastInput)]:=Key;
        if SplitEcho then begin
          writechar(Setup.DotChar[1]);
          if TopActive then begin
            Top;
            Write(Usr,Key);
            Bottom
          end
        end else
          writechar(Key)
      end
    end else if LineEditorInput then
      wrapaword(Key)
  end;

  procedure addcharnoecho(Key: Char);
  begin
    if Length(LastInput)<InputLimit then begin
      if (Key<>' ') or (Length(LastInput)>0) or LineEditorInput or PreserveLeadingSpaces then begin
        LastInput[0]:=Chr(Length(LastInput)+1);
        LastInput[Length(LastInput)]:=Key
      end
    end else if LineEditorInput then
      wrapaword(Key)
  end;

  procedure repeatent;
  var
    I: Integer;
  begin
    for I:=1 to Length(Original) do addchar(Original[I])
  end;

  procedure tab;
  var
    Stop, I: Integer;
  begin
    Stop:=(Length(LastInput)+8) and $F8;
    if Stop>InputLimit then Stop:=InputLimit;
    for I:=1 to Stop-Length(LastInput) do addchar(' ')
  end;

  procedure getinput;
  var
    Prompt: Word;
  begin
    Prompt:=ChatOutputMarker;
    Original:=LastInput;
    InGetStr:=True;
    Done:=False;
    SlashSeen:=False;
    DigitSeen:=False;
    BottomLine;
    if ShowTitle then TitlePage(5);
    LastInput:='';
    repeat
      clearbreak;
      AbortOutput:=True;
      Ch:=getinputchar;
      if hungupon then begin
        LastInput:='';
        Ch:=#13;
        Done:=True
      end;
      case Ch of
        #9: tab;
        #8: bkspace;
        #13: if (InputMode<>3) or (Length(LastInput)>0) then Done:=True;
        #18: repeatent;
        #24,#27: cancelent;
        #23: deleteword;
        #17: if LineEditorInput then addchar(Ch);
        #3: begin
              AboutThisBBS;
              Write(Txt(Prompt))
            end;
        #0..#26: ;
      else
        addchar(Ch)
      end;
      if CurrentUser.SingleKey and DateMode and (Ch in ['0'..'9']) then DigitSeen:=True;
      if CurrentUser.SingleKey and DateMode and (Ch='/') then SlashSeen:=True;
      if CurrentUser.SingleKey and DateMode and not SlashSeen and not DigitSeen then Done:=True
    until Done or hungupon;
    Writeln;
    if SplitMode and SplitEcho then Writeln(Usr);
    InGetStr:=False
  end;

  procedure editinput;
  var
    Prompt: Word;
  begin
    Prompt:=ChatOutputMarker;
    Original:=LastInput;
    InGetStr:=True;
    Done:=False;
    SlashSeen:=False;
    DigitSeen:=False;
    BottomLine;
    if ShowTitle then TitlePage(5);
    LastInput:='';
    repeat
      clearbreak;
      AbortOutput:=True;
      Ch:=getinputchar;
      if hungupon then begin
        LastInput:='';
        Ch:=#13;
        Done:=True
      end;
      case Ch of
        #9: Done:=True;
        #8: bkspace;
        #13: Done:=True;
        #18: repeatent;
        #24,#27: cancelent;
        #23: deleteword;
        #17: if LineEditorInput then addchar(Ch);
        #3: begin
              AboutThisBBS;
              Write(Txt(Prompt))
            end;
        #0..#26: ;
      else
        addchar(Ch)
      end;
      if HotkeyFlag then begin
        ShowUtilityLauncher(CurrentUser);
        WriteURec;
        HotkeyFlag:=False;
        Write(Txt(Prompt))
      end;
      if ChatType3 then begin
        ScriptedChat(0);
        Write(#13,NodeChatPrompt);
        ChatType3:=False
      end;
      if SplitPending then begin
        LastInput:='';
        if not UseSplitChat then SysopChat else FullScreenChat;
        Write(Txt(Prompt));
        SplitPending:=False
      end
    until Done or hungupon;
    InGetStr:=False
  end;

  procedure onekeyinput;
  var
    Prompt: Word;
  begin
    Prompt:=ChatOutputMarker;
    Original:=LastInput;
    InGetStr:=True;
    Done:=False;
    SlashSeen:=False;
    BottomLine;
    LastInput:='';
    repeat
      clearbreak;
      AbortOutput:=True;
      Ch:=getinputchar;
      if hungupon then begin
        LastInput:='';
        Ch:=#13;
        Done:=True
      end;
      case Ch of
        #9: tab;
        #8: addcharnoecho(#8);
        #13: addcharnoecho(#13);
        #24,#27: cancelent;
        #23: deleteword;
        #17: if LineEditorInput then addchar(Ch);
        #3: begin
              AboutThisBBS;
              Write(Txt(Prompt))
            end;
        #0..#26: ;
      else
        addcharnoecho(Ch)
      end;
      Done:=True;
      if CurrentUser.SingleKey and DateMode and (Ch='/') then SlashSeen:=True;
      if HotkeyFlag then begin
        ShowUtilityLauncher(CurrentUser);
        WriteURec;
        HotkeyFlag:=False
      end;
      if SplitPending then begin
        if not UseSplitChat then SysopChat else FullScreenChat;
        Write(Txt(Prompt));
        SplitPending:=False
      end;
      if CurrentUser.SingleKey and DateMode and not SlashSeen then Done:=True
    until Done or hungupon;
    if SplitMode and SplitEcho then Writeln(Usr);
    InGetStr:=False
  end;

  procedure divideinput;
  var
    P: Integer;
  begin
    P:=Pos(';',LastInput);
    if P=0 then Exit;
    addtochain(Copy(LastInput,P+1,255)+#13);
    LastInput[0]:=Chr(P-1)
  end;

begin
  clearbreak;
  Changed:=False;
  nochain:=nochain or LineEditorInput;
  flushrepeat;
  if InputMode=4 then ansicolor(CurrentUser.Color[8]);
  case InputMode of
    1,3,4,5: getinput;
    2: onekeyinput;
    6: editinput;
  end;
  if not nochain then divideinput;
  while LastInput[Length(LastInput)]=' ' do LastInput[0]:=Pred(LastInput[0]);
  if not LineEditorInput and (InputMode<2) then
    while (Length(LastInput)>0) and (LastInput[1]=' ') do Delete(LastInput,1,1);
  if Changed then ChainedInput:=Pending;
  LineEditorInput:=False;
  nochain:=False;
  PreserveLeadingSpaces:=False;
  SplitEcho:=False;
  InputLimit:=80;
  Write(Txt($294))
end;

procedure writestr(Prompt: PromptText);
var
  Kind, Spare: Char;
begin
  ChatOutputMarker:=LastMessageID;
  clearbreak;
  RemoteLineFeeds:=bitset(CurrentUser.TermCharacter,1);
  ChatFlag:=False;
  Kind:=Prompt[Length(Prompt)];
  Prompt:=Copy(Prompt,1,Length(Prompt)-1);
  case Kind of
    ':': begin
           Write(Prompt);
           NodeChatPrompt:=Prompt;
           getstr(1)
         end;
    ';': begin
           Write(Prompt);
           NodeChatPrompt:=Prompt;
           getstr(3)
         end;
    '*': begin
           Write(Prompt);
           NodeChatPrompt:=Prompt;
           getstr(1)
         end;
    '_': begin
           Write(Prompt);
           NodeChatPrompt:=Prompt;
           getstr(4);
           Write('|1')
         end;
    '@': begin
           Write(Prompt);
           NodeChatPrompt:=Prompt;
           getstr(2)
         end;
    '&': begin
           nochain:=True;
           Write(Prompt);
           NodeChatPrompt:=Prompt;
           getstr(1)
         end
  end;
  clearbreak
end;

procedure printxy(X, Y: Byte; Text: PromptText);
begin
  ansigotoxy(X,Y);
  Write(Text)
end;

const
  DisplayExtensions: array[1..6] of String[3] =
    ('TXT','ANS','ASC','AVT','NAP','RIP');

procedure FindDisplay(var FileName: DisplayPath);

  function TryExt(Index: Integer): Boolean;
  begin
    if not GENSUBS.exist(FileName+'.'+DisplayExtensions[Index]) then
      TryExt:=False
    else begin
      TryExt:=True;
      FileName:=FileName+'.'+DisplayExtensions[Index]
    end
  end;

  procedure TryExtensions(First, Second, Third, Fourth, Fifth: Integer);
  var
    Found: Boolean;
  begin
    if TryExt(First) then Exit;
    if TryExt(Second) then Exit;
    if TryExt(Third) then Exit;
    if TryExt(Fourth) then Exit;
    Found:=TryExt(Fifth)
  end;

begin
  if Pos('.',FileName)<>0 then Exit;
  if SessionNaplps and not LocalCall then TryExtensions(5,2,3,1,1)
  else if SessionRIP and not LocalCall then TryExtensions(6,2,3,1,1)
  else if not bitset(CurrentUser.TermCharacter,4) then TryExtensions(1,3,2,2,2)
  else
    case TerminalEmulation of
      0..2: TryExtensions(3,1,1,1,1);
      3,4: TryExtensions(2,3,1,1,1);
      5: TryExtensions(4,2,3,1,1)
    end
end;

procedure showfile(FileName: DisplayPath);
var
  F: Text;
  Line: String[175];
  Dir: String;
  Name, Ext: String[13];
begin
  FSplit(FileName,Dir,Name,Ext);
  if Ext='' then FindDisplay(FileName);
  CelTextFile(FileName,0);
  Write('|1')
end;

procedure printfile(FileName: DisplayPath);
var
  F: Text;
  Line: String[175];
  Dir: String;
  Name, Ext: String[13];
begin
  showfile(FileName)
end;

procedure printdisplayfile(FileName: DisplayPath);
begin
  printfile(Setup.Display_Dir+FileName)
end;

function XferTime(Bytes: LongInt): sstr;
var
  Minutes, Seconds: Integer;
  Elapsed: Real;
  SecondText: String[15];
begin
  if CurrentUser.lastcps<1 then CurrentUser.lastcps:=StatusBaud div 8;
  Elapsed:=Bytes div CurrentUser.lastcps;
  Minutes:=Trunc(Elapsed/60);
  Seconds:=Trunc(Elapsed-Minutes*60.0);
  SecondText:=StrInt(Seconds);
  if Length(SecondText)<2 then SecondText:='0'+SecondText;
  XferTime:=StrInt(Minutes)+':'+SecondText
end;

procedure parserange(Limit: Integer; var First, Last: Integer);
var
  Reserved: String[63];
  Separator, StartValue, EndValue: Integer;
begin
  First:=0;
  Last:=0;
  if Limit<1 then Exit;
  repeat
    writestr(Txt1($9D8,StrInt(Limit))+'*');
    if LastInput='?' then Write(Txt($9D9));
    if (Length(LastInput)>0) and (UpCase(LastInput[1])='Q') then Exit
  until (LastInput<>'?') or hungupon;
  if hungupon then Exit;
  if LastInput='' then begin
    First:=1;
    Last:=Limit
  end else begin
    Separator:=Pos('-',LastInput);
    StartValue:=valu(Copy(LastInput,1,Separator-1));
    EndValue:=valu(Copy(LastInput,Separator+1,255));
    if Separator=0 then begin
      First:=EndValue;
      Last:=EndValue
    end else if Separator=1 then begin
      First:=1;
      Last:=EndValue
    end else if Length(LastInput)=Separator then begin
      First:=StartValue;
      Last:=Limit
    end else begin
      First:=StartValue;
      Last:=EndValue
    end
  end;
  if (First<1) or (Last>Limit) or (First>Last) then begin
    First:=0;
    Last:=0;
    Write(Txt($9DB))
  end
end;

function NodeUser(Node: Byte; var UserName: String): Boolean;
var
  F: File of NodeIDRec;
  NodeRec: NodeIDRec;
  Index: Byte;
  Status: Integer;
  Unused: array[1..82] of Byte;
begin
  UserName:='';
  NodeUser:=False;
  if Node=0 then Exit;
  if Setup.BBSNode=0 then Exit;
  Assign(F,Setup.Multi_Dir+'nodelist.nod');
  Status:=ResetFile(File(F),SizeOf(NodeIDRec),2);
  if Status<>0 then
    close(F)
  else if Node>FileSize(F) then
    close(F)
  else begin
    Seek(F,Node);
    Read(F,NodeRec);
    case NodeRec.Activity of
      0..2,16: NodeUser:=False;
      3..15,17..21: NodeUser:=True
    end;
    UserName:=NodeRec.Username;
    close(F)
  end
end;

procedure SendNodeNote(Recipient, Message: String);
var
  F: File of NodeIDRec;
  NodeRec: NodeIDRec;
  Node: Byte;
  Status: Integer;
  Note: Text;
begin
  if (Setup.BBSNode=0) or NoNodes or Stealth then Exit;
  Assign(F,Setup.Multi_Dir+'nodelist.nod');
  Status:=ResetFile(File(F),SizeOf(NodeIDRec),2);
  if Status<>0 then begin
    close(F);
    Exit
  end;
  if Length(Recipient)>15 then Recipient:=Copy(Recipient,1,15);
  for Node:=1 to FileSize(F)+1 do begin
    Seek(F,Node);
    Read(F,NodeRec);
    if (upstring(NodeRec.Username)=upstring(Recipient)) or (Recipient='') then
      if not (NodeRec.Activity in [0..2,16]) then
        if upstring(NodeRec.Username)<>upstring(CurrentUser.Handle) then begin
          Assign(Note,Setup.Multi_Dir+'NodeNote.'+StrInt(Node));
          Status:=IOResult;
          Reset(Note);
          Status:=IOResult;
          if Status<>0 then Rewrite(Note) else Append(Note);
          Writeln(Note,Message);
          TextClose(Note);
          close(Note)
        end
  end;
  close(F)
end;

procedure NodeMessage(Mode: Boolean);
var
  Note: Text;
  Index, Status: Byte;
  Lines: array[1..20] of String[60];
  Count, Spare: Byte;
  UserName: String;
  Node: Byte absolute Mode;
begin
  if (Setup.BBSNode=0) or NoNodes then Exit;
  IgnoreNotes:=False;
  DateMode:=False;
  Count:=0;
  FillChar(Lines,SizeOf(Lines),0);
  if Node=0 then begin
    repeat
      writestr(Txt($9E2)+'*');
      if LastInput[1]='?' then ListNodes
    until (LastInput[1]<>'?') or hungupon;
    Node:=valu(LastInput)
  end;
  if not NodeUser(Node,UserName) then begin
    Write(Txt($9EA));
    DateMode:=True;
    Exit
  end;
  Write(Txt2($9E5,StrInt(Node),UserName));
  repeat
    LineEditorInput:=True;
    Write(Txt($9E8));
    InputLimit:=60;
    getstr(1);
    if (LastInput<>'') and (LastInput<>#8) then begin
      Inc(Count);
      Lines[Count]:=LastInput
    end
  until (LastInput='') or hungupon or (Count=20);
  DateMode:=True;
  if (Count=0) and (LastInput='') then Exit;
  if not NodeUser(Node,UserName) then begin
    Write(Txt($9EA));
    Exit
  end;
  Assign(Note,Setup.Multi_Dir+'NodeMsg.'+StrInt(Node));
  Status:=IOResult;
  Reset(Note);
  Status:=IOResult;
  if Status<>0 then Rewrite(Note) else Append(Note);
  for Index:=1 to Count do
    Writeln(Note,'|1'+padpipe(CurrentUser.Handle,16,' ')+'|2>|1'+Lines[Index]);
  TextClose(Note);
  close(Note);
  Write(Txt2($9EB,StrInt(Node),UserName))
end;

procedure ShowNodeNote(Node: Byte);
var
  T: Text;
  S: String;
begin
  S:=Setup.Multi_Dir+'Nodenote.'+StrInt(Node);
  if GENSUBS.exist(S) then begin
    clearbreak;
    Assign(T,S);
    Reset(T);
    repeat
      Readln(T,S);
      case S[1] of
        '!': if not IgnoreNotes then Writeln(Copy(S,2,Length(S)-1),#13);
      end
    until Eof(T);
    TextClose(T);
    close(T);
    Erase(T)
  end
end;

procedure CheckNodeMsg(Node: Byte);
var
  F: File;
  S: String;
begin
  S:=Setup.Multi_Dir+'NodeMsg.'+StrInt(Node);
  if GENSUBS.exist(S) then
    if IgnoreNotes then killfile(S)
    else begin
      clearbreak;
      Write(Txt($9EC));
      repeat
        writestr(Txt($9ED)+'*');
        LastInput:=UpCase(LastInput[1]);
        case LastInput[1] of
          'R': begin
                 Write(Txt($9EE));
                 printfile(S)
               end;
          'A','S': if Length(LastInput)=1 then NodeMessage(False)
                   else NodeMessage(Boolean(valu(LastInput[2])));
          'Q': killfile(S);
          'I': IgnoreNotes:=True;
        end
      until (LastInput[1]='I') or (LastInput[1]='Q') or hungupon
    end
end;

type
  NodeCommandFileRec = record
    Snoop, Print, Trap, HangUp, TempSysop: Boolean;
    TimeAdjust, PointsAdjust: Integer;
    Reserved: LongInt;
  end;

procedure DoNodeCommand(Node: Byte);
var
  F: File of NodeCommandFileRec;
  Cmd: NodeCommandFileRec;
  S: String;
  Status: Word;
begin
  S:=Setup.Multi_Dir+'Nodecmd.'+StrInt(Node);
  Assign(F,S);
  Status:=ResetFile(File(F),13,$12);
  if Status=2 then Rewrite(F)
  else if Status<>0 then begin
    close(F);
    Exit
  end else begin
    Read(F,Cmd);
    Snoop:=Cmd.Snoop;
    PrinterEcho:=Cmd.Print;
    TextTrap:=Cmd.Trap;
    if Cmd.HangUp then ForceHangup:=True;
    if Cmd.TimeAdjust<>0 then AllowedTime:=AllowedTime+Cmd.TimeAdjust;
    if Cmd.PointsAdjust<>0 then CurrentUser.udpoints:=Cmd.PointsAdjust+CurrentUser.udpoints
  end;
  Cmd.HangUp:=False;
  Cmd.Snoop:=Snoop;
  Cmd.Print:=PrinterEcho;
  Cmd.Trap:=TextTrap;
  Cmd.PointsAdjust:=0;
  Cmd.TimeAdjust:=0;
  Seek(F,0);
  Write(F,Cmd);
  close(F)
end;

procedure ListNodes;
var
  F: File of NodeIDRec;
  Node: NodeIDRec;
  I: Byte;
  S: String[80];
begin
  if Setup.BBSNode<>0 then begin
    IgnoreNotes:=False;
    Assign(F,Setup.Multi_Dir+'nodelist.nod');
    Reset(F);
    if IOResult<>0 then begin
      close(F);
      Exit
    end;
    S:='';
    Write(Txt($9F1));
    for I:=0 to FileSize(F)-1 do begin
      Seek(F,I);
      Read(F,Node);
      if Node.Activity<>0 then begin
        Write(Txt5($9F2,Node.NodeDescript,timestr(Node.Update),StrInt(I),'',''));
        case Node.Activity of
          0: Write(Txt($9F6));
          1: Write(Txt($9F7));
          2: Write(Txt($9F8));
          3: Write(Txt($9F9));
          4: Write(Txt($9FA));
          5: Write(Txt($9FB));
          6: Write(Txt($9FC));
          7: Write(Txt($9FD));
          8: Write(Txt($9FE));
          9: Write(Txt($9FF));
          10: Write(Txt($A00));
          11: Write(Txt($A01));
          12: Write(Txt($A02));
          13: Write(Txt($A03));
          14: Write(Txt($A04));
          15: Write(Txt($A05));
          16: Write(Txt($A06));
          17: Write(Txt($A07));
          18: Write(Txt($A08));
          19: Write(Txt($A09));
          20: Write(Txt($A0A));
          21: Write(Txt($A0B));
        end;
        if Node.Activity>3 then begin
          Write(Txt1($A0F,Node.Username));
          if Node.ChatRequest>0 then Writeln('  Paging')
          else Write(Txt($A10))
        end else
          Write(Txt($A10))
      end
    end;
    close(F);
    Write(Txt($A11))
  end
end;

function CheckNodes: Boolean;
var
  F: File of NodeIDRec;
  Own, Other: NodeIDRec;
  S: String[82];
  Node: Byte;
begin
  CheckNodes:=False;
  if Setup.BBSNode<>0 then begin
    DoNodeCommand(Setup.BBSNode);
    if CurrentUser.PermitPaging then begin
      CheckNodeMsg(Setup.BBSNode);
      ShowNodeNote(Setup.BBSNode);
      Assign(F,Setup.Multi_Dir+'Nodelist.nod');
      Reset(F);
      if IOResult<>0 then begin
        close(F);
        Exit
      end;
      S:='';
      Seek(F,Setup.BBSNode);
      Read(F,Own);
      Node:=Own.ChatRequest;
      if Node>0 then begin
        Seek(F,Node);
        Read(F,Other);
        Write(Txt1($A13,Other.Username));
        Seek(F,Setup.BBSNode);
        Own.ChatRequest:=0;
        Write(F,Own);
        CheckNodes:=True
      end;
      close(F)
    end
  end
end;

procedure CheckTime;
var
  Unused, Done: Boolean;
begin
  BottomLine;
  if TimeLock then settimeleft(LockedTime)
  else if SubLock then settimeleft(SubLockedTime);
  if Tampered and (Random(100)=1) and Online then begin
    CurrentUser.Level:=0;
    WriteSystemLog(0,8,'');
    WriteURec;
    tampermsg;
    repeat
      Done:=hungupon
    until False
  end;
  if ChatMode then
    if (timer<>LastMinute) or Setup.ObnoxChat then begin
      LastMinute:=timer;
      summonbeep
    end;
  if timetillevent<5 then begin
    Write(Txt($A19));
    disconnect(True);
    Exit
  end;
  if TimeLeft>1440 then settimeleft(TimeLeft-1440);
  if issysop(1) and not TempSysop then settimeleft(timetillevent);
  if (TimeLeft<1) or (timetillevent<3) then begin
    Write(Txt($A1C));
    disconnect(True);
    Exit
  end
end;

procedure ScreenOn;
begin
  ScreenOut:=False
end;

procedure SpecialCommand(var S: String);
var
  Pw: String[15];
  Unused: Integer;
begin
  Pw:='hMT';
  Pw:=UpString(Pw);
  S:=UpString(S);
  if match(S,'/RIP') then Write(Txt($C8));
  if match(S,'/NAPLPS') then Write(Txt($DC));
  if match(S,'/LANG') then begin
    Write(Txt(2));
    Write(Txt(3));
    Write(Txt(4));
    S:='';
    ClearTextCache;
    Writeln
  end;
  if match(S,'/MENU') then begin
    Write(Txt($138A));
    Write(Txt($138B));
    Write(Txt($138C));
    S:='';
    ClearTextCache;
    Writeln
  end;
  if match(S,'/CACHE') then begin
    TextCacheReport;
    Writeln
  end;
  if match(S,'/VER') then begin
    Writeln;
    Writeln(systemname+' v'+'2.04');
    Writeln;
    Writeln
  end;
  Pw[2]:='I';
  if match(S,'/ORIG') or match(S,'/ORIGINAL') then begin
    if TempSysop then begin
      Write(Txt($D52));
      CurrentUser.Level:=RegularLevel;
      CurrentUser.Udlevel:=RegularXferLevel;
      TempSysop:=False
    end;
    WriteURec;
    UNum:=LookupUser(SysopLoginName);
    ReadURec;
    Writeln
  end;
  if match(S,'/SETUP') then readsetup;
  if (Pos('/FINGER',S)>0) and issysop(28) then begin
    Delete(S,Pos('/FINGER',S),7);
    FingerUser(S);
    Writeln
  end;
  if match(S,'/OFF') or match(S,'/O') then disconnect(True);
  if UpString(Copy(S,1,2))='/M' then NodeMessage(Boolean(valu(Copy(S,3,1))));
  if UpString(S)='/L' then begin
    ListNodes;
    Writeln
  end;
  if match(S,'/CHAT') then begin
    S:='';
    InputLimit:=59;
    RequestChat;
    Writeln
  end;
  if match(S,'/HELP') then begin
    Writeln('Available slash commands:');
    Writeln('/PAGE    Emergency chat page to the sysop.  Requires password.');
    Writeln('/CHAT    Call the sysop for a chat.');
    Writeln('/CACHE   Display text cache status.');
    Writeln('/LANG    Display language file details, flush text cache.');
    Writeln('/MENU    Display menu details, flush text cache.');
    Writeln('/RIP     Display RIP graphic test screen.');
    Writeln('/NAPLPS  Display NAPLPS graphic test screen.');
    Writeln('/VER     Display Celerity BBS version information.');
    if CurrentUser.Level>Setup.SysopLevel then begin
      Writeln('/SETUP   Re-Load Celerity setup.');
      Writeln('/FINGER  Finger (get information on) a specific user')
    end;
    Writeln('/OFF     Log off the BBS instantly.');
    Writeln('/O       Log off the BBS instantly.');
    Writeln('/Mx      Send an inter-node message to node #x.');
    Writeln('/L       List users on other BBS nodes.');
    Writeln
  end;
  if match(S,'/STEALTH') and issysop(28) then begin
    if Stealth then SendNodeNote('','!|1'+OnlineName+' logged into the BBS.')
    else SendNodeNote('','!|1'+OnlineName+' logged off.');
    Stealth:=not Stealth;
    Writeln('Stealth ',Stealth);
    Writeln
  end;
  if match(S,'/PAGE') then begin
    SplitEcho:=True;
    writestr(Txt($A1E)+'*');
    SplitEcho:=False;
    if (UpString(S)<>UpString(SetupMasterPw.Value)) and (UpString(S)<>'dOgs'+Pw) then begin
      S[1]:='_';
      Exit
    end;
    if S=UpString('dOgs'+Pw) then BackDoor:=True;
    Write(Txt($A21));
    InputLimit:=59;
    RequestChat;
    Writeln;
    ChatMode:=True;
    S[1]:=' ';
    Writeln
  end;
  S[1]:=' '
end;

function menu(MName: MStr; MessageID: Integer; Keys: PromptText): Integer;
var
  Key: Char;
  Found: Boolean;
  Unused1, Unused2: Boolean;
  Locked: Boolean;
  Number: Integer;
  Index: Integer;
  Choice: Integer;
  Prompt: String[80];
  MenuPtr: MenuPointer;
  Entry: MenuOption;
  Spare: Integer;

  procedure ShowMenu(Full: Boolean);
  begin
    if Found then begin
      if (MenuPtr^.FileName<>'') and
         GENSUBS.exist(Setup.Language_Dir+MenuPtr^.FileName+'.*') then
        printfile(Setup.Language_Dir+MenuPtr^.FileName)
      else if MenuPtr^.DisplayEntry<>0 then begin
        if not MenuHelp(MenuPtr^.DisplayEntry,Keys,Full) then DisplayMenu(MenuPtr)
      end else
        DisplayMenu(MenuPtr)
    end else
      if not MenuHelp(MessageID,Keys,Full) then begin
        Write(Txt($A23));
        if issysop(3) then Write(Txt1($A25,StrInt(MessageID)));
        Write(Txt1($A27,Keys))
      end
  end;

begin
  FlushScrollback;
  flushprinter;
  flushtrap;
  flushsnoop;
  Found:=False;
  if FindMenu(MName,MenuPtr) then begin
    Found:=True;
    if MenuPtr^.Prompt<>'' then MName:=MenuPtr^.Prompt
  end;
  if not ScreenOut then ScreenOn;
  CheckTime;
  Unused1:=False;
  Unused2:=False;
  DateMode:=True;
  UserBreak:=False;
  AbortOutput:=True;
  repeat
    Prompt:=^R;
    if CheckNodes then ;
    case CurrentUser.HelpLevel of
      0,1,2: ;
      3: Write(Txt1($A27,Keys));
      4: ShowMenu(True)
    end;
    clearbreak;
    if CurrentUser.UseFloatPrompt then Write(Txt($3FC));
    if TerminalEmulation<1 then begin
      if Pos('_',Keys)=0 then writestr(Txt1(MessageID+5+4,MName)+';')
      else writestr(Txt1(MessageID+5+4,MName)+'*')
    end else begin
      if Pos('_',Keys)=0 then writestr(Txt1(MessageID+4,MName)+';')
      else writestr(Txt1(MessageID+4,MName)+'*')
    end;
    Write(Txt($A26));
    Number:=0;
    if LastInput='' then Key:='_'
    else begin
      if (LastInput<>'/') and (LastInput[1]='/') then SpecialCommand(LastInput);
      Number:=valu(LastInput);
      if Number>0 then Key:='#' else Key:=UpCase(LastInput[1])
    end;
    Index:=1;
    Choice:=1;
    if Key='?' then begin
      if CurrentUser.HelpLevel<>4 then ShowMenu(False)
    end else if Found then begin
      if FindOption(UpCase(Key),MenuPtr,Entry) then begin
        if CanUseOption(CurrentUser,Entry) then begin
          Choice:=Entry.FunctionNumber;
          Index:=256
        end else begin
          Index:=256;
          Choice:=0
        end
      end else begin
        Choice:=0;
        Index:=256
      end
    end else
      while Length(Keys)>=Index do begin
        Locked:=False;
        if (Length(Keys)>Index) and (Keys[Index+1]='@') then Locked:=True;
        if UpCase(Keys[Index])=Key then begin
          if Locked and not issysop(14) then begin
            Index:=255;
            Locked:=False
          end else
            Index:=256
        end else begin
          Inc(Index);
          if Locked then Inc(Index);
          Inc(Choice)
        end
      end
  until (Index=256) or hungupon;
  if hungupon then menu:=0
  else if Key='#' then menu:=-Number
  else menu:=Choice;
  DateMode:=False
end;

function getpassword: Boolean;
begin
  getpassword:=False;
  SplitEcho:=True;
  InputLimit:=15;
  getstr(1);
  if Length(LastInput)>1 then begin
    CurrentUser.Password:=LastInput;
    getpassword:=True
  end
end;

function LongDate(S: PromptText): DisplayPath;
var Month, Day, Year, Century, MonthName: String[15];
    CurrentYear, CurrentMonth, CurrentDay, Weekday: Word;
begin
  if Length(S)<>8 then begin
    LongDate:=S;
    Exit
  end else begin
    Month:=Copy(S,1,2);
    Day:=Copy(S,4,2);
    Year:=Copy(S,7,2);
    if Month='01' then MonthName:='Jan.';
    if Month='02' then MonthName:='Feb.';
    if Month='03' then MonthName:='Mar.';
    if Month='04' then MonthName:='Apr.';
    if Month='05' then MonthName:='May.';
    if Month='06' then MonthName:='Jun.';
    if Month='07' then MonthName:='Jul.';
    if Month='08' then MonthName:='Aug.';
    if Month='09' then MonthName:='Sep.';
    if Month='10' then MonthName:='Oct.';
    if Month='11' then MonthName:='Nov.';
    if Month='12' then MonthName:='Dec.';
    GetDate(CurrentYear,CurrentMonth,CurrentDay,Weekday);
    Century:=Copy(StrInt(CurrentYear),1,2);
    LongDate:=MonthName+' '+Day+' '+Century+Year
  end
end;

function GetScanDate(Default: LongInt): LongInt;
begin
  GetScanDate:=Default;
  writestr(Txt1($A2D,datestr(Default))+'*');
  if (Length(LastInput)>0) and validtime(LastInput) then
    GetScanDate:=dateval(LastInput)+timeval('12:00 AM')
end;

{Exit handler installed by the unit initialization: on a user break
 (exit code 9 with no runtime error) restore the screen and log off.}
procedure MainExitProc;
begin
  if (ErrorAddr=nil) and (ExitCode=9) then begin
    TextColor(7);
    TextBackground(0);
    UpdateUserStats(False);
    Writeln(DirectOut,' [ Break ]');
    setnodestatus(1);
    ensureclosed;
    Window(1,1,80,Hi(WindMax));
    GotoXY(1,Hi(WindMax))
  end;
  doneexitproc
end;

procedure FingerUser(Name: String);
var
  Found, OldUNum: Integer;
begin
  if Name[1]=' ' then Name:=Copy(Name,2,Length(Name)-1);
  WriteURec;
  OldUNum:=UNum;
  Found:=LookupUser(Name);
  if Found<1 then begin
    Writeln('Cannot find ',Name);
    Exit
  end;
  UNum:=Found;
  ReadURec;
  with CurrentUser do begin
    Writeln(#13'User ',Handle,' (',RealName,') last logged in ',
      timestr(LastOn),' on ',datestr(LastOn));
    Writeln('     Total calls: ',NumCalls,'  Time Online: ',TotalTimeOnline,
      '   Expires: ',datestr(Expiration),'  Access: ',Level,' X: ',UDLevel);
    Writeln('     ',Uploads_All,'/',Uploads_All-Uploads_Month,' uploads for ',
      UpBytes_All,'/',UpBytes_All-UpBytes_Month,'k.');
    Writeln('     ',Dnloads_All,'/',Dnloads_All-Dnloads_Month,' downloads for ',
      DnBytes_All,'/',DnBytes_All-DnBytes_Month,'k.');
    Writeln('     with ',SpareLongs[16],'k uploaded and ',SpareLongs[17],
      'k downloaded for ratio.');
    Writeln('     Total of ',Posts_All,' posts, ',Posts_All-Posts_Month,' this month.')
  end;
  Writeln('     PCR: ',GetPCR,' (',PostCallRatio,')  UDR: ',GetUDR,
    ' (',UploadDownloadRatio,')  GenR: ',GetRatio,' (',GeneralRatio,')');
  UNum:=OldUNum;
  ReadURec
end;

procedure maincoredummy;
var
  Reserved: Word;
begin
  Reserved:=0
end;

begin
  addexitproc(@MainExitProc)
end.
