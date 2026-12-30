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
    Name: String[30];
    MenuIndex: Word;
    AreaPath: ConferencePath;
    UserAreaPosition: LongInt;
    LastReadPosition: LongInt;
    TrackingMode: Byte;
    Accessible: Boolean;
    Next: ConferenceMenuLink;
  end;

var
  ConferenceMenuCursor, ConferenceMenu: ConferenceMenuLink;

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

procedure LoadConfMenu(Path: ConferencePath; var Count: Integer; var Tail: ConferenceMenuLink);
var
  Saved: ConferenceRec;
  Item: ConferenceRec;
  Total: Integer;
  I: Integer;
  Status: Integer;
  Unused: Integer;
  Done: Boolean;
  Scan: QscanSlots;
  Base: MsgBaseRec;
  Entry: ConferenceRec;
  Node: ConferenceMenuLink;
  Position: LongInt;
begin
  Done:=False;
  Saved:=Entry;
  Total:=NumConfItems(Path);
  I:=0;
  while (I<Total) and not Done and not hungupon do begin
    Status:=ReadConfItem(Item,I,Path);
    if Item.Password<>'' then begin
      writestr(Txt1($960,Item.Name)+'*');
      if upstring(LastInput)<>upstring(Item.Password) then Write(Txt($962))
      else Write(Txt($961))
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

procedure UpdateNewscan;
var
  Scan: QscanSlots;
  Position: LongInt;
begin
  Write(Txt($D90));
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

procedure FreeConfMenu;
var Node, Next: ConferenceMenuLink;
begin
  Node:=ConferenceMenu;
  while Node<>nil do begin
    Next:=Node^.Next;
    Dispose(Node);
    Node:=Next
  end
end;

function MsgScanFlag(Path: ConferencePath): Char;
var
  Scan: QscanSlots;
  Position: LongInt;
  Base: MsgBaseRec;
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

function XferScanFlag(Path: ConferencePath): Char;
var
  Scan: QscanSlots;
  Position: LongInt;
  Dir, Name, Ext: String;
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

function GfileScanFlag(Path: ConferencePath): Char;
var
  Scan: QscanSlots;
  Position: LongInt;
  Dir, Name, Ext: String;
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

procedure SetMsgScan(Path: ConferencePath; Mode: Integer);
var
  Scan: QscanSlots;
  Position: LongInt;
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

procedure SetXferScan(Path: ConferencePath; Mode: Integer);
var
  Scan: QscanSlots;
  Position: LongInt;
  Dir, Name, Ext: String;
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

procedure SetGfileScan(Path: ConferencePath; Mode: Integer);
var
  Scan: QscanSlots;
  Position: LongInt;
  Dir, Name, Ext: String;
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

function GlobalNewscan(Path: ConferencePath): Integer;
var
  PageSize: Integer;
  I: Integer;
  Top: Integer;
  Choice: Integer;
  Unused: Integer;
  Scan: QscanSlots;
  Visited: Boolean;
  Changed: Boolean;
  Position: LongInt;
  NewPosition: LongInt;
  Dir, Name, Ext: String;
  Saved: ConferenceRec;
  Item: ConferenceRec;
  Count: Integer;
  Status: Integer;
  Unused2: Integer;
  Dash: Integer;
  First: Integer;
  Last: Integer;

  procedure ShowItem(Index: Integer);
  var Status: Integer;
  begin
    Status:=ReadConfItem(Item,Index,Path);
    ansigotoxy(1,Index mod (PageSize+1)+5);
    if check_ACS(CurrentUser,Integer(StatusBaud),Setup.BBSNode,TimeLeft,Item.ReadAccess) then
      if Item.DataType>0 then begin
        Write(Txt2($62B,StrInt(Index+1),Item.Name));
        case Item.DataType of
          1: Write(Txt2($62C,'Msg','Message Base'));
          2: Write(Txt2($62C,'Xfer','Transfer Section'));
          3: Write(Txt2($62C,'Conf','Conference'));
        end;
        case Item.DataType of
          1: Write(Txt1($62D,MsgScanFlag(Item.DataFile)));
          2: Write(Txt1($62D,XferScanFlag(Item.DataFile)));
          3: Write(Txt1($62D,GfileScanFlag(Item.DataFile)));
        end;
        if Item.Password<>'' then Write(Txt($62E));
        Write(Txt($62F))
      end
  end;

  procedure ShowPage(Start: Integer);
  var I, LastItem, Stop: Integer;
  begin
    Write(Txt($629));
    LastItem:=NumConfItems(Path)-1;
    if Start<0 then Start:=0;
    Stop:=Start+PageSize;
    if Stop>LastItem then Stop:=LastItem;
    for I:=Start to Stop do ShowItem(I);
    Write(Txt($630))
  end;

  procedure SelectItem(Index, Mode: Integer);
  var Status: Integer;
  begin
    Status:=ReadConfItem(Item,Index,Path);
    if Item.Password<>'' then writestr(Txt($632)+'*')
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
    writestr(Txt($631)+'*');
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
      Write(Txt($633));
      if GetYN(True) then
        for I:=0 to Count-1 do SelectItem(I,1)
    end else if LastInput='C' then begin
      Write(Txt($634));
      if GetYN(True) then
        for I:=0 to Count-1 do SelectItem(I,0)
    end else if LastInput='A' then begin
      Write(Txt($635));
      if GetYN(True) then
        for I:=0 to Count-1 do SelectItem(I,2)
    end else if LastInput='P' then begin
      Write(Txt($636));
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

procedure EditNewscan(Path: ConferencePath);
var Result, Unused: Integer;
begin
  WriteSystemLog(17,29,'');
  Result:=GlobalNewscan(Path)
end;

procedure ConfigQwkScan;
var
  Scan: QscanSlots;
  Position: LongInt;
  Count: Integer;
begin
  Write(Txt($D90));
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
