{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit FSCHAT;
{Full-screen sysop chat, derived from the CHATSTUF screen editor.}

interface

procedure FullScreenChat;

implementation

uses Crt, Vars, CALLOG, USERRET, SUBS1, WINDOWS, GENSUBS, LANGTEXT, TERMIO, MODEM;

{ Update SavedOutputMarker and SavedParam during FullScreenChat. }
procedure FullScreenChat;
var
  K: Char;
  SavedMinutes: LongInt;  { Saved minutes for FullScreenChat }
  SavedParam: String;  { Saved param for FullScreenChat }
  Reserved: Word;  { Reserved storage }
  Width: Integer;  { Horizontal extent }
  Quit, CarrierLost, FromKeyboard: Boolean;  { Quit, carrier lost and from keyboard flag for FullScreenChat }
  SysopColumn, SysopRow, CallerColumn, CallerRow: Byte;  { Sysop column, sysop row, caller column and caller row for FullScreenChat }
  CurrentColor, NextColor: Byte;  { Current color and next color for FullScreenChat }
  Initializing: Boolean;  { Initializing flag for FullScreenChat }
  SysopLine, CallerLine: String[80];  { Sysop line and caller line for FullScreenChat }
  SavedOutputMarker: LongInt;  { Saved output marker for FullScreenChat }

  { Initialize panes and update SysopColumn. }
  procedure InitPanes;
  begin
    SysopColumn:=1;
    SysopRow:=5;
    CallerColumn:=1;
    CallerRow:=14;
    CurrentColor:=1;
    NextColor:=1;
    Initializing:=False;
    SysopLine:='';
    CallerLine:=''
  end;

  { Move cursor using ansigotoxy. }
  procedure MoveCursor(X,Y: Byte);
  begin
    ansigotoxy(X,Y)
  end;

  { Clear panes using MoveCursor. }
  procedure ClearPanes;
  var I: Byte;
  begin
    for I:=4 to 22 do begin
      MoveCursor(1,I);
      ansiclreol
    end
  end;

  { Set color and update NextColor. }
  procedure SetColor;
  begin
    if FromKeyboard then NextColor:=CurrentUser.Color[2]
    else NextColor:=CurrentUser.Color[4];
    if CurrentColor<>NextColor then CurrentColor:=NextColor
  end;

  { Draw divider using MoveCursor. }
  procedure DrawDivider;
  var Reserved: array[1..256] of Byte;  { Reserved storage }
  begin
    MoveCursor(1,13);
    Write(Txt5(1442,systemname,'2.04',
      timestr(now),OnlineName,RegisteredSysop))
  end;

  { Clear pane and update First. }
  procedure ClearPane(Side: Byte);
  var I, First, Last: Byte;  { I, first and last for ClearPane }
  begin
    First:=4;
    Last:=12;
    if Side=1 then begin
      First:=First+10;
      Last:=Last+10
    end;
    for I:=First to Last do begin
      MoveCursor(1,I);
      ansiclreol
    end;
    MoveCursor(1,First);
    DrawDivider
  end;

  { Update Cut and Wrapped for FullScreenChat. }
  procedure WordWrap(Side: Byte);
  var
    I, Reserved1, Reserved2, Reserved3, Reserved4: Byte;  { I, reserved1, reserved2, reserved3 and reserved4 for WordWrap }
    Wrapped: String[80];  { Wrapped for WordWrap }
    Cut: Byte;  { Cut for WordWrap }
    Done: Boolean;  { Signals completion of the loop }
  begin
    Done:=False;
    Cut:=0;
    Wrapped:='';
    I:=80;
    if Side=0 then begin
      if Pos(' ',SysopLine)<=0 then begin
        Writeln;
        SysopLine:='';
        SysopColumn:=1;
        Inc(SysopRow);
        Exit
      end;
      repeat
        if not Done and (Copy(SysopLine,I,1)=' ') then Cut:=I;
        if (Cut>0) and not Done then begin
          Wrapped:=Copy(SysopLine,I+1,255);
          ansicolor(CurrentUser.Color[2]);
          MoveCursor(Cut,SysopRow);
          Write(#27'[K');
          Inc(SysopRow);
          SysopColumn:=1;
          MoveCursor(SysopColumn,SysopRow);
          Write(Copy(SysopLine,Cut+1,80-Cut));
          SysopColumn:=Length(Copy(SysopLine,Cut+1,80-Cut))+1;
          MoveCursor(SysopColumn,SysopRow);
          Dec(SysopRow);
          Done:=True
        end;
        Dec(I)
      until I=1;
      SysopLine:=Wrapped
    end;
    if Side=1 then begin
      if Pos(' ',CallerLine)<=0 then begin
        Writeln;
        Inc(CallerRow);
        CallerColumn:=0;
        CallerLine:='';
        Exit
      end;
      Done:=False;
      Cut:=0;
      Wrapped:='';
      I:=80;
      repeat
        if not Done and (Copy(CallerLine,I,1)=' ') then Cut:=I;
        if (Cut>0) and not Done then begin
          Wrapped:=Copy(CallerLine,I+1,255);
          ansicolor(CurrentUser.Color[4]);
          MoveCursor(Cut,CallerRow);
          Write(#27'[K');
          Inc(CallerRow);
          CallerColumn:=1;
          MoveCursor(CallerColumn,CallerRow);
          Write(Copy(CallerLine,Cut+1,80-Cut));
          CallerColumn:=Length(Copy(CallerLine,Cut+1,80-Cut))+1;
          MoveCursor(CallerColumn,CallerRow);
          Dec(CallerRow);
          Done:=True
        end;
        Dec(I)
      until I=1;
      CallerLine:=Wrapped
    end
  end;

  { Update SysopRow and SysopColumn for FullScreenChat. }
  procedure AdvanceCursor;
  begin
    if FromKeyboard then begin
      if (SysopColumn=80) and (SysopRow<12) then begin
        WordWrap(0);
        Inc(SysopRow)
      end;
      if ((SysopRow=12) and (SysopColumn=80)) or (SysopRow>12) then begin
        ClearPane(0);
        SysopRow:=4;
        SysopColumn:=1;
        MoveCursor(SysopColumn,SysopRow);
        ansicolor(CurrentUser.Color[2]);
        Write(SysopLine);
        MoveCursor(80-Length(SysopLine)+1,SysopRow);
        WordWrap(0);
        Inc(SysopRow);
        MoveCursor(SysopColumn,SysopRow)
      end;
      MoveCursor(SysopColumn,SysopRow);
      Inc(SysopColumn)
    end;
    if not FromKeyboard then begin
      if (CallerColumn=80) and (CallerRow<22) then begin
        WordWrap(1);
        Inc(CallerRow)
      end;
      if ((CallerRow=22) and (CallerColumn=80)) or (CallerRow>22) then begin
        ClearPane(1);
        CallerRow:=14;
        CallerColumn:=1;
        MoveCursor(CallerColumn,CallerRow);
        ansicolor(CurrentUser.Color[4]);
        Write(CallerLine);
        MoveCursor(80-Length(CallerLine)+1,CallerRow);
        WordWrap(1);
        Inc(CallerRow);
        MoveCursor(CallerColumn,CallerRow)
      end;
      MoveCursor(CallerColumn,CallerRow);
      Inc(CallerColumn)
    end
  end;

  { Update SysopLine and CallerLine for FullScreenChat. }
  procedure TypedChar(C: Char);
  begin
    if UseSplitChat then AdvanceCursor;
    if FromKeyboard then SysopLine:=SysopLine+C
    else if not FromKeyboard then CallerLine:=CallerLine+C;
    if FromKeyboard then ansicolor(CurrentUser.Color[2])
    else ansicolor(CurrentUser.Color[4]);
    Write(C)
  end;

begin
  SavedOutputMarker:=ChatOutputMarker;
  SavedParam:=Params[1];
  ansicls;
  while KeyPressed do K:=ReadKey;
  setnodestatus(9);
  WriteSystemLog(1,9,'');
  CarrierLost:=False;
  ChatMode:=False;
  SavedMinutes:=TimeLeft;
  if CurrentUser.AutoChatCall then begin
    CurrentUser.AutoChatCall:=False;
    WriteURec
  end;
  Width:=80;
  clearbreak;
  AbortOutput:=True;
  GotoXY(1,1);
  TextAttr:=Setup.SysopToolColor;
  ClrEol;
  GotoXY(1,31);
  Write(TxtUsr(1440));
  TextColor(7);
  TextBackground(0);
  GotoXY(1,10);
  InitPanes;
  ClearPanes;
  DrawDivider;
  MoveCursor(1,4);
  Write(Txt1(1448,Setup.Appear));
  MoveCursor(1,5);
  Quit:=False;
  repeat
    OutputLineCount:=0;
    repeat until keyhit or (Carrier and (NumChars>0)) or not Carrier;
    FromKeyboard:=keyhit;
    InGetStr:=True;
    Read(DirectIn,K);
    if K=#127 then K:=#8;
    case K of
      #8:
        begin
          if (SysopColumn>0) and FromKeyboard then begin
            ModemInLock:=True;
            Dec(SysopColumn);
            MoveCursor(SysopColumn,SysopRow);
            Write(' ');
            MoveCursor(SysopColumn,SysopRow);
            SysopLine:=Copy(SysopLine,1,Length(SysopLine)-1);
            ModemInLock:=False
          end;
          if (CallerColumn>0) and not FromKeyboard then begin
            ModemInLock:=True;
            Dec(CallerColumn);
            MoveCursor(CallerColumn,CallerRow);
            Write(' ');
            MoveCursor(SysopColumn,SysopRow);
            CallerLine:=Copy(CallerLine,1,Length(CallerLine)-1);
            ModemInLock:=False
          end
        end;
      #0: ;
      #13:
        begin
          Writeln;
          BottomLine;
          if FromKeyboard then begin
            SysopColumn:=1;
            Inc(SysopRow);
            if (SysopRow=13) and (Integer(CallerColumn)>-1) then begin
              ClearPane(0);
              SetColor;
              SysopRow:=4;
              SysopColumn:=1;
              MoveCursor(SysopColumn,SysopRow);
              Write(SysopLine);
              SysopRow:=5;
              MoveCursor(SysopColumn,SysopRow);
              SetColor
            end;
            MoveCursor(SysopColumn,SysopRow);
            SysopLine:=''
          end;
          if not FromKeyboard then begin
            CallerColumn:=1;
            Inc(CallerRow);
            if (CallerRow=23) and (Integer(CallerColumn)>-1) then begin
              ClearPane(1);
              SetColor;
              CallerRow:=14;
              CallerColumn:=1;
              MoveCursor(CallerColumn,CallerRow);
              Write(CallerLine);
              CallerRow:=15;
              MoveCursor(CallerColumn,CallerRow);
              SetColor
            end;
            MoveCursor(CallerColumn,CallerRow);
            CallerLine:=''
          end
        end;
      #27: if FromKeyboard then Quit:=True;
      #32..#126: TypedChar(K);
      #1..#31: if FromKeyboard and Carrier then TypedChar(K)
    end;
    if SysopColumn<1 then SysopColumn:=1;
    if CallerColumn<1 then CallerColumn:=1;
    flushrepeat
  until Quit or not Carrier;
  clearbreak;
  ansicls;
  Write(Txt1(1449,Setup.DisAppear));
  setnodestatus(SavedNodeActivity);
  settimeleft(SavedMinutes);
  ChatOutputMarker:=SavedOutputMarker;
  Params[1]:=SavedParam
end;

begin
end.
