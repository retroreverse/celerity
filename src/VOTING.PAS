{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit VOTING;

{Voting booth. Ballot definitions use the toolkit's BallotRec format,
 and votes are stored as nibbles in UserRec.VoteData.}

interface

uses Records, USERRET, SUBS1;

function uservote(User: UserRec; Ballot: Byte): Byte;
procedure setuservote(var User: UserRec; Ballot, Choice: Byte);
function numtopics(FileName: String): Byte;
procedure clearvotes(Ballot: Byte);
procedure listtopic(Ballot: BallotRec; Number: Byte);
procedure listtopics(FileName: String);
procedure writecurtopic(Ballot: BallotRec);
procedure editballot(var Ballot: BallotRec);
procedure addtopic(FileName: String);
procedure deltopic(FileName: String);
procedure edittopic(FileName: String);
procedure addchoice(Ballot: BallotRec; Number: Byte; FileName: String);
procedure getvote(Ballot: BallotRec; Number: Byte; FileName: String);
procedure selecttopic(FileName: String);
procedure voteonmandatory(FileName: String);
procedure voteresults(FileName: String);

implementation

uses Vars, MAINCORE, LANGTEXT, CALLOG, GENSUBS;

function uservote(User: UserRec; Ballot: Byte): Byte;
var Unused: Word;
begin
  if Ballot=0 then Ballot:=16;
  if Ballot<9 then uservote:=User.VoteData[Ballot] and $0F
  else uservote:=(User.VoteData[Ballot-8] and $F0) div 15
end;

procedure setuservote(var User: UserRec; Ballot, Choice: Byte);
begin
  if Choice>15 then Choice:=15;
  if Choice=16 then Choice:=0;
  if Ballot<9 then
    User.VoteData[Ballot]:=(User.VoteData[Ballot] and $F0)+Choice
  else
    User.VoteData[Ballot-8]:=(User.VoteData[Ballot-8] and $0F)+(Choice shl 4)
end;

function numtopics(FileName: String): Byte;
var BallotFile: File of BallotRec;
begin
  Assign(BallotFile,FileName);
  Reset(BallotFile);
  numtopics:=FileSize(BallotFile);
  close(BallotFile)
end;

procedure clearvotes(Ballot: Byte);
var I: Integer;
    User: UserRec;
begin
  Reset(UFile);
  for I:=0 to FileSize(UFile)-1 do begin
    Seek(UFile,I);
    Read(UFile,User);
    setuservote(User,Ballot,0);
    Seek(UFile,I);
    Write(UFile,User)
  end;
  close(UFile)
end;

procedure listtopic(Ballot: BallotRec; Number: Byte);
begin
  Write(Txt2($10CC,StrInt(Number),Ballot.Title));
  if uservote(CurrentUser,Number)>0 then
    Write(Txt($10CE))
  else
    Write(Txt($10D0))
end;

procedure listtopics(FileName: String);
var F: File of BallotRec;
    Ballot: BallotRec;
    I: Byte;
begin
  Assign(F,FileName);
  if exist(FileName) then Reset(F)
  else Rewrite(F);
  Write(Txt($10D2));
  Write(Txt($10D4));
  for I:=0 to FileSize(F)-1 do begin
    Seek(F,I);
    Read(F,Ballot);
    if (Ballot.Title<>'') and
       ((Ballot.ReqBal=0) or
        (uservote(CurrentUser,Ballot.ReqBal)=Ballot.ReqChoice) or
        ((uservote(CurrentUser,Ballot.ReqBal)>0) and (Ballot.ReqChoice=0))) then
      listtopic(Ballot,I+1)
  end;
  close(F);
  Write(Txt($10D6))
end;

procedure writecurtopic(Ballot: BallotRec);
var I: Integer;
begin
  Write(Txt5($10EA,Ballot.Title,StrInt(Ballot.ReqBal),
    StrInt(Ballot.ReqChoice),yesno(Ballot.AllowAdd),''));
  for I:=1 to 15 do
    Write(Txt2($10EC,StrInt(I),Ballot.Choices[I]))
end;

procedure editballot(var Ballot: BallotRec);
var Done: Boolean;
    Choice: Integer;
begin
  Done:=False;
  repeat
    writecurtopic(Ballot);
    writestr(Txt($10EF)+'*');
    case UpCase(LastInput[1]) of
      '1'..'9': begin
        InputLimit:=30;
        Choice:=valu(LastInput);
        writestr(Txt1($10F0,Ballot.Choices[Choice])+'*');
        if LastInput<>'' then Ballot.Choices[Choice]:=LastInput
      end;
      'T': begin
        writestr(Txt1($10F1,Ballot.Title)+'*');
        if LastInput<>'' then Ballot.Title:=LastInput
      end;
      'R': begin
        writestr(Txt1($10F2,StrInt(Ballot.ReqBal))+'*');
        if LastInput<>'' then begin
          Ballot.ReqBal:=valu(LastInput);
          writestr(Txt($10F3)+'*');
          if LastInput<>'' then Ballot.ReqChoice:=valu(LastInput)
        end
      end;
      'U': begin
        Write(Txt($10F4));
        Ballot.AllowAdd:=GetYN(False)
      end;
      else Done:=True
    end
  until Done or hungupon
end;

procedure addtopic(FileName: String);
var Ballot, Existing: BallotRec;
    F: File of BallotRec;
    I: Byte;
begin
  Write(Txt($10D8));
  if not GetYN(False) then Exit;
  Ballot.Title:='Do you like voting?';
  Ballot.ReqBal:=0;
  Ballot.ReqChoice:=0;
  Ballot.Choices[1]:='Yes';
  Ballot.Choices[2]:='No';
  Ballot.AllowAdd:=False;
  Ballot.VotesCast:=0;
  for I:=3 to 15 do Ballot.Choices[I]:='';
  editballot(Ballot);
  Assign(F,FileName);
  Reset(F);
  if IOResult<>0 then Rewrite(F);
  I:=0;
  Seek(F,0);
  Read(F,Existing);
  while (Existing.Title<>'') and (I<FileSize(F)) do begin
    Inc(I);
    Seek(F,I);
    Read(F,Existing)
  end;
  Seek(F,I);
  Write(F,Ballot);
  close(F);
  clearvotes(I+1);
  WriteSystemLog(10,4,Ballot.Title);
  Write(Txt($10DA))
end;

procedure deltopic(FileName: String);
var Number, I: Byte;
    F: File of BallotRec;
    Ballot: BallotRec;
begin
  Write(Txt($10DC));
  writestr(Txt1($10DE,StrInt(numtopics(FileName)))+'*');
  Number:=valu(LastInput);
  if UpCase(LastInput[1])='L' then listtopics(FileName);
  if (Number>0) and (numtopics(FileName)>=Number) then begin
    Assign(F,FileName);
    Reset(F);
    Seek(F,Number-1);
    Read(F,Ballot);
    Ballot.Title:='';
    for I:=1 to 15 do Ballot.Choices[I]:='';
    Seek(F,Number-1);
    Write(F,Ballot);
    if FileSize(F)=Number then begin
      Seek(F,FileSize(F)-1);
      Truncate(F)
    end
  end;
  close(F);
  clearvotes(Number)
end;

procedure edittopic(FileName: String);
var Number, Unused: Byte;
    F: File of BallotRec;
    Ballot: BallotRec;
begin
  Write(Txt($10E0));
  writestr(Txt1($10E2,StrInt(numtopics(FileName)))+'*');
  Number:=valu(LastInput);
  if UpCase(LastInput[1])='L' then listtopics(FileName);
  if (Number>0) and (numtopics(FileName)>=Number) then begin
    Assign(F,FileName);
    Reset(F);
    Seek(F,Number-1);
    Read(F,Ballot);
    editballot(Ballot);
    Seek(F,Number-1);
    Write(F,Ballot);
    WriteSystemLog(10,2,Ballot.Title)
  end
end;

procedure addchoice(Ballot: BallotRec; Number: Byte; FileName: String);
var I, Choice: Integer;
    Unused: String;
    F: File of BallotRec;
begin
  for I:=15 downto 1 do
    if Ballot.Choices[I]='' then Choice:=I;
  InputLimit:=30;
  Write(Txt($10E4));
  writestr(Txt($10E6)+'*');
  if LastInput<>'' then Ballot.Choices[Choice]:=LastInput
  else Exit;
  Assign(F,FileName);
  Reset(F);
  Seek(F,Number-1);
  Write(F,Ballot);
  WriteSystemLog(10,5,Ballot.Title);
  setuservote(CurrentUser,Number,Choice)
end;

procedure getvote(Ballot: BallotRec; Number: Byte; FileName: String);
var I: Integer;
begin
  if Ballot.Title<>'' then begin
    Write(Txt1($10E8,Ballot.Title));
    for I:=1 to 15 do
      if Ballot.Choices[I]<>'' then
        Write(Txt2($10F9,StrInt(I),Ballot.Choices[I]));
    if Ballot.AllowAdd and (Ballot.Choices[15]='') then
      Write(Txt1($10FA,'A'));
    writestr(Txt($10FC)+'*');
    if valu(LastInput)>0 then
      setuservote(CurrentUser,Number,valu(LastInput))
    else case UpCase(LastInput[1]) of
      'Q': ;
      'A': if Ballot.AllowAdd and (Ballot.Choices[15]='') then
        addchoice(Ballot,Number,FileName)
    end
  end
end;

procedure selecttopic(FileName: String);
var Unused, Number: Word;
    Ballot: BallotRec;
    F: File of BallotRec;
begin
  repeat
    writestr(Txt1($10FE,StrInt(numtopics(FileName)))+'*');
    Number:=valu(LastInput);
    if UpCase(LastInput[1])='L' then listtopics(FileName);
    if UpCase(LastInput[1])='Q' then Number:=0;
    if (Number>0) and (numtopics(FileName)+1>Number) then begin
      Assign(F,FileName);
      Reset(F);
      Seek(F,Number-1);
      Read(F,Ballot);
      if (Ballot.ReqBal=0) or
         (uservote(CurrentUser,Ballot.ReqBal)=Ballot.ReqChoice) or
         ((uservote(CurrentUser,Ballot.ReqBal)>0) and (Ballot.ReqChoice=0)) then
        getvote(Ballot,Number,FileName)
      else
        setuservote(CurrentUser,Number,0);
      close(F)
    end
  until hungupon or (Number=0)
end;

procedure voteonmandatory(FileName: String);
var Unused, Number: Word;
    Ballot: BallotRec;
    F: File of BallotRec;
begin
  Write(Txt($1100));
  for Number:=1 to numtopics(FileName) do begin
    Assign(F,FileName);
    Reset(F);
    Seek(F,Number-1);
    Read(F,Ballot);
    if (uservote(CurrentUser,Number)=0) and
       ((Ballot.ReqBal=0) or
         (uservote(CurrentUser,Ballot.ReqBal)=Ballot.ReqChoice) or
         ((uservote(CurrentUser,Ballot.ReqBal)>0) and (Ballot.ReqChoice=0))) then
      getvote(Ballot,Number,FileName);
    close(F)
  end
end;

procedure voteresults(FileName: String);
var Number: Byte;
    F: File of BallotRec;
    Ballot: BallotRec;

  procedure ShowResults(Ballot: BallotRec; Number: Byte);
  var I: Word;
      User: UserRec;
      Total: Word;
      Counts: array[0..15] of Word;
  begin
    Total:=0;
    for I:=0 to 15 do Counts[I]:=0;
    Write(Txt($1102));
    WriteURec;
    Reset(UFile);
    for I:=1 to FileSize(UFile)-1 do begin
      Seek(UFile,I);
      Read(UFile,User);
      Inc(Counts[uservote(User,Number)])
    end;
    close(UFile);
    Write(Txt1($10E9,Ballot.Title));
    for I:=1 to 15 do Total:=Total+Counts[I];
    if Total<1 then
      Write(Txt($1103))
    else begin
      Write(Txt2($1104,StrInt(Counts[0]),StrInt(Counts[0]*100 div (Total+Counts[0]))));
      for I:=1 to 15 do
        if Ballot.Choices[I]<>'' then
          if uservote(CurrentUser,Number)=I then
            Write(Txt5($1105,Ballot.Choices[I],StrInt(Counts[I]),
              StrInt(Counts[I]*100 div Total),'*',''))
          else
            Write(Txt5($1105,Ballot.Choices[I],StrInt(Counts[I]),
              StrInt(Counts[I]*100 div Total),'',''))
    end
  end;

begin
  writestr(Txt1($1106,StrInt(numtopics(FileName)))+'*');
  Number:=valu(LastInput);
  if UpCase(LastInput[1])='L' then listtopics(FileName);
  if (Number>0) and (numtopics(FileName)>=Number) then begin
    Assign(F,FileName);
    Reset(F);
    Seek(F,Number-1);
    Read(F,Ballot);
    close(F);
    ShowResults(Ballot,Number)
  end
end;

begin
end.
