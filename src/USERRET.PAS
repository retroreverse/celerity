{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit USERRET;
{Adapted from TCS 1.50 USERRET.PAS for the Celerity user record and file layout.}

interface

uses Dos, Records, Vars, SUBS1, TITLEPG, GENSUBS;

type
  UserHandle = String[30];

var
  UFile: File of UserRec;  { File of UserRec records }
  CachedHandles: array[1..10] of UserHandle;  { Cached handles table }
  CachedIDs: array[1..10] of LongInt;  { Cached i ds table }

function NumUsers: Integer;
procedure WriteUFile(var U: UserRec; N: Integer);
procedure WriteURec;
procedure ReadURec;
function FindUserNumber(Name: UserHandle): Integer;
function LookupUser(var UName: UserHandle): Integer;
function FindUserID(Name: UserHandle): LongInt;
function AddUser(var U: UserRec): Integer;
procedure DeleteUser(N: Integer);
procedure UpdateUserStats(Disconnecting: Boolean);
function PostCallRatio(var U: UserRec): Real;
function FitsSpecs(var U: UserRec; var US: UserSpecsRec): Boolean;
function HighestUserID: LongInt;

implementation

{ Update Err during NumUsers. }
function NumUsers: Integer;
var F: File of UserRec;  { File opened using Setup.Main_Dir }
    Err: Word;  { Error from ResetFile }
begin
  Assign(F,Setup.Main_Dir+'users');
  repeat
    close(F);
    Err:=ResetFile(File(F),SizeOf(UserRec),2)
  until Err=0;
  NumUsers:=FileSize(F)-1;
  close(F)
end;

{ Write u file. }
procedure WriteUFile(var U: UserRec; N: Integer);
var Err: Word;  { Error from ResetFile }
begin
  if N<0 then Exit;
  repeat
    close(UFile);
    Err:=ResetFile(File(UFile),SizeOf(UserRec),2)
  until Err=0;
  Seek(UFile,N);
  Write(UFile,U);
  close(UFile)
end;

{ Store the selected user record. }
procedure WriteURec;
begin
  if UNum<1 then Exit;
  WriteUFile(CurrentUser,UNum)
end;

{ Load the selected user record. }
procedure ReadURec;
var Err: Word;  { Error from ResetFile }
begin
  if UNum<0 then Exit;
  repeat
    close(UFile);
    Err:=ResetFile(File(UFile),SizeOf(UserRec),2)
  until Err=0;
  Seek(UFile,UNum);
  Read(UFile,CurrentUser);
  close(UFile);
  OnlineName:=CurrentUser.Handle
end;

{ Find user ID and update Name. }
function FindUserID(Name: UserHandle): LongInt;
var
  I: LongInt;
  Found: Boolean;  { Indicates a matching entry }
  U: UserRec;  { Data read from UFile }
begin
  Found:=False;
  Name:=upstring(Name);
  FindUserID:=0;
  if Name='' then Exit;
  for I:=1 to 10 do
    if Name=CachedHandles[I] then begin
      FindUserID:=CachedIDs[I];
      Exit
    end;
  Reset(UFile);
  I:=0;
  repeat
    Seek(UFile,I);
    Read(UFile,U);
    if Name=upstring(U.Handle) then begin
      Found:=True;
      FindUserID:=U.UserID;
      for I:=2 to 10 do begin
        CachedHandles[I]:=CachedHandles[I-1];
        CachedIDs[I]:=CachedIDs[I-1]
      end;
      CachedHandles[1]:=upstring(U.Handle);
      CachedIDs[1]:=U.UserID
    end;
    Inc(I)
  until Found or (FileSize(UFile)<=I);
  close(UFile)
end;

{ Find user number. }
function FindUserNumber(Name: UserHandle): Integer;
var
  I: Integer;
  Found: Boolean;  { Indicates a matching entry }
  Err: Word;  { Error from ResetFile }
  U: UserRec;  { Data read from UFile }
begin
  Found:=False;
  FindUserNumber:=0;
  if Name='' then Exit;
  repeat
    close(UFile);
    Err:=ResetFile(File(UFile),SizeOf(UserRec),2)
  until (Err=0) or hungupon;
  I:=0;
  repeat
    Seek(UFile,I);
    Read(UFile,U);
    if upstring(Name)=upstring(U.Handle) then begin
      Found:=True;
      FindUserNumber:=I
    end;
    Inc(I)
  until Found or (FileSize(UFile)<=I);
  close(UFile)
end;

{ Update Total and Err during LookupUser. }
function LookupUser(var UName: UserHandle): Integer;
var
  Cnt: Integer;
  CandidateName: String[33];  { Candidate name for LookupUser }
  U: UserRec;  { Data read from UFile }
  Err: Word;  { Error from ResetFile }
  Total: Integer;  { Total for LookupUser }
begin
  LookupUser:=0;
  if UName='' then Exit;
  Cnt:=valu(UName);
  Total:=NumUsers;
  if upstring(UName)='SYSOP' then Cnt:=1;
  repeat
    close(UFile);
    Err:=ResetFile(File(UFile),SizeOf(UserRec),2)
  until (Err=0) or hungupon;
  if (Cnt>0) and (Total-1>=Cnt) then begin
    Seek(UFile,Cnt);
    Read(UFile,U);
    if U.Handle<>'' then begin
      LookupUser:=Cnt;
      UName:=U.Handle;
      close(UFile);
      Exit
    end
  end;
  Seek(UFile,1);
  for Cnt:=1 to Total do begin
    Seek(UFile,Cnt);
    Read(UFile,U);
    if upstring(UName)=upstring(U.Handle) then begin
      LookupUser:=Cnt;
      UName:=U.Handle;
      close(UFile);
      Exit
    end
  end;
  Seek(UFile,1);
  for Cnt:=1 to Total do begin
    Seek(UFile,Cnt);
    Read(UFile,U);
    if upstring(UName)=upstring(U.RealName) then begin
      LookupUser:=Cnt;
      UName:=U.Handle;
      close(UFile);
      Exit
    end
  end;
  close(UFile)
end;

{ Add user using WriteUFile. }
function AddUser(var U: UserRec): Integer;
label Found;
var
  Existing: UserRec;  { Data read from UFile }
  Num, Cnt: Integer;  { Number and count for AddUser }
  SavedXferLevel, Level: Integer;  { Saved transfer level and level for AddUser }
  Handle: UserHandle;  { Handle for AddUser }
  Password: String[15];  { Password for AddUser }
begin
  Num:=NumUsers+1;
  Reset(UFile);
  for Cnt:=1 to NumUsers do begin
    Seek(UFile,Cnt);
    Read(UFile,Existing);
    if Existing.Handle='' then begin
      Num:=Cnt;
      close(UFile);
      goto Found
    end
  end;
  close(UFile);
  if Num>1500 then begin
    AddUser:=-1;
    Exit
  end;
Found:
  Handle:=U.Handle;
  Level:=U.Level;
  Password:=U.Password;
  WriteUFile(U,Num);
  AddUser:=Num
end;

{ Delete user using WriteUFile. }
procedure DeleteUser(N: Integer);
var
  I: Integer;
  U: UserRec;  { Working UserRec record }
begin
  FillChar(U,SizeOf(U),0);
  for I:=1 to 5 do U.InfoForms[I]:=-1;
  WriteUFile(U,N)
end;

{ Update user stats and update CurrentUser.TotalTimeOnline. }
procedure UpdateUserStats(Disconnecting: Boolean);
var
  TimeOn: Integer;  { Time on for UpdateUserStats }
begin
  CurrentUser.TotalTimeOnline:=CurrentUser.TotalTimeOnline+timeontoday;
  CurrentUser.RemainingTimeCredit:=TimeLeft;
  if TempSysop then begin
    CurrentUser.Level:=RegularLevel;
    CurrentUser.Udlevel:=RegularXferLevel;
    Write(Usr,'Disabling Temporary Sysop Access')
  end;
  if not Disconnecting then WriteDataArea;
  WriteURec
end;

{ Evaluate postcallratio using NumCalls and Posts_All. }
function postcallratio (var u:userrec):real;
begin
  if u.NumCalls=0
    then postcallratio:=0
    else postcallratio:=u.Posts_All/u.NumCalls
end;

{ Update days and pcr during fitsspecs. }
function fitsspecs (var u:userrec; var us:userspecsrec):boolean;
var days:integer;  { Days for fitsspecs }
    pcr:real;  { Pcr from PostCallRatio }
    thisyear,thismonth,thisday,t:word;  { Thisyear, thismonth, thisday and t for fitsspecs }
    lastcall:datetime;  { Lastcall for fitsspecs }

  { Check the value against the supplied bounds. }
  function inrange (n,min,max:integer):boolean;
  begin
    inrange:=(n>=min) and (n<=max)
  end;

begin
  unpacktime (u.laston,lastcall);
  getdate (thisyear,thismonth,thisday,t);
  days:=(thisyear-lastcall.year)*365+(thismonth-lastcall.month)*30+
        (thisday-lastcall.day);
  pcr:=PostCallRatio(u);
  fitsspecs:=inrange (u.level,us.minlevel,us.maxlevel) and
             inrange (days,us.minlaston,us.maxlaston) and
             (pcr>=us.minpcr) and (pcr<=us.maxpcr)
end;

{ Return MaxID. }
function HighestUserID: LongInt;
var
  U: UserRec;  { Data read from UFile }
  MaxID, I: LongInt;  { Maximum ID and i for HighestUserID }
begin
  MaxID:=0;
  Reset(UFile);
  for I:=1 to FileSize(UFile) do begin
    Seek(UFile,I);
    Read(UFile,U);
    if (U.UserID<100000) and (U.UserID>MaxID) then MaxID:=U.UserID
  end;
  close(UFile);
  HighestUserID:=MaxID
end;

begin
end.
