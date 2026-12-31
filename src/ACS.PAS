{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit ACS;
{Access expressions. The Boolean reductions follow the Forum-family ACS parser.}

interface

uses Records, Vars;

function check_ACS(U: UserRec; Baud, Node, Minutes: Integer; Expression: String): Boolean;

implementation

uses Dos, GENSUBS;

{ Check access and update Expression. }
function check_ACS(U: UserRec; Baud, Node, Minutes: Integer; Expression: String): Boolean;
var
  Term, Reduced: String;  { Term and reduced for check_ACS }
  First, Last, I, J: Integer;  { First, last, i and j for check_ACS }
  C, Left, Right: Char;  { C, left and right for check_ACS }
  B: Boolean;  { Result of ArgStat }
  OperatorText: String;  { Operator text for check_ACS }
  Comparison: Integer;  { Comparison for check_ACS }

  { Parse number. }
  function ParseNumber(S: String): LongInt;
  var N: LongInt; Error: Integer;
  begin
    Val(S,N,Error);
    if Error<>0 then begin
      S:=Copy(S,1,Error-1);
      Val(S,N,Error)
    end;
    ParseNumber:=N;
    if S='' then ParseNumber:=0
  end;

  { Check bit. }
  function CheckBit(Mask, Bit: LongInt): Boolean;
  begin
    Bit:=LongInt(1) shl Bit;
    CheckBit:=((Bit and Mask) and Mask)=Bit
  end;

  { Update Hours and Mins for check_ACS. }
  function SecondsOfDay: Real;
  var
    Reg: Registers;  { Reg for SecondsOfDay }
    Hours, Mins, Seconds, Hundredths: Real;  { Hours, mins, seconds and hundredths for SecondsOfDay }
  begin
    Reg.AX:=$2C00;
    MsDos(Reg);
    Hours:=Reg.CX shr 8;
    Mins:=Reg.CX mod 256;
    Seconds:=Reg.DX shr 8;
    Hundredths:=Reg.DX mod 256;
    SecondsOfDay:=Hours*3600+Mins*60+Seconds+Hundredths/100
  end;

  { Retrieve rest and update Term. }
  procedure GetRest;
  var LastOperator: Integer;  { Last operator for GetRest }
  begin
    Term:='';
    First:=I;
    if (I<>1) and (Expression[I-1]='!') then begin
      Term:='!'+Term;
      Dec(First)
    end;
    repeat
      if Expression[I] in ['0'..'9','A'..'Z'] then begin
        Term:=Term+Expression[I];
        Inc(I)
      end
    until (I>Length(Expression)) or (Expression[I] in ['<'..'>']);
    OperatorText:='';
    repeat
      if Expression[I] in ['<'..'>'] then begin
        Term:=Term+Expression[I];
        OperatorText:=OperatorText+Expression[I];
        Inc(I)
      end
    until (I>Length(Expression)) or not (Expression[I] in ['<'..'>']);
    LastOperator:=I-1;
    if OperatorText='=' then Comparison:=1
    else if OperatorText='>' then Comparison:=2
    else if OperatorText='<' then Comparison:=3
    else if OperatorText='>=' then Comparison:=4
    else if OperatorText='<=' then Comparison:=5
    else Comparison:=0;
    J:=I;
    repeat
      if Expression[J] in ['0'..':'] then begin
        Term:=Term+Expression[J];
        Inc(J)
      end
    until (J>Length(Expression)) or not (Expression[J] in ['0'..':']);
    I:=J-1;
    Last:=I
  end;

  { Update BoolState and ValueText for check_ACS. }
  function ArgStat(S: String): Boolean;
  var
    ValueText: String;  { Value text for ArgStat }
    Year, Month, Day, DayOfWeek, Hour, Minute, Second, Sec100: Word;  { Year through sec100 for ArgStat }
    Value: Integer;  { Value from ParseNumber }
    BoolState, Res: Boolean;  { Bool state and res flag for ArgStat }
    Name, MinuteText: String;  { Name and minute text for ArgStat }
    Reserved: Integer;  { Reserved storage }
    TestValue: Integer;  { Test value for ArgStat }
  begin
    BoolState:=S[1]<>'!';
    if not BoolState then S:=Copy(S,2,Length(S)-1);
    ValueText:=Copy(S,Pos(OperatorText,S)+Length(OperatorText),Length(S)-Length(OperatorText));
    Value:=ParseNumber(ValueText);
    Name:=Copy(S,1,Pos(OperatorText,S)-1);
    TestValue:=-32768;
    if (S[1]='I') and (S[2] in ['0'..'9']) then begin
      Value:=valu(ValueText);
      TestValue:=AccessInputs[valu(S[2])];
      Comparison:=1
    end;
    if Name='SF' then Res:=CheckBit(U.SysopFlags,Value);
    if Name='UF' then Res:=CheckBit(U.AccessFlags,Value);
    if Name='BAUD' then
      case Comparison of
        0: Res:=False;
        1: Res:=(Baud=Value) or (Baud=0);
        2: Res:=(Baud>Value) or (Baud=0);
        3: Res:=(Baud<Value) or (Baud=0);
        4: Res:=(Baud>=Value) or (Baud=0);
        5: Res:=(Baud<=Value) or (Baud=0)
      end;
    if Name='CT' then begin
      GetTime(Hour,Minute,Second,Sec100);
      Str(Hour,Name);
      if PipeLength(Name)=1 then Name:='0'+Name;
      Str(Minute,MinuteText);
      Name:=Name+':'+MinuteText;
      case Comparison of
        0: Res:=False;
        1: Res:=Name=ValueText;
        2: Res:=Name>ValueText;
        3: Res:=Name<ValueText;
        4: Res:=Name>=ValueText;
        5: Res:=Name<=ValueText
      end
    end;
    if Name='DAY' then begin
      GetDate(Year,Month,Day,DayOfWeek);
      Res:=Ord(Expression[1])-48=DayOfWeek
    end;
    if Name='YYY' then Res:=Value<=Trunc(SecondsOfDay) div 60;
    if Name='NODE' then TestValue:=Node;
    if Name='AGE' then TestValue:=U.Age;
    if Name='XL' then TestValue:=U.UDLevel;
    if Name='UP' then TestValue:=U.UDPoints;
    if Name='SL' then TestValue:=U.Level;
    if Name='TL' then TestValue:=Minutes;
    if Name='UDR' then TestValue:=GetUDR;
    if Name='PCR' then TestValue:=GetPCR;
    if Name='GEN' then TestValue:=GetRatio;
    if TestValue<>-32768 then
      case Comparison of
        0: Res:=False;
        1: Res:=TestValue=Value;
        2: Res:=TestValue>Value;
        3: Res:=TestValue<Value;
        4: Res:=TestValue>=Value;
        5: Res:=TestValue<=Value
      end;
    if not BoolState then Res:=not Res;
    ArgStat:=Res
  end;

begin
  if TempSysop then begin
    check_ACS:=True;
    Exit
  end;
  Expression:=trim(Expression);
  for I:=1 to Length(Expression) do Expression[I]:=UpCase(Expression[I]);
  I:=0;
  while I<Length(Expression) do begin
    Inc(I);
    C:=Expression[I];
    if (C in ['A'..'Z']) and (I<>Length(Expression)) then begin
      GetRest;
      B:=ArgStat(Term);
      Delete(Expression,First,Length(Term));
      if B then Reduced:='^' else Reduced:='%';
      Insert(Reduced,Expression,First);
      Dec(I,Length(Term)-1)
    end
  end;
  Expression:='('+Expression+')';
  while Pos('&',Expression)<>0 do Delete(Expression,Pos('&',Expression),1);
  while Pos('^^',Expression)<>0 do Delete(Expression,Pos('^^',Expression),1);
  while Pos('(',Expression)<>0 do begin
    I:=1;
    while (Expression[I]<>')') and (I<=Length(Expression)) do begin
      if Expression[I]='(' then First:=I;
      Inc(I)
    end;
    Last:=I;
    Term:=Copy(Expression,First+1,Last-First-1);
    while Pos('|',Term)<>0 do begin
      I:=Pos('|',Term);
      Left:=Term[I-1];
      Right:=Term[I+1];
      Reduced:='%';
      if (Left in ['%','^']) and (Right in ['%','^']) then begin
        if (Left='^') or (Right='^') then Reduced:='^';
        Delete(Term,I-1,3);
        Insert(Reduced,Term,I-1)
      end else Delete(Term,I,1)
    end;
    while Pos('%%',Term)<>0 do Delete(Term,Pos('%%',Term),1);
    while Pos('^^',Term)<>0 do Delete(Term,Pos('^^',Term),1);
    while Pos('%^',Term)<>0 do Delete(Term,Pos('%^',Term)+1,1);
    while Pos('^%',Term)<>0 do Delete(Term,Pos('^%',Term),1);
    Delete(Expression,First,Last-First+1);
    Insert(Term,Expression,First)
  end;
  check_ACS:=not (Pos('%',Expression)<>0)
end;

end.
