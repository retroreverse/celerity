{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit UTILLAUN;
{Celerity utility launcher. The window helpers use the linked Turbo Toolkit
 and the same layout as TCS WINDOWS.}

interface

uses Crt, Dos, Records, Vars, FastTTT5, WinTTT5, MenuTTT5, ReadTTT5, USERRET, SUBS1, WINDOWS, CURSOR, GENSUBS;

function ToolForeground: Byte;
function ToolBackground: Byte;
procedure RunUtility(Command: String);
procedure ShowUtilityLauncher(U: UserRec);

implementation

type
  UtilityRec = packed record
    Name: String[30];
    ProgramPath: String[80];
    Parameters: String[30];
  end;

function ToolForeground: Byte;
begin
  ToolForeground:=Setup.SysopToolColor and $F
end;

function ToolBackground: Byte;
begin
  ToolBackground:=Setup.SysopToolColor shr 4
end;

procedure RunUtility(Command: String);
var
  Position: Byte;
  Dir, Name, Ext, ProgramPath, Args: String;
begin
  if Pos(',',Command)>0 then begin
    ProgramPath:=Copy(Command,1,Pos(',',Command)-1);
    Args:=Copy(Command,Pos(',',Command)+1,Length(Command)-Pos(',',Command)+1)
  end else begin
    ProgramPath:=Command;
    Args:=''
  end;
  WriteURec;
  WinTTT5.OnCursor;
  if Args='?' then begin
    MkWin(14,8,66,12,ToolForeground,ToolBackground,1);
    WriteCenter(9,ToolForeground,ToolBackground,'Command Line Parameters');
    Args:='';
    Read_String(25,11,30,'',0,Args);
    RmWin
  end;
  if Args<>'' then begin
    repeat
      Position:=Pos('%S',UpString(Args));
      if Position>0 then
        Args:=Copy(Args,1,Position-1)+Setup.Node_Dir+'Setup.dat'+
              Copy(Args,Position+2,Length(Args)-Position)
    until Position=0;
    repeat
      Position:=Pos('%U',UpString(Args));
      if Position>0 then
        Args:=Copy(Args,1,Position-1)+strlong(CurrentUser.UserID)+
              Copy(Args,Position+2,Length(Args)-Position)
    until Position=0;
    repeat
      Position:=Pos('%N',UpString(Args));
      if Position>0 then
        Args:=Copy(Args,1,Position-1)+StrInt(Setup.BBSNode)+
              Copy(Args,Position+2,Length(Args)-Position)
    until Position=0
  end;
  WholeScreen;
  ClrScr;
  if ProgramPath[Length(ProgramPath)]='*' then begin
    Dec(ProgramPath[0]);
    FSplit(ProgramPath,Dir,Name,Ext);
    Dec(Dir[0]);
    ChDir(Dir)
  end;
  swapexecute(ProgramPath,Args,0);
  changedir(Setup.Node_Dir);
  ReadURec;
  readsetup
end;

procedure ShowUtilityLauncher(U: UserRec);
var
  Menu: Menu_Record;
  Utilities: array[1..30] of UtilityRec;
  Choice, ErrorCode: Integer;
  SavedAttr: Byte;
  ScreenMode: Char;
  Done: Boolean;

  procedure FillBackground(X1,Y1,X2,Y2,F,B: Byte; Pattern: String);
  var X,Y,I: Integer;
      PatternBuffer: String;
  begin
    W_Error:=0;
    I:=1;
    Attrib(X1,Y1,X2,Y2,F,B);
    for Y:=Y1 to Y2 do
      for X:=X1 to X2 do begin
        PlainWrite(X,Y,Pattern[I]);
        Inc(I);
        if I>Length(Pattern) then I:=1
      end
  end;

  procedure LoadUtilities;
  var
    F: Text;
    Line: String;
    I, Count: Byte;
  begin
    Count:=0;
    Assign(F,Setup.Main_Dir+'extern.dat');
    Reset(F);
    if IOResult<>0 then begin
      close(F);
      TextClose(F);
      Utilities[1].Name:='No Entries';
      Utilities[1].ProgramPath:='';
      Utilities[1].Parameters:='';
      Exit
    end;
    repeat
      Readln(F,Line);
      if (Line<>'') and (Line[1]<>';') and (Line[1]<>' ') then begin
        Inc(Count);
        Utilities[Count].Name:=Copy(Line,1,Pos(',',Line)-1);
        Delete(Line,1,Pos(',',Line));
        if Pos(',',Line)>0 then begin
          Utilities[Count].ProgramPath:=Copy(Line,1,Pos(',',Line)-1);
          Delete(Line,1,Pos(',',Line))
        end else Utilities[Count].ProgramPath:=Line;
        if Line<>Utilities[Count].ProgramPath then Utilities[Count].Parameters:=Line
        else Utilities[Count].Parameters:=''
      end
    until (Count>23) or Eof(F);
    Inc(Count);
    Utilities[Count].Name:='E~xit';
    if Count<25 then
      for I:=Count+1 to 25 do Utilities[I].Name:='';
    TextClose(F);
    close(F)
  end;

  procedure BuildMenu;
  var I, Count: Byte;
  begin
    Count:=0;
    Menu_Set(Menu);
    with Menu do begin
      Heading1:=systemname+' On-Line';
      Heading2:='Utility Launcher Editor';
      for I:=1 to 25 do
        if Utilities[I].Name<>'' then begin
          Inc(Count);
          Topic[Count]:=Utilities[I].Name
        end;
      AddPrefix:=5;
      TopLeftXY[1]:=0;
      TopLeftXY[2]:=5;
      BoxType:=5;
      Margins:=5;
      Colors[1]:=15;
      Colors[2]:=11;
      Colors[3]:=14;
      Colors[4]:=ToolBackground;
      Colors[5]:=ToolForeground;
      AllowEsc:=True;
      TotalPicks:=Count;
      if DisplayLines<26 then case TotalPicks of
        0..15: PicksPerLine:=1;
        16..30: PicksPerLine:=2
      end else PicksPerLine:=1
    end
  end;

begin
  GetScreenMode(ScreenMode);
  CurrentUser.RemainingTimeCredit:=TimeLeft;
  Done:=False;
  SaveScreen(1);
  Write(Setup.WaitText);
  OffCursor;
  FillBackground(1,1,80,DisplayLines,4,0,'Celerity ');
  Choice:=1;
  LoadUtilities;
  BuildMenu;
  repeat
    CURSOR.CursorOff(ScreenMode);
    DisplayMenu(Menu,True,Choice,ErrorCode);
    if ErrorCode<>1 then begin
      SaveScreen(2);
      if Utilities[Choice].Name='E~xit' then Done:=True
      else RunUtility(Utilities[Choice].ProgramPath+','+Utilities[Choice].Parameters);
      RestoreScreen(2);
      DisposeScreen(2)
    end
  until Done or (ErrorCode=1);
  OnCursor;
  SlideRestoreScreen(1,7);
  DisposeScreen(1);
  RestoreMainWindow:=True;
  Bottom;
  BottomLine;
  TextAttr:=Setup.Color1;
  settimeleft(CurrentUser.RemainingTimeCredit)
end;

begin
end.
