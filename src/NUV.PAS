{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit NUV;

{New-user voting and transfer accounting.}

interface

uses Records, Vars;

function CountVotes(Votes: NuvSet): Integer;
procedure RemoveFromNuv(Handle: String);
procedure NuvValidate(Vote: NewUserVoteRec);
procedure AutoDelete(Vote: NewUserVoteRec);
procedure ListXfers(Uploads: Boolean);
function AlreadyVoted(Vote: NewUserVoteRec): Boolean;
function VotedYes(Vote: NewUserVoteRec): Boolean;
procedure ListCallers;
procedure NUVComment(var Vote: NewUserVoteRec);
procedure ListAccounts;
procedure VoteOn;
procedure ProcessNuv;

implementation

uses MAINCORE, LANGTEXT, NEWUSER, TVSTRM2, CALLOG, USERRET, MAILRET, SUBS1, TITLEPG, GENSUBS;

{ Tally votes for the current topic. }
function CountVotes(Votes: NuvSet): Integer;
var I: Integer;
    Unused: Word;
    Count: Byte;  { Count for CountVotes }
begin
  Count:=0;
  for I:=1 to 100 do
    if Votes[I]>0 then Inc(Count);
  CountVotes:=Count
end;

{ Access USERVOTE.DAT. }
procedure RemoveFromNuv(Handle: String);
var I: Integer;
    Unused: Word;
    Error: Word;  { Error from ResetFile }
    Found: Boolean;  { Indicates a matching entry }
    UnusedPosition: Word;  { Reserved storage }
    Vote: NewUserVoteRec;  { Data read from F }
    F: File of NewUserVoteRec;  { File opened using Setup.Data_Dir }
begin
  I:=-1;
  Found:=False;
  if not exist(Setup.Data_Dir+'USERVOTE.DAT') then begin
    Write(Txt(2894));
    Exit
  end;
  Assign(F,Setup.Data_Dir+'USERVOTE.DAT');
  repeat
    close(F);
    Error:=ResetFile(File(F),SizeOf(Vote),2)
  until (Error=0) or hungupon;
  repeat
    Inc(I);
    Seek(F,I);
    Read(F,Vote);
    if Vote.Handle=Handle then Found:=True
  until Found or (I=FileSize(F)-1);
  Vote.Handle:='';
  Seek(F,I);
  if Found then Write(F,Vote)
end;

{ Update Position and Error during NuvValidate. }
procedure NuvValidate(Vote: NewUserVoteRec);
var
  User: UserRec;  { Data read from UFile }
  I: Byte;
  Position, Error: Word;  { Position and error for NuvValidate }
  Template: PQVal;  { Template for NuvValidate }
  LastCall: LongInt;  { Last call for NuvValidate }
begin
  Position:=LookupUser(Vote.Handle);
  if Position<1 then Exit;
  repeat
    close(UFile);
    Error:=ResetFile(File(UFile),SizeOf(User),2)
  until (Error=0) or hungupon;
  Seek(UFile,Position);
  Read(UFile,User);
  Write(Txt1(2830,User.Handle));
  if User.UdPoints<1 then User.UdPoints:=Setup.QvalXP;
  if FindQVal('New User Voting',Template) then
    with Template^ do begin
      WriteSystemLog(22,8,User.Handle);
      User.Level:=Integer(QvalMsgCon);
      User.UdLevel:=Integer(QvalXferCon);
      User.AccessFlags:=QvalFlags;
      for I:=0 to 4 do
        if ((1 shl I) and QvalLvl and QvalLvl)=(1 shl I) then
          User.Exempt[I+1]:=True;
      if QvalNote<>'' then User.Note:=QvalNote
    end
  else begin
    WriteSystemLog(22,9,User.Handle);
    AppendErrorLog('No "New User Voting" quick validate template.  Check access:'+User.Handle);
    User.UdLevel:=Setup.QvalXfer;
    User.RemainingTimeCredit:=Setup.UserTime[Setup.QvalLvl];
    User.Level:=Setup.QvalLvl;
    User.Note:=Setup.QvalNote
  end;
  User.VoteYes:=CountVotes(Vote.VoteYes);
  User.VoteNo:=CountVotes(Vote.VoteNo);
  LastCall:=User.LastOn;
  User.LastOn:=0;
  ApplyAccess(User);
  User.LastOn:=LastCall;
  Seek(UFile,Position);
  Write(UFile,User);
  close(UFile);
  RemoveFromNuv(User.Handle);
  WriteSystemLog(22,3,User.Handle)
end;

{ Update Position and Error during AutoDelete. }
procedure AutoDelete(Vote: NewUserVoteRec);
var User: UserRec;  { Data read from UFile }
    Position, Unused, Error: Word;  { Position, unused and error for AutoDelete }
begin
  Position:=LookupUser(Vote.Handle);
  if Position<1 then Exit;
  repeat
    close(UFile);
    Error:=ResetFile(File(UFile),SizeOf(User),2)
  until (Error=0) or hungupon;
  Seek(UFile,Position);
  Read(UFile,User);
  Write(Txt1(2831,User.Handle));
  DelMail(User.Handle);
  User.Level:=-5;
  User.VoteYes:=CountVotes(Vote.VoteYes);
  User.VoteNo:=CountVotes(Vote.VoteNo);
  Seek(UFile,Position);
  Write(UFile,User);
  close(UFile);
  RemoveFromNuv(User.Handle);
  WriteSystemLog(22,4,User.Handle)
end;

{ Process nuv using USERVOTE.DAT. }
procedure ProcessNuv;
var I: Integer;
    F: File of NewUserVoteRec;  { File opened using Setup.Data_Dir }
    Vote: NewUserVoteRec;  { Data read from F }
    Error: Word;  { Error from ResetFile }
begin
  Write(Txt(2835));
  if not exist(Setup.Data_Dir+'USERVOTE.DAT') then begin
    Write(Txt(2894));
    Exit
  end;
  Assign(F,Setup.Data_Dir+'USERVOTE.DAT');
  repeat
    close(F);
    Error:=ResetFile(File(F),SizeOf(Vote),2)
  until (Error=0) or hungupon;
  for I:=0 to FileSize(F)-1 do begin
    Seek(F,I);
    Read(F,Vote);
    if Vote.Handle<>'' then begin
      Write(Txt1(2837,Vote.Handle));
      if LongInt(Setup.YesVote)<=LongInt(Word(CountVotes(Vote.VoteYes))) then
        NuvValidate(Vote)
      else if LongInt(Setup.NoVote)<=LongInt(Word(CountVotes(Vote.VoteNo))) then
        AutoDelete(Vote)
      else Write(Txt(2838))
    end
  end;
  Write(Txt(2839))
end;

{ Check for an existing vote by this user. }
function AlreadyVoted(Vote: NewUserVoteRec): Boolean;
var I: Integer;
begin
  AlreadyVoted:=False;
  for I:=1 to 100 do
    if (Vote.VoteYes[I]=CurrentUser.UserID) or
       (Vote.VoteNo[I]=CurrentUser.UserID) then
      AlreadyVoted:=True
end;

{ Evaluate VotedYes using Vote and VoteYes. }
function VotedYes(Vote: NewUserVoteRec): Boolean;
var I: Integer;
begin
  VotedYes:=False;
  for I:=1 to 100 do
    if Vote.VoteYes[I]=CurrentUser.UserID then
      VotedYes:=True
end;

{ List accounts using USERVOTE.DAT. }
procedure ListAccounts;
var I: Integer;
    F: File of NewUserVoteRec;  { File opened using Setup.Data_Dir }
    Vote: NewUserVoteRec;  { Data read from F }
    Error: Word;  { Error from ResetFile }
begin
  Write(Txt(2840));
  if not exist(Setup.Data_Dir+'USERVOTE.DAT') then begin
    Write(Txt(2894));
    Exit
  end;
  Assign(F,Setup.Data_Dir+'USERVOTE.DAT');
  repeat
    close(F);
    Error:=ResetFile(File(F),SizeOf(Vote),2)
  until (Error=0) or hungupon;
  Seek(F,0);
  for I:=0 to FileSize(F)-1 do begin
    Read(F,Vote);
    if Vote.Handle<>'' then begin
      tab(Vote.Handle,24);
      if AlreadyVoted(Vote) then begin
        Write(Txt2(2843,strword(CountVotes(Vote.VoteYes)),
          strword(CountVotes(Vote.VoteNo))));
        if VotedYes(Vote) then Write(Txt(2846))
        else Write(Txt(2847))
      end else Write(Txt(2848))
    end
  end;
  Write(Txt(2849))
end;

{ Record a comment on the new user ballot. }
procedure NUVComment(var Vote: NewUserVoteRec);
var I: Integer;
begin
  Write(Txt(2850));
  if not GetYN(True) then Exit;
  I:=1;
  while (Vote.Comment[I]<>'') and (Pos(OnlineName,Vote.Comment[I])=0) and (I<21) do Inc(I);
  if I=21 then begin
    Write(Txt(2853));
    Exit
  end;
  InputLimit:=60;
  writestr(Txt(2856)+'*');
  if LastInput<>'' then
    Vote.Comment[I]:='|2'+Copy(OnlineName+blankline,1,17)+'|3:|4'+LastInput
end;

{ Access USERVOTE.DAT and info5.inf. }
procedure VoteOn;
var
  Choice: Char;  { Selected option }
  Index, I: Integer;  { Index and i for VoteOn }
  SkipVoted, VoteAgain, Recorded: Boolean;  { Skip voted, vote again and recorded flag for VoteOn }
  F: File of NewUserVoteRec;  { File opened using Setup.Data_Dir }
  Vote: NewUserVoteRec;  { Data read from F }
  Error: Word;  { Error from ResetFile }
begin
  Write(Txt(2860));
  if not exist(Setup.Data_Dir+'USERVOTE.DAT') then begin
    Write(Txt(2894));
    Exit
  end;
  Assign(F,Setup.Data_Dir+'USERVOTE.DAT');
  repeat
    close(F);
    Error:=ResetFile(File(F),SizeOf(Vote),2)
  until (Error=0) or hungupon;
  Seek(F,0);
  Write(Txt(2862));
  if not GetYN(True) then SkipVoted:=True else SkipVoted:=False;
  for Index:=0 to FileSize(F)-1 do begin
    Read(F,Vote);
    VoteAgain:=False;
    if Vote.Handle<>'' then begin
      Write(Txt1(2864,Vote.Handle));
      if not AlreadyVoted(Vote) and not issysop(12) then
        Write(Txt(2866))
      else begin
        Write(Txt2(2868,strword(CountVotes(Vote.VoteYes)),
          strword(CountVotes(Vote.VoteNo))));
        if Vote.Comment[1]<>'' then begin
          Write(Txt(2870));
          if GetYN(False) then
            for I:=1 to 20 do
              if Vote.Comment[I]<>'' then Writeln(Vote.Comment[I])
        end;
        if SkipVoted then begin
          Write(Txt(2872));
          if GetYN(False) then VoteAgain:=True else VoteAgain:=False
        end else VoteAgain:=False
      end;
      if VoteAgain or not AlreadyVoted(Vote) then begin
        if exist(Setup.Display_Dir+'info5.inf') then begin
          Write(Txt1(2874,Vote.Handle));
          if GetYN(True) then ViewInfAnswers(5,Vote.Handle)
        end;
        if issysop(12) and exist(Setup.Display_Dir+'info1.inf') then begin
          Write(Txt1(2876,Vote.Handle));
          if GetYN(False) then ViewInfAnswers(1,Vote.Handle)
        end;
        if Setup.RequireUpload then
          if exist(Setup.NUU_Dir+'UPL-'+strlong(Vote.UserID)) then begin
            Write(Txt1(2878,Vote.Handle));
            if GetYN(True) then
              printfile(Setup.NUU_Dir+'UPL-'+strlong(Vote.UserID))
          end else Write(Txt1(2880,Vote.Handle));
        if Vote.Comment[1]<>'' then begin
          Write(Txt(2870));
          if GetYN(True) then
            for I:=1 to 20 do
              if Vote.Comment[I]<>'' then Writeln(Vote.Comment[I])
        end;
        LastInput:='A';
        Write(Txt1(2882,Vote.Handle));
        if issysop(12) then Write(Txt(2884));
        writestr(Txt(2886)+'*');
        Choice:=UpCase(LastInput[1]);
        case Choice of
          'Y': begin
            for I:=1 to 100 do begin
              if Vote.VoteYes[I]=CurrentUser.UserID then Vote.VoteYes[I]:=0;
              if Vote.VoteNo[I]=CurrentUser.UserID then Vote.VoteNo[I]:=0
            end;
            Recorded:=False;
            I:=0;
            repeat
              Inc(I);
              if Vote.VoteYes[I]=0 then begin
                Vote.VoteYes[I]:=CurrentUser.UserID;
                Recorded:=True
              end
            until Recorded or (I=100);
            NUVComment(Vote);
            WriteSystemLog(22,1,Vote.Handle)
          end;
          'N': begin
            for I:=1 to 100 do begin
              if Vote.VoteYes[I]=CurrentUser.UserID then Vote.VoteYes[I]:=0;
              if Vote.VoteNo[I]=CurrentUser.UserID then Vote.VoteNo[I]:=0
            end;
            Recorded:=False;
            I:=0;
            repeat
              Inc(I);
              if Vote.VoteNo[I]=0 then begin
                Vote.VoteNo[I]:=CurrentUser.UserID;
                Recorded:=True
              end
            until Recorded or (I=100);
            NUVComment(Vote);
            WriteSystemLog(22,2,Vote.Handle)
          end;
          'A': WriteSystemLog(22,7,Vote.Handle);
          'R': if issysop(12) then begin
            RemoveFromNuv(Vote.Handle);
            WriteSystemLog(22,5,Vote.Handle)
          end;
          'V': if issysop(12) then begin
            writestr(Txt1(2888,Vote.Handle)+'*');
            WriteSystemLog(22,6,Vote.Handle);
            case UpCase(LastInput[1]) of
              'V': NuvValidate(Vote);
              'D': AutoDelete(Vote)
            end
          end;
          'I': if issysop(12) then begin end
        end;
        if (Choice='Y') or (Choice='N') then begin
          Seek(F,Index);
          Write(F,Vote)
        end;
        if Setup.AutoNUV then
          if LongInt(Word(CountVotes(Vote.VoteYes)))>=LongInt(Setup.YesVote) then
            NuvValidate(Vote)
          else if LongInt(Word(CountVotes(Vote.VoteNo)))>=LongInt(Setup.NoVote) then
            AutoDelete(Vote)
      end
    end
  end;
  Write(Txt(2890))
end;

{ List xfers using xferlist.upl and xferlist.dnl. }
procedure ListXfers(Uploads: Boolean);
var F: File of XferListRec;  { File opened using Setup.Data_Dir }
    I: Integer;
    T: XferListRec;
begin
  if CurrentUser.Level<Setup.ListXferLvl then Exit;
  if Uploads then Assign(F,Setup.Data_Dir+'xferlist.upl')
  else Assign(F,Setup.Data_Dir+'xferlist.dnl');
  Reset(F);
  if IOResult=0 then begin
    Write(Txt(2900));
    UserBreak:=False;
    Write(Txt(2902));
    AbortOutput:=False;
    UserBreak:=False;
    for I:=FileSize(F)-1 downto 0 do
      if not UserBreak then begin
        Seek(F,I);
        Read(F,T);
        Write(Txt10(2905,T.UserName,T.FileName,strlong(T.Size),
          datestr(T.When),timestr(T.When),StrInt(T.CPS),'','','',''))
      end
  end;
  close(F);
  Write(Txt(2907))
end;

{ List callers using Caller.log. }
procedure ListCallers;
var F: File of CallerLogRec;  { File opened using Setup.Data_Dir }
    I: Integer;
    Error: Word;  { Error from ResetFile }
    C: CallerLogRec;  { Data read from F }
begin
  if CurrentUser.Level<Setup.ListLastLvl then Exit;
  Assign(F,Setup.Data_Dir+'Caller.log');
  Error:=ResetFile(File(F),SizeOf(C),2);
  if Error<>0 then Exit;
  Write(Txt(2710));
  UserBreak:=False;
  AbortOutput:=False;
  Write(Txt(2713));
  for I:=0 to FileSize(F)-1 do
    if not UserBreak then begin
      Read(F,C);
      if C.Speed>0 then
        Write(Txt10(2716,strlong(C.CallNumber),StrInt(C.NodeNumber),
          C.UserName,C.Location,datestr(C.TimeOfCall),timestr(C.TimeOfCall),
          strlong(C.Speed),'','',''))
      else
        Write(Txt10(2716,strlong(C.CallNumber),StrInt(C.NodeNumber),
          C.UserName,C.Location,datestr(C.TimeOfCall),timestr(C.TimeOfCall),
          'Local','','',''))
    end;
  close(F);
  Write(Txt(2711))
end;

begin
end.
