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

{ Update Ballot during uservote. }
function uservote(User: UserRec; Ballot: Byte): Byte;
var Unused: Word;
begin
  if Ballot=0 then Ballot:=16;
  if Ballot<9 then uservote:=User.VoteData[Ballot] and $0F
  else uservote:=(User.VoteData[Ballot-8] and $F0) div 15
end;

{ Set uservote and update Choice. }
procedure setuservote(var User: UserRec; Ballot, Choice: Byte);
begin
  if Choice>15 then Choice:=15;
  if Choice=16 then Choice:=0;
  if Ballot<9 then
    User.VoteData[Ballot]:=(User.VoteData[Ballot] and $F0)+Choice
  else
    User.VoteData[Ballot-8]:=(User.VoteData[Ballot-8] and $0F)+(Choice shl 4)
end;

{ Count voting topics. }
function numtopics(FileName: String): Byte;
var BallotFile: File of BallotRec;  { File opened using FileName }
begin
  Assign(BallotFile,FileName);
  Reset(BallotFile);
  numtopics:=FileSize(BallotFile);
  close(BallotFile)
end;

{ Clear votes using setuservote. }
procedure clearvotes(Ballot: Byte);
var I: Integer;
    User: UserRec;  { Data read from UFile }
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

{ List topic. }
procedure listtopic(Ballot: BallotRec; Number: Byte);
begin
  Write(Txt2(4300,StrInt(Number),Ballot.Title));
  if uservote(CurrentUser,Number)>0 then
    Write(Txt(4302))
  else
    Write(Txt(4304))
end;

{ List topics using listtopic. }
procedure listtopics(FileName: String);
var F: File of BallotRec;  { File opened using FileName }
    Ballot: BallotRec;  { Data read from F }
    I: Byte;
begin
  Assign(F,FileName);
  if exist(FileName) then Reset(F)
  else Rewrite(F);
  Write(Txt(4306));
  Write(Txt(4308));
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
  Write(Txt(4310))
end;

{ Write curtopic using StrInt. }
procedure writecurtopic(Ballot: BallotRec);
var I: Integer;
begin
  Write(Txt5(4330,Ballot.Title,StrInt(Ballot.ReqBal),
    StrInt(Ballot.ReqChoice),yesno(Ballot.AllowAdd),''));
  for I:=1 to 15 do
    Write(Txt2(4332,StrInt(I),Ballot.Choices[I]))
end;

{ Edit ballot and update Choice. }
procedure editballot(var Ballot: BallotRec);
var Done: Boolean;  { Signals completion of the loop }
    Choice: Integer;  { Choice from valu }
begin
  Done:=False;
  repeat
    writecurtopic(Ballot);
    writestr(Txt(4335)+'*');
    case UpCase(LastInput[1]) of
      '1'..'9': begin
        InputLimit:=30;
        Choice:=valu(LastInput);
        writestr(Txt1(4336,Ballot.Choices[Choice])+'*');
        if LastInput<>'' then Ballot.Choices[Choice]:=LastInput
      end;
      'T': begin
        writestr(Txt1(4337,Ballot.Title)+'*');
        if LastInput<>'' then Ballot.Title:=LastInput
      end;
      'R': begin
        writestr(Txt1(4338,StrInt(Ballot.ReqBal))+'*');
        if LastInput<>'' then begin
          Ballot.ReqBal:=valu(LastInput);
          writestr(Txt(4339)+'*');
          if LastInput<>'' then Ballot.ReqChoice:=valu(LastInput)
        end
      end;
      'U': begin
        Write(Txt(4340));
        Ballot.AllowAdd:=GetYN(False)
      end;
      else Done:=True
    end
  until Done or hungupon
end;

{ Add topic and update Ballot.Title. }
procedure addtopic(FileName: String);
var Ballot, Existing: BallotRec;  { Working BallotRec record }
    F: File of BallotRec;  { File opened using FileName }
    I: Byte;
begin
  Write(Txt(4312));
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
  Write(Txt(4314))
end;

{ Update Number and Ballot.Title during deltopic. }
procedure deltopic(FileName: String);
var Number, I: Byte;  { Number and i for deltopic }
    F: File of BallotRec;  { File opened using FileName }
    Ballot: BallotRec;  { Data read from F }
begin
  Write(Txt(4316));
  writestr(Txt1(4318,StrInt(numtopics(FileName)))+'*');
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

{ Edit topic and update Number. }
procedure edittopic(FileName: String);
var Number, Unused: Byte;  { Number and unused for edittopic }
    F: File of BallotRec;  { File opened using FileName }
    Ballot: BallotRec;  { Data read from F }
begin
  Write(Txt(4320));
  writestr(Txt1(4322,StrInt(numtopics(FileName)))+'*');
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

{ Add choice using WriteSystemLog. }
procedure addchoice(Ballot: BallotRec; Number: Byte; FileName: String);
var I, Choice: Integer;  { I and choice for addchoice }
    Unused: String;
    F: File of BallotRec;  { File opened using FileName }
begin
  for I:=15 downto 1 do
    if Ballot.Choices[I]='' then Choice:=I;
  InputLimit:=30;
  Write(Txt(4324));
  writestr(Txt(4326)+'*');
  if LastInput<>'' then Ballot.Choices[Choice]:=LastInput
  else Exit;
  Assign(F,FileName);
  Reset(F);
  Seek(F,Number-1);
  Write(F,Ballot);
  WriteSystemLog(10,5,Ballot.Title);
  setuservote(CurrentUser,Number,Choice)
end;

{ Retrieve vote using setuservote. }
procedure getvote(Ballot: BallotRec; Number: Byte; FileName: String);
var I: Integer;
begin
  if Ballot.Title<>'' then begin
    Write(Txt1(4328,Ballot.Title));
    for I:=1 to 15 do
      if Ballot.Choices[I]<>'' then
        Write(Txt2(4345,StrInt(I),Ballot.Choices[I]));
    if Ballot.AllowAdd and (Ballot.Choices[15]='') then
      Write(Txt1(4346,'A'));
    writestr(Txt(4348)+'*');
    if valu(LastInput)>0 then
      setuservote(CurrentUser,Number,valu(LastInput))
    else case UpCase(LastInput[1]) of
      'Q': ;
      'A': if Ballot.AllowAdd and (Ballot.Choices[15]='') then
        addchoice(Ballot,Number,FileName)
    end
  end
end;

{ Select topic and update Number. }
procedure selecttopic(FileName: String);
var Unused, Number: Word;  { Reserved storage }
    Ballot: BallotRec;  { Data read from F }
    F: File of BallotRec;  { File opened using FileName }
begin
  repeat
    writestr(Txt1(4350,StrInt(numtopics(FileName)))+'*');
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

{ Update Number during voteonmandatory. }
procedure voteonmandatory(FileName: String);
var Unused, Number: Word;  { Reserved storage }
    Ballot: BallotRec;  { Data read from F }
    F: File of BallotRec;  { File opened using FileName }
begin
  Write(Txt(4352));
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

{ Update Number during voteresults. }
procedure voteresults(FileName: String);
var Number: Byte;  { Record position for F }
    F: File of BallotRec;  { File opened using FileName }
    Ballot: BallotRec;  { Data read from F }

  { Show results and update Total. }
  procedure ShowResults(Ballot: BallotRec; Number: Byte);
  var I: Word;
      User: UserRec;  { Data read from UFile }
      Total: Word;  { Total for ShowResults }
      Counts: array[0..15] of Word;  { Counts table for ShowResults }
  begin
    Total:=0;
    for I:=0 to 15 do Counts[I]:=0;
    Write(Txt(4354));
    WriteURec;
    Reset(UFile);
    for I:=1 to FileSize(UFile)-1 do begin
      Seek(UFile,I);
      Read(UFile,User);
      Inc(Counts[uservote(User,Number)])
    end;
    close(UFile);
    Write(Txt1(4329,Ballot.Title));
    for I:=1 to 15 do Total:=Total+Counts[I];
    if Total<1 then
      Write(Txt(4355))
    else begin
      Write(Txt2(4356,StrInt(Counts[0]),StrInt(Counts[0]*100 div (Total+Counts[0]))));
      for I:=1 to 15 do
        if Ballot.Choices[I]<>'' then
          if uservote(CurrentUser,Number)=I then
            Write(Txt5(4357,Ballot.Choices[I],StrInt(Counts[I]),
              StrInt(Counts[I]*100 div Total),'*',''))
          else
            Write(Txt5(4357,Ballot.Choices[I],StrInt(Counts[I]),
              StrInt(Counts[I]*100 div Total),'',''))
    end
  end;

begin
  writestr(Txt1(4358,StrInt(numtopics(FileName)))+'*');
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
