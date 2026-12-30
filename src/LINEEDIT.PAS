{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit LINEEDIT;

interface

uses EditTyp;

function linereedit(var M: MessageBuffer; Offset, Size: LongInt;
  Title, Addressee: String; Width: Byte): Boolean;

implementation

uses MAINCORE, LANGTEXT, TERMIO, Vars, MSGBASE, SUBS1, GENSUBS;

function linereedit(var M: MessageBuffer; Offset, Size: LongInt;
  Title, Addressee: String; Width: Byte): Boolean;
var
  Done, EditMode: Boolean;
  CurrentLine, FirstLine, LastLine: Integer;

  procedure init;
  var I: Byte;
  begin
    linereedit:=False;
    Done:=False;
    EditMode:=False;
    CurrentLine:=M.NumLines+1;
    Write(Txt($0A32));
    Write(Txt($0A35));
    for I:=1 to Byte(M.NumLines) do Writeln(M.Text[I])
  end;

  procedure setbreak;
  begin
    clearbreak;
    AbortOutput:=True;
    dontstop:=True;
    LineEditorInput:=True;
    OutputLineCount:=0
  end;

  function msgisblank: Boolean;
  begin
    msgisblank:=M.NumLines=0
  end;

  function getrange: Boolean;
  begin
    parserange(M.NumLines,FirstLine,LastLine);
    getrange:=FirstLine<>0
  end;

  function getlinenum(Action: MStr): Boolean;
  begin
    writestr(Txt1($0A38,Action));
    FirstLine:=valu(LastInput);
    LastLine:=FirstLine;
    if (FirstLine>=1) and (FirstLine<=M.NumLines) then
      getlinenum:=True
    else begin
      getlinenum:=False;
      Write(Txt($0A3B))
    end
  end;

  procedure inslines(First, Last: Integer);
  var Count, I: Integer;
  begin
    Count:=Last-First+1;
    M.NumLines:=M.NumLines+Count;
    for I:=M.NumLines downto Last+1 do M.Text[I]:=M.Text[I-Count]
  end;

  procedure dellines(First, Last: Integer);
  var Count, I: Integer;
  begin
    Count:=Last-First+1;
    M.NumLines:=M.NumLines-Count;
    for I:=First to M.NumLines do M.Text[I]:=M.Text[I+Count]
  end;

  procedure insertline;
  var Unused: Integer;
  begin
    if M.NumLines=MaxMessageSize then Exit;
    inslines(CurrentLine,CurrentLine);
    M.Text[CurrentLine]:=LastInput;
    CurrentLine:=CurrentLine+1
  end;

  function iseditcommand: Boolean;
  begin
    iseditcommand:=(LastInput[1]='/') and (Length(LastInput)>0)
  end;

  function userissure: Boolean;
  begin
    Write(Txt($0A3E));
    userissure:=GetYN(False)
  end;

  procedure topofmsg;
  begin
    Write(Txt($0A41))
  end;

  procedure abortmes;
  begin
    Done:=userissure
  end;

  procedure backline;
  begin
    if M.NumLines<1 then topofmsg
    else begin
      Write(Txt($0A45));
      CurrentLine:=CurrentLine-1;
      dellines(CurrentLine,CurrentLine)
    end
  end;

  procedure continuemes;
  begin
    Write(Txt($0A48));
    CurrentLine:=M.NumLines+1;
    EditMode:=False
  end;

  procedure deletelines;
  begin
    if not getrange then Exit;
    if (FirstLine=1) and (LastLine=M.NumLines) then begin
      Write(Txt($0A3E));
      if not GetYN(False) then Exit
    end;
    dellines(FirstLine,LastLine)
  end;

  procedure seteditmode;
  begin
    EditMode:=True
  end;

  procedure fixline;
  var Unused: LStr;
  begin
    if not getlinenum('fix') then Exit;
    setbreak;
    LineEditorInput:=False;
    InputLimit:=Width;
    PreserveLeadingSpaces:=True;
    writestr(Txt1($0A4D,M.Text[FirstLine]));
    if Length(LastInput)<>0 then M.Text[FirstLine]:=LastInput;
    continuemes
  end;

  procedure quotemes(Mode: Byte);
  var
    Source: MessageBuffer;
    I, First, Last: Byte;
    Preview: LStr;
    DisplayWidth, Count: Word;
    Reserved: array[1..3] of Byte;
    Quoted: MessageBuffer;
  begin
    if (Size<0) or (Offset=0) then begin
      Writeln(Txt($525));
      Exit
    end;
    if (Mode<1) or (Mode>3) then Mode:=1;
    LoadMsg(Size,Offset,Title,Quoted,Boolean(Mode));
    DisplayWidth:=80;
    if Quoted.NumLines=0 then begin
      Write(Txt($525));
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
    Write(Txt($527));
    writestr(Txt($528)+'*');
    First:=valu(LastInput);
    if (First<1) or (First>Source.NumLines) then Exit;
    writestr(Txt($529)+'*');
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

  procedure insertlines;
  begin
    if not getlinenum('insert before') then continuemes;
    CurrentLine:=FirstLine
  end;

  procedure listmes;
  var
    I, First, Last: Integer;
    ShowNumbers: Boolean;
  begin
    if msgisblank then Exit;
    parserange(M.NumLines,First,Last);
    if First=0 then Exit;
    Write(Txt($0A50));
    ShowNumbers:=GetYN(False);
    for I:=First to Last do begin
      if ShowNumbers then Writeln(I,':');
      Writeln(M.Text[I]);
      if UserBreak then Exit
    end
  end;

  procedure centerline;
  var Spaces: LStr;
  begin
    FillChar(Spaces[1],80,' ');
    if EditMode then begin
      setbreak;
      InputLimit:=Width;
      LineEditorInput:=False;
      writestr(Txt($0A53)+'*')
    end else Delete(LastInput,1,1);
    while (Length(LastInput)>0) and (LastInput[1]=' ') do Delete(LastInput,1,1);
    if Length(LastInput)=0 then Exit;
    Spaces[0]:=Chr((Width-Length(LastInput)) div 2);
    LastInput:=Spaces+LastInput;
    insertline
  end;

  procedure clearmes;
  begin
    if userissure then begin
      Write(Txt($0A32));
      M.NumLines:=0;
      CurrentLine:=1
    end
  end;

  procedure searchandreplace;
  var
    SearchText, Replacement: LStr;
    Line: ^LStr;
    Ask: Boolean;
    LineNumber, Column, SearchLength, MaxColumn: Integer;

    procedure replace;
    var NewText, OldText: LStr;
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

    procedure maybereplace;
    var I: Integer;
    begin
      if Ask then begin
        Writeln(LineNumber,':',Line^);
        for I:=1 to Column-1 do Write(' ');
        for I:=1 to SearchLength do Write('^');
        Writeln;
        Write(Txt($0A57));
        if not GetYN(True) then Exit
      end;
      replace
    end;

  begin
    if msgisblank then Exit;
    writestr(Txt($0A5A)+'*');
    if Length(LastInput)=0 then Exit;
    SearchText:=UpString(LastInput);
    SearchLength:=Length(LastInput);
    writestr(Txt($0A5D)+'*');
    Replacement:=LastInput;
    if Length(LastInput)>25 then Exit;
    Write(Txt($0A60));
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
    Write(Txt($0A63))
  end;

  procedure savemes;
  begin
    Done:=True;
    if M.NumLines<>0 then begin
      Write(Txt($0A66));
      linereedit:=True
    end
  end;

  procedure edithelp;
  begin
    Write(Txt($0A33));
    EditMode:=True
  end;

  procedure editcommand;
  var Key: Char;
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

  procedure editcommands;
  begin
    editcommand;
    while EditMode and not Done do begin
      writestr(Txt($0A69)+'*');
      if hungupon then Done:=True else editcommand
    end
  end;

  procedure getline;
  begin
    ChatOutputMarker:=$0A48;
    setbreak;
    LastInput:='/E';
    if M.NumLines=MaxMessageSize then begin
      Write(Txt($0A6D));
      Exit
    end;
    if hungupon then Exit;
    if M.NumLines>=MaxMessageSize-5 then
      Write(Txt1($0A70,StrInt(MaxMessageSize-M.NumLines)));
    if M.NumLines+1<CurrentLine then CurrentLine:=M.NumLines+1;
    InputLimit:=Width;
    getstr(1);
    if LastInput=^H then begin
      if CurrentLine>1 then begin
        Write(Txt($0A73));
        CurrentLine:=CurrentLine-1;
        ChainedInput:=M.Text[CurrentLine];
        dellines(CurrentLine,CurrentLine)
      end else topofmsg
    end else if not iseditcommand then insertline
  end;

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
