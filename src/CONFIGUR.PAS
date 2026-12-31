{ Interactive configuration editor. }
{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit CONFIGUR;

interface

type
  TColorPrompt = String[30];

procedure ClearPrompt;
procedure ListConfig;
procedure PersonalInfo;
procedure ToggleOptions;
function MakeAttr(Foreground, Background: Integer; Bright, Blink: Boolean): Byte;
procedure SplitAttr(Attr: Byte; var Foreground, Background: Integer; var Bright, Blink: Boolean);
procedure showcolor(Attr: Byte);
function colorval(Name: TColorPrompt): Integer;
procedure badcolor;
procedure getattrib(Prompt: TColorPrompt; var Attr: Byte);
procedure emulation;
procedure getdisplaylen;
procedure writecolorstr(Prompt: TColorPrompt; Attr: Byte);
procedure showmacros;
procedure getmacros;
procedure configurenewscan;
procedure yourstatus;
procedure showthing(Choice: Char);
procedure showit;
procedure ConfigScreen;
procedure configure;
procedure configurdummy;

implementation

uses Vars, Records, MainCore, TermIO, GenSubs, Subs1, UserRet, Windows, LangSel, CalLog, LangText, MsgBase, ConfMenu;

const
  ColorNames: array[0..8] of String[7] =
    ('Black', 'Blue', 'Green', 'Cyan', 'Red', 'Magenta', 'Brown', 'White', 'Yellow');

{ Clear prompt using ansigotoxy. }
procedure ClearPrompt;
var
  Row: Byte;
begin
  for Row:=20 to 23 do begin
    ansigotoxy(1, Row);
    ansiclreol
  end
end;

{ List config and update CurrentUser.CurList. }
procedure ListConfig;
var
  Selected: Integer;  { Selected for ListConfig }

  { Show list screen using ansicls. }
  procedure ShowListScreen;
  begin
    ansicls;
    WriteLn('|5ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿ |4ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿');
    WriteLn('|5³ File Listing Configuration    ³ |4³ Hit A/Z to move up and down the list.  A  ³');
    WriteLn('|5³                               ³ |4³ + or T will toggle the current item on or ³');
    WriteLn('|5³ [1] Filename      :      ( 8) ³ |4³ off.  A numeric key (1 to 0) will toggle  ³');
    WriteLn('|5³ [2] Extension     :      ( 4) ³ |4³ the corresponding item.  The FREE box     ³');
    WriteLn('|5³ [3] Skip Offline  :      ( 0) ³ |4³ indicates how many spaces you have free,  ³');
    WriteLn('|5³ [4] Size in Bytes :      ( 6) ³ |4³ the SPACE REQUIRED box indicates spaces   ³');
    WriteLn('|5³ [5] Download Cost :      ( 5) ³ |4³ of the currenntly selected item.  The box ³');
    WriteLn('|5³ [6] Uploaded By   :      (11) ³ |4³ at the bottom shows an example.  Type a   ³');
    WriteLn('|5³ [7] Date Uploaded :      ( 9) ³ |4³ Q to quit when you are finished editing.  ³');
    WriteLn('|5³ [8] Popularity    :      ( 3) ³ |4ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ');
    WriteLn('|5³ [9] Description   :      (48) ³ |3ÚÄÄÄÄÄÄÄÄÄÄÄÄÄ¿ ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿');
    WriteLn('|5³ [0] Add Extra Line:      ( 0) ³ |3³ Free :      ³ ³ Spaces Required :      ³');
    WriteLn('|5ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ |3ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÙ ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ');
    WriteLn;
    WriteLn('|5ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿');
    WriteLn('|5³                                                                             ³');
    WriteLn('|5³ |4ÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ |5³');
    WriteLn('|5³                                                                             ³');
    WriteLn('|5ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ');
  end;

  { Show field. }
  procedure ShowField(Field: Byte; Header: Boolean);
  var
    Reserved: array[1..16] of Byte;  { Reserved storage }
  begin
    if Header then begin
      case Field of
        1: Write('Filename');
        2: Write('.Ext');
        4: Write(' Size ');
        5: Write('Cost ');
        6: Write('Uploader   ');
        7: Write('Uploaded ');
        8: Write('Dn ');
        9: Write('Description');
      end
    end else
      case Field of
        1: Write('CELERITY');
        2: Write('.ZIP');
        4: Write(' 870k ');
        5: Write('Free ');
        6: Write('The Byter  ');
        7: Write('05/17/96 ');
        8: Write('87 ');
        9: Write('Revolutionary BBS program     ');
      end
  end;

  { Show sample and update Field. }
  procedure ShowSample;
  var
    Field: Byte;
  begin
    ansigotoxy(3,17);
    ansiclreol;
    ansigotoxy(79,17);
    Write('|5³');
    ansigotoxy(3,19);
    ansiclreol;
    ansigotoxy(79,19);
    Write('|5³');
    ansigotoxy(3,17);
    for Field:=0 to 2 do
      if bitset(CurrentUser.FileList[CurrentUser.CurList],Field) then
        ShowField(Field,True);
    Write(' ');
    for Field:=3 to 9 do
      if bitset(CurrentUser.FileList[CurrentUser.CurList],Field) then
        ShowField(Field,True);
    ansigotoxy(3,19);
    for Field:=0 to 2 do
      if bitset(CurrentUser.FileList[CurrentUser.CurList],Field) then
        ShowField(Field,False);
    Write(' ');
    for Field:=3 to 9 do
      if bitset(CurrentUser.FileList[CurrentUser.CurList],Field) then
        ShowField(Field,False)
  end;

  { Show toggle using ansigotoxy. }
  procedure ShowToggle(Field: Byte);
  var
    Row: Byte;  { Row for ShowToggle }
  begin
    case Field of
      1: Row:=4;
      2: Row:=5;
      3: Row:=6;
      4: Row:=7;
      5: Row:=8;
      6: Row:=9;
      7: Row:=10;
      8: Row:=11;
      9: Row:=12;
      0: Row:=13
    end;
    ansigotoxy(23,Row);
    if bitset(CurrentUser.FileList[CurrentUser.CurList],Field) then
      Write('|8 û ')
    else Write('|8   ');
    ansigotoxy(4,Row);
    if Field=Selected then Write('|7'+StrInt(Selected))
    else if Row<13 then Write('|1'+StrInt(Row-3))
    else begin
      ansigotoxy(4,13);
      Write('|10')
    end
  end;

  { Show toggles and update Field. }
  procedure ShowToggles;
  var
    Field: Byte;
  begin
    for Field:=0 to 9 do ShowToggle(Field)
  end;

  { Evaluate FieldWidth using Field. }
  function FieldWidth(Field: Byte): Byte;
  begin
    case Field of
      1: FieldWidth:=8;
      2: FieldWidth:=4;
      4: FieldWidth:=6;
      5: FieldWidth:=5;
      6: FieldWidth:=11;
      7: FieldWidth:=9;
      8: FieldWidth:=3;
      9: FieldWidth:=48;
      0,3: FieldWidth:=0
    end
  end;

  { Return Width. }
  function LineWidth: Integer;
  var
    Field, Width: Byte;  { Field and width for LineWidth }
  begin
    Width:=5;
    for Field:=0 to 9 do
      if bitset(CurrentUser.FileList[CurrentUser.CurList],Field) then
        Width:=Width+FieldWidth(Field);
    LineWidth:=Width
  end;

  { Show width using printxy. }
  procedure ShowWidth;
  begin
    if 79-LineWidth>0 then
      printxy(44,13,'|4'+StrInt(79-LineWidth)+' ')
    else printxy(44,13,'|7'+Copy(StrInt(79-LineWidth)+' ',1,3));
    printxy(71,13,'|4'+StrInt(FieldWidth(Selected))+' ')
  end;

  { Toggle field using bitset. }
  procedure ToggleField(Field: Byte);
  begin
    if (LineWidth+FieldWidth(Field)<=79) or
       bitset(CurrentUser.FileList[CurrentUser.CurList],Field) then begin
      if bitset(CurrentUser.FileList[CurrentUser.CurList],Field) then
        CurrentUser.FileList[CurrentUser.CurList]:=setbitl(CurrentUser.FileList[CurrentUser.CurList],Field,False)
      else
        CurrentUser.FileList[CurrentUser.CurList]:=setbitl(CurrentUser.FileList[CurrentUser.CurList],Field,True);
      ShowWidth;
      ShowSample
    end
  end;

  { Edit list and update LastInput. }
  function EditList: Boolean;
  var
    Choice: Char;  { Selected option }
    Reserved, Previous: Integer;  { Reserved storage }
  begin
    EditList:=True;
    ansigotoxy(1,22);
    LastInput:='';
    writestr(Txt(1462)+'@');
    Choice:=UpCase(LastInput[1]);
    Previous:=Selected;
    case Choice of
      'A': Dec(Selected);
      'Z': Inc(Selected);
      '0'..'9': begin
        ToggleField(valu(Choice));
        ShowToggle(valu(Choice))
      end;
      'T','.','+',' ',#13: ToggleField(Selected);
      'Q': EditList:=False
    end;
    if Selected>9 then Selected:=0;
    if Selected<0 then Selected:=9;
    ShowToggle(Selected);
    if Selected<>Previous then begin
      ShowWidth;
      ShowToggle(Previous);
      ShowToggle(Selected)
    end
  end;

  { Select list and update LastInput. }
  procedure SelectList;
  var
    Choice: Char;  { Selected option }

    { List menu and update Field. }
    procedure ListMenu;
    var
      Reserved, Field: Byte;  { Reserved storage }
    begin
      Write('[F]  Filename       (8)  ');
      if bitset(CurrentUser.FileList[CurrentUser.CurList],1) then WriteLn('Yes')
      else WriteLn('No ');
      Write('[E]  File Extension (4)  ');
      if bitset(CurrentUser.FileList[CurrentUser.CurList],2) then WriteLn('Yes')
      else WriteLn('No ');
      Write('[S]  File Size      (6)  ');
      if bitset(CurrentUser.FileList[CurrentUser.CurList],4) then WriteLn('Yes')
      else WriteLn('No ');
      Write('[C]  Point Cost     (5)  ');
      if bitset(CurrentUser.FileList[CurrentUser.CurList],5) then WriteLn('Yes')
      else WriteLn('No ');
      Write('[O]  Skip Offline   (6)  ');
      if bitset(CurrentUser.FileList[CurrentUser.CurList],3) then WriteLn('Yes')
      else WriteLn('No ');
      Write('[W]  Date uploaded  (9)  ');
      if bitset(CurrentUser.FileList[CurrentUser.CurList],7) then WriteLn('Yes')
      else WriteLn('No ');
      Write('[U]  Uploaded by   (11)  ');
      if bitset(CurrentUser.FileList[CurrentUser.CurList],6) then WriteLn('Yes')
      else WriteLn('No ');
      Write('[T]  # Downloaded   (3)  ');
      if bitset(CurrentUser.FileList[CurrentUser.CurList],8) then WriteLn('Yes')
      else WriteLn('No ');
      if Setup.Files_Descript then begin
        Write('[D]  Description   (48)  ');
        if bitset(CurrentUser.FileList[CurrentUser.CurList],9) then WriteLn('Yes')
        else WriteLn('No ')
      end;
      Write('[L]  Trailing Linefeed   ');
      if bitset(CurrentUser.FileList[CurrentUser.CurList],0) then WriteLn('Yes')
      else WriteLn('No ');
      Write('[Q]  Quit');
      WriteLn;
      Write('#   ');
      for Field:=1 to 10 do
        if bitset(CurrentUser.FileList[CurrentUser.CurList],Field) then
          ShowField(Field,True);
      WriteLn;
      sendrepeat(#196,79);
      Write(#13'1  ');
      for Field:=1 to 10 do
        if bitset(CurrentUser.FileList[CurrentUser.CurList],Field) then
          ShowField(Field,False);
      WriteLn
    end;

  begin
    WriteLn(Txt(1480));
    repeat
      LastInput:='';
      Choice:='-';
      ListMenu;
      Write('Spaces free: |4',79-LineWidth);
      if LineWidth>79 then Write('  WARNING:  Too many spaces used!');
      InputLimit:=1;
      writestr(#13'[Listing Configuration] &');
      Choice:=UpCase(LastInput[1]);
      case Choice of
        'F': ToggleField(1);
        'E': ToggleField(2);
        'O': ToggleField(3);
        'S': ToggleField(4);
        'C': ToggleField(5);
        'W': ToggleField(7);
        'U': ToggleField(6);
        'T': ToggleField(8);
        'D': ToggleField(9);
        'L': ToggleField(0);
        'Q': if LineWidth>79 then WriteLn(DirectOut,'Hey dummy - read your screen!')
      end
    until ((LineWidth<80) and (Choice='Q')) or hungupon
  end;

begin
  ansicls;
  CurrentUser.CurList:=1;
  WriteSystemLog(3,6,'');
  if TerminalEmulation=0 then SelectList
  else begin
    Selected:=1;
    ShowListScreen;
    ShowToggles;
    ShowWidth;
    ShowSample;
    repeat until (not EditList) or hungupon;
    ansigotoxy(1,23)
  end
end;

{ Update Choice during PersonalInfo. }
procedure PersonalInfo;
var
  Choice: Char;  { Selected option }

  { Show personal using ansicls. }
  procedure ShowPersonal;
  begin
    ansicls;
    WriteLn('|7Personal Information');
    ansigotoxy(1,5);
    WriteLn('|5[|6A|5] |3Age             |3'+StrInt(CurrentUser.Age));
    WriteLn('|5[|6M|5] |3Mailing Address |3'+CurrentUser.Address[1]);
    WriteLn('                    |3'+CurrentUser.Address[2]);
    if Setup.UserNoteEdit then Write('|5[|6N|5] ')
    else Write('|5    ');
    WriteLn('User Note       |3'+CurrentUser.Note);
    WriteLn('|5[|6S|5] |3Signature       |3'+CurrentUser.Signature);
    WriteLn('|5[|6P|5] |3Password        |3Classified');
    WriteLn('|5[|6Q|5] |3Quit');
    WriteLn
  end;

  { Change age and update CurrentUser.Age. }
  procedure ChangeAge;
  begin
    ansigotoxy(21,5);
    InputLimit:=2;
    writestr('_');
    if valu(LastInput)>10 then CurrentUser.Age:=valu(LastInput);
    ansigotoxy(21,5);
    Write('|3',CurrentUser.Age,'   ')
  end;

  { Change address using ansigotoxy. }
  procedure ChangeAddress;
  begin
    ansigotoxy(21,6);
    InputLimit:=30;
    writestr('_');
    if Length(LastInput)>0 then CurrentUser.Address[1]:=LastInput;
    ansigotoxy(21,6);
    Write('|3',CurrentUser.Address[1]);
    ansiclreol;
    ansigotoxy(21,7);
    InputLimit:=30;
    writestr('_');
    if Length(LastInput)>0 then CurrentUser.Address[2]:=LastInput;
    ansigotoxy(21,7);
    Write('|3',CurrentUser.Address[2]);
    ansiclreol
  end;

  { Change note and update CurrentUser.Note. }
  procedure ChangeNote;
  begin
    ansigotoxy(21,8);
    InputLimit:=30;
    writestr('_');
    if Length(LastInput)>0 then CurrentUser.Note:=LastInput;
    ansigotoxy(21,8);
    Write('|3',CurrentUser.Note);
    ansiclreol
  end;

  { Change signature and update CurrentUser.Signature. }
  procedure ChangeSignature;
  begin
    ansigotoxy(21,9);
    InputLimit:=58;
    writestr('*');
    CurrentUser.Signature:=LastInput;
    ansigotoxy(21,9);
    Write('|3',CurrentUser.Signature);
    ansiclreol
  end;

  { Change password and update CurrentUser.Password. }
  procedure changepassword;
  begin
    ansigotoxy(21,10);
    InputLimit:=15;
    writestr('_');
    if Length(LastInput)>0 then CurrentUser.Password:=LastInput;
    ansigotoxy(21,10);
    Write(CurrentUser.Password);
    ansiclreol;
    WriteSystemLog(1,1,'')
  end;

begin
  ShowPersonal;
  repeat
    ansigotoxy(1,11);
    writestr('|2Personal Selection :@');
    Choice:=UpCase(LastInput[1]);
    case Choice of
      '?': ShowPersonal;
      'A': ChangeAge;
      'N': if Setup.UserNoteEdit then ChangeNote;
      'M': ChangeAddress;
      'S': ChangeSignature;
      'P': changepassword
    end
  until (Choice='Q') or hungupon;
  WriteURec
end;

{ Toggle options and update LastInput. }
procedure ToggleOptions;
var
  Choice: Char;  { Selected option }

  { Show option using printxy. }
  procedure ShowOption(Key: Char);
  begin
    case Key of
      'C': if CurrentUser.UseColor then printxy(39,5,'|3Color')
           else printxy(39,5,'|3B/W  ');
      'E': if CurrentUser.UseFSE then printxy(39,6,'|3Full Screen')
           else printxy(39,6,'|3Line Editor');
      'F': if CurrentUser.UseFloatPrompt then printxy(39,7,'|3Floating')
           else printxy(39,7,'|3Normal  ');
      'K': if CurrentUser.SingleKey then printxy(39,8,'|3Single Key')
           else printxy(39,8,'|3Normal    ');
      'L': if bitset(CurrentUser.TermCharacter,1) then printxy(39,9,'|3Linefeeds   ')
           else printxy(39,9,'|3No Linefeeds');
      'M': if CurrentUser.PermitPaging then printxy(39,10,'|3Permit  ')
           else printxy(39,10,'|3Prohibit');
      'N': if CurrentUser.ScanNet then printxy(39,11,'|3Show Notes')
           else printxy(39,11,'|3Skip Notes');
      'Y': if CurrentUser.UseYesNo then printxy(39,12,'|3Toggle')
           else printxy(39,12,'|3Normal');
      'T': if CurrentUser.SkipTopTen then printxy(39,13,'|3Skipped ')
           else printxy(39,13,'|3Shown   ');
      'G': if CurrentUser.Naplps then printxy(39,14,'|3Enable  ')
           else printxy(39,14,'|3Disable');
      'R': if CurrentUser.RIP then printxy(39,15,'|3Enable  ')
           else printxy(39,15,'|3Disable');
      'P': if Boolean(CurrentUser.QwkPacker) then printxy(39,16,'|3Enable  ')
           else printxy(39,16,'|3Disable');
    end
  end;

  { Show options using ShowOption. }
  procedure ShowOptions;
  begin
    ShowOption('C');
    ShowOption('E');
    ShowOption('F');
    ShowOption('K');
    ShowOption('L');
    ShowOption('M');
    ShowOption('N');
    ShowOption('Y');
    ShowOption('P');
    ShowOption('T');
    ShowOption('G');
    ShowOption('R')
  end;

  { Call ansicls and sendrepeat for ToggleOptions. }
  procedure OptionsScreen;
  begin
    ansicls;
    Write('|5Ú');
    sendrepeat(#196,24);
    WriteLn(#191);
    WriteLn('|5³ |1System Options Toggles |5³');
    Write(#192);
    sendrepeat(#196,24);
    WriteLn(#217);
    Write('|5Ú');
    sendrepeat(#196,49);
    WriteLn(#191);
    WriteLn('³ [C] Use Color w/ANSI or Avatar    :             ³');
    WriteLn('³ [E] Editor Type                   :             ³');
    WriteLn('³ [F] Prompt Format                 :             ³');
    WriteLn('³ [K] Key input                     :             ³');
    WriteLn('³ [L] Send linefeeds                :             ³');
    WriteLn('³ [M] Accept Multinode Messages     :             ³');
    WriteLn('³ [N] Account Status Notes at login :             ³');
    WriteLn('³ [Y] Use Yes/No Prompts            :             ³');
    WriteLn('³ [T] Top Ten Post/Xfer Listings    :             ³');
    WriteLn('³ [G] NAPLPS Graphics Emulation     :             ³');
    WriteLn('³ [R] RIPScrip Graphics Emulation   :             ³');
    WriteLn('³ [P] Global Newscan Prompting      :             ³');
    WriteLn('³ [Q] Quit Toggle Editing                         ³');
    Write('|5À');
    sendrepeat(#196,49);
    WriteLn(#217);
    ShowOptions
  end;

begin
  OptionsScreen;
  repeat
    ansigotoxy(1,19);
    LastInput:='';
    writestr('|2User Configuration: @');
    Choice:=UpCase(LastInput[1]);
    case Choice of
      'A': begin end;
      'C': CurrentUser.UseColor:=not CurrentUser.UseColor;
      'E': CurrentUser.UseFSE:=not CurrentUser.UseFSE;
      'F': CurrentUser.UseFloatPrompt:=not CurrentUser.UseFloatPrompt;
      'K': CurrentUser.SingleKey:=not CurrentUser.SingleKey;
      'L': CurrentUser.TermCharacter:=setbitl(CurrentUser.TermCharacter,1,
              not bitset(CurrentUser.TermCharacter,1));
      'M': CurrentUser.PermitPaging:=not CurrentUser.PermitPaging;
      'N': CurrentUser.ScanNet:=not CurrentUser.ScanNet;
      'R': begin
        CurrentUser.RIP:=not CurrentUser.RIP;
        SessionRIP:=CurrentUser.RIP
      end;
      'Y': CurrentUser.UseYesNo:=not CurrentUser.UseYesNo;
      'T': CurrentUser.SkipTopTen:=not CurrentUser.SkipTopTen;
      'G': begin
        CurrentUser.Naplps:=not CurrentUser.Naplps;
        SessionNaplps:=CurrentUser.Naplps
      end;
      'P': CurrentUser.QwkPacker:=Char(not Boolean(CurrentUser.QwkPacker));
    end;
    ShowOption(UpCase(Choice))
  until (UpCase(Choice)='Q') or hungupon
end;

{ Build attribute. }
function MakeAttr(Foreground, Background: Integer; Bright, Blink: Boolean): Byte;
begin
  MakeAttr:=Foreground+(Byte(Bright) shl 3)+(Background shl 4)+(Byte(Blink) shl 7)
end;

{ Update Foreground and Bright during SplitAttr. }
procedure SplitAttr(Attr: Byte; var Foreground, Background: Integer; var Bright, Blink: Boolean);
begin
  Foreground:=Attr and 7;
  Bright:=(Attr and 8)=8;
  Background:=(Attr shr 4) and 7;
  Blink:=(Attr and 128)=128
end;

{ Show color and update Description. }
procedure showcolor(Attr: Byte);
var
  Foreground, Background: Integer;  { Foreground and background for showcolor }
  Bright, Blink: Boolean;  { Bright and blink flag for showcolor }
  Description: String[30];  { Description for showcolor }
begin
  Description:='';
  SplitAttr(Attr, Foreground, Background, Bright, Blink);
  ansicolor(Attr);
  if Bright then Description:=Description+'Bright ';
  case Foreground of
    0: Description:=Description+'Black';
    1: Description:=Description+'Blue';
    2: Description:=Description+'Green';
    3: Description:=Description+'Cyan';
    4: Description:=Description+'Red';
    5: Description:=Description+'Magenta';
    6: if Bright then Description:=Description+'Yellow'
       else Description:=Description+'Brown';
    7: Description:=Description+'White'
  end;
  if Background>0 then Description:=Description+' on '+ColorNames[Background];
  if Length(Description)>23 then Description:=Copy(Description,1,23);
  Write(Description);
  for Foreground:=Length(Description) to 24 do Write(' ')
end;

{ Convert the color selection to an attribute. }
function colorval(Name: TColorPrompt): Integer;
var
  Index: Integer;  { Index into ColorNames }
begin
  colorval:=-1;
  if match(Name,'None') then colorval:=0
  else
    for Index:=0 to 8 do
      if match(Name,ColorNames[Index]) then begin
        if Index=8 then Index:=6;
        colorval:=Index;
        Exit
      end
end;

{ Call ansigotoxy from badcolor. }
procedure badcolor;
var
  Reserved: Integer;  { Reserved storage }
begin
  ansigotoxy(1,22);
  WriteLn('Invalid color!  Valid colors are:');
  Write('Black, |BBlue, |GGreen, |CCyan, |RRed, |MMagenta, |yBrown, |WWhite, and |YYellow|1.')
end;

{ Retrieve attrib and update Bright. }
procedure getattrib(Prompt: TColorPrompt; var Attr: Byte);
var
  Foreground, Background: Integer;  { Foreground and background for getattrib }
  Bright, Blink: Boolean;  { Bright and blink flag for getattrib }

  { Read color and update Selected. }
  procedure ReadColor(var Color: Integer; Name: TColorPrompt);
  var
    Selected: Integer;  { Selected from colorval }
  begin
    repeat
      ansigotoxy(1,21);
      ansiclreol;
      writestr('Enter new '+Name+' Color: *');
      if hungupon or (LastInput='') then Exit;
      Selected:=colorval(LastInput);
      if Selected=-1 then badcolor
      else Color:=Selected
    until Selected<>-1
  end;

begin
  if (TerminalEmulation<>2) and (TerminalEmulation<=3) then
    writestr('You must use ANSI, Atari VT52, or Avatar for color.  [Enter]*')
  else begin
    WriteSystemLog(3,7,'');
    SplitAttr(Attr,Foreground,Background,Bright,Blink);
    Write('Current ',Prompt,' Color: ');
    showcolor(Attr);
    if Prompt='Eight' then Write('|7  Inverse Color');
    WriteLn;
    ReadColor(Foreground,'Foreground');
    ReadColor(Background,'Background');
    ansigotoxy(1,21);
    ansiclreol;
    Write('High intensity? ');
    Bright:=GetYN(False);
    Blink:=False;
    Attr:=MakeAttr(Foreground,Background,Bright,Blink)
  end
end;

{ Update CurrentUser.SavedTermEmul and TerminalEmulation during emulation. }
procedure emulation;
begin
  WriteSystemLog(3,9,'');
  WriteLn('  [1]: VT100 / IBM ANSI Color      [2]  Avatar        (Strongly Suggested)');
  WriteLn('  [3]: VT52 Emulation              [4]  Atari VT52    (Discouraged)');
  writestr('Emulation [1-4 or N for none]:');
  if LastInput='' then Exit;
  case UpCase(LastInput[1]) of
    '1': CurrentUser.SavedTermEmul:=4;
    '2': CurrentUser.SavedTermEmul:=5;
    '3': CurrentUser.SavedTermEmul:=1;
    '4': CurrentUser.SavedTermEmul:=2;
    'N': CurrentUser.SavedTermEmul:=0;
    '5': CurrentUser.SavedTermEmul:=3
  end;
  TerminalEmulation:=CurrentUser.SavedTermEmul;
  CurrentUser.TermCharacter:=setbitl(CurrentUser.TermCharacter,4,True);
  ClearPrompt;
  ansigotoxy(1,21);
  WriteLn('These are 8-bit ASCII characters:  è¯°Î               ');
  WriteLn('They should resemble an hourglass, a right arrow, a shaded box, and a crosshair');
  Write('Do these look like they should?  ');
  CurrentUser.TermCharacter:=setbitl(CurrentUser.TermCharacter,4,GetYN(True))
end;

{ Retrieve displaylen and update Lines. }
procedure getdisplaylen;
var
  Lines: Integer;  { Lines from valu }
begin
  WriteLn('Current display length is: |3',CurrentUser.DisplayLen);
  writestr('Enter new display length:');
  if Length(LastInput)>0 then begin
    Lines:=valu(LastInput);
    if (Lines<11) or (Lines>70) then WriteLn('Invalid!')
    else CurrentUser.DisplayLen:=Lines
  end;
  Write('Do you want -More- prompts?  ');
  CurrentUser.TermCharacter:=setbitl(CurrentUser.TermCharacter,3,GetYN(False));
  setscreen(10)
end;

{ Write colorstr using tab. }
procedure writecolorstr(Prompt: TColorPrompt; Attr: Byte);
begin
  if UserBreak then Exit;
  tab(Prompt+':',9);
  showcolor(Attr);
  ansicolor(CurrentUser.Color[3])
end;

{ Show macros using ansicls. }
procedure showmacros;
var
  Index: Byte;  { Index into Macro }
begin
  ansicls;
  WriteLn;
  for Index:=1 to 3 do
    WriteLn('|1Message macro #',Index,' is currently:'#13,CurrentUser.Macro[Index]);
  WriteLn;
  WriteLn('|1')
end;

{ Retrieve macros using showmacros. }
procedure getmacros;
var
  Index: Byte;  { Index from valu }
begin
  repeat
    showmacros;
    writestr('Macro # to change [Q/Quit]:');
    if LastInput='' then begin
      WriteLn;
      Exit
    end;
    Index:=valu(LastInput[1]);
    if LastInput[1]='?' then showmacros;
    if Index>3 then Index:=0;
    if Index<1 then Index:=0;
    if Index>0 then begin
      WriteLn;
      writestr('Enter new Macro #'+StrInt(Index)+':');
      if Length(LastInput)>0 then CurrentUser.Macro[Index]:=LastInput;
      WriteLn
    end
  until (Index=0) or hungupon
end;

{ Access MAIN.CNF and GFILE.CNF. }
procedure configurenewscan;
begin
  Write(Txt(1578));
  if GetYN(False) then Write(Txt(1569));
  writestr(Txt1(1576,StrInt(CurrentUser.Dummy2))+'*');
  if (valu(LastInput)>0) and (valu(LastInput)<11) then
    CurrentUser.Dummy2:=valu(LastInput)
  else if LastInput='0' then CurrentUser.Dummy2:=0
  else LastInput:=StrInt(CurrentUser.Dummy2);
  repeat
    Write(Txt1(1570,StrInt(CurrentUser.Dummy2)));
    if exist(Setup.Conf_Dir+'MAIN.CNF') then Write(Txt1(1571,'B'));
    if exist(Setup.Conf_Dir+'GFILE.CNF') then Write(Txt1(1572,'G'));
    if exist(Setup.Conf_Dir+'PRIVATE.CNF') then Write(Txt1(1573,'P'));
    if exist(Setup.Conf_Dir+'XFER.CNF') then Write(Txt1(1574,'X'));
    writestr(Txt(1575)+'*');
    case UpCase(LastInput[1]) of
      '1','B': EditNewscan(Setup.Conf_Dir+'MAIN.CNF');
      '2','G': EditNewscan(Setup.Conf_Dir+'GFILE.CNF');
      '3','P': EditNewscan(Setup.Conf_Dir+'Private.CNF');
      '4','X': EditNewscan(Setup.Conf_Dir+'XFER.CNF');
      'Q','0': Exit
    end
  until (UpCase(LastInput[1])='0') or hungupon
end;

{ Update CurrentUser.HelpLevel during yourstatus. }
procedure yourstatus;
begin
  ansicls;
  WriteLn('User Configuration');
  Write('|5[|6A|5] |3Terminal Emulation: |3');
  case CurrentUser.SavedTermEmul of
    0: WriteLn('None');
    1: WriteLn('VT52');
    2: WriteLn('Atari ST');
    3: WriteLn('VT100');
    4: WriteLn('IBM ANSI');
    5: WriteLn('Avatar');
  end;
  Write('|5[|61|5] ');
  writecolorstr('|3Color #1',CurrentUser.Color[1]);
  Write('|5[|62|5] ');
  writecolorstr('|3Color #2',CurrentUser.Color[2]);
  WriteLn;
  Write('|5[|63|5] ');
  writecolorstr('|3Color #3',CurrentUser.Color[3]);
  Write('|5[|64|5] ');
  writecolorstr('|3Color #4',CurrentUser.Color[4]);
  WriteLn;
  Write('|5[|65|5] ');
  writecolorstr('|3Color #5',CurrentUser.Color[5]);
  Write('|5[|66|5] ');
  writecolorstr('|3Color #6',CurrentUser.Color[6]);
  WriteLn;
  Write('|5[|67|5] ');
  writecolorstr('|3Color #7',CurrentUser.Color[7]);
  Write('|5[|68|5] ');
  writecolorstr('|3Color #8',CurrentUser.Color[8]);
  WriteLn;
  Write('|5[|6D|5] |3Display Lines:|6',CurrentUser.DisplayLen);
  if bitset(CurrentUser.TermCharacter,3) then Write('|3 -More-');
  WriteLn;
  Write('|5[|6L|5] |3Linefeeds    :');
  if bitset(CurrentUser.TermCharacter,1) then WriteLn('On')
  else WriteLn('Off');
  Write('|5[|6X|5] |3Help Level   :');
  case CurrentUser.HelpLevel of
    0: CurrentUser.HelpLevel:=2;
    1: WriteLn('Expert      ');
    2: WriteLn('Intermediate');
    3: WriteLn('Novice      ');
    4: WriteLn('Beginner    ');
  else CurrentUser.HelpLevel:=2
  end;
  WriteLn('|5[|6P|5] |3Password     :CLASSIFIED');
  Write('|5[|6E|5] |3Editor       :');
  if CurrentUser.UseFSE then WriteLn('ANSI Full Screen')
  else WriteLn('Line Editor');
  WriteLn('|5[|6G|5] |3Global Newscan Configuration');
  WriteLn('|5[|6M|5] |3Macro Editor');
  WriteLn('|5[|6F|5] |3Configure Xfer Listing');
  WriteLn('|5[|6Q|5] |3Quit');
  WriteLn;
  if CurrentUser.FileList[CurrentUser.CurList]=0 then WriteLn('|7Make sure you configure your file listing!')
end;

{ Show thing and update CurrentUser.HelpLevel. }
procedure showthing(Choice: Char);
begin
  case Choice of
    'A': case CurrentUser.SavedTermEmul of
      0: printxy(30,5,'None      ');
      1: printxy(30,5,'VT52      ');
      2: printxy(30,5,'Atari ST  ');
      3: printxy(30,5,'VT100     ');
      4: printxy(30,5,'IBM ANSI  ');
      5: printxy(30,5,'Avatar    ');
    end;
    'D': if bitset(CurrentUser.TermCharacter,3) then
      printxy(30,6,StrInt(CurrentUser.DisplayLen)+' -More-')
    else
      printxy(30,6,StrInt(CurrentUser.DisplayLen)+'       ');
    'L': if bitset(CurrentUser.TermCharacter,1) then
      printxy(30,7,'Linefeeds   ')
    else
      printxy(30,7,'No Linefeeds');
    'X': case CurrentUser.HelpLevel of
      0: CurrentUser.HelpLevel:=2;
      1: printxy(30,8,'Expert      ');
      2: printxy(30,8,'Intermediate');
      3: printxy(30,8,'Novice      ');
      4: printxy(30,8,'Beginner    ');
    else CurrentUser.HelpLevel:=2
    end;
    '1': begin
      ansigotoxy(18,11);
      showcolor(CurrentUser.Color[1])
    end;
    '2': begin
      ansigotoxy(18,12);
      showcolor(CurrentUser.Color[2])
    end;
    '3': begin
      ansigotoxy(18,13);
      showcolor(CurrentUser.Color[3])
    end;
    '4': begin
      ansigotoxy(18,14);
      showcolor(CurrentUser.Color[4])
    end;
    '5': begin
      ansigotoxy(18,15);
      showcolor(CurrentUser.Color[5])
    end;
    '6': begin
      ansigotoxy(18,16);
      showcolor(CurrentUser.Color[6])
    end;
    '7': begin
      ansigotoxy(18,17);
      showcolor(CurrentUser.Color[7])
    end;
    '8': begin
      ansigotoxy(18,18);
      showcolor(CurrentUser.Color[8])
    end;
  end
end;

{ Call showthing from showit. }
procedure showit;
begin
  showthing('A');
  showthing('D');
  showthing('L');
  showthing('X');
  showthing('1');
  showthing('2');
  showthing('3');
  showthing('4');
  showthing('5');
  showthing('6');
  showthing('7');
  showthing('8')
end;

{ Update OutputLineCount during ConfigScreen. }
procedure ConfigScreen;
begin
  ansicls;
  Write('|5Ú');
  sendrepeat(#196,24);
  WriteLn(#191);
  WriteLn('|5³ |1Celerity Configuration |5³');
  Write(#192);
  sendrepeat(#196,24);
  WriteLn(#217);
  ansigotoxy(1,4);
  Write('|7Ú');
  sendrepeat(#196,42);
  Write('¿|3Ú');
  sendrepeat(#196,33);
  WriteLn(#191);
  WriteLn('|7³ [|5A|7] Terminal Emulation   :               ³|3³ Press the letter corresponding  ³');
  WriteLn('|7³ [|5D|7] Display Length       :               ³|3³ to the option to toggle or to   ³');
  WriteLn('|7³  |5 |7                                       ³|3³ change.  [|5Q|3] will quit.  Make   ³');
  WriteLn('|7³ [|5X|7] Help Level           :               ³|3³ sure you config file listings.  ³');
  WriteLn('|7ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ|3ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ');
  WriteLn('|7ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿');
  WriteLn('|7³ [|51|7] Color #1 :                           ³³                                 ³');
  WriteLn('|7³ [|52|7] Color #2 :                           ³³ [|5L|7] Language File Selection     ³');
  WriteLn('|7³ [|53|7] Color #3 :                           ³ÃÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ´');
  WriteLn('|7³ [|54|7] Color #4 :                           ³³ [|5T|7] Option Toggles              ³');
  WriteLn('|7³ [|55|7] Color #5 :                           ³³ [|5P|7] User Personal Information   ³');
  WriteLn('|7³ [|56|7] Color #6 :                           ³³ [|5G|7] Global Newscan Configure    ³');
  WriteLn('|7³ [|57|7] Color #7 :                           ³³ [|5M|7] Macro Editor                ³');
  WriteLn('|7³ [|58|7] Color #8 :                           ³³ [|5F|7] File Listing Configuration  ³');
  WriteLn('|7ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ');
  showit;
  OutputLineCount:=0
end;

{ Update HasEmulation and LastInput during configure. }
procedure configure;
var
  Choice: Char;  { Selected option }
  HasEmulation: Boolean;  { Has emulation flag for configure }
begin
  HasEmulation:=TerminalEmulation>0;
  if HasEmulation then ConfigScreen;
  repeat
    if not HasEmulation then yourstatus;
    InputLimit:=1;
    Write('|1');
    if HasEmulation then ClearPrompt;
    ansigotoxy(1,21);
    LastInput:='';
    writestr('|2User Configuration: @');
    ClearPrompt;
    ansigotoxy(1,20);
    Choice:=UpCase(LastInput[1]);
    case Choice of
      '1': getattrib('One',CurrentUser.Color[1]);
      '2': getattrib('Two',CurrentUser.Color[2]);
      '3': getattrib('Three',CurrentUser.Color[3]);
      '4': getattrib('Four',CurrentUser.Color[4]);
      '5': getattrib('Five',CurrentUser.Color[5]);
      '6': getattrib('Six',CurrentUser.Color[6]);
      '7': getattrib('Seven',CurrentUser.Color[7]);
      '8': getattrib('Eight',CurrentUser.Color[8]);
      'D': getdisplaylen;
      'A': emulation;
      'T': ToggleOptions;
      'X': begin
        Inc(CurrentUser.HelpLevel);
        if CurrentUser.HelpLevel>4 then CurrentUser.HelpLevel:=1
      end;
      'G': configurenewscan;
      'M': getmacros;
      'F': ListConfig;
      'P': PersonalInfo;
      'L': SelectLanguageAndMenu(0,0);
      'Q': begin end
    end;
    showthing(Choice);
    if Choice in ['D','F'..'G','L'..'M','P','T'] then
      if HasEmulation then ConfigScreen else yourstatus
  until (Choice='Q') or hungupon;
  WriteURec;
  ansicls;
  Bottom;
  BottomLine
end;

{ Provide a placeholder entry point for CONFIGUR. }
procedure configurdummy;
var
  Reserved: Word;  { Reserved storage }
begin
  Reserved:=0
end;

begin
end.
