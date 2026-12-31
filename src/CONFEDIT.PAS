{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit CONFEDIT;
{Conference items and message-base configuration.}

interface

uses Records;

type
  TConferencePath = String[79];
  TConferenceCode = String[15];

function EditBase(var Base: MsgBaseRec): Boolean;
function NextQwkConf: Integer;
function CreateBase(Entry: ConferenceRec): Boolean;
function ListConference(Path: TConferencePath; UseDisplay: Boolean): Integer;
function EditConfItem(var Entry: ConferenceRec): Boolean;
function AddConfItem(Path: TConferencePath): Boolean;
function FirstConfItem: Integer;
function JoinConference(Code: TConferenceCode): Integer;
procedure ModifyBase(var Base: MsgBaseRec);
function EditConference(Path: TConferencePath): Boolean;
procedure DeleteConfItem(Path: TConferencePath);
procedure SortConference(Path: String);
procedure SetConfFile(Path: String);
procedure confeditdummy;

implementation

uses Dos, Vars, MsgBase, XferUtil, Subs1, GenSubs, MainCore, LangText, ACS, TermIO, CalLog;

var
  ConferenceFileName: String[12] absolute CurrentConferenceName;  { Conference file name in CONFEDIT }

{ Edit base and update Draft. }
function EditBase(var Base: MsgBaseRec): Boolean;
var
  Draft: MsgBaseRec;  { Working MsgBaseRec record }
  Done: Boolean;  { Signals completion of the loop }
  Choice: Char;  { Selected option }
  Reserved: array[1..768] of Byte;  { Reserved storage }

  { Show base row using ansigotoxy. }
  procedure ShowBaseRow(Item: Byte);
  begin
    ansigotoxy(1,Item+6);
    ansiclreol;
    Write(#22'['#20+Chr(Item+64)+#22'] '#18);
    case Item of
      1: Write('Name...........'#19+Draft.Name);
      2: Write('QWK Name.......'#19+Draft.QwkName);
      3: Write('Data Path......'#19+Draft.DataPath);
      4: Write('QWK Conf #.....'#19,Draft.QwkConfNum);
      5: begin
        Write('Networks.......'#19);
        case Draft.NetType of
          0: Write('[Local] ');
          1: Write('[CelNet] ');
          2: Write('[Fido] ');
          3: Write('[MercNet] ');
          4: Write('[QWKNet] ')
        end;
        Write(Draft.AreaName);
        Write(' @ ',Draft.NetAddress)
      end;
      6: Write('Options........'#19);
      7: Write('Base News Path.'#19,Draft.BaseNews);
      8: Write('Origin Line....'#19,Draft.OriginLine)
    end;
    WriteLn
  end;

  { Show base and update Item. }
  procedure ShowBase;
  var Item: Byte;
  begin
    ansicls;
    WriteLn('Edit Item');
    for Item:=1 to 8 do ShowBaseRow(Item);
    WriteLn(#22'['#20'S'#22'] '#18'Quit and Save');
    WriteLn(#22'['#20'Q'#22'] '#18'Quit and Abort')
  end;

  { Edit net type and update Draft.NetType. }
  procedure EditNetType;
  begin
    ansicls;
    writestr('Base Network Type: (0-local, 1-Celnet, 2-Fido) ['+
      StrInt(Draft.NetType)+']:*');
    if LastInput<>'' then Draft.NetType:=valu(LastInput);
    case Draft.NetType of
      0: begin
        Draft.NetAddress:='';
        Draft.AreaName:='';
        Draft.NetIdent:=''
      end;
      1: begin
        writestr('Network Address (format: 010112) ['+Draft.NetAddress+']:*');
        if LastInput<>'' then Draft.NetAddress:=LastInput;
        InputLimit:=8;
        writestr('CelerityNet ID (ex:SNETNEWS) ['+Draft.AreaName+']:*');
        if LastInput<>'' then Draft.AreaName:=UpString(LastInput);
        writestr('Network Identifier (ex:CelerityNet) ['+Draft.NetIdent+']:*');
        if LastInput<>'' then Draft.NetIdent:=LastInput
      end;
      2: begin
        writestr('Network Address (format: ZONE:NET/NODE) ['+Draft.NetAddress+']:*');
        if LastInput<>'' then Draft.NetAddress:=LastInput;
        writestr('Network Echo Name (ex:BREIP-SYSOPS) ['+Draft.AreaName+']:*');
        if LastInput<>'' then Draft.AreaName:=LastInput;
        writestr('Network Identifier (ex:CelerityNet) ['+Draft.NetIdent+']:*');
        if LastInput<>'' then Draft.NetIdent:=LastInput
      end
    end;
    ShowBase
  end;

  { Edit base options and update Draft.BoardMsgLimit. }
  procedure EditBaseOptions;
  begin
    Write(Txt(2430));
    writestr(Txt1(2431,StrInt(Draft.BoardMsgLimit))+'*');
    if LastInput<>'' then Draft.BoardMsgLimit:=valu(LastInput);
    Write(Txt(2432));
    Draft.AllowAnony:=GetYN(Draft.AllowAnony);
    Write(Txt(2433));
    Draft.AllowUpload:=GetYN(Draft.AllowUpload);
    Write(Txt(2434));
    Draft.AllowDnload:=GetYN(Draft.AllowDnload);
    Write(Txt(2435));
    Draft.AllowFileAttach:=GetYN(Draft.AllowFileAttach);
    Write(Txt(2436));
    Draft.AllowAnsi:=GetYN(Draft.AllowAnsi);
    Write(Txt(2437));
    Draft.AllowNaplps:=GetYN(Draft.AllowNaplps);
    Write(Txt(2438));
    Draft.AllowPrivateMsg:=GetYN(Draft.AllowPrivateMsg);
    Write(Txt(2442));
    Draft.RealNames:=GetYN(Draft.RealNames);
    Write(Txt(2443));
    Draft.TimeStopped:=GetYN(Draft.TimeStopped);
    if Setup.UseFPS then begin
      writestr(Txt1(2444,StrInt(Draft.FileCredit))+'*');
      if LastInput<>'' then Draft.FileCredit:=valu(LastInput)
    end;
    if Draft.AllowFileAttach then begin
      writestr(Txt1(2439,Draft.AttachedPath)+'*');
      if LastInput<>'' then Draft.AttachedPath:=LastInput;
      if not direxist(Draft.AttachedPath) then begin
        Write(Txt1(2440,Draft.AttachedPath));
        if GetYN(True) then
          if not makedir(Draft.AttachedPath) then Write(Txt($989))
      end
    end;
    ShowBase
  end;

  { Edit base row and update Draft.Name. }
  procedure EditBaseRow(Item: Byte);
  var Directory, Name, Extension: String;  { Directory, name and extension for EditBaseRow }
  begin
    ansigotoxy(20,Item+6);
    ansiclreol;
    case Item of
      1,3,7,8: begin
        case Item of
          3,4: InputLimit:=127
        else InputLimit:=60
        end;
        writestr('*');
        if LastInput<>'' then
          case Item of
            1: Draft.Name:=LastInput;
            3: begin
              if LastInput[2]<>':' then LastInput:=Setup.Conf_Dir+LastInput;
              FSplit(LastInput,Directory,Name,Extension);
              Draft.IndexPath:=Directory+Name+'.IDX';
              Draft.DataPath:=Directory+Name+'.DAT';
              Draft.QscanPath:=Directory+Name+'.QSN'
            end;
            7: Draft.BaseNews:=LastInput;
            8: Draft.OriginLine:=LastInput
          end
      end;
      2: begin
        InputLimit:=15;
        writestr('*');
        if LastInput<>'' then
          case Item of
            2: Draft.QwkName:=LastInput
          end
      end;
      4: begin
        InputLimit:=4;
        writestr('*');
        if LastInput<>'' then Draft.QwkConfNum:=valu(LastInput)
      end;
      5: EditNetType;
      6: EditBaseOptions
    end;
    case Item of
      1: WriteSystemLog(17,2,Draft.Name);
      2: WriteSystemLog(17,3,Draft.QwkName);
      3: WriteSystemLog(17,4,Draft.DataPath);
      4: WriteSystemLog(17,5,StrInt(Draft.QwkConfNum));
      5: WriteSystemLog(17,6,'');
      6: WriteSystemLog(17,7,'')
    end
  end;

begin
  Draft:=Base;
  ShowBase;
  Done:=False;
  WriteSystemLog(17,1,Draft.Name);
  repeat
    ansigotoxy(1,20);
    writestr(#16'Edit Base:@');
    Choice:=UpCase(LastInput[1]);
    if Choice in ['A'..'I'] then begin
      EditBaseRow(Ord(Choice)-64);
      ShowBaseRow(Ord(Choice)-64)
    end;
    case Choice of
      'A': begin
        if Draft.DataPath='' then Draft.DataPath:=abbreviate(Draft.Name,8)+'.DAT';
        if Draft.IndexPath='' then Draft.IndexPath:=abbreviate(Draft.Name,8)+'.IDX';
        if Draft.QscanPath='' then Draft.QscanPath:=abbreviate(Draft.Name,8)+'.QSN';
        ShowBaseRow(3);
        ShowBaseRow(4)
      end;
      'C','D': begin
        ShowBaseRow(4);
        ShowBaseRow(5)
      end;
      'S': begin
        Done:=True;
        Base:=Draft;
        EditBase:=True
      end;
      'Q': begin
        Write('Abandon this item? ');
        if GetYN(False) then begin
          Done:=True;
          EditBase:=False
        end
      end
    end
  until hungupon or Done
end;

{ Compute Highest+1 for the caller. }
function NextQwkConf: Integer;
var
  Bases: File of MsgBaseRec;  { File opened using Setup.Conf_Dir }
  Search: SearchRec;  { Working SearchRec record }
  Base: MsgBaseRec;  { Data read from Bases }
  Highest, Status, SearchStatus: Integer;  { Highest, status and search status for NextQwkConf }
begin
  Highest:=0;
  FindFirst(Setup.Conf_Dir+'*.BSE',AnyFile,Search);
  SearchStatus:=0;
  while SearchStatus=0 do begin
    Assign(Bases,Setup.Conf_Dir+Search.Name);
    Status:=ResetFile(File(Bases),SizeOf(MsgBaseRec),2);
    if Status=0 then begin
      Read(Bases,Base);
      if Base.QwkConfNum>Highest then Highest:=Base.QwkConfNum
    end;
    close(Bases);
    FindNext(Search);
    SearchStatus:=DosError
  end;
  NextQwkConf:=Highest+1
end;

{ Create base and update Draft.Name. }
function CreateBase(Entry: ConferenceRec): Boolean;
var
  ReservedBase, Draft: MsgBaseRec;  { Reserved storage }
  ReservedFile: array[1..262] of Byte;  { Reserved storage }
  Saved: Boolean;  { Saved flag for CreateBase }
  Directory, Name, Extension: String;  { Directory, name and extension for CreateBase }
begin
  Write(Txt(2406));
  if GetYN(True) then begin
    FillChar(Draft,SizeOf(Draft),0);
    FSplit(Entry.DataFile,Directory,Name,Extension);
    WriteSystemLog(17,8,'');
    Draft.Name:=Entry.Name;
    Draft.QwkName:=Entry.Name;
    Draft.AttachedPath:='';
    Draft.DataPath:=Directory+Name+'.DAT';
    Draft.IndexPath:='';
    Draft.QscanPath:='';
    Draft.OriginLine:=Setup.OriginLine;
    Draft.BoardMsgLimit:=100;
    Draft.CurrentMsgCount:=0;
    Draft.NetType:=0;
    Draft.NetAddress:='';
    Draft.AreaName:='';
    Draft.BaseNews:='';
    Draft.Compression:=0;
    Draft.PostSizeLimit:=0;
    Draft.FileCredit:=0;
    Draft.RealNames:=False;
    Draft.AllowAnsi:=True;
    Draft.AllowNaplps:=True;
    Draft.AllowAnony:=False;
    Draft.AllowFileAttach:=False;
    Draft.AllowPrivateMsg:=False;
    Draft.AllowUpload:=True;
    Draft.AllowDnload:=True;
    Draft.RequireValidate:=False;
    Draft.TimeStopped:=False;
    Draft.Option1:=False;
    Draft.Option2:=False;
    Draft.Option3:=False;
    Draft.Option4:=False;
    Draft.Option5:=False;
    Draft.CurMsgRefID:=0;
    Draft.QwkConfNum:=NextQwkConf;
    Saved:=False;
    while not Saved and EditBase(Draft) do begin
      if hungupon then Saved:=True;
      if WriteBase(Draft,CurrentAreaPath) then Saved:=True
      else Write(Txt1(2407,Draft.DataPath))
    end;
    if Saved then CreateBase:=True
    else CreateBase:=False
  end
end;

{ Update Edited and Base during ModifyBase. }
procedure ModifyBase(var Base: MsgBaseRec);
var
  Saved, UnusedBase: MsgBaseRec;  { Working MsgBaseRec record }
  Bases: File of MsgBaseRec;  { File opened using CurrentAreaPath }
  Unused: array[1..8] of Byte;
  Edited: Boolean;  { Edited flag for ModifyBase }
begin
  Write(Txt1(2408,Base.Name));
  if GetYN(True) then begin
    Saved:=Base;
    Edited:=False;
    while not Edited and EditBase(Base) do begin
      Assign(Bases,CurrentAreaPath);
      Rewrite(Bases);
      Write(Bases,Base);
      close(Bases);
      Edited:=True
    end;
    if not Edited then Base:=Saved
  end
end;

{ Edit conference item and update Draft. }
function EditConfItem(var Entry: ConferenceRec): Boolean;
var
  Draft: ConferenceRec;  { Working ConferenceRec record }
  TypeNames: array[1..9] of String[20];  { Type names table for EditConfItem }
  SelectedType: Byte;  { Index into TypeExtensions }
  TypeExtensions: array[1..9] of String[3];  { Type extensions table for EditConfItem }
  Done: Boolean;  { Signals completion of the loop }
  Choice: Char;  { Selected option }
  Directory, Name, Extension: String;  { Directory, name and extension for EditConfItem }

  { Show conference row using ansigotoxy. }
  procedure ShowConferenceRow(Item: Byte);
  begin
    ansigotoxy(1,Item+6);
    ansiclreol;
    Write(#22'['#20+Chr(Item+64)+#22'] '#18);
    case Item of
      1: Write('Name...........'#19+Draft.Name);
      2: Write('Access Code....'#19+Draft.AccessCode);
      3: Write('Read Access....'#19+Draft.ReadAccess);
      4: Write('Post Access....'#19+Draft.PostAccess);
      5: Write('Admin Access...'#19+Draft.AdminAccess);
      6: Write('Password.......'#19+Draft.Password);
      7: Write('Menu File......'#19+Draft.ConfMenu);
      8: Write('Data Type......'#19+TypeNames[SelectedType]);
      9: Write('Data Path......'#19+Draft.DataFile)
    end;
    WriteLn
  end;

  { Edit conference row and update Draft.Name. }
  procedure EditConferenceRow(Item: Byte);
  begin
    if Item<=9 then begin
      ansigotoxy(20,Item+6);
      ansiclreol;
      case Item of
        1: begin
          InputLimit:=40;
          writestr('*');
          if LastInput<>'' then begin
            Draft.Name:=LastInput;
            WriteSystemLog(17,10,LastInput)
          end
        end;
        2: begin
          InputLimit:=15;
          writestr('*');
          if LastInput<>'' then begin
            Draft.AccessCode:=rempipe(LastInput);
            WriteSystemLog(17,11,LastInput)
          end
        end;
        3: begin
          InputLimit:=60;
          writestr('*');
          if LastInput<>'' then begin
            Draft.ReadAccess:=LastInput;
            WriteSystemLog(17,12,LastInput)
          end
        end;
        4: begin
          InputLimit:=60;
          writestr('*');
          if LastInput<>'' then begin
            Draft.PostAccess:=LastInput;
            WriteSystemLog(17,13,LastInput)
          end
        end;
        5: begin
          InputLimit:=60;
          writestr('*');
          if LastInput<>'' then begin
            Draft.AdminAccess:=LastInput;
            WriteSystemLog(17,14,LastInput)
          end
        end;
        6: begin
          InputLimit:=10;
          writestr('*');
          if LastInput<>'' then begin
            Draft.Password:=LastInput;
            WriteSystemLog(17,15,LastInput)
          end else begin
            ansigotoxy(20,Item+6);
            Write('Erase Password? ');
            if GetYN(False) then begin
              Draft.Password:='';
              WriteSystemLog(17,15,'')
            end
          end
        end;
        7: begin
          InputLimit:=60;
          writestr('*');
          if LastInput<>'' then begin
            if LastInput[2]<>':' then Draft.ConfMenu:=Setup.Display_Dir+LastInput
            else Draft.ConfMenu:=LastInput;
            WriteSystemLog(17,16,Draft.ConfMenu)
          end
        end;
        8: begin
          Inc(SelectedType);
          if SelectedType>9 then SelectedType:=1;
          WriteSystemLog(17,17,StrInt(SelectedType))
        end;
        9: begin
          InputLimit:=80;
          writestr('*');
          if LastInput<>'' then begin
            if LastInput[2]<>':' then LastInput:=Setup.Conf_Dir+LastInput;
            Draft.DataFile:=LastInput;
            WriteSystemLog(17,18,LastInput)
          end
        end
      end
    end
  end;

  { Show conference and update Item. }
  procedure ShowConference;
  var Item: Byte;
  begin
    ansicls;
    WriteLn('Edit Conf. Item');
    for Item:=1 to 9 do ShowConferenceRow(Item);
    WriteLn(#22'['#20'S'#22'] '#18'Quit and Save');
    WriteLn(#22'['#20'Q'#22'] '#18'Quit and Abort')
  end;

begin
  TypeNames[1]:='Message Base';
  TypeNames[2]:='Transfer Area';
  TypeNames[3]:='Conference Menu';
  TypeNames[4]:='Doors Hallway';
  TypeNames[5]:='Bulletin Section';
  TypeNames[6]:='Art Gallery';
  TypeNames[7]:='BBS List';
  TypeNames[8]:='Voting Booth';
  TypeNames[9]:='[Unused]';
  TypeExtensions[1]:='BSE';
  TypeExtensions[2]:='XFR';
  TypeExtensions[3]:='CNF';
  TypeExtensions[4]:='DOR';
  TypeExtensions[5]:='BUL';
  TypeExtensions[6]:='ART';
  TypeExtensions[7]:='LST';
  TypeExtensions[8]:='VOT';
  TypeExtensions[9]:='UNU';
  Draft:=Entry;
  if Draft.DataType=0 then SelectedType:=1
  else SelectedType:=Draft.DataType;
  ShowConference;
  Done:=False;
  WriteSystemLog(17,9,Draft.Name);
  repeat
    ansigotoxy(1,23);
    writestr(Txt(2425)+'*');
    Choice:=UpCase(LastInput[1]);
    if Choice in ['A'..'I'] then begin
      EditConferenceRow(Ord(Choice)-64);
      ShowConferenceRow(Ord(Choice)-64)
    end;
    case Choice of
      'A': begin
        if Draft.DataFile='' then
          Draft.DataFile:=abbreviate(Draft.Name,8)+'.'+TypeExtensions[SelectedType];
        ShowConferenceRow(9)
      end;
      'H': begin
        Draft.DataFile:='';
        if Draft.Name<>'' then
          Draft.DataFile:=abbreviate(Draft.Name,8)+'.'+TypeExtensions[SelectedType];
        ShowConferenceRow(9)
      end;
      'I': begin
        FSplit(Draft.DataFile,Directory,Name,Extension);
        Draft.DataFile:=Name+'.'+TypeExtensions[SelectedType];
        ShowConferenceRow(9)
      end;
      'S': begin
        ansigotoxy(1,22);
        Write('Save this item? ');
        if GetYN(True) then begin
          Draft.DataType:=SelectedType;
          if Draft.DataFile[2]<>':' then Draft.DataFile:=Setup.Conf_Dir+Draft.DataFile;
          Entry:=Draft;
          Done:=True;
          EditConfItem:=True
        end;
        ansigotoxy(1,22);
        ansiclreol
      end;
      'Q': begin
        ansigotoxy(1,22);
        Write('Abandon this item? ');
        if GetYN(False) then begin
          Done:=True;
          EditConfItem:=False
        end;
        ansigotoxy(1,22);
        ansiclreol
      end
    end
  until hungupon or Done
end;

{ Add conference item and update Draft.AdminAccess. }
function AddConfItem(Path: TConferencePath): Boolean;
var
  ReservedFile: File;  { Binary file handle for AddConfItem }
  Existing, Draft: ConferenceRec;  { Working ConferenceRec record }
  Status, Index, Count: Integer;  { Status, index and count for AddConfItem }
  Saved, Duplicate: Boolean;  { Saved and duplicate flag for AddConfItem }
  Reserved: array[1..142] of Byte;  { Reserved storage }
  Vacant: Byte;  { Vacant for AddConfItem }
begin
  Write(Txt(2409));
  if GetYN(True) then begin
    FillChar(Draft,SizeOf(Draft),0);
    FillChar(Reserved,SizeOf(Reserved),0);
    Draft.AdminAccess:='SL='+StrInt(Setup.SysopLevel);
    Saved:=False;
    WriteSystemLog(17,19,'');
    Count:=NumConfItems(Path);
    Vacant:=0;
    Draft.AccessCode:=StrInt(Count+1);
    while not Saved and EditConfItem(Draft) and not hungupon do begin
      if not exist(Path) then begin
        Status:=WriteConfItem(Draft,-1,Path);
        Saved:=True
      end else begin
        Duplicate:=False;
        Index:=0;
        while not Duplicate and (Index<Count) and not hungupon do begin
          Status:=ReadConfItem(Existing,Index,Path);
          if Existing.DataType=0 then begin
            if Vacant=0 then Vacant:=Index;
            Inc(Index)
          end else
            if (Existing.AccessCode<>Draft.AccessCode) and
               (Existing.Name<>Draft.Name) and (Existing.DataFile<>Draft.DataFile) then Inc(Index)
            else Duplicate:=True
        end;
        if not Duplicate then begin
          if Vacant=0 then Draft.Index:=Count
          else Draft.Index:=Vacant;
          Status:=WriteConfItem(Draft,Draft.Index,Path);
          CurrentConfEntry:=Draft;
          Saved:=True
        end else Write(Txt(2410))
      end
    end;
    if Saved then AddConfItem:=True
    else AddConfItem:=False
  end
end;

{ Edit conference and update Status. }
function EditConference(Path: TConferencePath): Boolean;
var
  Existing, Draft: ConferenceRec;  { Working ConferenceRec record }
  Selected, Unused, Status, Index, Count: Integer;  { Selected, unused, status, index and count for EditConference }
  Saved, Found, Duplicate: Boolean;  { Saved, found and duplicate flag for EditConference }
  Reserved: array[1..143] of Byte;  { Reserved storage }
begin
  if not issysop(20) then Exit;
  Status:=ListConference(Path,False);
  Count:=NumConfItems(Path);
  if Count<1 then begin
    Write(Txt1(2411,'modify'));
    Exit
  end;
  writestr(Txt(2413)+'*');
  if LastInput='' then Exit;
  Index:=0;
  Found:=False;
  LastInput:=UpString(LastInput);
  while (Index<Count) and not Found and not hungupon do begin
    Status:=ReadConfItem(Draft,Index,Path);
    if (LastInput=UpString(Draft.AccessCode)) and (Draft.DataType>0) then Found:=True
    else Inc(Index)
  end;
  Selected:=Index;
  Saved:=False;
  if Found then
    while not Saved and EditConfItem(Draft) and not hungupon do begin
      Duplicate:=False;
      Index:=0;
      while not Duplicate and (Index<Count) and not hungupon do begin
        if Index<>Selected then begin
          Status:=ReadConfItem(Existing,Index,Path);
          if (Existing.DataType>0) and
             ((Existing.AccessCode=Draft.AccessCode) or (Existing.Name=Draft.Name) or
              (Existing.DataFile=Draft.DataFile)) then Duplicate:=True
        end;
        Inc(Index)
      end;
      if not Duplicate then begin
        Draft.Index:=Count;
        Status:=WriteConfItem(Draft,Selected,Path);
        CurrentConfEntry:=Draft;
        Saved:=True
      end else Write(Txt(2410))
    end;
  if Saved then EditConference:=True
  else EditConference:=False
end;

{ List conference and update Status. }
function ListConference(Path: TConferencePath; UseDisplay: Boolean): Integer;
var
  ReservedFile: File;  { Binary file handle for ListConference }
  Entry: ConferenceRec;  { Working ConferenceRec record }
  Count, Index: Integer;  { Count and index for ListConference }
  Status: Byte;  { Status for ListConference }
  Directory, Name, Extension: String;  { Directory, name and extension for ListConference }
begin
  FSplit(Path,Directory,Name,Extension);
  if UseDisplay and exist(Directory+Name+'.CAL') then
    showfile(Directory+Name+'.CAL')
  else begin
    Write(Txt(2380));
    Count:=NumConfItems(Path);
    if Count<1 then ListConference:=-1
    else begin
      for Index:=0 to Count-1 do begin
        Status:=Byte(ReadConfItem(Entry,Index,Path));
        if check_ACS(CurrentUser,Integer(StatusBaud),Setup.BBSNode,TimeLeft,Entry.ReadAccess) then
          if Entry.DataType>0 then begin
            Write(Txt2(2381,Entry.AccessCode,Entry.Name));
            case Entry.DataType of
              1: Write(Txt(2382));
              2: Write(Txt(2383));
              3: Write(Txt(2384));
              4: Write(Txt(2385));
              5: Write(Txt(2386));
              6: Write(Txt(2387));
              7: Write(Txt(2388));
              8: Write(Txt(2389));
              9: Write(Txt(2390))
            end
          end
      end;
      Write(Txt(2391));
      ListConference:=0
    end;
    if not PathStackEmpty(True) then Write(Txt($958));
    Write(Txt(2393));
    if issysop(20) then Write(Txt(2394));
    Write(Txt(2395))
  end
end;

{ Update Status and CurrentConfEntry during FirstConfItem. }
function FirstConfItem: Integer;
var
  Entries: File of ConferenceRec;  { File opened using CurrentConferenceFile }
  Entry: ConferenceRec;  { Data read from Entries }
  Found: Boolean;  { Indicates a matching entry }
  Status: Byte;  { Status for FirstConfItem }
  Count, Index: LongInt;  { Count and index for FirstConfItem }
begin
  Assign(Entries,CurrentConferenceFile);
  Status:=Byte(ResetFile(File(Entries),SizeOf(ConferenceRec),2));
  if Status<>0 then begin
    if Status=5 then begin
      FirstConfItem:=-1;
      Write(Txt(604))
    end else FirstConfItem:=-2
  end else begin
    Index:=0;
    Found:=False;
    Count:=FileSize(Entries);
    while not Found and (Index<Count) and not hungupon do begin
      Seek(Entries,Index);
      Read(Entries,Entry);
      if check_ACS(CurrentUser,Integer(StatusBaud),Setup.BBSNode,TimeLeft,Entry.ReadAccess) then begin
        CurrentConfEntry:=Entry;
        FirstConfItem:=0;
        Found:=True
      end else Inc(Index)
    end;
    if not Found then FirstConfItem:=-1
  end;
  close(Entries)
end;

{ Delete conference item and update Status. }
procedure DeleteConfItem(Path: TConferencePath);
var
  DataType, Count, Index, Status, Unused: Integer;  { Data type, count, index, status and unused for DeleteConfItem }
  Found: Boolean;  { Indicates a matching entry }
  Draft: ConferenceRec;  { Working ConferenceRec record }
  Reserved: array[1..270] of Byte;  { Reserved storage }
  Directory, Name, Extension: String;  { Directory, name and extension for DeleteConfItem }
begin
  if not issysop(20) then Exit;
  Status:=ListConference(Path,False);
  Count:=NumConfItems(Path);
  if Count<1 then begin
    Write(Txt1(2411,'delete'));
    Exit
  end;
  writestr(Txt(2412)+'*');
  if LastInput='' then Exit;
  Index:=0;
  Found:=False;
  LastInput:=UpString(LastInput);
  while (Index<Count) and not Found and not hungupon do begin
    Status:=ReadConfItem(Draft,Index,Path);
    if LastInput=UpString(Draft.AccessCode) then Found:=True
    else Inc(Index)
  end;
  if Found then begin
    Write(Txt1(2414,Draft.Name));
    if GetYN(False) then begin
      DataType:=Draft.DataType;
      Draft.DataType:=0;
      Draft.Name:='';
      Status:=WriteConfItem(Draft,Index,Path);
      Write(Txt(2415));
      if GetYN(True) then begin
        killfile(Draft.DataFile);
        FSplit(Draft.DataFile,Directory,Name,Extension);
        case DataType of
          1: begin
            killfile(Directory+Name+'.QSN');
            killfile(Directory+Name+'.IDX');
            killfile(Directory+Name+'.DAT')
          end;
          2: killfile(Directory+Name+'.QSX');
          3: killfile(Directory+Name+'.QSC')
        end
      end;
      FillChar(Draft,SizeOf(Draft),0);
      Status:=WriteConfItem(Draft,Index,Path)
    end
  end else Write(Txt(2416))
end;

{ Update Code and Status during JoinConference. }
function JoinConference(Code: TConferenceCode): Integer;
var
  Entries: File of ConferenceRec;  { File opened using CurrentConferenceFile }
  Saved, First, Entry: ConferenceRec;  { Working ConferenceRec record }
  Index, Count, Status: Integer;  { Index, count and status for JoinConference }
  Found: Boolean;  { Indicates a matching entry }
begin
  Found:=False;
  Saved:=CurrentConfEntry;
  Code:=UpString(Code);
  Assign(Entries,CurrentConferenceFile);
  Status:=ResetFile(File(Entries),SizeOf(ConferenceRec),2);
  Index:=0;
  Count:=FileSize(Entries);
  close(Entries);
  if Status<>0 then Write(Txt(2417))
  else begin
    if not PathStackEmpty(True) and (UpString(Code)='Q') then begin
      CurrentConferenceFile:=PopPath(True);
      if ReadConfItem(CurrentConfEntry,0,CurrentConferenceFile)=0 then JoinConference:=3
      else begin
        CurrentConfEntry:=Saved;
        JoinConference:=-1
      end;
      Exit
    end;
    while not Found and (Index<Count) and not hungupon do begin
      Status:=ReadConfItem(Entry,Index,CurrentConferenceFile);
      if (UpString(Entry.AccessCode)=Code) and
         check_ACS(CurrentUser,Integer(StatusBaud),Setup.BBSNode,TimeLeft,Entry.ReadAccess) then begin
        if Entry.Password<>'' then begin
          writestr(Txt1(2400,Entry.Name)+'*');
          if UpString(LastInput)=UpString(Entry.Password) then Write(Txt(2401))
          else begin
            Write(Txt(2402));
            JoinConference:=-1;
            CurrentConfEntry:=Saved;
            Exit
          end
        end;
        Found:=True;
        CurrentConfEntry:=Entry;
        if exist(CurrentConfEntry.ConfMenu) then showfile(CurrentConfEntry.ConfMenu);
        CurrentConferenceItem:=CurrentConfEntry.Name;
        WriteSystemLog(17,20,Entry.Name);
        case Entry.DataType of
          1: JoinConference:=1;
          2: JoinConference:=2;
          3: begin
            PushPath(CurrentConferenceFile,True);
            if ReadConfItem(First,0,CurrentConfEntry.DataFile)<>0 then begin
              if issysop(20) then begin
                if AddConfItem(CurrentConfEntry.DataFile) then begin
                  CurrentConferenceFile:=CurrentConfEntry.DataFile;
                  JoinConference:=3
                end
              end else begin
                CurrentConfEntry:=Saved;
                JoinConference:=-1
              end
            end else begin
              CurrentConferenceFile:=CurrentConfEntry.DataFile;
              JoinConference:=3
            end
          end;
          4: JoinConference:=4;
          5: JoinConference:=5;
          6: JoinConference:=6;
          7: JoinConference:=7;
          8: JoinConference:=8;
          9: begin
            WriteLn('Section Not Yet Supported!');
            JoinConference:=-1;
            CurrentConfEntry:=Saved
          end
        end
      end;
      Inc(Index)
    end
  end;
  if not Found then begin
    JoinConference:=-1;
    CurrentConfEntry:=Saved
  end
end;

{ Sort conference and update Status. }
procedure SortConference(Path: String);
var
  Entries: File of ConferenceRec;  { File opened using Path }
  First, Second: ConferenceRec;  { Working ConferenceRec record }
  Count, Index, LeftIndex, RightIndex, Gap, Status: Integer;  { Count through status for SortConference }
  LeftCode, RightCode: TConferenceCode;  { Left code and right code for SortConference }
  Reserved: array[1..34] of Byte;  { Reserved storage }

  { Build a code suitable for sorting. }
  function SortableCode(Code: String): String;
  var
    Tail: String;  { Tail for SortableCode }
    Index, Width: Byte;  { Index and width for SortableCode }
  begin
    Index:=Length(Code);
    repeat
      if (Code[Index] in ['0'..'9']) and
         ((Index=1) or not (Code[Index-1] in ['0'..'9'])) then begin
        Tail:=Copy(Code,Index,Length(Code)-(Index-1));
        Code:=Copy(Code,1,Index-1);
        for Width:=Length(Code+Tail) to 15 do Code:=Code+'0';
        Code:=Code+Tail
      end;
      Dec(Index)
    until Index=0;
    SortableCode:=Code
  end;

  { Read sort entries. }
  procedure ReadSortEntries(LeftIndex, RightIndex: Integer; var Left, Right: ConferenceRec);
  begin
    Seek(Entries,LeftIndex-1);
    Read(Entries,Left);
    Seek(Entries,RightIndex-1);
    Read(Entries,Right)
  end;

  { Write sort entries. }
  procedure WriteSortEntries(LeftIndex, RightIndex: Integer; Left, Right: ConferenceRec);
  begin
    Seek(Entries,LeftIndex-1);
    Write(Entries,Left);
    Seek(Entries,RightIndex-1);
    Write(Entries,Right)
  end;

begin
  Assign(Entries,Path);
  repeat
    close(Entries);
    Status:=ResetFile(File(Entries),SizeOf(ConferenceRec),18)
  until (Byte(Status) in [0,2]) or hungupon;
  Count:=FileSize(Entries);
  Gap:=Count div 2;
  Write(Txt(2424));
  WriteSystemLog(17,24,Path);
  while Gap>0 do begin
    for Index:=Gap+1 to Count do begin
      LeftIndex:=Index-Gap;
      while LeftIndex>0 do begin
        RightIndex:=LeftIndex+Gap;
        Write('.');
        ReadSortEntries(LeftIndex,RightIndex,First,Second);
        LeftCode:=UpString(First.AccessCode);
        RightCode:=UpString(Second.AccessCode);
        if SortableCode(LeftCode)<SortableCode(RightCode) then LeftIndex:=0
        else WriteSortEntries(LeftIndex,RightIndex,Second,First);
        LeftIndex:=LeftIndex-Gap
      end
    end;
    Gap:=Gap div 2
  end;
  Index:=0;
  LeftIndex:=0;
  while Index<FileSize(Entries) do begin
    Seek(Entries,Index);
    Read(Entries,First);
    if First.DataType=0 then begin
      for LeftIndex:=Index+1 to FileSize(Entries) do begin
        Seek(Entries,LeftIndex);
        Read(Entries,Second);
        Seek(Entries,LeftIndex-1);
        Write(Entries,Second)
      end;
      Seek(Entries,FileSize(Entries)-1);
      Truncate(Entries)
    end else Inc(Index)
  end;
  close(Entries);
  WriteLn(#13)
end;

{ Set conference file and update ConferenceFileName. }
procedure SetConfFile(Path: String);
var Directory, Name, Extension: String;  { Directory, name and extension for SetConfFile }
begin
  FSplit(Path,Directory,Name,Extension);
  ConferenceFileName:=Name+Extension
end;

{ Provide a placeholder entry point for CONFEDIT. }
procedure confeditdummy;
var Index: Integer;  { Index for confeditdummy }
begin
  Index:=0
end;

begin
end.
