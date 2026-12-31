{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit CHATSTUF;
{Sysop chat. The single-window editor follows Forum CHATSTUF.PAS.}

interface

procedure SimpleChat;
procedure SplitChat;
procedure SysopChat;

implementation

uses Crt, Vars, UTILLAUN, USERRET, SUBS1, WINDOWS, GENSUBS, LANGTEXT, TERMIO, MODEM;

type ChatLine = String[80];

procedure SimpleChat;
var
  K: Char;
  Reserved: array[1..3] of Byte;
  Quit, FromKeyboard: Boolean;
  ReservedByte: Byte;
  LineBuffer: ChatLine;
  L: Byte absolute LineBuffer;
  Key: ChatKey;

  procedure WordWrap;
  var
    I, WrapLength: Integer;
    Wrapped: ChatLine;
  begin
    Wrapped:='';
    I:=80;
    while (I>0) and (LineBuffer[I]<>' ') do I:=I-1;
    if I=0 then Wrapped:=K
    else begin
      Wrapped:=Copy(LineBuffer,I+1,255);
      WrapLength:=Length(Wrapped)-1;
      if WrapLength>0 then begin
        for I:=1 to WrapLength do Write(#8);
        for I:=1 to WrapLength do Write(' ')
      end
    end;
    Writeln;
    Write(Wrapped);
    LineBuffer:=Wrapped
  end;

  procedure TypedChar(C: Char);
  begin
    L:=L+1;
    LineBuffer[L]:=C;
    if L=80 then WordWrap else Write(C)
  end;

begin
  Quit:=False;
  L:=0;
  repeat
    OutputLineCount:=0;
    repeat until keyhit or (Carrier and (NumChars>0));
    FromKeyboard:=False;
    Key.Extended:=False;
    if keyhit then begin
      bioschatkey(Key);
      K:=Key.Code;
      FromKeyboard:=True
    end else if NumChars>0 then K:=GetChar else K:=#0;
    if keyhit then FromKeyboard:=True;
    if FromKeyboard then begin
      if Key.Extended then begin
        case K of
          #27: Quit:=True;
          #59: Quit:=True;
          #61: ;
          #62: Quit:=True;
          #63,#60: ShowUtilityLauncher(CurrentUser)
        end
      end else
        case K of
          #8,#127,#14:
            if L>0 then begin
              Write(#8,' ',#8);
              Dec(L)
            end;
          #13:
            begin
              Writeln;
              L:=0;
              BottomLine
            end;
        else
          Write('|1');
          TypedChar(K)
        end
    end else if K<>#0 then
      case K of
        #0: ;
        #27: Quit:=True;
        #8,#127:
          if L>0 then begin
            Write(#8,' ',#8);
            Dec(L)
          end;
        #13:
          begin
            Writeln;
            L:=0;
            BottomLine
          end;
      else
        Write('|2');
        TypedChar(K)
      end;
    flushrepeat
  until Quit or hungupon
end;

procedure SplitChat;
var
  K: Char;
  Reserved: array[1..3] of Byte;
  Quit, FromKeyboard: Boolean;
  ReservedByte: Byte;
  SysopLines, CallerLines: array[0..2] of ChatLine;
  SysopColumn, CallerColumn, SysopRow, CallerRow: Byte;
  Key: ChatKey;

  procedure WordWrap(SysopSide: Boolean);
  var
    I, WrapLength: Integer;
    Wrapped: ChatLine;
    Line: ChatLine;
  begin
    Wrapped:='';
    if SysopSide then Line:=SysopLines[2] else Line:=CallerLines[2];
    I:=80;
    while (I>0) and (Line[I]<>' ') do I:=I-1;
    if I=0 then Wrapped:=K
    else begin
      Wrapped:=Copy(Line,I+1,255);
      WrapLength:=Length(Wrapped)-1;
      if WrapLength>0 then begin
        for I:=1 to WrapLength do Write(#8);
        for I:=1 to WrapLength do Write(' ')
      end
    end;
    Writeln;
    Write(Wrapped);
    if SysopSide then begin
      SysopLines[0]:=SysopLines[1];
      SysopLines[1]:=SysopLines[2];
      SysopLines[2]:=Wrapped
    end else begin
      CallerLines[0]:=CallerLines[1];
      CallerLines[1]:=CallerLines[2];
      CallerLines[2]:=Wrapped
    end
  end;

  procedure TypedChar(C: Char; SysopSide: Boolean);
  begin
    if SysopSide then begin
      Inc(SysopColumn);
      SysopLines[2][SysopColumn]:=C;
      if SysopColumn=80 then WordWrap(True)
      else begin
        GotoXY(SysopColumn,SysopRow);
        Write(C)
      end
    end else begin
      Inc(CallerColumn);
      CallerLines[2][CallerColumn]:=C;
      if CallerColumn=80 then WordWrap(False)
      else begin
        GotoXY(CallerColumn,CallerRow);
        Write(C)
      end
    end
  end;

  procedure ClearPane(SysopSide: Boolean);
  var
    Row: Byte;
    Reserved: array[1..257] of Byte;
  begin
    if SysopSide then
      for Row:=2 to 11 do begin
        ansigotoxy(1,Row);
        Write(#27'[K')
      end
    else
      for Row:=13 to 22 do begin
        ansigotoxy(1,Row);
        Write(#27'[K')
      end;
    ansigotoxy(1,13);
    Write(Txt5(1442,systemname,'2.04',
      timestr(now),OnlineName,RegisteredSysop))
  end;

  procedure ScrollPane(SysopSide: Boolean);
  begin
    if SysopSide then begin
      ClearPane(True);
      GotoXY(2,1); Write(SysopLines[0]);
      GotoXY(3,1); Write(SysopLines[1]);
      GotoXY(4,1); Write(SysopLines[2]);
      SysopRow:=4
    end else begin
      ClearPane(False);
      GotoXY(13,1); Write(CallerLines[0]);
      GotoXY(14,1); Write(CallerLines[1]);
      GotoXY(15,1); Write(CallerLines[2]);
      CallerRow:=15
    end
  end;

begin
  Quit:=False;
  if keyhit then bioschatkey(Key);
  SysopRow:=2;
  CallerRow:=13;
  SysopColumn:=0;
  CallerColumn:=0;
  ClearPane(True);
  ClearPane(False);
  repeat
    OutputLineCount:=0;
    repeat until keyhit or (Carrier and (NumChars>0));
    FromKeyboard:=False;
    Key.Extended:=False;
    if keyhit then begin
      bioschatkey(Key);
      K:=Key.Code;
      FromKeyboard:=True
    end else if NumChars>0 then K:=GetChar else K:=#0;
    if keyhit then FromKeyboard:=True;
    if FromKeyboard then begin
      if Key.Extended then begin
        case K of
          #59: Quit:=True;
          #61: ;
          #62: Quit:=True;
          #63,#60: ShowUtilityLauncher(CurrentUser);
          #64: ;
          #65: ;
          #66: ;
          #67: ;
          #68: ;
          #75: Dec(AllowedTime);
          #77: Inc(AllowedTime)
        end
      end else
        case K of
          #8,#127,#14:
            if SysopColumn>0 then begin
              Write(#8,' ',#8);
              Dec(SysopColumn)
            end;
          #13:
            begin
              Writeln;
              SysopColumn:=0;
              SysopLines[0]:=SysopLines[1];
              SysopLines[1]:=SysopLines[2];
              SysopLines[2]:='';
              Inc(SysopRow);
              BottomLine
            end;
        else
          Write('|1');
          TypedChar(K,True)
        end;
      if SysopRow>10 then ScrollPane(True)
    end else if K<>#0 then begin
      case K of
        #0: ;
        #8,#127:
          if CallerColumn>0 then begin
            Write(#8,' ',#8);
            Dec(CallerColumn)
          end;
        #13:
          begin
            Writeln;
            CallerColumn:=0;
            CallerLines[0]:=CallerLines[1];
            CallerLines[1]:=CallerLines[2];
            CallerLines[2]:='';
            Inc(CallerRow);
            BottomLine
          end;
      else
        Write('|2');
        TypedChar(K,False)
      end;
      if CallerRow>21 then ScrollPane(False)
    end;
    flushrepeat
  until Quit or (not LocalCall and not Carrier)
end;

procedure SysopChat;
var
  SavedMinutes, SavedOutputMarker: LongInt;
  SavedParam: String;
begin
  SavedMinutes:=TimeLeft;
  SavedParam:=Params[1];
  setnodestatus(9);
  ChatMode:=False;
  if CurrentUser.AutoChatCall then begin
    CurrentUser.AutoChatCall:=False;
    WriteURec
  end;
  ChatPartner:='';
  clearbreak;
  AbortOutput:=True;
  SavedOutputMarker:=ChatOutputMarker;
  Write(Txt(1448));
  ChatMode:=False;
  if UseSplitChat then SplitChat else SimpleChat;
  clearbreak;
  Write(Txt(1449));
  setnodestatus(SavedNodeActivity);
  settimeleft(SavedMinutes);
  ChatOutputMarker:=SavedOutputMarker;
  Params[1]:=SavedParam
end;

begin
end.
