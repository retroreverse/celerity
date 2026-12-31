{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit LANGSEL;
{The language and menu selector uses Celerity's published LANGFILE.DAT record.}

interface

uses Dos, Records, Vars, SUBS1, ACS, GENSUBS, MAINCORE, LANGTEXT, TERMIO;

procedure SelectLanguageAndMenu(LanguageChoice, MenuChoice: Integer);

implementation

{ Select language and menu using langfile.dat. }
procedure SelectLanguageAndMenu(LanguageChoice, MenuChoice: Integer);
var
  Entry: LangRec;  { Data written to Index }
  Index: File of LangRec;  { File opened using Setup.Language_Dir }
  Err, Choice: Word;  { Error and choice for SelectLanguageAndMenu }
  ColorFile: File;  { File opened using Entry.LangPath }
  LastWritten: LongInt;  { Last written for SelectLanguageAndMenu }
  Colors: array[1..8] of Byte;  { Data read from ColorFile }

  { List choices using language.bbs and menus.bbs. }
  procedure ListChoices(ListLanguage, ListMenus: Boolean);
  var
    I: Word;
  begin
    ansicls;
    if ListLanguage then
      if exist(Setup.Language_Dir+'language.bbs') then begin
        printfile(Setup.Language_Dir+'language.bbs');
        Exit
      end;
    if ListMenus then
      if exist(Setup.Language_Dir+'menus.bbs') then begin
        printfile(Setup.Language_Dir+'menus.bbs');
        Exit
      end;
    for I:=1 to FileSize(Index) do begin
      Seek(Index,I-1);
      Read(Index,Entry);
      if check_ACS(CurrentUser,StatusBaud,Setup.BBSNode,TimeLeft,Entry.AccessCode) and
         ((ListLanguage and (Entry.LangPath<>'')) or
          (ListMenus and (Entry.MenuPath<>''))) then
        if CurrentUser.LangSelect=I then Writeln('[',I,']  ',Entry.Intro)
        else Writeln(' ',I,'   ',Entry.Intro)
    end
  end;

begin
  ClearTextCache;
  Assign(Index,Setup.Language_Dir+'langfile.dat');
  Err:=ResetFile(File(Index),SizeOf(LangRec),2);
  if LanguageChoice>0 then GetFTime(Index,LastWritten);
  if Err=2 then begin
    Rewrite(Index);
    Entry.Intro:='Celerity Default Set';
    Entry.LangPath:=Setup.Language_Dir+'language';
    Entry.MenuPath:=Setup.Language_Dir+'menu';
    for Choice:=1 to 5 do Entry.Archives[Choice]:='';
    for Choice:=1 to 5 do Entry.ArchDesc[Choice]:='';
    Entry.AccessCode:='';
    Entry.DisplayLines:=25;
    Entry.DisplayCols:=80;
    Entry.Ascii7:=True;
    Entry.Ascii8:=True;
    Entry.ANSI:=True;
    Entry.Avatar:=False;
    Entry.Vt52:=False;
    Entry.Vt52Atari:=False;
    Entry.Vt100:=False;
    Entry.Iemsi:=False;
    Entry.Naplps:=False;
    Entry.Rip:=False;
    Entry.Dummy1:=False;
    Entry.Dummy2:=False;
    Entry.Dummy3:=False;
    Entry.Dummy4:=False;
    Entry.Dummy5:=False;
    Write(Index,Entry);
    close(Index);
    LanguagePath:=Entry.LangPath;
    Writeln('Defining new language file');
    Exit
  end;
  Seek(Index,0);
  Read(Index,Entry);
  LanguagePath:=Entry.LangPath;
  MenuPath:=Entry.MenuPath;
  if (LanguageChoice<0) and (MenuChoice<0) then begin
    close(Index);
    Exit
  end;

  if LanguageChoice=0 then begin
    ListChoices(True,False);
    writestr('Choose the language file you wish to use: *');
    Choice:=valu(LastInput);
    if (Choice<1) or (Choice>FileSize(Index)) then Choice:=1
  end else Choice:=LanguageChoice;
  Seek(Index,Word(Choice-1));
  Read(Index,Entry);
  if (check_ACS(CurrentUser,StatusBaud,Setup.BBSNode,TimeLeft,Entry.AccessCode) and
      (Entry.LangPath<>'') and exist(Entry.LangPath+'.LNI')) or (Choice=1) then begin
    LanguagePath:=Entry.LangPath;
    CurrentUser.LangSelect:=Choice;
    Write(Txt(2));
    if LanguageChoice=0 then begin
      Write('Load colors associated with this language file?  ');
      if GetYN(False) then begin
        Assign(ColorFile,Entry.LangPath+'.LNI');
        Err:=ResetFile(ColorFile,1,2);
        BlockRead(ColorFile,Colors,SizeOf(Colors));
        close(ColorFile);
        for Choice:=1 to 8 do CurrentUser.Color[Choice]:=Colors[Choice]
      end
    end
  end;

  if MenuChoice=0 then begin
    ListChoices(False,True);
    writestr('Choose the Menu file you wish to use: *');
    Choice:=valu(LastInput);
    if (Choice<1) or (Choice>FileSize(Index)) then Choice:=1
  end else Choice:=MenuChoice;
  Seek(Index,Word(Choice-1));
  Read(Index,Entry);
  close(Index);
  if (check_ACS(CurrentUser,StatusBaud,Setup.BBSNode,TimeLeft,Entry.AccessCode) and
      (Entry.MenuPath<>'') and exist(Entry.MenuPath+'.DSI')) or (Choice=1) then begin
    MenuPath:=Entry.MenuPath;
    CurrentUser.MenuSelect:=Choice;
    Write(Txt(5002))
  end
end;

end.
