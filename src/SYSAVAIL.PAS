{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit SYSAVAIL;
{The sysop availability cases follow TCS SUBS1. The typed file records
 come from Celerity's distributed RECORDS unit.}

interface

uses Crt, Records, Vars, GENSUBS;

type
  AvailabilityText = String[15];

function ReadStatus(var Status: SystemCallsRec; Node: Byte): Boolean;
procedure WriteStatus(var Status: SystemCallsRec; Node: Byte);
procedure ReadHistory(var History: SystemHistoryRec);
procedure WriteHistory(var History: SystemHistoryRec);
function GetTotalCalls: LongInt;
procedure CountCall;
function SysopIsAvail: Boolean;
function SysopAvailStr: AvailabilityText;
procedure ToggleSysopAvail;
function CountUnvotedUsers: Word;

implementation

function ReadStatus(var Status: SystemCallsRec; Node: Byte): Boolean;
var
  F: File of SystemCallsRec;
  Err: Word;
  Count: Integer;
begin
  FillChar(Status, SizeOf(Status), 0);
  Assign(F, Setup.Main_Dir + 'status.dat');
  Err := ResetFile(File(F), SizeOf(Status), 2);
  if Err = 2 then begin
    Rewrite(F);
    with Status do begin
      CallsToday := 0;
      TotalCalls := 0;
      CallsYesterday := 0;
      TotalDaysUp := 0;
      DateFirstOnline := now
    end;
    for Count := 0 to Setup.BBSNode do Write(F, Status);
    Close(F);
    ReadStatus := True
  end else begin
    Count := 0;
    if Err = 5 then repeat
      Inc(Count);
      Delay(10);
      Close(F);
      Err := ResetFile(File(F), SizeOf(Status), 2)
    until (Err = 0) or (Count > 3000);
    if Err <> 0 then begin
      Close(F);
      ReadStatus := False
    end else begin
      if Node > FileSize(F) then begin
        Seek(F, Node);
        FillChar(Status, SizeOf(Status), 0);
        with Status do begin
          CallsToday := 0;
          TotalCalls := 0;
          CallsYesterday := 0;
          TotalDaysUp := 0;
          DateFirstOnline := now
        end;
        Write(F, Status)
      end;
      Seek(F, Node);
      Read(F, Status);
      Close(F);
      ReadStatus := True
    end
  end
end;

procedure WriteStatus(var Status: SystemCallsRec; Node: Byte);
var
  F: File of SystemCallsRec;
  Err: Word;
  Count: Integer;
begin
  Assign(F, Setup.Main_Dir + 'status.dat');
  Err := 5;
  Err := ResetFile(File(F), SizeOf(Status), $12);
  Count := 0;
  if Err = 5 then repeat
    Inc(Count);
    Delay(10);
    Close(F);
    Err := ResetFile(File(F), SizeOf(Status), $12)
  until (Err = 0) or (Count > 3000);
  if Err <> 0 then Close(F)
  else begin
    Status.ScreenOutput := True;
    Seek(F, Node);
    Write(F, Status);
    Close(F)
  end
end;

procedure ReadHistory(var History: SystemHistoryRec);
var
  F: File of SystemHistoryRec;
  Err: Word;
  Count: Integer;
begin
  Assign(F, Setup.Data_Dir + 'history.dat');
  Count := 0;
  Err := ResetFile(File(F), SizeOf(History), 2);
  if Err = 5 then repeat
    Inc(Count);
    Delay(10);
    Close(F);
    Err := ResetFile(File(F), SizeOf(History), 2)
  until (Err = 0) or (Count > 3000);
  Seek(F, FileSize(F) - 1);
  Read(F, History);
  Close(F)
end;

procedure WriteHistory(var History: SystemHistoryRec);
var
  F: File of SystemHistoryRec;
  Err: Word;
  Count: Integer;
begin
  Assign(F, Setup.Data_Dir + 'history.dat');
  Count := 0;
  Err := ResetFile(File(F), SizeOf(History), 2);
  if Err = 5 then repeat
    Inc(Count);
    Delay(10);
    Close(F);
    Err := ResetFile(File(F), SizeOf(History), 2)
  until (Err = 0) or (Count > 3000);
  Seek(F, FileSize(F) - 1);
  Write(F, History);
  Close(F)
end;

function GetTotalCalls: LongInt;
var
  StatusFile: File of SystemCallsRec;
  Status: SystemCallsRec;
  Err: Word;
begin
  if ReadStatus(Status, 0) then GetTotalCalls := Status.TotalCalls
  else GetTotalCalls := -1
end;

procedure CountCall;
var
  StatusFile: File of SystemCallsRec;
  Status: SystemCallsRec;
  Err: Word;
  History: SystemHistoryRec;
begin
  if ReadStatus(Status, 0) then begin
    Inc(Status.TotalCalls);
    WriteStatus(Status, 0)
  end;
  ReadHistory(History);
  Inc(History.Calls);
  WriteHistory(History)
end;

function SysopIsAvail: Boolean;
var
  Status: SystemCallsRec;
  ReadOk: Boolean;
begin
  ReadOk := ReadStatus(Status, Setup.BBSNode);
  case Status.SysopAvailable of
    'Y': SysopIsAvail := True;
    'N': SysopIsAvail := False;
    'B': SysopIsAvail := withintime(Setup.AvailTime, Setup.UnavailTime)
  end
end;

function SysopAvailStr: AvailabilityText;
var
  Status: SystemCallsRec;
  Text: AvailabilityText;
  ReadOk: Boolean;
begin
  ReadOk := ReadStatus(Status, Setup.BBSNode);
  Text := 'Unknown';
  case Status.SysopAvailable of
    'Y': Text := 'Yes';
    'N': Text := 'No';
    'B': if withintime(Setup.AvailTime, Setup.UnavailTime) then
           Text := 'Yes, By Time'
         else
           Text := 'No, By Time';
    else begin
      Status.SysopAvailable := 'N';
      WriteStatus(Status, Setup.BBSNode)
    end
  end;
  SysopAvailStr := Text
end;

procedure ToggleSysopAvail;
var
  Status: SystemCallsRec;
  ReadOk: Boolean;
begin
  ReadOk := ReadStatus(Status, Setup.BBSNode);
  case Status.SysopAvailable of
    'Y': Status.SysopAvailable := 'N';
    'N': Status.SysopAvailable := 'B';
    'B': Status.SysopAvailable := 'Y';
    else Status.SysopAvailable := 'N'
  end;
  WriteStatus(Status, Setup.BBSNode)
end;

function CountUnvotedUsers: Word;
var
  F: File of NewUserVoteRec;
  Vote: NewUserVoteRec;
  Index, Count: Word;

  function AlreadyVoted: Boolean;
  var
    I: Integer;
  begin
    AlreadyVoted := False;
    for I := 1 to 100 do
      if (Vote.VoteYes[I] = CurrentUser.UserID) or (Vote.VoteNo[I] = CurrentUser.UserID) then
        AlreadyVoted := True
  end;

begin
  Count := 0;
  CountUnvotedUsers := 0;
  if not exist(Setup.Data_Dir + 'USERVOTE.DAT') then Exit;
  Assign(F, Setup.Data_Dir + 'USERVOTE.DAT');
  Reset(F);
  Seek(F, 0);
  for Index := 0 to FileSize(F) - 1 do begin
    Read(F, Vote);
    if (Vote.Handle <> '') and not AlreadyVoted then Inc(Count)
  end;
  Close(F);
  CountUnvotedUsers := Count
end;

end.
