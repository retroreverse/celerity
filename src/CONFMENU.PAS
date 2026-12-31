{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit CONFMENU;

{Conference and area menus: builds the newscan list from MAIN.CNF,
 XFER.CNF, GFILE.CNF and PRIVATE.CNF, and runs the conference menu where
 the user sets each message base or transfer section's newscan mode.}

interface

uses Dos, Records, Vars, MSGREAD, MSGBASE, CALLOG, SUBS1, ACS, GENSUBS, MAINCORE, LANGTEXT, TERMIO;

type
  ConferencePath = String[79];
  ConferenceMenuLink = ^ConferenceMenuNode;
  ConferenceMenuNode = packed record
    Name: String[30];  { +0x00 Name in ConferenceMenuNode }
    MenuIndex: Word;  { +0x1F Menu index in ConferenceMenuNode }
    AreaPath: ConferencePath;  { +0x21 Area path in ConferenceMenuNode }
    UserAreaPosition: LongInt;  { User area position in ConferenceMenuNode }
    LastReadPosition: LongInt;  { Last read position in ConferenceMenuNode }
    TrackingMode: Byte;  { Tracking mode in ConferenceMenuNode }
    Accessible: Boolean;  { Accessible flag in ConferenceMenuNode }
    Next: ConferenceMenuLink;  { Next in ConferenceMenuNode }
  end;

var
  ConferenceMenuCursor, ConferenceMenu: ConferenceMenuLink;  { Conference menu cursor and conference menu }

procedure LoadConfMenu(Path: ConferencePath; var Count: Integer; var Tail: ConferenceMenuLink);
procedure FreeConfMenu;
procedure UpdateNewscan;
function MsgScanFlag(Path: ConferencePath): Char;
function XferScanFlag(Path: ConferencePath): Char;
function GfileScanFlag(Path: ConferencePath): Char;
procedure SetMsgScan(Path: ConferencePath; Mode: Integer);
procedure SetXferScan(Path: ConferencePath; Mode: Integer);
procedure SetGfileScan(Path: ConferencePath; Mode: Integer);
function GlobalNewscan(Path: ConferencePath): Integer;
procedure EditNewscan(Path: ConferencePath);
procedure ConfigQwkScan;

implementation

{ Load conference menu and update Total. }
procedure LoadConfMenu(Path: ConferencePath; var Count: Integer; var Tail: ConferenceMenuLink);
var
  Saved: ConferenceRec;  { Working ConferenceRec record }
  Item: ConferenceRec;  { Working ConferenceRec record }
  Total: Integer;  { Total from NumConfItems }
  I: Integer;
  Status: Integer;  { Status from ReadConfItem }
  Unused: Integer;
  Done: Boolean;  { Signals completion of the loop }
  Scan: QscanSlots;  { Scan for LoadConfMenu }
  Base: MsgBaseRec;  { Working MsgBaseRec record }
  Entry: ConferenceRec;  { Working ConferenceRec record }
  Node: ConferenceMenuLink;  { Node for LoadConfMenu }
  Position: LongInt;  { Position from FindScanRec }
begin
  Done:=False;
  Saved:=Entry;
  Total:=NumConfItems(Path);
  I:=0;
  while (I<Total) and not Done and not hungupon do begin
    Status:=ReadConfItem(Item,I,Path);
    if Item.Password<>'' then begin
      writestr(Txt1(2400,Item.Name)+'*');
      if upstring(LastInput)<>upstring(Item.Password) then Write(Txt(2402))
      else Write(Txt(2401))
    end else LastInput:=Item.Password;
    if upstring(LastInput)=upstring(Item.Password) then
      if (Item.DataType=1) and
         check_ACS(CurrentUser,Integer(StatusBaud),Setup.BBSNode,TimeLeft,Item.ReadAccess) then begin
          Entry:=Item;
          CurrentAreaPath:=Entry.DataFile;
          New(Node);
          if ReadBase(Base,CurrentAreaPath) then begin
            Inc(Count);
            Scan.UserID:=CurrentUser.UserID;
            Position:=FindScanRec(Scan,QscanRecNo,Base.QscanPath);
            if Position>=0 then begin
              Node^.Name:=Base.QwkName;
              Node^.MenuIndex:=Base.QwkConfNum;
              Node^.AreaPath:=CurrentAreaPath;
              Node^.UserAreaPosition:=Position;
              Node^.LastReadPosition:=0;
              Node^.TrackingMode:=Scan.ScanMe[CurrentUser.Dummy2];
              Node^.Accessible:=check_ACS(CurrentUser,Integer(StatusBaud),Setup.BBSNode,TimeLeft,Entry.PostAccess);
              Node^.Next:=nil;
              if Tail=nil then ConferenceMenu:=Node
              else Tail^.Next:=Node;
              Tail:=Node
            end else begin
              Node^.Name:=Base.QwkName;
              Node^.MenuIndex:=Base.QwkConfNum;
              Node^.AreaPath:=CurrentAreaPath;
              Node^.UserAreaPosition:=0;
              Node^.LastReadPosition:=0;
              Node^.TrackingMode:=0;
              Node^.Accessible:=check_ACS(CurrentUser,Integer(StatusBaud),Setup.BBSNode,TimeLeft,Entry.PostAccess);
              Node^.Next:=nil;
              if Tail=nil then ConferenceMenu:=Node
              else Tail^.Next:=Node;
              Tail:=Node
            end
          end else Dispose(Node)
      end else if (Item.DataType=3) and
         check_ACS(CurrentUser,Integer(StatusBaud),Setup.BBSNode,TimeLeft,Item.ReadAccess) then
        LoadConfMenu(Item.DataFile,Count,Tail);
    Inc(I)
  end;
  Entry:=Saved
end;

{ Update newscan and update ConferenceMenuCursor. }
procedure UpdateNewscan;
var
  Scan: QscanSlots;  { Scan for UpdateNewscan }
  Position: LongInt;  { Position from FindScanRec }
begin
  Write(Txt(3472));
  if GetYN(True) then begin
    ConferenceMenuCursor:=ConferenceMenu;
    while ConferenceMenuCursor<>nil do begin
      if ConferenceMenuCursor^.TrackingMode<>0 then
        if ReadBase(CurrentBase,ConferenceMenuCursor^.AreaPath) then begin
          Scan.UserID:=CurrentUser.UserID;
          Position:=FindScanRec(Scan,QscanRecNo,CurrentBase.QscanPath);
          if Position>=0 then
            SetLastRead(Position,ConferenceMenuCursor^.LastReadPosition,QscanRecNo,CurrentBase.QscanPath)
        end;
      ConferenceMenuCursor:=ConferenceMenuCursor^.Next
    end
  end
end;

{ Free conference menu and update Node. }
procedure FreeConfMenu;
var Node, Next: ConferenceMenuLink;  { Node and next for FreeConfMenu }
begin
  Node:=ConferenceMenu;
  while Node<>nil do begin
    Next:=Node^.Next;
    Dispose(Node);
    Node:=Next
  end
end;

{ Update CurrentAreaPath and Scan.UserID during MsgScanFlag. }
function MsgScanFlag(Path: ConferencePath): Char;
var
  Scan: QscanSlots;  { Scan for MsgScanFlag }
  Position: LongInt;  { Position from FindScanRec }
  Base: MsgBaseRec;  { Working MsgBaseRec record }
begin
  MsgScanFlag:='?';
  FillChar(Scan,SizeOf(Scan),0);
  CurrentAreaPath:=Path;
  if ReadBase(Base,CurrentAreaPath) then begin
    Scan.UserID:=CurrentUser.UserID;
    Position:=FindScanRec(Scan,QscanRecNo,Base.QscanPath);
    case Integer(Position) of
      -2: Exit;
      -1: Exit;
    else
      case Scan.ScanMe[CurrentUser.Dummy2] of
        0: MsgScanFlag:=' ';
        1: MsgScanFlag:='*';
        2: MsgScanFlag:='A';
        3: MsgScanFlag:='P';
      end
    end
  end
end;

{ Update CurrentAreaPath and Scan.UserID during XferScanFlag. }
function XferScanFlag(Path: ConferencePath): Char;
var
  Scan: QscanSlots;  { Scan for XferScanFlag }
  Position: LongInt;  { Position from FindScanRec }
  Dir, Name, Ext: String;  { Directory, name and extension for XferScanFlag }
begin
  XferScanFlag:='?';
  FSplit(Path,Dir,Name,Ext);
  FillChar(Scan,SizeOf(Scan),0);
  CurrentAreaPath:=Path;
  Scan.UserID:=CurrentUser.UserID;
  Position:=FindScanRec(Scan,QscanRecNo,Dir+Name+'.QSX');
  case Integer(Position) of
    -2: Exit;
    -1: Exit;
  else
    case Scan.ScanMe[CurrentUser.Dummy2] of
      0: XferScanFlag:=' ';
      1: XferScanFlag:='*';
      2: XferScanFlag:='A';
      3: XferScanFlag:='P';
    end
  end
end;

{ Update CurrentAreaPath and Scan.UserID during GfileScanFlag. }
function GfileScanFlag(Path: ConferencePath): Char;
var
  Scan: QscanSlots;  { Scan for GfileScanFlag }
  Position: LongInt;  { Position from FindScanRec }
  Dir, Name, Ext: String;  { Directory, name and extension for GfileScanFlag }
begin
  GfileScanFlag:='?';
  FSplit(Path,Dir,Name,Ext);
  FillChar(Scan,SizeOf(Scan),0);
  CurrentAreaPath:=Path;
  Scan.UserID:=CurrentUser.UserID;
  Position:=FindScanRec(Scan,QscanRecNo,Dir+Name+'.QSC');
  case Integer(Position) of
    -2: Exit;
    -1: Exit;
  else
    case Scan.ScanMe[CurrentUser.Dummy2] of
      0: GfileScanFlag:=' ';
      1: GfileScanFlag:='*';
      2: GfileScanFlag:='A';
      3: GfileScanFlag:='P';
    end
  end
end;

{ Set message scan and update CurrentAreaPath. }
procedure SetMsgScan(Path: ConferencePath; Mode: Integer);
var
  Scan: QscanSlots;  { Scan for SetMsgScan }
  Position: LongInt;  { Position from FindScanRec }
begin
  FillChar(Scan,SizeOf(Scan),0);
  CurrentAreaPath:=Path;
  if ReadBase(CurrentBase,CurrentAreaPath) then begin
    Scan.UserID:=CurrentUser.UserID;
    Position:=FindScanRec(Scan,QscanRecNo,CurrentBase.QscanPath);
    if Mode=-1 then Inc(Scan.ScanMe[CurrentUser.Dummy2])
    else Scan.ScanMe[CurrentUser.Dummy2]:=Mode;
    if Scan.ScanMe[CurrentUser.Dummy2]>3 then Scan.ScanMe[CurrentUser.Dummy2]:=0;
    WriteScanRec(Scan,QscanRecNo,CurrentBase.QscanPath)
  end
end;

{ Set transfer scan and update CurrentAreaPath. }
procedure SetXferScan(Path: ConferencePath; Mode: Integer);
var
  Scan: QscanSlots;  { Scan for SetXferScan }
  Position: LongInt;  { Position from FindScanRec }
  Dir, Name, Ext: String;  { Directory, name and extension for SetXferScan }
begin
  FSplit(Path,Dir,Name,Ext);
  FillChar(Scan,SizeOf(Scan),0);
  CurrentAreaPath:=Path;
  Scan.UserID:=CurrentUser.UserID;
  Position:=FindScanRec(Scan,QscanRecNo,Dir+Name+'.QSX');
  if Mode=-1 then Inc(Scan.ScanMe[CurrentUser.Dummy2])
  else Scan.ScanMe[CurrentUser.Dummy2]:=Mode;
  if Scan.ScanMe[CurrentUser.Dummy2]>2 then Scan.ScanMe[CurrentUser.Dummy2]:=0;
  WriteScanRec(Scan,QscanRecNo,Dir+Name+'.QSX')
end;

{ Set gfile scan and update CurrentAreaPath. }
procedure SetGfileScan(Path: ConferencePath; Mode: Integer);
var
  Scan: QscanSlots;  { Scan for SetGfileScan }
  Position: LongInt;  { Position from FindScanRec }
  Dir, Name, Ext: String;  { Directory, name and extension for SetGfileScan }
begin
  FSplit(Path,Dir,Name,Ext);
  FillChar(Scan,SizeOf(Scan),0);
  CurrentAreaPath:=Path;
  Scan.UserID:=CurrentUser.UserID;
  Position:=FindScanRec(Scan,QscanRecNo,Dir+Name+'.QSC');
  if Mode=-1 then Scan.ScanMe[CurrentUser.Dummy2]:=not Scan.ScanMe[CurrentUser.Dummy2]
  else Scan.ScanMe[CurrentUser.Dummy2]:=Mode;
  if Scan.ScanMe[CurrentUser.Dummy2]>3 then Scan.ScanMe[CurrentUser.Dummy2]:=0;
  WriteScanRec(Scan,QscanRecNo,Dir+Name+'.QSC')
end;

{ Update PageSize and CurrentAreaPath during GlobalNewscan. }
function GlobalNewscan(Path: ConferencePath): Integer;
var
  PageSize: Integer;  { Page size for GlobalNewscan }
  I: Integer;
  Top: Integer;  { Top for GlobalNewscan }
  Choice: Integer;  { Choice from valu }
  Unused: Integer;
  Scan: QscanSlots;  { Scan for GlobalNewscan }
  Visited: Boolean;  { Visited flag for GlobalNewscan }
  Changed: Boolean;  { Tracks pending edits }
  Position: LongInt;  { Position from FindScanRec }
  NewPosition: LongInt;  { New position from NewScanRec }
  Dir, Name, Ext: String;  { Directory, name and extension for GlobalNewscan }
  Saved: ConferenceRec;  { Working ConferenceRec record }
  Item: ConferenceRec;  { Working ConferenceRec record }
  Count: Integer;  { Count from NumConfItems }
  Status: Integer;  { Status for GlobalNewscan }
  Unused2: Integer;  { Reserved storage }
  Dash: Integer;  { Dash for GlobalNewscan }
  First: Integer;  { First from valu }
  Last: Integer;  { Last from valu }

  { Show item and update Status. }
  procedure ShowItem(Index: Integer);
  var Status: Integer;  { Status from ReadConfItem }
  begin
    Status:=ReadConfItem(Item,Index,Path);
    ansigotoxy(1,Index mod (PageSize+1)+5);
    if check_ACS(CurrentUser,Integer(StatusBaud),Setup.BBSNode,TimeLeft,Item.ReadAccess) then
      if Item.DataType>0 then begin
        Write(Txt2(1579,StrInt(Index+1),Item.Name));
        case Item.DataType of
          1: Write(Txt2(1580,'Msg','Message Base'));
          2: Write(Txt2(1580,'Xfer','Transfer Section'));
          3: Write(Txt2(1580,'Conf','Conference'));
        end;
        case Item.DataType of
          1: Write(Txt1(1581,MsgScanFlag(Item.DataFile)));
          2: Write(Txt1(1581,XferScanFlag(Item.DataFile)));
          3: Write(Txt1(1581,GfileScanFlag(Item.DataFile)));
        end;
        if Item.Password<>'' then Write(Txt(1582));
        Write(Txt(1583))
      end
  end;

  { Show page and update LastItem. }
  procedure ShowPage(Start: Integer);
  var I, LastItem, Stop: Integer;  { I, last item and stop for ShowPage }
  begin
    Write(Txt(1577));
    LastItem:=NumConfItems(Path)-1;
    if Start<0 then Start:=0;
    Stop:=Start+PageSize;
    if Stop>LastItem then Stop:=LastItem;
    for I:=Start to Stop do ShowItem(I);
    Write(Txt(1584))
  end;

  { Select item and update Status. }
  procedure SelectItem(Index, Mode: Integer);
  var Status: Integer;  { Status from ReadConfItem }
  begin
    Status:=ReadConfItem(Item,Index,Path);
    if Item.Password<>'' then writestr(Txt(1586)+'*')
    else LastInput:=Item.Password;
    if check_ACS(CurrentUser,Integer(StatusBaud),Setup.BBSNode,TimeLeft,Item.ReadAccess) then
      if upstring(LastInput)=upstring(Item.Password) then begin
        if Item.DataType=1 then SetMsgScan(Item.DataFile,Mode)
        else if Item.DataType=2 then SetXferScan(Item.DataFile,Mode)
        else if Item.DataType=3 then begin
          CurrentConfEntry:=Item;
          if Mode=-1 then begin
            Status:=GlobalNewscan(CurrentConfEntry.DataFile);
            if Status<>0 then Changed:=True;
            ShowPage(Top)
          end else SetGfileScan(Item.DataFile,Mode)
        end;
        if (Index>=Top) and (Top+PageSize>=Index) then ShowItem(Index)
        else begin
          Top:=Index-Index mod (PageSize+1);
          ShowPage(Top)
        end
      end
  end;

begin
  PageSize:=CurrentUser.DisplayLen-11;
  FSplit(Path,Dir,Name,Ext);
  FillChar(Scan,SizeOf(Scan),0);
  CurrentAreaPath:=Path;
  Scan.UserID:=CurrentUser.UserID;
  Position:=FindScanRec(Scan,QscanRecNo,Dir+Name+'.QSC');
  case Integer(Position) of
    -2: begin
          GlobalNewscan:=0;
          Exit
        end;
    -1: begin
          NewPosition:=NewScanRec(Scan,QscanRecNo,Dir+Name+'.QSC');
          Visited:=True
        end;
  else
    if Scan.ScanMe[CurrentUser.Dummy2]=0 then Visited:=False
    else Visited:=True
  end;
  Scan.ScanMe[CurrentUser.Dummy2]:=1;
  WriteScanRec(Scan,QscanRecNo,Dir+Name+'.QSC');
  GlobalNewscan:=0;
  Changed:=False;
  Saved:=CurrentConfEntry;
  Count:=NumConfItems(Path);
  Status:=0;
  Top:=0;
  ShowPage(Top);
  repeat
    writestr(Txt(1585)+'*');
    LastInput:=upstring(LastInput);
    if (valu(LastInput)>0) and (valu(LastInput)<=Count) then begin
      Choice:=valu(LastInput)-1;
      SelectItem(Choice,-1)
    end else if LastInput='+' then begin
      if Top+PageSize+1<=Count then Top:=Top+PageSize+1;
      ShowPage(Top)
    end else if LastInput='-' then begin
      Top:=Top-PageSize-1;
      if Top<0 then Top:=0;
      ShowPage(Top)
    end else if LastInput='S' then begin
      Write(Txt(1587));
      if GetYN(True) then
        for I:=0 to Count-1 do SelectItem(I,1)
    end else if LastInput='C' then begin
      Write(Txt(1588));
      if GetYN(True) then
        for I:=0 to Count-1 do SelectItem(I,0)
    end else if LastInput='A' then begin
      Write(Txt(1589));
      if GetYN(True) then
        for I:=0 to Count-1 do SelectItem(I,2)
    end else if LastInput='P' then begin
      Write(Txt(1590));
      if GetYN(True) then
        for I:=0 to Count-1 do SelectItem(I,3)
    end else if (Length(LastInput)>1) and (LastInput[1] in ['A','C','P','S']) then begin
      Dash:=Pos('-',LastInput);
      if Dash>0 then begin
        First:=valu(Copy(LastInput,2,Dash-2));
        Last:=valu(Copy(LastInput,Dash+1,255));
        if Last<First then Last:=First
      end else begin
        First:=valu(Copy(LastInput,2,80));
        Last:=First
      end;
      if First<1 then First:=1;
      if Last>Count then Last:=Count;
      case LastInput[1] of
        'C': for I:=First-1 to Last-1 do SelectItem(I,0);
        'S': for I:=First-1 to Last-1 do SelectItem(I,1);
        'A': for I:=First-1 to Last-1 do SelectItem(I,2);
        'P': for I:=First-1 to Last-1 do SelectItem(I,3);
      end
    end else if LastInput='?' then ShowPage(Top)
  until hungupon or (LastInput[1]='Q');
  LastInput:='?';
  CurrentConfEntry:=Saved
end;

{ Edit newscan using WriteSystemLog. }
procedure EditNewscan(Path: ConferencePath);
var Result, Unused: Integer;  { Result and unused for EditNewscan }
begin
  WriteSystemLog(17,29,'');
  Result:=GlobalNewscan(Path)
end;

{ Update ConferenceMenu and ConferenceMenuCursor during ConfigQwkScan. }
procedure ConfigQwkScan;
var
  Scan: QscanSlots;  { Scan for ConfigQwkScan }
  Position: LongInt;  { Position from FindScanRec }
  Count: Integer;  { Count for ConfigQwkScan }
begin
  Write(Txt(3472));
  if GetYN(True) then begin
    ConferenceMenu:=nil;
    ConferenceMenuCursor:=ConferenceMenu;
    Count:=0;
    LoadConfMenu(Setup.Conf_Dir+'main.cnf',Count,ConferenceMenuCursor);
    LoadConfMenu(Setup.Conf_Dir+'xfer.cnf',Count,ConferenceMenuCursor);
    LoadConfMenu(Setup.Conf_Dir+'gfile.cnf',Count,ConferenceMenuCursor);
    LoadConfMenu(Setup.Conf_Dir+'private.cnf',Count,ConferenceMenuCursor);
    ConferenceMenuCursor:=ConferenceMenu;
    while ConferenceMenuCursor<>nil do begin
      if ConferenceMenuCursor^.TrackingMode<>0 then
        if ReadBase(CurrentBase,ConferenceMenuCursor^.AreaPath) then begin
          Scan.UserID:=CurrentUser.UserID;
          Position:=FindScanRec(Scan,QscanRecNo,CurrentBase.QscanPath);
          if Position=-1 then Position:=NewScanRec(Scan,QscanRecNo,CurrentBase.QscanPath);
          if Position>=0 then
            SetLastRead(Position,LastMsgId(CurrentBase),QscanRecNo,CurrentBase.QscanPath)
        end;
      ConferenceMenuCursor:=ConferenceMenuCursor^.Next
    end;
    FreeConfMenu
  end
end;

begin
end.
