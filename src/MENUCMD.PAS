{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit MENUCMD;
{Menu command dispatch and the global, conference, message and transfer newscans.}

interface

uses Records, EditTyp, AnsiEdit;

type
  MenuFilePath = String[80];
  SysOpConferenceCode = String[15];

var
  VoteFile, BbsListFile, ArtFile, DoorFile, NewsFile: String[80];  { Vote file, BBS list file, art file, door file and news file }

function ScanMsgBase(Path: EditorPath): Integer;
function ScanConfBase(Entry: ConferenceRec): Integer;
function ScanConfAll(Entry: ConferenceRec): Integer;
function ScanAllConfs(Path: EditorPath): Integer;
procedure ExecCommand(Cmd: String; Num: Integer; Param: String);
procedure TestMenus;
procedure votingbooth(FileName: String);
procedure rumors;
procedure mainsysopcommands;
procedure bbslist(FileName: MenuFilePath);
procedure AutoMsgMenu;
procedure ArtMenu(FileName: MenuFilePath);
procedure doorsmenu(FileName: MenuFilePath);
procedure SysopExtras;
procedure StatsMenu;
procedure NewsMenu(FileName: MenuFilePath; Since: LongInt);
procedure SysopDos;
procedure LevelScan;
procedure NuvMenu;
procedure EditUsers;
procedure newscanall;
procedure MiscMenu;
procedure LocalMenu;
procedure MainPrompt;
function ConfSelect(Code: SysOpConferenceCode): Integer;
procedure SearchMsgs(Base: MsgBaseRec);
procedure MsgMenu(Path: EditorPath);
procedure EnterConf(FileName: EditorPath);
procedure GlobalMenu;
procedure FileSysop;
procedure batchmenu;
procedure FileMenu;
function XferSection(Entry: ConferenceRec; Since: LongInt): Integer;
procedure QwkMenu;
procedure emailmenu;
procedure MailRead(UnreadOnly: Boolean);
procedure SysopEditFile(var Entry: Records.FileRec);
procedure EditMyFile;
procedure CountFiles(AllAreas: Boolean);
procedure BrowseFiles;
procedure newfiles;
procedure ValidateFiles;

implementation

uses Dos, Crt, Vars, GenSubs, Subs1, MainCore, LangText, TermIO, CalLog, Top10, MsgBase, MsgRead,
  NodeChat, Init, ACS, StatMenu, Voting, OneLiner, MainMenu, NewUser, UserEdit, Doors, DialDir, ArtGal,
  Nuv, News, MsgIO, DirList, UserXfer, UserRet, TitlePg, Protocol, FileArea, QwkMail, Configur,
  MailRet, Email, FileUtil, FileXfer, XferUtil, ConfMenu, ConfEdit, About, FileList, Windows;

type
  AreaEntries = File of AreaRec;
  FileEntries = File of Records.FileRec;

{ Scan message base and update SkipNewscan. }
function ScanMsgBase(Path: EditorPath): Integer;
var
  Choice, Ref: Integer;  { Choice and ref for ScanMsgBase }
  Scan: QscanSlots;  { Scan for ScanMsgBase }
  Ok, Quit, Saved: Boolean;  { Ok, quit and saved flag for ScanMsgBase }
  Count: LongInt;  { Count from NumMsgs }
begin
  if not SkipNewscan then begin
    if not Setup.UseTopTen or CurrentUser.SkipTopTen and Setup.UserTopTenDisable then else begin
      ansicls;
      ShowTopTen(1);
      ShowTopTen(2);
      writeprompt
    end;
    Write(Txt(3760));
    SkipNewscan := True
  end;
  CurrentAreaPath := Path;
  if ReadBase(CurrentBase, CurrentAreaPath) then begin
    Saved := False;
    Scan.UserID := CurrentUser.UserID;
    ScanCurrentMsg := FindScanRec(Scan, QscanRecNo, CurrentBase.QscanPath);
    if ScanCurrentMsg < 0 then
      if ScanCurrentMsg = -1 then
        ScanCurrentMsg := NewScanRec(Scan, QscanRecNo, CurrentBase.QscanPath)
      else begin
        ScanMsgBase := 0;
        Write(Txt1(71, CurrentBase.Name));
        Exit
      end;
    Ref := FindMsg(ScanCurrentMsg, CurrentBase);
    if Ref >= 0 then ScanCurrentMsg := Ref else ScanCurrentMsg := 0;
    if Scan.ScanMe[CurrentUser.Dummy2] = 0 then begin
      ScanMsgBase := 0;
      Exit
    end else if Scan.ScanMe[CurrentUser.Dummy2] = 2 then begin
      Write(Txt1(2420, CurrentBase.Name));
      if GetYN(True) then begin
        Write(Txt1(2419, CurrentBase.Name));
        if GetYN(False) then Scan.ScanMe[CurrentUser.Dummy2] := 3
        else Scan.ScanMe[CurrentUser.Dummy2] := 1
      end else Scan.ScanMe[CurrentUser.Dummy2] := 0;
      WriteScanRec(Scan, QscanRecNo, CurrentBase.QscanPath);
      Saved := True
    end
  end else begin
    ScanMsgBase := 0;
    Exit
  end;
  if Scan.ScanMe[CurrentUser.Dummy2] = 0 then Exit;
  if not Saved then begin
    if CurrentUser.QwkPacker <> #0 then begin
      repeat
        LastInput := '-';
        writestr(Txt1(4654, CurrentBase.Name) + '@');
        if LastInput = '?' then Write(Txt(4656))
      until (LastInput <> '?') or hungupon;
      if LastInput[0] <> #0 then WriteLn
    end else begin
      Write(Txt1(4644, CurrentBase.Name));
      LastInput := '-'
    end;
    case UpCase(LastInput[1]) of
      'P': PostMsg(CurrentAreaPath);
      'S': begin
        ScanMsgBase := 0;
        Exit
      end;
      'R': begin
        Scan.ScanMe[CurrentUser.Dummy2] := 0;
        WriteScanRec(Scan, QscanRecNo, CurrentBase.QscanPath);
        ScanMsgBase := 0;
        Exit
      end;
      'Q': begin
        ScanMsgBase := -1;
        Exit
      end;
      'A': begin
        ScanMsgBase := -2;
        Exit
      end;
    else
      Count := NumMsgs(CurrentBase.IndexPath);
      if Count - 1 <= ScanCurrentMsg then begin
        ScanMsgBase := 0;
        Exit
      end
    end
  end;
  Ok := True;
  Quit := False;
  WriteSystemLog(17, 21, CurrentBase.Name);
  PersonalOnly := Scan.ScanMe[CurrentUser.Dummy2] = 3;
  Ok := NextMsg(ScanCurrentMsg);
  if Ok then begin
    ScanPrevMsg := ScanCurrentMsg;
    Inc(ScanCurrentMsg)
  end;
  if CurrentBase.TimeStopped then begin
    if not SubLock then SubLockedTime := TimeLeft;
    SubLock := True;
    Write(Txt(4755))
  end;
  while Ok and not Quit and not hungupon do begin
    setnodestatus(5);
    Choice := menu('New Message Scan', 5240, 'QAPLR_-KSD/FE#');
    if Choice > 99 then begin
      NextMenu := Choice;
      Exit
    end else
      case Choice of
        1: begin
          ScanMsgBase := -1;
          Exit
        end;
        2: begin
          Dec(ScanCurrentMsg);
          Ok := NextMsg(ScanCurrentMsg);
          if Ok then begin
            ScanPrevMsg := ScanCurrentMsg;
            Inc(ScanCurrentMsg)
          end
        end;
        3: PostMsg(CurrentAreaPath);
        4: ListMessages(CurrentBase);
        5: ReplyMsg(ScanPrevMsg, CurrentAreaPath);
        6: begin
          Ok := NextMsg(ScanCurrentMsg);
          if Ok then begin
            ScanPrevMsg := ScanCurrentMsg;
            Inc(ScanCurrentMsg)
          end
        end;
        7: begin
          Dec(ScanCurrentMsg, 2);
          Ok := PrevMsg(ScanCurrentMsg);
          if Ok then begin
            ScanPrevMsg := ScanCurrentMsg;
            Inc(ScanCurrentMsg)
          end else ScanCurrentMsg := 0
        end;
        8: DeleteMsg(ScanPrevMsg, CurrentBase, False);
        9: Quit := True;
        10: ExportMsg(ScanPrevMsg, CurrentBase);
        11: MultiChat;
        12: begin
          Write(Txt2(4715, strint(ScanCurrentMsg), strint(ScanCurrentMsg + 20)));
          ListMsgs(ScanCurrentMsg, ScanCurrentMsg + 20, CurrentBase)
        end;
        13: EditMsg(ScanPrevMsg, CurrentBase);
      else
        if Choice < 0 then begin
          Ref := FindMsg(-Choice, CurrentBase);
          if Ref >= 0 then begin
            ScanCurrentMsg := Ref;
            Ok := NextMsg(ScanCurrentMsg);
            if Ok then begin
              ScanPrevMsg := ScanCurrentMsg;
              Inc(ScanCurrentMsg)
            end
          end
        end
      end
  end;
  Write(Txt1(2421, CurrentBase.Name));
  if GetYN(False) then PostMsg(CurrentAreaPath);
  ScanMsgBase := 0
end;

{ Scan conference base and update QscanFile. }
function ScanConfBase(Entry: ConferenceRec): Integer;
var
  Choice, Ref: Integer;  { Choice and ref for ScanConfBase }
  Scan: QscanSlots;  { Scan for ScanConfBase }
  Quit, Saved: Boolean;  { Quit and saved flag for ScanConfBase }
  Count: LongInt;  { Count for ScanConfBase }
  QscanFile: EditorPath;  { Qscan file for ScanConfBase }
  D: DirStr;  { D for ScanConfBase }
  N: NameStr;  { N for ScanConfBase }
  E: ExtStr;  { E for ScanConfBase }
begin
  ScanConfBase := 0;
  FSplit(Entry.DataFile, D, N, E);
  QscanFile := D + N + '.QSX';
  Scan.UserID := CurrentUser.UserID;
  if not exist(Entry.DataFile) then begin
    Write(Txt1(71, Entry.Name));
    Exit
  end;
  Ref := FindScanRec(Scan, QscanRecNo, QscanFile);
  if Ref = -1 then Ref := NewScanRec(Scan, QscanRecNo, QscanFile);
  if Scan.ScanMe[CurrentUser.Dummy2] = 0 then Exit
  else if Scan.ScanMe[CurrentUser.Dummy2] = 2 then begin
    Write(Txt1(2422, Entry.Name));
    if GetYN(True) then Scan.ScanMe[CurrentUser.Dummy2] := 1
    else Scan.ScanMe[CurrentUser.Dummy2] := 0;
    WriteScanRec(Scan, QscanRecNo, QscanFile);
    Saved := True;
    if Scan.ScanMe[CurrentUser.Dummy2] = 0 then begin
      ScanConfBase := 0;
      Exit
    end
  end;
  if CurrentUser.QwkPacker <> #0 then
    repeat
      LastInput := '-';
      writestr(Txt1(4650, Entry.Name) + '*');
      if LastInput = '?' then Write(Txt(4652))
    until (LastInput <> '?') or hungupon
  else begin
    Write(Txt1(4643, Entry.Name));
    LastInput := '-'
  end;
  if LastInput[0] <> #0 then WriteLn;
  case UpCase(LastInput[1]) of
    'S': begin
      ScanConfBase := 0;
      Exit
    end;
    'R': begin
      Scan.ScanMe[CurrentUser.Dummy2] := 0;
      WriteScanRec(Scan, QscanRecNo, QscanFile);
      ScanConfBase := 0;
      Exit
    end;
    'Q': begin
      ScanConfBase := -1;
      Exit
    end;
    'A': begin
      ScanConfBase := -2;
      Exit
    end;
    'E': Ref := XferSection(Entry, -1);
  else
    WriteSystemLog(17, 22, Entry.Name);
    Ref := XferSection(Entry, Scan.LastRead[CurrentUser.Dummy2]);
    if Ref = -1 then begin
      ScanConfBase := -1;
      Exit
    end;
    SetLastRead(CurrentUser.UserID, now, QscanRecNo, QscanFile)
  end
end;

{ Scan conference all and update Abort. }
function ScanConfAll(Entry: ConferenceRec): Integer;
var
  Choice, Ref: Integer;  { Choice and ref for ScanConfAll }
  Scan: QscanSlots;  { Scan for ScanConfAll }
  Quit, Abort, Saved: Boolean;  { Quit, abort and saved flag for ScanConfAll }
  Total: LongInt;  { Total for ScanConfAll }
  QscanFile: EditorPath;  { Qscan file for ScanConfAll }
  D: DirStr;  { D for ScanConfAll }
  N: NameStr;  { N for ScanConfAll }
  E: ExtStr;  { E for ScanConfAll }
  Item: ConferenceRec;  { Working ConferenceRec record }
  Count, I, Unused: Integer;  { Count, i and unused for ScanConfAll }
begin
  ScanConfAll := 0;
  Abort := False;
  Count := NumConfItems(Entry.DataFile);
  I := 0;
  FSplit(Entry.DataFile, D, N, E);
  QscanFile := D + N + '.QSC';
  Scan.UserID := CurrentUser.UserID;
  if not exist(Entry.DataFile) then begin
    Write(Txt1(71, Entry.Name));
    Exit
  end;
  Ref := FindScanRec(Scan, QscanRecNo, QscanFile);
  if Ref = -1 then Ref := NewScanRec(Scan, QscanRecNo, QscanFile);
  if Scan.ScanMe[CurrentUser.Dummy2] = 0 then Exit
  else if Scan.ScanMe[CurrentUser.Dummy2] = 2 then begin
    Write(Txt1(2423, Entry.Name));
    if GetYN(True) then Scan.ScanMe[CurrentUser.Dummy2] := 1
    else Scan.ScanMe[CurrentUser.Dummy2] := 0;
    WriteScanRec(Scan, QscanRecNo, QscanFile);
    Saved := True;
    if Scan.ScanMe[CurrentUser.Dummy2] = 0 then Exit
  end;
  if CurrentUser.QwkPacker <> #0 then begin
    repeat
      LastInput := '-';
      writestr(Txt1(4651, Entry.Name) + '*');
      if LastInput = '?' then Write(Txt(4653))
    until (LastInput <> '?') or hungupon;
    if LastInput[0] <> #0 then WriteLn;
    case UpCase(LastInput[1]) of
      'S': begin
        ScanConfAll := 0;
        Exit
      end;
      'R': begin
        Scan.ScanMe[CurrentUser.Dummy2] := 0;
        WriteScanRec(Scan, QscanRecNo, QscanFile);
        ScanConfAll := 0;
        Exit
      end;
      'Q': begin
        ScanConfAll := -1;
        Exit
      end;
      'A': begin
        ScanConfAll := -2;
        Exit
      end
    end
  end else Write(Txt1(4645, Entry.Name));
  WriteSystemLog(17, 23, Entry.Name);
  ScanConfAll := 0;
  while (I < Count) and not Abort and not hungupon do begin
    Ref := ReadConfItem(Item, I, Entry.DataFile);
    if (Item.DataType = 1) and check_ACS(CurrentUser, StatusBaud,
      Setup.bbsnode, TimeLeft, Item.ReadAccess) then begin
      CurrentConfEntry := Item;
      Ref := ScanMsgBase(CurrentConfEntry.DataFile);
      if Ref = -1 then Abort := True
    end else if (Item.DataType = 2) and check_ACS(CurrentUser, StatusBaud,
      Setup.bbsnode, TimeLeft, Item.ReadAccess) then begin
      CurrentConfEntry := Item;
      Ref := ScanConfBase(CurrentConfEntry);
      if Ref = -1 then Abort := True
    end else if (Item.DataType = 3) and check_ACS(CurrentUser, StatusBaud,
      Setup.bbsnode, TimeLeft, Item.ReadAccess) then begin
      CurrentConfEntry := Item;
      Ref := ScanConfAll(CurrentConfEntry);
      if Ref = -1 then Abort := True
    end;
    Inc(I)
  end;
  if Abort then ScanConfAll := -1 else ScanConfAll := 0
end;

{ Scan all confs and update Abort. }
function ScanAllConfs(Path: EditorPath): Integer;
var
  Item: ConferenceRec;  { Working ConferenceRec record }
  Count, I, Ref, Unused: Integer;  { Count, i, ref and unused for ScanAllConfs }
  Abort: Boolean;  { Set when the operation is interrupted }
begin
  Abort := False;
  Count := NumConfItems(Path);
  I := 0;
  while (I < Count) and not Abort and not hungupon do begin
    Ref := ReadConfItem(Item, I, Path);
    if check_ACS(CurrentUser, StatusBaud, Setup.bbsnode, TimeLeft, Item.ReadAccess)
      and (Item.Password[0] <> #0) then begin
      writestr(Txt1(2400, Item.Name) + '*');
      if upstring(LastInput) = upstring(Item.Password) then Write(Txt(2401))
      else Write(Txt(2402))
    end else LastInput := Item.Password;
    if (upstring(LastInput) = upstring(Item.Password))
      and check_ACS(CurrentUser, StatusBaud, Setup.bbsnode, TimeLeft, Item.ReadAccess) then
      if Item.DataType = 1 then begin
        CurrentConfEntry := Item;
        CurrentConferenceItem := CurrentConfEntry.Name;
        Ref := ScanMsgBase(CurrentConfEntry.DataFile);
        SubLock := False
      end else if Item.DataType = 2 then begin
        CurrentConfEntry := Item;
        CurrentConferenceItem := CurrentConfEntry.Name;
        Ref := ScanConfBase(CurrentConfEntry)
      end else if Item.DataType = 3 then begin
        CurrentConfEntry := Item;
        CurrentConferenceItem := CurrentConfEntry.Name;
        Ref := ScanConfAll(CurrentConfEntry)
      end;
    Inc(I);
    if Ref <> 0 then Abort := True
  end;
  ScanAllConfs := Ref;
  UpdateTopTen(1);
  UpdateTopTen(2)
end;

{ Update VoteFile and BbsListFile during ExecCommand. }
procedure ExecCommand(Cmd: String; Num: Integer; Param: String);
var
  Ch: Char;  { Result of UserEditor }
begin
  if Copy(upstring(Cmd), 1, 3) = 'VOT' then begin
    Delete(Cmd, 1, 3);
    case valu(Cmd) of
      1: selecttopic(VoteFile);
      2: listtopics(VoteFile);
      3: voteresults(VoteFile);
      4: addtopic(VoteFile);
      5: deltopic(VoteFile);
      6: edittopic(VoteFile);
      7: voteonmandatory(VoteFile);
      8: VoteFile := Param
    end
  end else if Copy(upstring(Cmd), 1, 3) = 'ONE' then begin
    Delete(Cmd, 1, 3);
    case valu(Cmd) of
      1: ShowOneLiner(Num, True);
      2: AddOneLiner;
      3: ListOneLiners;
      4: DeleteOneLiner;
      5: PurgeOneLiners;
      6: RandomOneLiner
    end
  end else if Copy(upstring(Cmd), 1, 3) = 'SYS' then begin
    Delete(Cmd, 1, 3);
    case valu(Cmd) of
      1: viewsyslog;
      2: CreateUser;
      3: BrowseUsers;
      4: showallsysops;
      5: editoldspecs;
      6: readerrlog;
      7: specialediting;
      8: ExecuteExternal(Setup.Main_Dir + 'remote.exe /c ' + strint(Setup.UseCom))
    end
  end else if Copy(upstring(Cmd), 1, 3) = 'OLD' then begin
    Delete(Cmd, 1, 3);
    case valu(Cmd) of
      1: emailmenu;
      2: StatsMenu;
      3: EditUsers;
      4: MultiChat;
      5: SysopDos;
      6: rumors;
      7: mainsysopcommands;
      8: bbslist(BbsListFile);
      9: AutoMsgMenu;
      10: ArtMenu(ArtFile);
      11: doorsmenu(DoorFile);
      12: NuvMenu;
      13: SysopExtras;
      14: NewsMenu(NewsFile, Num);
      15: LevelScan;
      16: MiscMenu;
      17: LocalMenu;
      18: MainPrompt;
      19: GlobalMenu;
      20: FileSysop;
      21: batchmenu;
      22: QwkMenu;
      23: emailmenu;
      24: EditMyFile;
      25: BrowseFiles;
      26: newfiles;
      27: ValidateFiles
    end
  end else if Copy(upstring(Cmd), 1, 3) = 'BBS' then begin
    Delete(Cmd, 1, 3);
    case valu(Cmd) of
      1: AddDialEntry(BbsListFile);
      2: DeleteDialEntry(BbsListFile);
      3: ListDialDir(BbsListFile);
      4: BbsListFile := Param
    end
  end else if Copy(upstring(Cmd), 1, 3) = 'AUT' then begin
    Delete(Cmd, 1, 3);
    case valu(Cmd) of
      1: ShowAutoMsg;
      2: WriteAutoMsg;
      3: UploadAutoMsg
    end
  end else if Copy(upstring(Cmd), 1, 3) = 'ART' then begin
    Delete(Cmd, 1, 3);
    case valu(Cmd) of
      1: PlayArt(Num, ArtFile);
      2: DownloadArt(Num, ArtFile);
      3: UploadArt(ArtFile);
      4: ListArt(ArtFile);
      5: DeleteArt(ArtFile);
      6: ArtFile := Param
    end
  end else if Copy(upstring(Cmd), 1, 3) = 'DOR' then begin
    Delete(Cmd, 1, 3);
    case valu(Cmd) of
      1: OpenDoor(Num, DoorFile);
      2: ListDoors(DoorFile);
      3: CreateDoor(DoorFile);
      4: DeleteDoor(DoorFile);
      5: ChangeDoor(DoorFile);
      6: DoorFile := Param
    end
  end else if Copy(upstring(Cmd), 1, 3) = 'PRM' then begin
    Delete(Cmd, 1, 3);
    case valu(Cmd) of
      1: TruncUsers;
      2: SetCalls;
      3: SetDaysUp;
      4: settime;
      5: showsystemstatus
    end
  end else if Copy(upstring(Cmd), 1, 3) = 'STA' then begin
    Delete(Cmd, 1, 3);
    case valu(Cmd) of
      1: diskcalcs;
      2: SystemInfo;
      3: ShowHistory;
      4: ListCallers;
      5: ListXfers(True);
      6: ListXfers(False)
    end
  end else if Copy(upstring(Cmd), 1, 3) = 'NWS' then begin
    Delete(Cmd, 1, 3);
    case valu(Cmd) of
      1: ReadNews(Num, NewsFile);
      2: UploadNews(NewsFile);
      3: ListNews(NewsFile);
      4: DeleteNews(NewsFile);
      5: WriteNews(NewsFile);
      6: NewsFile := Param
    end
  end else if Copy(upstring(Cmd), 1, 3) = 'FMG' then begin
    Delete(Cmd, 1, 3);
    case valu(Cmd) of
      1: begin
        writestr('File path/name to edit: *');
        if LastInput[0] <> #0 then EditTextFile(LastInput)
      end;
      2: directory
    end
  end else if Copy(upstring(Cmd), 1, 3) = 'NUV' then begin
    Delete(Cmd, 1, 3);
    case valu(Cmd) of
      1: ListAccounts;
      2: VoteOn;
      3: ProcessNuv
    end
  end else if Copy(upstring(Cmd), 1, 3) = 'UED' then begin
    Delete(Cmd, 1, 3);
    case valu(Cmd) of
      1: begin
        TransferUser;
        Ch := UserEditor(CurrentUser)
      end;
      2: LevelScan;
      3: TransferUser;
      4: begin
        if TempSysop then begin
          Write(Txt(3410));
          CurrentUser.Level := RegularLevel;
          CurrentUser.Udlevel := RegularXferLevel;
          TempSysop := False
        end;
        WriteURec;
        UNum := LookupUser(SysopLoginName);
        ReadURec
      end;
      5: if CurrentUser.Handle <> SysopLoginName then begin
        Write('Load original user?  ');
        if GetYN(True) then begin
          if TempSysop then begin
            Write(Txt(3410));
            CurrentUser.Level := RegularLevel;
            CurrentUser.Udlevel := RegularXferLevel;
            TempSysop := False
          end;
          WriteURec;
          UNum := LookupUser(SysopLoginName);
          ReadURec
        end
      end;
      6: SelectUser(UNum);
      7: RemoveUser
    end
  end
end;

{ Test menus using ExecCommand. }
procedure TestMenus;
var
  Cat, Param: String;  { Cat and param for TestMenus }
  N: Integer;  { Result of valu }
begin
  repeat
    WriteLn('ALPHA FEATURE: Test new menu system.');
    WriteLn('Currently available menu categories include:');
    WriteLn('VOT  ONE  SYS  OLD  BBS  AUT  ART  DOR  PRM  STA  NWS  FMG  NUV  UED');
    WriteLn('Enter "quit" to finish.');
    WriteLn;
    writestr('Which category:');
    Cat := upstring(LastInput);
    if Cat = 'QUIT' then Exit;
    writestr('Which function:');
    Cat := Cat + LastInput;
    writestr('Integer parameter:');
    N := valu(LastInput);
    writestr('String parameter:');
    Param := LastInput;
    WriteLn('Testing ', Cat, '  i:', N, ' s:', Param);
    ExecCommand(Cat, N, Param)
  until hungupon
end;

{ Update Choice and NextMenu during votingbooth. }
procedure votingbooth(FileName: String);
var
  Choice: Integer;  { Choice from menu }
begin
  repeat
    Choice := menu('Voting Booth', 5230, 'VLSCDENQ');
    if Choice > 99 then begin
      NextMenu := Choice;
      Exit
    end;
    case Choice of
      1: selecttopic(FileName);
      2: listtopics(FileName);
      3: voteresults(FileName);
      4: if issysop(18) then addtopic(FileName);
      5: if issysop(18) then deltopic(FileName);
      6: if issysop(18) then edittopic(FileName);
      7: voteonmandatory(FileName)
    end
  until (Choice = 8) or hungupon
end;

{ Update Choice during rumors. }
procedure rumors;
var
  Choice: Integer;  { Choice from menu }
begin
  if Setup.UseRumor then
    repeat
      Choice := menu('One-Liner Menu', 5060, 'ADLSPQ#');
      if Choice < 0 then ShowOneLiner(Abs(Choice), True)
      else
        case Choice of
          1: AddOneLiner;
          2: DeleteOneLiner;
          3: ListOneLiners;
          4: ShowOneLiner(0, True);
          5: if issysop(13) then PurgeOneLiners;
          6: Exit;
        else
        end
    until (Choice = 6) or hungupon
end;

{ Update Choice and NextMenu during mainsysopcommands. }
procedure mainsysopcommands;
var
  Choice: Integer;  { Choice from menu }
begin
  setnodestatus(17);
  repeat
    Choice := menu('Sysop Commands', 5070, 'ELMNOPRSTUVZQ/DF');
    if Choice > 99 then begin
      NextMenu := Choice;
      Exit
    end;
    ansicls;
    case Choice of
      1: emailmenu;
      2: viewsyslog;
      3: CreateUser;
      4: NuvMenu;
      5: BrowseUsers;
      6: SysopExtras;
      7: showallsysops;
      8: StatsMenu;
      9: editoldspecs;
      10: EditUsers;
      11: readerrlog;
      12: specialediting;
      13: ;
      14: MultiChat;
      15: if issysop(24) then
        ExecuteExternal(Setup.Main_Dir + 'remote.exe /c ' + strint(Setup.UseCom));
      16: SysopDos
    end
  until (Choice = 13) or hungupon;
  setnodestatus(SavedNodeActivity)
end;

{ Update Choice and NextMenu during bbslist. }
procedure bbslist(FileName: MenuFilePath);
var
  Choice: Integer;  { Choice from menu }
begin
  ansicls;
  repeat
    Choice := menu('BBS List', 5080, 'ADLSPQ');
    if Choice > 99 then begin
      NextMenu := Choice;
      Exit
    end;
    case Choice of
      -31768..-1: ShowDialEntry(FileName, Abs(Choice));
      1: AddDialEntry(FileName);
      2: DeleteDialEntry(FileName);
      3: ListDialDir(FileName);
      4: ;
      5: ;
      6: ;
    end
  until (Choice = 6) or hungupon
end;

{ Update Choice and NextMenu during AutoMsgMenu. }
procedure AutoMsgMenu;
var
  Choice: Integer;  { Choice from menu }
begin
  if CurrentUser.Level < Setup.AutoMsgLvl then Exit;
  repeat
      Choice := menu('Auto Message', 5090, 'VWUQ');
      if Choice > 99 then begin
        NextMenu := Choice;
        Exit
      end;
      case Choice of
        1: ShowAutoMsg;
        2: WriteAutoMsg;
        3: UploadAutoMsg
      end
    until (Choice = 4) or hungupon
end;

{ Update Choice and NextMenu during ArtMenu. }
procedure ArtMenu(FileName: MenuFilePath);
var
  Choice: Integer;  { Choice from menu }
begin
  repeat
    Choice := menu('Art Gallery', 5100, 'VULKDQ#');
    if Choice > 99 then NextMenu := Choice;
    if NextMenu > 0 then Exit;
    if Choice < 0 then PlayArt(Abs(Choice), FileName)
    else
      case Choice of
        1: PlayArt(0, FileName);
        2: UploadArt(FileName);
        3: ListArt(FileName);
        4: DeleteArt(FileName);
        5: DownloadArt(0, FileName);
        6: Exit;
      else
      end
  until (Choice = 6) or hungupon
end;

{ Update Choice and NextMenu during doorsmenu. }
procedure doorsmenu(FileName: MenuFilePath);
var
  Choice: Integer;  { Choice from menu }
  Reserved: array[1..200] of Byte;  { Reserved storage }
begin
  if (Vars.PostCallRatio > GetPCR) and (CurrentUser.Level < Setup.PCRExempt)
    and not CurrentUser.Exempt[1] then begin
    Write(Txt(1444));
    Write(Txt1(1445, strint(GetPCR)));
    Write(Txt1(1446, strint(Vars.PostCallRatio)));
    writeprompt
  end else
  repeat
    Choice := menu('Doors', 5110, 'LOCDEQ');
    if Choice > 99 then begin
      NextMenu := Choice;
      Exit
    end else
      case Choice of
        -200..-1: OpenDoor(Abs(Choice), FileName);
        1: ListDoors(FileName);
        2: OpenDoor(0, FileName);
        3: if issysop(16) then CreateDoor(FileName);
        4: if issysop(16) then DeleteDoor(FileName);
        5: if issysop(16) then ChangeDoor(FileName)
      end
  until (Choice = 6) or hungupon
end;

{ Update LastInput during SysopExtras. }
procedure SysopExtras;
var
  Ch: Char;
  Reserved: array[1..140] of Byte;  { Reserved storage }
begin
  if not issysop(4) then Exit;
  setnodestatus(17);
  Write(Txt(1459));
  repeat
    LastInput := '';
    showsystemstatus;
    writestr(Txt(1460) + '*');
    Ch := UpCase(LastInput[1]);
    case Ch of
      'U': TruncUsers;
      'C': SetCalls;
      'D': SetDaysUp;
      'T': settime;
      '?': showsystemstatus;
      'Q': ;
    end
  until (Ch = 'Q') or hungupon;
  setnodestatus(SavedNodeActivity)
end;

{ Update Choice and NextMenu during StatsMenu. }
procedure StatsMenu;
var
  Unused, Choice: Integer;  { Reserved storage }
begin
  Write(Txt(2800));
  repeat
    Choice := menu('Statistics', 5130, 'SIHCUDQ');
    if Choice > 99 then begin
      NextMenu := Choice;
      Exit
    end else
      case Choice of
        1: diskcalcs;
        2: SystemInfo;
        3: ShowHistory;
        4: ListCallers;
        5: ListXfers(True);
        6: ListXfers(False)
      end
  until (Choice = 7) or hungupon
end;

{ Update Choice and NextMenu during NewsMenu. }
procedure NewsMenu(FileName: MenuFilePath; Since: LongInt);
var
  Choice: Integer;  { Choice from menu }
  D, N, E: String;  { D, n and e for NewsMenu }
begin
  if Since <> -1 then ScanNews(Since, FileName, True)
  else begin
    FSplit(FileName, D, N, E);
    if exist(D + N + '.BUH') then printfile(D + N + 'BUH');
    repeat
      Choice := menu('News Room', 5300, 'VULDWEQ#');
      if Choice > 99 then NextMenu := Choice;
      if NextMenu > 0 then Exit;
      if Choice < 0 then ReadNews(Abs(Choice), FileName)
      else
        case Choice of
          1: ReadNews(0, FileName);
          2: if issysop(23) then UploadNews(FileName);
          3: ListNews(FileName);
          4: if issysop(23) then DeleteNews(FileName);
          5: if issysop(23) then WriteNews(FileName);
          6: if issysop(23) then ChangeNews(FileName);
          7: Exit;
        else
        end
    until (Choice = 7) or hungupon
  end
end;

{ Update Choice and NextMenu during SysopDos. }
procedure SysopDos;
var
  Choice: Integer;  { Choice from menu }
  StartDir: String[80];  { Directory active at startup }
begin
  setnodestatus(17);
  GetDir(0, StartDir);
  repeat
    Choice := menu('File Manager', 5310, 'CDEFQ');
    if Choice > 99 then begin
      NextMenu := Choice;
      Exit
    end;
    ansicls;
    case Choice of
      1: ;
      2: if issysop(24) then ExecuteExternal(Setup.Main_Dir + 'remote.exe /c ' + StrInt(Setup.UseCom));
      3: begin
        writestr('File path/name to edit: *');
        if LastInput[0] <> #0 then EditTextFile(LastInput)
      end;
      4: DirList.Directory;
      5: ;
    end
  until (Choice = 5) or hungupon;
  setnodestatus(SavedNodeActivity)
end;

{ Update Quit and MinLevel during LevelScan. }
procedure LevelScan;
var
  MinLevel, MaxLevel: Integer;  { Minimum level and maximum level for LevelScan }
  Number, Unused: Word;  { Number and unused for LevelScan }
  User: UserRec;  { Data read from UFile }
  Quit, UnusedFlag: Boolean;  { Quit and unused flag flag for LevelScan }
  Choice: Byte;  { Choice from menu }
begin
  Quit := False;
  Write(Txt(4490));
  InputLimit := 3;
  writestr(Txt(4491) + '*');
  MinLevel := valu(LastInput);
  writestr(Txt(4492) + '*');
  MaxLevel := valu(LastInput);
  if MinLevel > MaxLevel then Exit;
  Number := 0;
  repeat
    Inc(Number);
    Reset(UFile);
    Seek(UFile, Number);
    Read(UFile, User);
    close(UFile);
    if (User.Level >= MinLevel) and (User.Level <= MaxLevel) and (User.Handle[0] <> #0) then begin
      ShowFoundUser(User);
      Choice := menu('User Scan', 5320, 'DESVQ');
      if Choice > 99 then begin
        NextMenu := Choice;
        Exit
      end;
      case Choice of
        1: begin
          Write(Txt1(4493, User.Handle));
          if GetYN(False) then begin
            DelMail(User.Handle);
            FillChar(User, SizeOf(User), 0);
            Reset(UFile);
            Seek(UFile, Number);
            Write(UFile, User);
            close(UFile)
          end
        end;
        2: begin
          { The callee ignores the second argument. The original passes the full record number. }
          asm
            lea di, User
            push ss
            push di
            push Number
            call UserLookup
          end;
          Reset(UFile);
          Seek(UFile, Number);
          Write(UFile, User);
          close(UFile)
        end;
        3: ;
        4: begin
          QuickValidate(User);
          Reset(UFile);
          Seek(UFile, Number);
          Write(UFile, User);
          close(UFile)
        end;
        5: Quit := True
      end
    end
  until Quit or (Number > NumUsers - 1)
end;

{ Update Choice and NextMenu during NuvMenu. }
procedure NuvMenu;
var
  Choice, Unused: Integer;  { Choice and unused for NuvMenu }
begin
  if CurrentUser.Level >= Setup.NuvLvl then begin
    Write(Txt(2892));
    repeat
      Choice := menu('New User Voting', 5040, 'LVPQ');
      if Choice > 99 then begin
        NextMenu := Choice;
        Exit
      end;
      WriteLn;
      case Choice of
        1: ListAccounts;
        2: VoteOn;
        3: if issysop(12) then ProcessNuv
      end
    until hungupon or (Choice = 4)
  end
end;

{ Edit users and update CanEdit. }
procedure EditUsers;
var
  Choice: Integer;  { Choice from menu }
  CanEdit: Boolean;  { Can edit from issysop }
  ResultKey: Char;  { Result key from UserEditor }
begin
  CanEdit := issysop(2);
  repeat
    Choice := menu('User Custodian', 5050, 'ESLOMKC.Q');
    if Choice > 99 then begin
      NextMenu := Choice;
      Exit
    end;
    case Choice of
      1: begin
        if CanEdit then TransferUser;
        ResultKey := UserEditor(CurrentUser)
      end;
      2: LevelScan;
      3: if CanEdit then TransferUser;
      4: begin
        if TempSysop then begin
          Write(Txt(3410));
          CurrentUser.Level := RegularLevel;
          CurrentUser.UDLevel := RegularXferLevel;
          TempSysop := False
        end;
        WriteURec;
        UNum := LookupUser(SysopLoginName);
        ReadURec
      end;
      5: SelectUser(UNum);
      6: RemoveUser;
      7: configure;
      9: ;
    end
  until hungupon or (Choice = 9);
  if Setup.SystemType <> 1 then begin
    if CurrentUser.UserPCR < 1 then Vars.PostCallRatio := valu(StrInt(Setup.XferPcr))
    else Vars.PostCallRatio := CurrentUser.UserPCR;
    if CurrentUser.UserUDR < 1 then UploadDownloadRatio := valu(StrInt(Setup.UDRatio))
    else UploadDownloadRatio := CurrentUser.UserUDR;
    if CurrentUser.UserGenR < 1 then GeneralRatio := valu(StrInt(Setup.GenRatio))
    else GeneralRatio := CurrentUser.UserGenR
  end;
  if CurrentUser.Handle <> SysopLoginName then begin
    Write('Load original user?  ');
    if GetYN(True) then begin
      if TempSysop then begin
        Write(Txt(3410));
        CurrentUser.Level := RegularLevel;
        CurrentUser.UDLevel := RegularXferLevel;
        TempSysop := False
      end;
      WriteURec;
      UNum := LookupUser(SysopLoginName);
      ReadURec
    end
  end
end;

{ Update Choice and NextMenu during newscanall. }
procedure newscanall;
label CheckDone;
var
  Choice: Integer;  { Choice from menu }
begin
  repeat
    Choice := menu('Global Newscan', 5350, 'CODUGQ#0');
    if Choice > 99 then begin
      NextMenu := Choice;
      goto CheckDone
    end;
    if Choice in [3..5] then begin
      writestr(Txt1(1004, StrInt(CurrentUser.Dummy2)) + '*');
      if (valu(LastInput) > 0) and (valu(LastInput) < 11) then
        CurrentUser.Dummy2 := valu(LastInput)
      else if LastInput = '0' then CurrentUser.Dummy2 := 0
    end;
    if (Choice < 0) or (Choice = 8) then begin
      CurrentUser.Dummy2 := Abs(Choice);
      Choice := 5
    end;
    case Choice of
      1: configurenewscan;
      2: UploadReplies('');
      3: DownloadQwk(Setup.Conf_Dir + 'Main.Cnf');
      4: ConfigQwkScan;
      5: begin
        SysopScan := True;
        Write(Txt(1006));
        if (ScanAllConfs(Setup.Conf_Dir + 'main.cnf') <> -1)
          and (ScanAllConfs(Setup.Conf_Dir + 'gfile.cnf') <> -1)
          and (ScanAllConfs(Setup.Conf_Dir + 'private.cnf') <> -1)
          and (ScanAllConfs(Setup.Conf_Dir + 'xfer.cnf') <> -1) then;
        Write(Txt(1015));
        SysopScan := False
      end;
      6: ;
    end;
  CheckDone:
  until hungupon or (Choice = 6)
end;

{ Access gallery.art and BBSLIST.LST. }
procedure MiscMenu;
label CheckDone;
var
  Choice: Integer;  { Choice from menu }
begin
  repeat
    Choice := menu('Miscellaneous Functions', 5270, 'ABFGILNDOQMSUJ$%&.+V');
    if Choice > 99 then begin
      NextMenu := Choice;
      goto CheckDone
    end;
    case Choice of
      1: ArtMenu(Setup.Conf_Dir + 'gallery.art');
      2: bbslist(Setup.Conf_Dir + 'BBSLIST.LST');
      3: SysopFeedback;
      4: EnterConf(Setup.Conf_Dir + 'GFile.cnf');
      5: InfoFormMenu;
      6: listusers;
      7: NewsMenu(Setup.Conf_Dir + 'news.bul', -1);
      8: doorsmenu(Setup.Conf_Dir + 'Maindoor.dor');
      9: offtcs;
      10: ;
      11: rumors;
      12: StatsMenu;
      13: NuvMenu;
      14: AutoMsgMenu;
      15: if exist(Setup.Display_Dir + 'DONATION') then printfile(Setup.Display_Dir + 'DONATION');
      16: if issysop(14) then mainsysopcommands;
      17: if exist(Setup.Display_Dir + 'AD.BBS') then printfile(Setup.Display_Dir + 'AD.BBS');
      18: AboutThisBBS;
      19: ;
      20: votingbooth(Setup.Conf_Dir + 'ballot.vot')
    end;
  CheckDone:
  until hungupon or (Choice = 10)
end;

{ Update NodeStatus.Username and Choice during LocalMenu. }
procedure LocalMenu;
var
  Choice: Byte;  { Choice from menu }
  Unused: array[1..3] of Byte;
begin
  NodeStatus.Username := OnlineName;
  if LocalCommand then doorsmenu(Setup.Conf_Dir + 'Maindoor.dor');
  repeat
    if CurrentUser.UseFloatPrompt then ansigotoxy(1, CurrentUser.DisplayLen);
    ansiclreol;
    RandomOneLiner;
    setnodestatus(4);
    Choice := menu('Main Level', 5280, 'MBXTGZECYOK/Q%!DPJ=-^');
    case Choice of
      1: MiscMenu;
      2: EnterConf(Setup.Conf_Dir + 'main.cnf');
      3,4: EnterConf(Setup.Conf_Dir + 'xfer.cnf');
      5: newscanall;
      6: EnterConf(Setup.Conf_Dir + 'GFile.cnf');
      7: emailmenu;
      8: RequestChat;
      9: ShowUserStatistics;
      10: offtcs;
      11: configure;
      12: MultiChat;
      13: QwkMenu;
      14: if issysop(14) then mainsysopcommands;
      15: if issysop(15) then EditUsers;
      16: doorsmenu(Setup.Conf_Dir + 'Maindoor.dor');
      17: EnterConf(Setup.Conf_Dir + 'private.cnf');
      18: AutoMsgMenu;
      19: showfile(Setup.Main_Dir + 'test.txt');
      20: if issysop(14) then TestMenus;
      21: WriteLn(datestr(CurrentUser.AccountCreated), ' when acct created')
    end;
    if Choice > 99 then NextMenu := Choice
  until hungupon;
  MainLevelActive := False
end;

{ Access Maindoor.dor and gallery.art. }
procedure MainPrompt;
label CheckDone;
var
  Choice, Unused: Integer;  { Choice and unused for MainPrompt }
begin
  repeat
    NodeStatus.Username := OnlineName;
    setnodestatus(4);
    if LocalCommand then doorsmenu(Setup.Conf_Dir + 'Maindoor.dor');
    ansigotoxy(1, CurrentUser.DisplayLen);
    ansiclreol;
    RandomOneLiner;
    Choice := menu('Main Menu', 5290, 'ABCDEFG=IJKLMNOPQRSTUWVXYZ$-%!&./');
    if Choice > 99 then begin
      NextMenu := Choice;
      goto CheckDone
    end;
    case Choice of
      1: ArtMenu(Setup.Conf_Dir + 'gallery.art');
      2: bbslist(Setup.Conf_Dir + 'BBSLIST.LST');
      3: RequestChat;
      4: doorsmenu(Setup.Conf_Dir + 'Maindoor.dor');
      5: emailmenu;
      6: SysopFeedback;
      7: newscanall;
      8: showfile(Setup.Main_Dir + 'test.txt');
      9: InfoFormMenu;
      10: AutoMsgMenu;
      11: configure;
      12: listusers;
      13: EnterConf(Setup.Conf_Dir + 'Main.Cnf');
      14: NewsMenu(Setup.Conf_Dir + 'news.bul', -1);
      15: offtcs;
      16: EnterConf(Setup.Conf_Dir + 'private.cnf');
      17: QwkMenu;
      18: rumors;
      19: StatsMenu;
      20,24: EnterConf(Setup.Conf_Dir + 'xfer.Cnf');
      21: NuvMenu;
      22: ListNodes;
      23: votingbooth(Setup.Conf_Dir + 'Ballot.vot');
      25: ShowUserStatistics;
      26: EnterConf(Setup.Conf_Dir + 'GFile.cnf');
      27: if exist(Setup.Display_Dir + 'DONATION') then printfile(Setup.Display_Dir + 'DONATION');
      28: if issysop(14) then TestMenus;
      29: if issysop(14) then mainsysopcommands;
      30: if issysop(15) then EditUsers;
      31: if exist(Setup.Display_Dir + 'AD.BBS') then printfile(Setup.Display_Dir + 'AD.BBS');
      32: AboutThisBBS;
      33: MultiChat
    end;
  CheckDone:
  until hungupon
end;

{ Update CurrentConfEntry and First during ConfSelect. }
function ConfSelect(Code: SysOpConferenceCode): Integer;
label Finished;
var
  Unused, Kind: Integer;  { Reserved storage }
  Reserved: array[1..902] of Byte;  { Reserved storage }
  ResultCode: Integer;  { Result code for ConfSelect }
  Scan: QscanSlots;  { Scan for ConfSelect }
  Saved, First: ConferenceRec;  { Working ConferenceRec record }
begin
  ResultCode := 0;
  Saved := CurrentConfEntry;
  if FirstConfItem < 0 then begin
    CurrentConfEntry := Saved;
    Exit
  end;
  First := CurrentConfEntry;
  CurrentConfEntry := Saved;
  if Code[0] <> #0 then goto Finished;
  if LastInput[0] > #1 then LastInput := Copy(LastInput, 2, 255)
  else begin
    if CurrentUser.HelpLevel >= 2 then Kind := ListConference(CurrentConferenceFile, True);
    repeat
      writestr(Txt1(2396, First.Name) + '*');
      if LastInput = '?' then Kind := ListConference(CurrentConferenceFile, True)
    until (LastInput <> '?') or hungupon
  end;
  if hungupon then Exit;
  if LastInput[1] = '*' then LastInput := Copy(LastInput, 2, 255);
  if LastInput = '?' then begin
    Kind := ListConference(CurrentConferenceFile, True);
    Exit
  end;
  if UpString(LastInput) = 'N' then begin
    ConfSelect := -6;
    Exit
  end;
  if UpString(LastInput) = '^' then begin
    ConfSelect := -5;
    Exit
  end;
  if LastInput = '%' then begin
    ConfSelect := -4;
    Exit
  end;
  if (UpString(LastInput) = 'Q') and PathStackEmpty(True) then begin
    ConfSelect := -5;
    Exit
  end;
  if LastInput[0] = #0 then LastInput := First.AccessCode;
  Kind := JoinConference(LastInput);
  if Kind = -1 then ResultCode := -1
  else begin
    Write(Txt1(4658, CurrentConfEntry.Name));
    WriteSystemLog(17, 20, CurrentConfEntry.Name);
    SubLock := False;
    case Kind of
      1: begin
        if not SkipNewscan then begin
          if not Setup.UseTopTen or CurrentUser.SkipTopTen and Setup.UserTopTenDisable then else begin
            ansicls;
            ShowTopTen(1);
            ShowTopTen(2);
            writeprompt
          end;
          Write(Txt(3760));
          SkipNewscan := True
        end;
        CurrentAreaPath := CurrentConfEntry.DataFile;
        if MessageMenuActive then begin
          if exist(CurrentAreaPath) then begin
            if not ReadBase(CurrentBase, CurrentAreaPath) then begin
              Write(Txt1(71, CurrentBase.Name));
              Exit
            end
          end else if issysop(20) then begin
            if not CreateBase(CurrentConfEntry) then begin
              ResultCode := -1;
              Exit
            end else if not ReadBase(CurrentBase, CurrentAreaPath) then begin
              Write(Txt1(71, CurrentBase.Name));
              Exit
            end
          end else begin
            Write(Txt1(71, CurrentBase.Name));
            Exit
          end;
          Scan.UserID := CurrentUser.UserID;
          ScanCurrentMsg := FindScanRec(Scan, QscanRecNo, CurrentBase.QscanPath) + 1;
          if CurrentBase.TimeStopped then begin
            if not SubLock then SubLockedTime := TimeLeft;
            SubLock := True;
            Write(Txt(4755))
          end;
          if ScanCurrentMsg < 0 then
            if ScanCurrentMsg = -1 then ScanCurrentMsg := NewScanRec(Scan, QscanRecNo, CurrentBase.QscanPath)
            else begin
              ResultCode := -1;
              Exit
            end
        end else begin
          if CurrentBase.TimeStopped then begin
            if not SubLock then SubLockedTime := TimeLeft;
            SubLock := True;
            Write(Txt(4755))
          end;
          MsgMenu(CurrentAreaPath)
        end
      end;
      2: Kind := XferSection(CurrentConfEntry, -1);
      3: ResultCode := -3;
      4: doorsmenu(CurrentConfEntry.DataFile);
      5: NewsMenu(CurrentConfEntry.DataFile, -1);
      6: ArtMenu(CurrentConfEntry.DataFile);
      7: bbslist(CurrentConfEntry.DataFile);
      8: votingbooth(CurrentConfEntry.DataFile);
      9: ;
    end
  end;
Finished:
  ConfSelect := ResultCode
end;

{ Search messages and update UserBreak. }
procedure SearchMsgs(Base: MsgBaseRec);
var
  Entry: MsgIndexRec;  { Working MsgIndexRec record }
  Reserved: Word;  { Reserved storage }
  Status, Choice, Count: Integer;  { Status, choice and count for SearchMsgs }
  Index: LongInt;  { Index for SearchMsgs }
  SearchType: Char;  { Search type for SearchMsgs }
  Term: String;  { Term for SearchMsgs }
  Found: Boolean;  { Indicates a matching entry }
begin
  UserBreak := False;
  Found := False;
  AbortOutput := False;
  writestr(Txt(4754) + '*');
  SearchType := UpCase(LastInput[1]);
  if SearchType in ['A', 'C', 'P', 'T', 'Y'] then begin
    if SearchType = 'C' then begin
      writestr(Txt(4756) + '*');
      Term := LastInput;
      WriteSystemLog(17, 30, Base.Name + ' for ' + LastInput)
    end;
    if SearchType = 'A' then begin
      writestr(Txt(4753) + '*');
      Term := LastInput;
      WriteSystemLog(17, 30, Base.Name + ' author: ' + LastInput)
    end;
    if SearchType = 'T' then begin
      writestr(Txt(4751) + '*');
      Term := LastInput;
      WriteSystemLog(17, 30, Base.Name + ' title: ' + LastInput)
    end;
    Count := NumMsgs(Base.IndexPath);
    Index := 0;
    while (Index <= Count) and not hungupon and not xpressed and not UserBreak do begin
      Status := ReadIndex(Index, Entry, Base.IndexPath);
      if not Entry.Deleted then
        case SearchType of
          'P', 'Y': if match(Entry.LeftTo, CurrentUser.Handle)
            or match(Entry.LeftTo, CurrentUser.RealName)
            or match(Entry.Author, CurrentUser.Handle) then Found := True;
          'A': if match(Entry.Author, Term) then Found := True;
          'T': if Pos(UpString(Term), UpString(Entry.Title)) > 0 then Found := True;
          'C': if FindInText(Base.DataPath, Term, Entry.Offset, Entry.Size) then Found := True
        end;
      if Found then begin
        Found := False;
        ShowMsgHeader(Entry, Index);
        ShowMsgText(Entry, Base.DataPath, ShowKludges);
        Inc(Entry.TimesRead);
        WriteIndex(Index, Entry, Base.IndexPath);
        repeat
          Choice := menu('Message Search', 5330, 'QAPLR_KD/FE');
          if Choice > 99 then begin
            NextMenu := Choice;
            Exit
          end else
            case Choice of
              1: Exit;
              2: begin
                ShowMsgHeader(Entry, Index);
                ShowMsgText(Entry, Base.DataPath, ShowKludges)
              end;
              3: PostMsg(CurrentAreaPath);
              4: ListMessages(Base);
              5: ReplyMsg(Index, CurrentAreaPath);
              6: ;
              7: DeleteMsg(Index, Base, False);
              8: ExportMsg(Index, Base);
              9: MultiChat;
              10: begin
                Write(Txt2(4715, StrInt(Index), StrInt(Index + 20)));
                ListMsgs(Index, Index + 20, Base)
              end;
              11: EditMsg(Index, Base)
            end
        until hungupon or (Choice = 6)
      end;
      Inc(Index)
    end
  end
end;

{ Update DataPathStack and MessageMenuActive during MsgMenu. }
procedure MsgMenu(Path: EditorPath);
var
  Choice: Integer;  { Choice from menu }
  Ref: LongInt;  { Ref from FindMsg }
  Reserved: Word;  { Reserved storage }
  Scan: QscanSlots;  { Scan for MsgMenu }
begin
  UpdateTopTen(1);
  UpdateTopTen(2);
  DataPathStack := nil;
  MessageMenuActive := True;
  CurrentAreaPath := Path;
  if not exist(CurrentAreaPath) then
    if issysop(20) then begin
      if not CreateBase(CurrentConfEntry) then Exit
    end else Exit;
  if not ReadBase(CurrentBase, CurrentAreaPath) then begin
    Write(Txt1(71, CurrentBase.Name));
    Exit
  end;
  Scan.UserID := CurrentUser.UserID;
  ScanCurrentMsg := FindScanRec(Scan, QscanRecNo, CurrentBase.QscanPath);
  if ScanCurrentMsg < 0 then
    if ScanCurrentMsg = -1 then ScanCurrentMsg := NewScanRec(Scan, QscanRecNo, CurrentBase.QscanPath)
    else Exit;
  Ref := FindMsg(ScanCurrentMsg, CurrentBase);
  if Ref >= 0 then ScanCurrentMsg := Ref else ScanCurrentMsg := 0;
  ScanPrevMsg := 0;
  repeat
    setnodestatus(5);
    Choice := menu('Message Forum', 5250, 'QAPLMR_-KDN/FSE#');
    if Choice > 99 then begin
      NextMenu := Choice;
      setnodestatus(SavedNodeActivity);
      Exit
    end else
      case Choice of
        1: ;
        2: Ref := ConfSelect('');
        3: PostMsg(CurrentAreaPath);
        4: ListMessages(CurrentBase);
        5: if issysop(20) or check_ACS(CurrentUser, StatusBaud, Setup.BBSNode,
             TimeLeft, CurrentConfEntry.AdminAccess) then ModifyBase(CurrentBase);
        6: ReplyMsg(ScanPrevMsg, CurrentAreaPath);
        7: if NextMsg(ScanCurrentMsg) then begin
          ScanPrevMsg := ScanCurrentMsg;
          Inc(ScanCurrentMsg)
        end else Write(Txt2(4705, strlong(LastMsgId(CurrentBase)),
          strlong(FirstMsgId(CurrentBase))));
        8: begin
          Dec(ScanCurrentMsg, 2);
          if PrevMsg(ScanCurrentMsg) then begin
            ScanPrevMsg := ScanCurrentMsg;
            Inc(ScanCurrentMsg)
          end else ScanCurrentMsg := 0
        end;
        9: DeleteMsg(ScanPrevMsg, CurrentBase, False);
        10: ExportMsg(ScanPrevMsg, CurrentBase);
        11: Ref := ScanMsgBase(CurrentAreaPath);
        12: MultiChat;
        13: begin
          Write(Txt2(4715, StrInt(ScanCurrentMsg), StrInt(ScanCurrentMsg + 20)));
          ListMsgs(ScanCurrentMsg, ScanCurrentMsg + 20, CurrentBase)
        end;
        14: SearchMsgs(CurrentBase);
        15: EditMsg(ScanPrevMsg, CurrentBase)
      else
        if Choice < 0 then begin
          Ref := FindMsg(-Choice, CurrentBase);
          if Ref >= 0 then begin
            ScanCurrentMsg := Ref;
            if NextMsg(ScanCurrentMsg) then begin
              ScanPrevMsg := ScanCurrentMsg;
              Inc(ScanCurrentMsg)
            end
          end
        end
      end
  until (Choice = 1) or hungupon;
  MessageMenuActive := False;
  setnodestatus(SavedNodeActivity)
end;

{ Enter conference and update CurrentConferenceFile. }
procedure EnterConf(FileName: EditorPath);
var
  Choice, Status: Integer;  { Choice and status for EnterConf }
  Edited: Boolean;  { Edited from AddConfItem }
begin
  CurrentConferenceFile := FileName;
  IndexPathStack := nil;
  MessageMenuActive := False;
  Status := FirstConfItem;
  case Status of
    0: ;
    -1: begin
      Write(Txt(2417));
      Exit
    end;
    -2: begin
      Write(Txt(2417));
      if issysop(20) then begin
        if not AddConfItem(CurrentConferenceFile) then Exit
        else if FirstConfItem <> 0 then Exit
      end else Exit
    end
  end;
  SetConfFile(CurrentConferenceFile);
  setnodestatus(20);
  repeat
    Status := ConfSelect('');
    case Status of
      -4: begin
        repeat
          setnodestatus(5);
          if Status = -3 then Status := ConfSelect('');
          Choice := menu('Conference Menu', 5260, 'QCAMDS');
          if Choice > 99 then begin
            NextMenu := Choice;
            setnodestatus(SavedNodeActivity);
            Exit
          end else
            case Choice of
              1: begin
                setnodestatus(SavedNodeActivity);
                Exit
              end;
              2: if issysop(20) then Edited := AddConfItem(CurrentConferenceFile);
              3: Status := ConfSelect('');
              4: if issysop(20) then Edited := EditConference(CurrentConferenceFile);
              5: if issysop(20) then DeleteConfItem(CurrentConferenceFile);
              6: if issysop(20) then SortConference(CurrentConferenceFile)
            end
        until (Choice = 1) or hungupon;
        LastInput := '-'
      end;
      -5: begin
        setnodestatus(SavedNodeActivity);
        Exit
      end;
      -6: Choice := ScanAllConfs(CurrentConferenceFile)
    end
  until (Status = -5) or hungupon;
  setnodestatus(SavedNodeActivity);
  Write(Txt(2379))
end;

{ Update Choice and NextMenu during GlobalMenu. }
procedure GlobalMenu;
var
  Choice: Integer;  { Choice from menu }
begin
  repeat
    Choice := menu('Global Management', 5200, 'SPCVODZTQBAYIFX');
    if Choice > 99 then begin
      NextMenu := Choice;
      Exit
    end;
    case Choice of
      1: sortarea(True);
      2: ReassignPoints(True);
      3: CleanOffline(True);
      4: VerifyFiles(True);
      5: DeleteOldFiles(True);
      6: AreaDosCommand(True);
      7: addmultiplefiles(True);
      8: TouchFiles(True);
      10: BackupOffline(True);
      11: CheckDataFiles;
      12: Recompress(True);
      13: DescScan;
      14: ConvertISO;
      15: ExportDescs
    end
  until (Choice = 9) or hungupon
end;

{ Update Choice and NextMenu during FileSysop. }
procedure FileSysop;
var
  Choice: Integer;  { Choice from menu }
begin
  WriteSystemLog(15, 3, ActiveArea.Name);
  repeat
    setnodestatus(18);
    Write(Txt5(2109, drivespace(ActiveArea.XmodemDir), ActiveArea.Name, StrInt(CurArea), '', ''));
    Choice := menu('File Sponsor', 5210, 'AEDFLKRNSMUOPCW*XBIVZJQG-=+TY');
    if Choice > 99 then begin
      NextMenu := Choice;
      Exit
    end;
    case Choice of
      1: getarea;
      2: EditMyFile;
      3: removefile;
      4: DirList.Directory;
      5: CountFiles(False);
      6: killarea;
      7: EditArea(ActiveArea);
      8: ValidateFiles;
      9: sortarea(False);
      10: movefile;
      11: BackupOffline(False);
      12: reorderareas;
      13: ReassignPoints(False);
      14: sendmail('', '', '', True);
      15: addresidentfile;
      16: getarea;
      17: DownloadPath;
      18: RangeCommand;
      19: CleanOffline(False);
      20: VerifyFiles(False);
      21: ViewArchive(0);
      22: NextMenu := 2;
      23: ;
      24: GlobalMenu;
      25: StatsMenu;
      26: viewsyslog;
      27: sysopadd;
      28: FindRepeats(False);
      29: Recompress(False)
    end
  until hungupon or (Choice = 23) or (NextMenu > 0);
  setnodestatus(SavedNodeActivity)
end;

{ Update Ovl16Flag and Choice during batchmenu. }
procedure batchmenu;
var
  Choice: Integer;  { Choice from menu }
begin
  if Byte(Ovl16Flag) > 50 then Ovl16Flag := False;
  Write(Txt(1615));
  repeat
    Choice := menu('Batch Operations', 5160, 'ABCDLRU+Q');
    case Choice of
      1: getarea;
      2: BiDirectional;
      3: ClearBatch;
      4: BatchDownload;
      5: ListBatch;
      6: RemoveFromBatch;
      7: BatchUpload;
      8: AddToBatch(False)
    end
  until hungupon or (Choice = 9)
end;

{ Update NextMenu and SavedArea during FileMenu. }
procedure FileMenu;
var
  Choice: LongInt;  { Choice from menu }
  SavedArea: Integer;  { Saved area for FileMenu }
  Reserved: array[1..650] of Byte;  { Reserved storage }
begin
  NextMenu := 0;
  repeat
    if CurrentUser.UseFloatPrompt then begin
      ansigotoxy(1, CurrentUser.DisplayLen);
      Write(Txt2(2125, ActiveArea.Name, StrInt(CurArea)));
      ansiclreol
    end else Write(Txt2(2125, ActiveArea.Name, StrInt(CurArea)));
    SavedArea := CurArea;
    Choice := menu('Transfers', 5220, 'UDLFYA*SQ%NVHZWETRCB+XIOJMP/G');
    if Choice > 99 then begin
      NextMenu := Choice;
      setnodestatus(SavedNodeActivity);
      Exit
    end;
    if hungupon then Exit;
    case Integer(Choice) of
      1: BatchUpload;
      2: if Byte(Ovl16Flag) > 0 then BatchDownload else download(0);
      3: CountFiles(False);
      4: SysopFeedback;
      5: if Setup.SystemType = 1 then ShowXferStats else yourudstatus;
      6,7: getarea;
      8: begin
        FileSearch;
        setarea(SavedArea)
      end;
      9: ;
      10: if IsValidator then FileSysop;
      11: begin
        FileScanSince := GetScanDate(FileScanSince);
        newfiles;
        setarea(SavedArea)
      end;
      12: begin
        FileScanSince := GetScanDate(FileScanSince);
        BrowseFiles;
        setarea(SavedArea)
      end;
      13: printdisplayfile('FILESEC.HLP');
      14: ViewArchive(0);
      15: ListConfig;
      16: if Setup.SystemType <> 1 then EditMyFile;
      17: typefile;
      18: RemoveFromBatch;
      19: MasterList;
      20: batchmenu;
      21: AddToBatch(False);
      22: ExtractDownload;
      23: FileInfo(0);
      24: offtcs;
      25: NextMenu := 1;
      26: if (Setup.SystemType <> 1) and (Setup.SystemType <> 2) then requestfile(RegisteredSysop);
      27: CheckIntegrity(0);
      28: begin
        MultiChat;
        setnodestatus(6)
      end;
      29: upload
    end;
    if (NextMenu > 0) and ((Setup.SystemType = 0) or (Setup.SystemType = 3)) then Choice := 9
  until hungupon or (Choice = 9)
end;

{ Update CurrentFileConference and Error during XferSection. }
function XferSection(Entry: ConferenceRec; Since: LongInt): Integer;
var
  Error: Integer;  { Error from ResetFile }
begin
  XferSection := 0;
  setnodestatus(6);
  killfiles(Setup.Temp_Dir);
  ApplyUserNotices(CurrentUser);
  CurrentFileConference := Entry;
  Assign(FileAreaData, Entry.DataFile);
  Error := ResetFile(FileAreaData, SizeOf(AreaRec), 2);
  if Error = 2 then begin
    close(FileAreaData);
    Rewrite(AreaEntries(FileAreaData));
    Write(Txt(2117));
    ActiveArea.XmodemDir := Setup.Data_Dir + '\';
    if issysop(20) and not SysopScan and not makearea then begin
      CloseXfer;
      Exit
    end
  end;
  Seek(AreaEntries(FileAreaData), 0);
  Read(AreaEntries(FileAreaData), ActiveArea);
  close(FileAreaData);
  if not check_ACS(CurrentUser, StatusBaud, Setup.BBSNode, TimeLeft, ActiveArea.AccessCode) then begin
    Write(Txt(2119));
    writeprompt;
    CloseXfer;
    Exit
  end;
  CurAreaName := ActiveArea.Name;
  if (Setup.SystemType <> 1) and (Vars.PostCallRatio > GetPCR)
    and (CurrentUser.Level < Setup.PCRExempt) and not CurrentUser.Exempt[1] then begin
    Write(Txt2(2122, StrInt(GetPCR), StrInt(Vars.PostCallRatio)));
    writeprompt;
    CloseXfer;
    Exit
  end;
  udsection;
  MasterSearchFlag := False;
  if Since <> -1 then begin
    FileScanSince := Since;
    newfiles;
    CloseXfer;
    if MasterSearchFlag then XferSection := -1
  end else begin
    FileMenu;
    CloseXfer;
    if (NextMenu = 1) and (LastInput[0] > #1) then
      if CurrentUser.SkipTopTen then ChainedInput := Copy(LastInput, 2, Length(LastInput) - 1) + ';'
      else ChainedInput := Copy(LastInput, 2, Length(LastInput) - 1) + ';N' + #27;
    if NextMenu = 2 then
      if LastInput[0] > #1 then
        if CurrentUser.SkipTopTen then ChainedInput := Copy(LastInput, 2, Length(LastInput) - 1) + ';%;'
        else ChainedInput := Copy(LastInput, 2, Length(LastInput) - 1) + ';N%;'
      else ChainedInput := '';
    if NextMenu = 3 then ChainedInput := 'Q;';
    LastInput := '';
    NextMenu := 0
  end
end;

{ Update Choice and NextMenu during QwkMenu. }
procedure QwkMenu;
var
  Choice: Integer;  { Choice from menu }
begin
  repeat
    Choice := menu('QWK Offline Manager', 5340, 'UOCDGQ');
    if Choice > 99 then begin
      NextMenu := Choice;
      Exit
    end;
    case Choice of
      1,2: UploadReplies(Setup.Conf_Dir + 'main.cnf');
      3,4: DownloadQwk(Setup.Conf_Dir + 'Main.Cnf');
      5: configurenewscan;
      6: ;
    end
  until (Choice = 6) or hungupon
end;

{ Update OfferUnread and MessageOffset during emailmenu. }
procedure emailmenu;
var
  Choice: Byte;  { Choice from menu }
  OfferUnread: Boolean;  { Offer unread flag for emailmenu }
begin
  setnodestatus(21);
  OfferUnread := True;
  Write(Txt(1545));
  LoadMailList(True);
  if (UnreadCount > 0) and OfferUnread then begin
    Write(Txt(1546));
    if GetYN(True) then begin
      OfferUnread := False;
      MailRead(True)
    end
  end;
  repeat
    MessageOffset := 0;
    MessageSize := 0;
    Choice := menu('Electronic Mail', 5020, 'VSFRLQZ');
    case Choice of
      1: readmail(0);
      2: sendmail('', '', '', True);
      3: SysopFeedback;
      4: MailRead(False);
      5: begin
        FreeMailList;
        LoadMailList(True)
      end;
      7: begin
        Write(Txt(1547));
        if GetYN(False) then DelMail(OnlineName)
      end
    end
  until hungupon or (Choice = 6);
  FreeMailList;
  setnodestatus(SavedNodeActivity)
end;

{ Update Choice during MailRead. }
procedure MailRead(UnreadOnly: Boolean);
var
  Entry: MsgIndexRec;  { Working MsgIndexRec record }
  Unused: array[1..10] of Byte;
  Index: Word;  { Index for MailRead }
  Choice, UnusedByte: Byte;  { Choice and unused byte for MailRead }
  Done: Boolean;  { Signals completion of the loop }
begin
  Done := False;
  if IncomingCount < 1 then begin
    Write(Txt(1538));
    Exit
  end;
  if UnreadOnly then Index := FirstUnread else Index := 1;
  listmail(False);
  writeprompt;
  GetMailEntry(Index, Entry, False);
  readit(Index, Entry, False);
  repeat
    Choice := menu('Scan Mail', 5010, 'RFSANQL#_D');
    case Choice of
      1: copymail(Entry.Author, Entry.AuthorAddr, Entry.Title,
        Setup.Mail_Dir + 'mail.dat', Entry.Size, Entry.Offset, True);
      2: forwardmail(Index, Entry);
      3: begin
        Inc(Index);
        if Index <= IncomingCount then begin
          GetMailEntry(Index, Entry, False);
          readit(Index, Entry, False)
        end else Done := True
      end;
      4: readit(Index, Entry, False);
      5,9: begin
        Write(Txt(1540));
        if not GetYN(False) then begin
          deletemail(Index, Entry, False);
          Dec(Index)
        end;
        Inc(Index);
        if Index <= IncomingCount then begin
          GetMailEntry(Index, Entry, False);
          readit(Index, Entry, False)
        end else Done := True
      end;
      6: Done := True;
      7: listmail(False);
      10: ExportMail(Entry)
    else
      if Choice < 0 then begin
        if Abs(Choice) <= IncomingCount then begin
          Index := Abs(Choice);
          GetMailEntry(Index, Entry, False);
          readit(Index, Entry, False)
        end else Write(Txt(1561))
      end
    end;
    if Index > IncomingCount then Done := True
  until Done or hungupon
end;

{ Update Choice and NextMenu during SysopEditFile. }
procedure SysopEditFile(var Entry: Records.FileRec);
var
  Choice: Integer;  { Choice from menu }
  FileToRename: File;  { File opened using MakePath }
begin
  WriteSystemLog(16, 4, Entry.FileName);
  Write(Txt(2176));
  FileDetails(Entry, True);
  repeat
    Choice := menu('Extended Edit', 5140, 'QUFNRLVTDM');
    if Choice > 99 then begin
      NextMenu := Choice;
      Exit
    end;
    case Choice of
      1: ;
      2: begin
        writestr(Txt1(2179, Entry.SentBy) + '*');
        if LastInput[0] <> #0 then Entry.SentBy := LastInput
      end;
      3: begin
        Write(Txt(2182));
        Entry.FreeFile := GetYN(Entry.FreeFile)
      end;
      4: begin
        Write(Txt(2185));
        Entry.NewFile := GetYN(Entry.NewFile)
      end;
      5: begin
        writestr(Txt(1852) + '*');
        if match(LastInput, Entry.FileName) then Entry.FileName := LastInput
        else if LastInput[0] > #0 then
          if validfilename(LastInput) then begin
            if exist(MakePath(Entry.Path, LastInput)) then Write(Txt(1854))
            else begin
              Assign(FileToRename, MakePath(Entry.Path, Entry.FileName));
              Rename(FileToRename, MakePath(Entry.Path, LastInput));
              if IOResult = 0 then begin
                Entry.FileName := LastInput;
                Write(Txt(1856))
              end else Write(Txt(1858))
            end
          end else Write(Txt(1860))
      end;
      6: begin
        writestr(Txt1(2189, Entry.Path) + '*');
        if LastInput[0] <> #0 then Entry.Path := LastInput;
        if Entry.Path[Length(Entry.Path)] <> '\' then Entry.Path := Entry.Path + '\'
      end;
      7: begin
        writestr(Txt1(2192, StrInt(Entry.Points)) + '*');
        if LastInput[0] <> #0 then Entry.Points := longvalu(LastInput)
      end;
      8: begin
        writestr(Txt1(2195, StrInt(Entry.Downloaded)) + '*');
        if LastInput[0] <> #0 then Entry.Downloaded := valu(LastInput)
      end;
      9: begin
        Write(Txt(2198));
        if GetYN(True) then Entry.WhenRated := now
      end;
      10: begin
        writestr(Txt(2196) + '*');
        if LastInput[0] <> #0 then begin
          if LastInput[Length(LastInput)] <> '\' then LastInput := LastInput + '\';
          if copyfile(Entry.Path + Entry.FileName, LastInput + Entry.FileName, True, True) then
            Entry.Path := LastInput
          else Write(Txt(2197))
        end
      end
    else
      FileDetails(Entry, True)
    end
  until (Choice = 1) or hungupon;
  Write(Txt(2199))
end;

{ Check ownership or validator access before editing the upload entry. }
procedure EditMyFile;
var
  Entry: Records.FileRec;  { Working Records.FileRec record }
  Number, Choice: Integer;  { Number and choice for EditMyFile }
  FullPath: String[80];  { Full path from MakePath }
  Unused: Byte;
  Sponsor: Boolean;  { Sponsor flag for EditMyFile }

  { Confirm deletion, log the full path and remove the selected file. }
  procedure DeleteUserFile(Number: Integer; Entry: Records.FileRec);
  {$I MCDELETE.INC}

begin
  Number := getfilenum(1634);
  if Number = 0 then Exit;
  Reset(FileEntries(UploadData));
  Seek(FileEntries(UploadData), Number - 1);
  Read(FileEntries(UploadData), Entry);
  close(UploadData);
  FullPath := MakePath(Entry.Path, Entry.FileName);
  Sponsor := IsValidator;
  if (Entry.SentBy <> CurrentUser.Handle) and not Sponsor then begin
    Write(Txt(1864));
    Exit
  end;
  WriteSystemLog(15, 13, Entry.FileName);
  repeat
    Write(Txt(2175));
    FileDetails(Entry, Sponsor);
    Choice := menu('User File Editor', 5150, 'QKDVFEPSX');
    if Choice > 99 then begin
      NextMenu := Choice;
      Exit
    end;
    case Choice of
      2: begin
        DeleteUserFile(Number, Entry);
        Exit
      end;
      3: begin
        if ActiveArea.ImportDiz and ActiveArea.AskAboutDiz or issysop(6) then begin
          if not GetDiz(Entry, 0) then GetDescription(Entry, True)
        end else GetDescription(Entry, True);
        WriteSystemLog(15, 12, Entry.FileName)
      end;
      4: if Setup.UserDLcost then SetFileCost(Entry);
      6: ExtDescDummy(Entry);
      7: GetPrivateFor(Entry);
      8: if not Setup.Files_Password then Write(Txt($74A))
         else GetFilePassword(Entry);
      9: if Sponsor then SysopEditFile(Entry)
    end
  until hungupon or (Choice = 1);
  getfsize(Entry);
  Reset(FileEntries(UploadData));
  Seek(FileEntries(UploadData), Number - 1);
  Write(FileEntries(UploadData), Entry);
  close(UploadData)
end;

{ Count files and update Quit. }
procedure CountFiles(AllAreas: Boolean);
var
  Position: LongInt;  { Position for CountFiles }
  Unused, Count, First, Last, Previous, Back: Integer;  { Reserved storage }
  Continuous: Boolean;  { Continuous flag for CountFiles }
  Reserved: array[1..269] of Byte;  { Reserved storage }
  Quit: Boolean;  { Quit flag for CountFiles }

  { List commands and update Choice. }
  procedure ListCommands;
  var
    Choice: Integer;  { Choice from menu }
    Done: Boolean;  { Signals completion of the loop }
  begin
    repeat
      Done := False;
      Choice := menu('File Listing', 5190, 'QNAD+IZE!TXKB_#');
      if Choice < 0 then begin
        First := -Choice - 1;
        if First < 0 then First := 0;
        if First > Count then First := Count - 1;
        Exit
      end;
      if Choice > 99 then begin
        NextMenu := Choice;
        Exit
      end;
      case Choice of
        1: Quit := True;
        2: Continuous := True;
        3: begin
          First := Previous;
          Done := True
        end;
        4: download(0);
        5: AddToBatch(False);
        6: FileInfo(0);
        7: ViewArchive(0);
        8: if IsValidator then EditMyFile;
        9: if IsValidator then ValidateFiles;
        10: typefile;
        11: ExtractDownload;
        12: if IsValidator then removefile;
        13: begin
          First := Back;
          Done := True
        end;
        14: Done := True
      end
    until hungupon or (Choice = 1) or (Choice = 2) or Done
  end;

begin
  if EmptyArea then Exit;
  Quit := False;
  Continuous := False;
  Count := numuds;
  if Count = 1 then Write(Txt1(1916, '1'))
  else Write(Txt1(1918, StrInt(Count)));
  parserange(Count, First, Last);
  if First = 0 then Exit;
  Position := 0;
  Back := 0;
  Dec(First);
  repeat
    Back := Previous;
    Previous := First;
    listfiles(First + 1, Last, Position, Continuous);
    First := Position;
    if (Position < Last) and not Continuous then ListCommands
  until (Position >= Last) or (Position > Count) or hungupon or Quit or UserBreak
end;

{ Update Selected and Continuous during BrowseFiles. }
procedure BrowseFiles;
var
  Error: Integer;  { Error from ResetFile }
  Slot, Selected, Unused1, Unused2, Lines: Word;  { Slot, selected, unused1, unused2 and lines for BrowseFiles }
  Count: Integer;  { Count from FileSize }
  Block, BytesRead: Word;  { Block and bytes read for BrowseFiles }
  PreviousRow: Byte;  { Previous row for BrowseFiles }
  Entry: Records.FileRec;  { Working Records.FileRec record }
  Quit, Continuous: Boolean;  { Quit and continuous flag for BrowseFiles }
  FileStamp: LongInt;  { File stamp for BrowseFiles }
  F: File;  { File opened using ActiveArea.DataName }
  Entries: array[1..20] of Records.FileRec;  { Data read from F }

  { Update LastInput and Choice for BrowseFiles. }
  procedure NewscanCommands;
  var
    Choice: Integer;  { Choice from menu }
    Done: Boolean;  { Signals completion of the loop }
    Unused: array[1..2] of Byte;
  begin
    repeat
      Done := False;
      LastInput := '_';
      Choice := menu('File Newscan', 5180, 'QSAD+IZE!TX_NK');
      if Choice > 99 then begin
        NextMenu := Choice;
        Exit
      end;
      case Choice of
        1: MasterSearchFlag := True;
        2: Quit := True;
        3: if Block * 20 >= Selected then begin
          Slot := 0;
          Entry := Entries[Slot + 1]
        end else begin
          Slot := Selected - Block * 20;
          if Slot < 0 then Slot := 0;
          Entry := Entries[Slot + 1]
        end;
        4: download(0);
        5: AddToBatch(False);
        6: FileInfo(0);
        7: ViewArchive(0);
        8: if IsValidator then EditMyFile;
        9: if IsValidator then ValidateFiles;
        10: typefile;
        11: ExtractDownload;
        12: Done := True;
        13: Continuous := True;
        14: if IsValidator then removefile
      end
    until hungupon or (Choice in [1..3, 12, 13]) or Done;
    Selected := Slot
  end;

begin
  Selected := 1;
  Continuous := False;
  Quit := False;
  if not exist(ActiveArea.DataName + '.dir') then Exit;
  Reset(FileEntries(UploadData));
  GetFTime(UploadData, FileStamp);
  Count := FileSize(FileEntries(UploadData));
  close(UploadData);
  if FileScanSince > FileStamp then Exit;
  Lines := 0;
  Block := 0;
  Unused2 := 0;
  Assign(F, ActiveArea.DataName + '.dir');
  repeat
    close(F);
    Error := ResetFile(F, 1, 2)
  until (Byte(Error) in [0,2]) or hungupon;
  repeat
    BlockRead(F, Entries, SizeOf(Entries), BytesRead);
    Slot := 0;
    if BytesRead > 0 then
      repeat
        Entry := Entries[Slot + 1];
        if (Entry.WhenRated > FileScanSince) or (Entry.When > FileScanSince) then begin
          if Lines = 0 then begin
            ListHeader;
            Lines := WhereY
          end;
          if (Entry.DescLength + Lines >= CurrentUser.DisplayLen - 3)
            and (WhereY <> PreviousRow) and not Continuous then begin
            DashLine;
            NewscanCommands;
            if MasterSearchFlag or Quit then begin
              close(F);
              Exit
            end else begin
              Selected := Block * 20 + Slot;
              ListHeader;
              Lines := WhereY;
              PreviousRow := WhereY;
              Lines := listfile(Selected + 1, Entry) + Lines
            end
          end else Lines := listfile(Slot + 1 + Block * 20, Entry) + Lines;
          if UserBreak or xpressed or hungupon then begin
            close(F);
            BottomLine;
            Exit
          end
        end;
        Inc(Slot)
      until (Slot * SizeOf(Records.FileRec) >= BytesRead) or (Slot = 20);
    Inc(Block)
  until (BytesRead = 0) or hungupon;
  close(F);
  if Lines > 0 then begin
    DashLine;
    NewscanCommands
  end
end;

{ Update MasterSearchFlag and Error during newfiles. }
procedure newfiles;
var
  Index, Error: Integer;  { Index and error for newfiles }
  Area: AreaRec;  { Working AreaRec record }
begin
  MasterSearchFlag := False;
  for Index := 1 to NumAreas do begin
    Error := ResetFile(FileAreaData, SizeOf(AreaRec), 2);
    if Error <> 0 then begin
      close(FileAreaData);
      LogError('Error %I reading area', '', '');
      Exit
    end;
    Seek(AreaEntries(FileAreaData), Index - 1);
    Read(AreaEntries(FileAreaData), Area);
    close(FileAreaData);
    if check_ACS(CurrentUser, StatusBaud, Setup.BBSNode, TimeLeft, Area.AccessCode) then begin
      if NewscanAborted then Exit;
      setarea(Index);
      Write(Txt2(2128, StrInt(Index), ActiveArea.Name));
      if NewscanAborted then Exit;
      if MasterSearchFlag then Exit;
      BrowseFiles;
      if MasterSearchFlag then Exit
    end
  end;
  Write(Txt(1914))
end;

{ Leave the caller state unchanged in this empty hook. }
procedure ValidateFiles;
var
  Area, Number, UserNumber: Integer;  { Area, number and user number for ValidateFiles }
  Unused: Byte;
  Entry: Records.FileRec;  { Working Records.FileRec record }
  Uploader: UserRec;  { Working UserRec record }
  NoFiles, StopScan: Boolean;  { No files and stop scan flag for ValidateFiles }

  { Delete scan file and update NoFiles. }
  procedure DeleteScanFile(Number: Integer; Entry: Records.FileRec);
  {$I MCDELETE.INC}

  { Validate file and update Credit. }
  procedure ValidateFile(Award: Integer);
  var
    Credit: Integer;  { Credit from valu }
  begin
    Credit := Award;
    Entry.Points := Award;
    Entry.PtsGiven := Award * Setup.UploadFactor;
    Entry.NewFile := False;
    Entry.WhenRated := now;
    Award := Award * Setup.UploadFactor;
    if Award > -2 then begin
      UserNumber := FindUserNumber(Entry.SentBy);
      if UserNumber = 0 then Write(Txt1(1876, Entry.SentBy))
      else begin
        Credit := Award;
        NotifyUser(#8 + Entry.FileName, Entry.SentBy);
        NotifyUser(#1 + strlong(Entry.FileSize), Entry.SentBy);
        if Setup.UseFPS then begin
          writestr(Txt2(1878, Entry.SentBy, StrInt(Award)) + '*');
          if LastInput[0] = #0 then Credit := Award
          else Credit := valu(LastInput);
          Write(Txt2(1880, Entry.SentBy, StrInt(Credit)));
          Entry.PtsGiven := Credit;
          NotifyUser(#3 + StrInt(Entry.PtsGiven), Entry.SentBy)
        end;
        if UserNumber = Vars.UNum then WriteURec;
        Reset(UFile);
        Seek(UFile, UserNumber - 1);
        Read(UFile, Uploader);
        Uploader.ValPoints := Uploader.ValPoints + Credit;
        Seek(UFile, UserNumber - 1);
        Write(UFile, Uploader);
        close(UFile);
        if UserNumber = Vars.UNum then ReadURec
      end
    end;
    Reset(FileEntries(UploadData));
    Seek(FileEntries(UploadData), Number - 1);
    Write(FileEntries(UploadData), Entry);
    close(UploadData)
  end;

  { Scan area and update Number. }
  procedure ScanArea;
  var
    Choice, Step: Integer;  { Choice and step for ScanArea }
    NextFile: Boolean;  { Next file flag for ScanArea }
  begin
    Number := 1;
    Step := 0;
    while Number + Step <= numuds do begin
      Number := Number + Step;
      Step := 1;
      Reset(FileEntries(UploadData));
      Seek(FileEntries(UploadData), Number - 1);
      Read(FileEntries(UploadData), Entry);
      close(UploadData);
      if Entry.NewFile then begin
        NoFiles := False;
        NextFile := False;
        repeat
          FileDetails(Entry, True);
          Choice := menu('Sysop FileScan', 5170, 'EMSVZ0QK#');
          LastInput := ' ' + StrInt(Number);
          if Choice < 0 then begin
            ValidateFile(-Choice);
            NextFile := True
          end else
            case Choice of
              1: begin
                EditMyFile;
                Reset(FileEntries(UploadData));
                Seek(FileEntries(UploadData), Number - 1);
                Read(FileEntries(UploadData), Entry);
                close(UploadData)
              end;
              2: begin
                movefile;
                Step := 0
              end;
              3: NextFile := True;
              4: begin
                if Setup.UseFPS and (Setup.PointVal > 0) then begin
                  writestr(Txt1(1700,
                    strlong(Entry.FileSize div 1024 div Setup.PointVal * 1024)) + '*');
                  if LastInput[0] = #0 then LastInput := strlong(Entry.FileSize div 1024 div Setup.PointVal)
                end else LastInput := '0';
                ValidateFile(valu(LastInput));
                NextFile := True
              end;
              5: ViewArchive(Number);
              6: begin
                ValidateFile(0);
                NextFile := True
              end;
              7: begin
                StopScan := True;
                Exit
              end;
              8: begin
                DeleteScanFile(Number, Entry);
                if Number > 0 then Dec(Number);
                NextFile := True
              end
            end
        until NextFile or (Step = 0)
      end
    end
  end;

begin
  NoFiles := True;
  WriteSystemLog(16, 1, '');
  if IsValidator then begin
    Write(Txt(1882));
    if GetYN(True) then begin
      StopScan := False;
      for Area := 1 to NumAreas do begin
        setarea(Area);
        ScanArea;
        if StopScan then Exit
      end
    end else ScanArea
  end else ScanArea;
  if NoFiles then Write(Txt(1884))
end;

begin
end.
