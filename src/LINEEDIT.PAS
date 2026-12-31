{ Line editing and input state. }
{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit LINEEDIT;

interface

uses EditTyp;

function linereedit(var M: MessageBuffer; Offset, Size: LongInt;
  Title, Addressee: String; Width: Byte): Boolean;

implementation

uses MAINCORE, LANGTEXT, TERMIO, Vars, MSGBASE, SUBS1, GENSUBS;

{ Edit the supplied line interactively. }
function linereedit(var M: MessageBuffer; Offset, Size: LongInt;
  Title, Addressee: String; Width: Byte): Boolean;
var
  Done, EditMode: Boolean;  { Done and edit mode flag for linereedit }
  CurrentLine, FirstLine, LastLine: Integer;  { Current line, first line and last line for linereedit }

  { Update linereedit and EditMode for linereedit. }
  procedure init;
  var I: Byte;
  begin
    linereedit:=False;
    Done:=False;
    EditMode:=False;
    CurrentLine:=M.NumLines+1;
    Write(Txt(2610));
    Write(Txt(2613));
    for I:=1 to Byte(M.NumLines) do Writeln(M.Text[I])
  end;

  { Set break and update AbortOutput. }
  procedure setbreak;
  begin
    clearbreak;
    AbortOutput:=True;
    dontstop:=True;
    LineEditorInput:=True;
    OutputLineCount:=0
  end;

  { Test whether M.NumLines = 0. }
  function msgisblank: Boolean;
  begin
    msgisblank:=M.NumLines=0
  end;

  { Test whether FirstLine <> 0. }
  function getrange: Boolean;
  begin
    parserange(M.NumLines,FirstLine,LastLine);
    getrange:=FirstLine<>0
  end;

  { Retrieve linenum and update FirstLine. }
  function getlinenum(Action: MStr): Boolean;
  begin
    writestr(Txt1(2616,Action));
    FirstLine:=valu(LastInput);
    LastLine:=FirstLine;
    if (FirstLine>=1) and (FirstLine<=M.NumLines) then
      getlinenum:=True
    else begin
      getlinenum:=False;
      Write(Txt(2619))
    end
  end;

  { Update M.NumLines for linereedit. }
  procedure inslines(First, Last: Integer);
  var Count, I: Integer;  { Count and i for inslines }
  begin
    Count:=Last-First+1;
    M.NumLines:=M.NumLines+Count;
    for I:=M.NumLines downto Last+1 do M.Text[I]:=M.Text[I-Count]
  end;

  { Update M.NumLines for linereedit. }
  procedure dellines(First, Last: Integer);
  var Count, I: Integer;  { Count and i for dellines }
  begin
    Count:=Last-First+1;
    M.NumLines:=M.NumLines-Count;
    for I:=First to M.NumLines do M.Text[I]:=M.Text[I+Count]
  end;

  { Insert line and update CurrentLine. }
  procedure insertline;
  var Unused: Integer;
  begin
    if M.NumLines=MaxMessageSize then Exit;
    inslines(CurrentLine,CurrentLine);
    M.Text[CurrentLine]:=LastInput;
    CurrentLine:=CurrentLine+1
  end;

  { Evaluate iseditcommand using LastInput. }
  function iseditcommand: Boolean;
  begin
    iseditcommand:=(LastInput[1]='/') and (Length(LastInput)>0)
  end;

  { Return the result of GetYN. }
  function userissure: Boolean;
  begin
    Write(Txt(2622));
    userissure:=GetYN(False)
  end;

  { Write output for linereedit. }
  procedure topofmsg;
  begin
    Write(Txt(2625))
  end;

  { Handle abortmes using Done and userissure. }
  procedure abortmes;
  begin
    Done:=userissure
  end;

  { Update CurrentLine for linereedit. }
  procedure backline;
  begin
    if M.NumLines<1 then topofmsg
    else begin
      Write(Txt(2629));
      CurrentLine:=CurrentLine-1;
      dellines(CurrentLine,CurrentLine)
    end
  end;

  { Update CurrentLine and EditMode for linereedit. }
  procedure continuemes;
  begin
    Write(Txt(2632));
    CurrentLine:=M.NumLines+1;
    EditMode:=False
  end;

  { Delete lines using dellines. }
  procedure deletelines;
  begin
    if not getrange then Exit;
    if (FirstLine=1) and (LastLine=M.NumLines) then begin
      Write(Txt(2622));
      if not GetYN(False) then Exit
    end;
    dellines(FirstLine,LastLine)
  end;

  { Set editmode. }
  procedure seteditmode;
  begin
    EditMode:=True
  end;

  { Update LineEditorInput and PreserveLeadingSpaces for linereedit. }
  procedure fixline;
  var Unused: LStr;
  begin
    if not getlinenum('fix') then Exit;
    setbreak;
    LineEditorInput:=False;
    InputLimit:=Width;
    PreserveLeadingSpaces:=True;
    writestr(Txt1(2637,M.Text[FirstLine]));
    if Length(LastInput)<>0 then M.Text[FirstLine]:=LastInput;
    continuemes
  end;

  { Update Mode and DisplayWidth for linereedit. }
  procedure quotemes(Mode: Byte);
  var
    Source: MessageBuffer;  { Source for quotemes }
    I, First, Last: Byte;  { I, first and last for quotemes }
    Preview: LStr;  { Preview for quotemes }
    DisplayWidth, Count: Word;  { Display width and count for quotemes }
    Reserved: array[1..3] of Byte;  { Reserved storage }
    Quoted: MessageBuffer;  { Quoted for quotemes }
  begin
    if (Size<0) or (Offset=0) then begin
      Writeln(Txt(1317));
      Exit
    end;
    if (Mode<1) or (Mode>3) then Mode:=1;
    LoadMsg(Size,Offset,Title,Quoted,Boolean(Mode));
    DisplayWidth:=80;
    if Quoted.NumLines=0 then begin
      Write(Txt(1317));
      Exit
    end;
    Source:=Quoted;
    ansicls;
    for I:=1 to Byte(Source.NumLines) do begin
      Preview:='|1'+Copy(StrInt(I)+blankline,1,2)+'>|2'+Source.Text[I];
      if PipeLength(Preview)>=DisplayWidth then Count:=DisplayWidth-1
      else Count:=Length(Preview);
      Writeln(Copy(Preview,1,Count))
    end;
    Writeln;
    Write(Txt(1319));
    writestr(Txt(1320)+'*');
    First:=valu(LastInput);
    if (First<1) or (First>Source.NumLines) then Exit;
    writestr(Txt(1321)+'*');
    Last:=valu(LastInput);
    if Last>Source.NumLines then Last:=Source.NumLines;
    if Last=0 then Last:=First;
    if Last-First>16 then Last:=First+16;
    if Length(QuoteFormats[Mode].Header)<>0 then begin
      M.NumLines:=CurrentLine;
      Inc(CurrentLine);
      Preview:=QuoteFormats[Mode].Header;
      if Pos('%1',Preview)>0 then begin
        Preview:=Copy(QuoteFormats[Mode].Header,1,Pos('%1',QuoteFormats[Mode].Header)-1);
        Preview:=Preview+Addressee+Copy(QuoteFormats[Mode].Header,
          Pos('%1',QuoteFormats[Mode].Header)+2,
          Length(QuoteFormats[Mode].Header)-Pos('%1',QuoteFormats[Mode].Header)+2)
      end;
      M.Text[CurrentLine]:=Preview;
      Writeln(M.Text[CurrentLine]);
      M.NumLines:=CurrentLine;
      Inc(CurrentLine)
    end;
    for I:=First to Last do begin
      Preview:=QuoteFormats[Mode].Prefix;
      if Pos('%2',Preview)>0 then begin
        Preview:=Copy(QuoteFormats[Mode].Prefix,1,Pos('%2',QuoteFormats[Mode].Prefix)-1);
        Preview:=Preview+Addressee[1];
        if Pos(' ',Addressee)>0 then
          Preview:=Preview+Addressee[Pos(' ',Addressee)+1]
        else Preview:=Preview+Addressee[2];
        Preview:=Preview+Copy(QuoteFormats[Mode].Prefix,Pos('%2',QuoteFormats[Mode].Prefix)+2,
          Length(QuoteFormats[Mode].Prefix)-Pos('%2',QuoteFormats[Mode].Prefix)+2)
      end;
      M.Text[CurrentLine]:=Preview+Copy(Source.Text[I],1,Length(Source.Text[I]));
      Writeln(M.Text[CurrentLine]);
      M.NumLines:=CurrentLine;
      Inc(CurrentLine)
    end;
    if Length(QuoteFormats[Mode].Footer)<>0 then begin
      M.NumLines:=CurrentLine;
      M.Text[CurrentLine]:=QuoteFormats[Mode].Footer;
      Writeln(M.Text[CurrentLine])
    end;
    Inc(CurrentLine)
  end;

  { Insert lines and update CurrentLine. }
  procedure insertlines;
  begin
    if not getlinenum('insert before') then continuemes;
    CurrentLine:=FirstLine
  end;

  { List mes and update ShowNumbers. }
  procedure listmes;
  var
    I, First, Last: Integer;  { I, first and last for listmes }
    ShowNumbers: Boolean;  { Show numbers from GetYN }
  begin
    if msgisblank then Exit;
    parserange(M.NumLines,First,Last);
    if First=0 then Exit;
    Write(Txt(2640));
    ShowNumbers:=GetYN(False);
    for I:=First to Last do begin
      if ShowNumbers then Writeln(I,':');
      Writeln(M.Text[I]);
      if UserBreak then Exit
    end
  end;

  { Update LineEditorInput and LastInput for linereedit. }
  procedure centerline;
  var Spaces: LStr;  { Spaces for centerline }
  begin
    FillChar(Spaces[1],80,' ');
    if EditMode then begin
      setbreak;
      InputLimit:=Width;
      LineEditorInput:=False;
      writestr(Txt(2643)+'*')
    end else Delete(LastInput,1,1);
    while (Length(LastInput)>0) and (LastInput[1]=' ') do Delete(LastInput,1,1);
    if Length(LastInput)=0 then Exit;
    Spaces[0]:=Chr((Width-Length(LastInput)) div 2);
    LastInput:=Spaces+LastInput;
    insertline
  end;

  { Clear mes and update M.NumLines. }
  procedure clearmes;
  begin
    if userissure then begin
      Write(Txt(2610));
      M.NumLines:=0;
      CurrentLine:=1
    end
  end;

  { Search andreplace and update SearchText. }
  procedure searchandreplace;
  var
    SearchText, Replacement: LStr;  { Search text and replacement for searchandreplace }
    Line: ^LStr;  { Line from Addr }
    Ask: Boolean;  { Ask from GetYN }
    LineNumber, Column, SearchLength, MaxColumn: Integer;  { Line number, column, search length and maximum column for searchandreplace }

    { Update OldText and NewText for searchandreplace. }
    procedure replace;
    var NewText, OldText: LStr;  { New text and old text for replace }
    begin
      OldText:=Copy(Line^,Column,SearchLength);
      NewText:=Replacement;
      if Length(NewText)>0 then
        if OldText[1] in ['A'..'Z'] then NewText[1]:=UpCase(NewText[1]);
      Delete(Line^,Column,SearchLength);
      while Length(Line^)+Length(NewText)>Width do Line^[0]:=Pred(Line^[0]);
      Insert(NewText,Line^,Column);
      Column:=Length(NewText)+Column-1
    end;

    { Call replace for searchandreplace. }
    procedure maybereplace;
    var I: Integer;
    begin
      if Ask then begin
        Writeln(LineNumber,':',Line^);
        for I:=1 to Column-1 do Write(' ');
        for I:=1 to SearchLength do Write('^');
        Writeln;
        Write(Txt(2647));
        if not GetYN(True) then Exit
      end;
      replace
    end;

  begin
    if msgisblank then Exit;
    writestr(Txt(2650)+'*');
    if Length(LastInput)=0 then Exit;
    SearchText:=UpString(LastInput);
    SearchLength:=Length(LastInput);
    writestr(Txt(2653)+'*');
    Replacement:=LastInput;
    if Length(LastInput)>25 then Exit;
    Write(Txt(2656));
    Ask:=GetYN(True);
    MaxColumn:=Length(Line^)-SearchLength+1;
    for LineNumber:=1 to M.NumLines do begin
      Line:=Addr(M.Text[LineNumber]);
      MaxColumn:=Length(Line^)-SearchLength+1;
      Column:=0;
      while Column<MaxColumn do begin
        Column:=Column+1;
        if match(SearchText,Copy(Line^,Column,SearchLength)) then maybereplace;
        MaxColumn:=Length(Line^)-SearchLength+1
      end
    end;
    Write(Txt(2659))
  end;

  { Save mes and update linereedit. }
  procedure savemes;
  begin
    Done:=True;
    if M.NumLines<>0 then begin
      Write(Txt(2662));
      linereedit:=True
    end
  end;

  { Edit help and update EditMode. }
  procedure edithelp;
  begin
    Write(Txt(2611));
    EditMode:=True
  end;

  { Edit command and update EditMode. }
  procedure editcommand;
  var Key: Char;  { Key for editcommand }
  begin
    while iseditcommand and (Length(LastInput)>0) do Delete(LastInput,1,1);
    if Length(LastInput)=0 then begin
      EditMode:=True;
      Exit
    end;
    Key:=UpCase(LastInput[1]);
    case Key of
      'A': abortmes;
      'B': backline;
      'C': continuemes;
      'D': deletelines;
      'E': seteditmode;
      'F': fixline;
      'I': insertlines;
      'L': listmes;
      'M': centerline;
      'N': clearmes;
      'Q': if Length(LastInput)>1 then quotemes(valu(LastInput[2]))
           else quotemes(1);
      'R': searchandreplace;
      'S': savemes;
      else edithelp
    end
  end;

  { Edit commands using editcommand. }
  procedure editcommands;
  begin
    editcommand;
    while EditMode and not Done do begin
      writestr(Txt(2665)+'*');
      if hungupon then Done:=True else editcommand
    end
  end;

  { Retrieve line and update ChatOutputMarker. }
  procedure getline;
  begin
    ChatOutputMarker:=2632;
    setbreak;
    LastInput:='/E';
    if M.NumLines=MaxMessageSize then begin
      Write(Txt(2669));
      Exit
    end;
    if hungupon then Exit;
    if M.NumLines>=MaxMessageSize-5 then
      Write(Txt1(2672,StrInt(MaxMessageSize-M.NumLines)));
    if M.NumLines+1<CurrentLine then CurrentLine:=M.NumLines+1;
    InputLimit:=Width;
    getstr(1);
    if LastInput=^H then begin
      if CurrentLine>1 then begin
        Write(Txt(2675));
        CurrentLine:=CurrentLine-1;
        ChainedInput:=M.Text[CurrentLine];
        dellines(CurrentLine,CurrentLine)
      end else topofmsg
    end else if not iseditcommand then insertline
  end;

  { Retrieve lines and update LastInput. }
  procedure getlines;
  begin
    repeat
      getline
    until hungupon or iseditcommand or (M.NumLines=MaxMessageSize);
    if not iseditcommand then LastInput:='/'
  end;

begin
  init;
  repeat
    getlines;
    editcommands
  until Done;
  if (CurrentUser.Signature<>'') and (Width=79) and not M.Anon then begin
    Inc(M.NumLines);
    M.Text[M.NumLines]:=CurrentUser.Signature
  end
end;

begin
end.
