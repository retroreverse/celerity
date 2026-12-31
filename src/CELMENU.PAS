{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit CELMENU;
{CELMENU.INI menu sections, entry requirements, and boxed display.}

interface

uses Records;

type
  MenuName = String[30];
  OptionPointer = ^MenuOption;
  MenuOption = packed record
    Key: Char;  { +0x00 Key in MenuOption }
    Caption: MenuName;  { +0x01 Caption in MenuOption }
    MessageConf, FileConf, MinLevel, MinXferLevel, SysopFlag, MinAge: Byte;  { Message conference through minimum age in MenuOption }
    MinBaud: LongInt;  { Minimum baud in MenuOption }
    FunctionNumber: Integer;  { Function number in MenuOption }
    Next: OptionPointer;  { Next in MenuOption }
  end;
  MenuPointer = ^MenuSection;
  MenuSection = packed record
    Name, Prompt: MenuName;  { +0x00 Name and prompt in MenuSection }
    FileName: String[12];  { File name in MenuSection }
    MenuEntry, DisplayEntry: Integer;  { Menu entry and display entry in MenuSection }
    Next: MenuPointer;  { Next in MenuSection }
    Options: OptionPointer;  { Options in MenuSection }
  end;

var MenuHead: MenuPointer;  { Menu head in CELMENU }

procedure LoadMenus(var Head: MenuPointer);
function IsSectionHeader(Line: String): Boolean;
function ParseOption(Line: String; var Entry: MenuOption): Boolean;
function FindMenu(Name: MenuName; var Menu: MenuPointer): Boolean;
procedure DisplayMenu(Menu: MenuPointer);
function PadRight(S: String; Ch: Char; Width: Integer): String;
function FindOption(Key: Char; Menu: MenuPointer; var Entry: MenuOption): Boolean;
function CanUseOption(U: UserRec; Entry: MenuOption): Boolean;

implementation

uses Vars, SUBS1, GENSUBS;

{ Check CanUseOption for the caller and update Valid. }
function CanUseOption(U: UserRec; Entry: MenuOption): Boolean;
var Valid: Boolean;  { Valid flag for CanUseOption }
begin
  Valid:=True;
  if (Entry.SysopFlag>0) and not flagset(Entry.SysopFlag,U.SysopFlags) then begin
    CanUseOption:=False;
    Exit
  end;
  if (Entry.MinLevel>0) and (Entry.MinLevel>U.Level) then begin
    CanUseOption:=False;
    Exit
  end;
  if (Entry.MinXferLevel>0) and (Entry.MinXferLevel>U.UDLevel) then begin
    CanUseOption:=False;
    Exit
  end;
  if (Entry.MinAge>0) and (U.Age<Entry.MinAge) then begin
    CanUseOption:=False;
    Exit
  end;
  if (Entry.MinBaud>0) and (StatusBaud<Entry.MinBaud) then begin
    CanUseOption:=False;
    Exit
  end;
  CanUseOption:=True
end;

{ Check IsSectionHeader for the caller. }
function IsSectionHeader(Line: String): Boolean;
begin
  if (Pos('[',Line)<>0) and (Pos(']',Line)<>0) then IsSectionHeader:=True
  else IsSectionHeader:=False
end;

{ Parse option and update Status. }
function ParseOption(Line: String; var Entry: MenuOption): Boolean;
var
  LineLength, First, Last, Reserved1, Number, I: Integer;  { Line length through i for ParseOption }
  Baud: LongInt;  { Baud from longvalu }
  Reserved2, Status: Integer;  { Reserved storage }
  Reserved3: MenuName;  { Reserved storage }
begin
  Status:=0;
  LineLength:=Length(Line);
  FillChar(Entry,SizeOf(Entry),0);
  I:=1;
  Entry.Key:=Line[1];
  I:=3;
  if I<=LineLength then begin
    while Line[I]<>'"' do Inc(I);
    Inc(I);
    First:=I;
    while Line[I]<>'"' do Inc(I);
    Last:=I;
    Inc(I);
    Entry.Caption:=Copy(Line,First,Last-First)
  end;
  Line:=UpString(Line);
  Number:=valu(keyvalue('MC=',Line));
  if Number>0 then Entry.MessageConf:=Number;
  Number:=valu(keyvalue('XC=',Line));
  if Number>0 then Entry.FileConf:=Number;
  Number:=valu(keyvalue('SL=',Line));
  if (Number>0) and (Number<101) then Entry.MinLevel:=Number;
  Number:=valu(keyvalue('XL=',Line));
  if Number>0 then Entry.MinXferLevel:=Number;
  Number:=valu(keyvalue('AGE=',Line));
  if Number>0 then Entry.MinAge:=Number;
  Number:=valu(keyvalue('SF=',Line));
  if Number>0 then Entry.SysopFlag:=Number;
  Number:=valu(keyvalue('FN=',Line));
  if Number>0 then begin
    Entry.FunctionNumber:=Number;
    Inc(Status)
  end;
  Baud:=longvalu(keyvalue('BAUD=',Line));
  if Baud>0 then Entry.MinBaud:=Baud;
  if Status<>1 then ParseOption:=False
  else ParseOption:=True
end;

{ Load menus using CELMENU.INI. }
procedure LoadMenus(var Head: MenuPointer);
var
  Menu: MenuSection;  { Menu for LoadMenus }
  Tail, NewMenu: MenuPointer;  { Tail and new menu for LoadMenus }
  Reserved: LongInt;  { Reserved storage }
  F: Text;  { File opened using Setup.Language_Dir }
  Error: Word;  { Error status }

  { Read menu and update Section.Options. }
  function ReadMenu(var Section: MenuSection): Boolean;
  var
    Line: String;  { Line from stripcomment }
    EqualsAt: Integer;  { Equals at for ReadMenu }
    Entry: MenuOption;  { Entry for ReadMenu }
    NewEntry, Tail: OptionPointer;  { New entry and tail for ReadMenu }
  begin
    FillChar(Section,SizeOf(Section),0);
    Section.Options:=nil;
    Section.Next:=nil;
    Line:='';
    repeat
      Readln(F,Line)
    until IsSectionHeader(Line) or Eof(F);
    if Eof(F) then begin
      ReadMenu:=False;
      Exit
    end;
    Line:=stripcomment(Line);
    Section.Name:=Copy(Line,Pos('[',Line)+1,Pos(']',Line)-Pos('[',Line)-1);
    repeat
      Readln(F,Line);
      Line:=stripcomment(Line);
      EqualsAt:=Pos('=',Line);
      if Pos('MENUENTRY=',UpString(Line))<>0 then begin
        Section.MenuEntry:=valu(Copy(Line,EqualsAt+1,Length(Line)-EqualsAt));
        Section.DisplayEntry:=valu(Copy(Line,EqualsAt+1,Length(Line)-EqualsAt))
      end else if Pos('MENUFILE=',UpString(Line))<>0 then
        Section.FileName:=Copy(Line,EqualsAt+1,Length(Line)-EqualsAt)
      else if Pos('DSPENTRY=',UpString(Line))<>0 then
        Section.DisplayEntry:=valu(Copy(Line,EqualsAt+1,Length(Line)-EqualsAt))
      else if Pos('MENUPROMPT=',UpString(Line))<>0 then
        Section.Prompt:=Copy(Line,EqualsAt+1,Length(Line)-EqualsAt)
      else if EqualsAt=2 then
        if ParseOption(Line,Entry) then begin
          if MaxAvail>=SizeOf(MenuOption) then GetMem(NewEntry,SizeOf(MenuOption))
          else Exit;
          NewEntry^:=Entry;
          if Section.Options=nil then begin
            Section.Options:=NewEntry;
            Tail:=NewEntry;
            Tail^.Next:=nil
          end else begin
            Tail^.Next:=NewEntry;
            Tail:=NewEntry;
            Tail^.Next:=nil
          end
        end
    until IsSectionHeader(Line) or Eof(F);
    if Section.Options=nil then ReadMenu:=False
    else ReadMenu:=True
  end;

begin
  Error:=IOResult;
  Head:=nil;
  Assign(F,Setup.Language_Dir+'CELMENU.INI');
  Reset(F);
  Error:=IOResult;
  if Error<>0 then begin
    TextClose(F);
    close(F);
    Exit
  end;
  while ReadMenu(Menu) do begin
    if MaxAvail>=SizeOf(MenuSection) then GetMem(NewMenu,SizeOf(MenuSection))
    else begin
      Writeln('Hey.. we''re outta memory!');
      TextClose(F);
      close(F);
      Exit
    end;
    NewMenu^:=Menu;
    if Head=nil then begin
      Head:=NewMenu;
      Tail:=NewMenu;
      Tail^.Next:=nil
    end else begin
      Tail^.Next:=NewMenu;
      Tail:=NewMenu;
      Tail^.Next:=nil
    end
  end;
  TextClose(F);
  close(F)
end;

{ Find menu. }
function FindMenu(Name: MenuName; var Menu: MenuPointer): Boolean;
var P: MenuPointer; Done: Boolean;  { P for FindMenu }
begin
  Done:=False;
  if MenuHead=nil then begin
    FindMenu:=False;
    Exit
  end;
  P:=MenuHead;
  repeat
    if UpString(P^.Name)=UpString(Name) then begin
      Menu:=P;
      FindMenu:=True;
      Done:=True
    end else if P^.Next=nil then begin
      Done:=True;
      FindMenu:=False;
      Menu:=nil
    end else P:=P^.Next
  until Done
end;

{ Pad the string on the right to the requested width. }
function PadRight(S: String; Ch: Char; Width: Integer): String;
var I: Integer;
begin
  for I:=PipeLength(S) to Width do S:=S+Ch;
  PadRight:=S
end;

{$I+}
{ Display menu and update Title. }
procedure DisplayMenu(Menu: MenuPointer);
{The label preserves TP7's far-pointer reload on the prompt branch.}
label CopyPrompt;
var
  Count, Width, Reserved, Extra, Center: Integer;  { Count, width, reserved, extra and center for DisplayMenu }
  P: OptionPointer;  { P for DisplayMenu }
  Line, Border: String[80];  { Line and border for DisplayMenu }
  Title: MenuName;  { Title for DisplayMenu }
  Pending: Boolean;  { Pending flag for DisplayMenu }
begin
  if Menu^.Prompt<>'' then begin
    CopyPrompt: Title:=Menu^.Prompt
  end else begin
    Title:=Menu^.Name
  end;
  P:=Menu^.Options;
  Count:=0;
  while P<>nil do begin
    Inc(Count);
    P:=P^.Next
  end;
  P:=Menu^.Options;
  if CurrentUser.DisplayLen-8>Count then Width:=39 else Width:=69;
  Pending:=True;
  Border:='ออออออออออออออออออออออออออออออออออออออออออออออออออออออออออออออออออออออ';
  Border:=Copy(Border,1,Width+1);
  Line:='[|3 '+Title+' |5]';
  Center:=(PipeLength(Border)-PipeLength(Line)) shr 1;
  Writeln('|5ษ'+Copy(Border,1,Center)+Line+
    Copy(Border,1,Width+2-(PipeLength(Line)+Center))+'ป');
  Writeln('|5บ|8'+PadRight('',' ',Width)+'|5บ');
  Line:='';
  while P<>nil do begin
    Extra:=0;
    if CanUseOption(CurrentUser,P^) then
      if P^.Caption<>'' then begin
        Line:=Line+' '+P^.Key+'  '+PadRight(P^.Caption,' ',29);
        if CurrentUser.DisplayLen-8>Count then begin
          Pending:=False;
          Extra:=1
        end;
        if Pending then Pending:=not Pending
        else begin
          Writeln('|5บ|8'+Line+PadRight('',' ',Width+Extra-PipeLength(Line))+'|5บ');
          Line:='';
          Pending:=not Pending
        end
      end;
    P:=P^.Next
  end;
  if Line<>'' then Writeln('|5บ|8'+PadRight(Line,' ',Width)+'|5บ');
  Writeln('|5บ|8'+PadRight('',' ',Width)+'|5บ');
  Writeln('|5ศ'+PadRight('','อ',Width)+'ผ');
  Writeln
end;
{$I-}

{ Find option and update Entry. }
function FindOption(Key: Char; Menu: MenuPointer; var Entry: MenuOption): Boolean;
var P: OptionPointer; Found: Boolean;  { P for FindOption }
begin
  Found:=False;
  P:=Menu^.Options;
  while (P<>nil) and not Found do begin
    if (UpCase(P^.Key)=UpCase(Key)) and CanUseOption(CurrentUser,P^) then begin
      Found:=True;
      Entry:=P^
    end else P:=P^.Next
  end;
  if Found then FindOption:=True else FindOption:=False
end;

begin
  MenuHead:=nil
end.
