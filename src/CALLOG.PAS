{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit CALLOG;
{Caller and activity logs. CallerLogRec is from the shipped Celerity
 RECORDS.PAS; SUBS1.PAS from TCS 1.50 identifies the error-log lineage.}

interface

uses Records, GENSUBS;

type CallerLine = String[80];


procedure LogCaller(Name: MStr);
function getlastcaller(Position: Byte): CallerLine;
procedure NotifyUserID(MessageText: String; UserID: LongInt);
procedure NotifyUser(MessageText, UserName: String);
procedure LogTransfer(FileName, OtherUser: MStr; Bytes: LongInt;
  CPS: Word; Upload: Boolean);
procedure EchoLog(Menu, Subcommand: Integer; Parameter: UpStr);
procedure LogError(ErrorText, ProcName, Parameter: CallerLine);
function IOErrorText(Code: Integer): CallerLine;
procedure LogFileError(ProcName, FileName: MStr);
procedure WriteSystemLog(Menu, Subcommand: Integer; Parameter: UpStr);
procedure AppendErrorLog(MessageText: String);
procedure LogNewUser(User: UserRec);

implementation

uses Vars, USERRET, SYSLOG, SUBS1, SYSAVAIL;

{ Log caller using Caller.log and caller.lst. }
procedure LogCaller(Name: MStr);
var
  F: File of CallerLogRec;  { File opened using Setup.Data_Dir }
  Caller: CallerLogRec;  { Data read from F }
  Reserved: array[1..140] of Byte;  { Reserved storage }
  Count, I, Error: Word;  { Count, i and error for LogCaller }
  ListFile: Text;  { File opened using Setup.Node_Dir }
begin
  Assign(F,Setup.Data_Dir+'Caller.log');
  repeat
    close(F);
    Error:=ResetFile(File(F),SizeOf(Caller),2);
    if Error=2 then Rewrite(F)
  until (Error=0) or hungupon;
  if Error<>0 then begin
    close(F);
    Exit
  end;
  Count:=FileSize(F);
  if Count>250 then Count:=250;
  if Count>0 then
    for I:=Count-1 downto 0 do begin
      Seek(F,I);
      Read(F,Caller);
      Seek(F,I+1);
      Write(F,Caller)
    end;
  FillChar(Caller,SizeOf(Caller),0);
  Caller.UserName:=Name;
  Caller.Location:='';
  Caller.CallNumber:=GetTotalCalls;
  Caller.TimeOfCall:=now;
  Caller.Speed:=StatusBaud;
  Caller.ConnectMode:=0;
  Caller.NodeNumber:=Setup.BBSNode;
  Seek(F,0);
  Write(F,Caller);
  close(F);

  Assign(ListFile,Setup.Node_Dir+'caller.lst');
  Rewrite(ListFile);
  Writeln(ListFile,CurrentUser.Handle);
  Writeln(ListFile,CurrentUser.UserID);
  Writeln(ListFile,Setup.BBSNode);
  Writeln(ListFile,datestr(now));
  Writeln(ListFile,timestr(now));
  Writeln(ListFile,StatusBaud);
  Writeln(ListFile,ConnectText);
  TextClose(ListFile);
  close(ListFile)
end;

{ Retrieve lastcaller using Caller.log. }
function getlastcaller(Position: Byte): CallerLine;
var
  F: File of CallerLogRec;  { File opened using Setup.Data_Dir }
  Caller: CallerLogRec;  { Data read from F }
  Reserved: array[1..144] of Byte;  { Reserved storage }
  Error: Word;  { Error from ResetFile }
begin
  Assign(F,Setup.Data_Dir+'Caller.log');
  Error:=ResetFile(File(F),SizeOf(Caller),2);
  getlastcaller:='';
  if Error<>0 then begin
    close(F);
    Exit
  end else begin
    Seek(F,Position+0);
    Read(F,Caller);
    getlastcaller:=Caller.UserName+' at '+timestr(Caller.TimeOfCall)
  end;
  close(F)
end;

{ Call Append from NotifyUserID. }
procedure NotifyUserID(MessageText: String; UserID: LongInt);
var F: Text;  { File opened using Setup.Mail_Dir }
begin
  Assign(F,Setup.Mail_Dir+strlong(UserID)+'.not');
  Append(F);
  if IOResult<>0 then Rewrite(F);
  Writeln(F,MessageText);
  TextClose(F);
  close(F)
end;

{ Call Append from NotifyUser. }
procedure NotifyUser(MessageText, UserName: String);
var F: Text;  { File opened using Setup.Mail_Dir }
begin
  Assign(F,Setup.Mail_Dir+strlong(FindUserID(UserName))+'.not');
  Append(F);
  if IOResult<>0 then Rewrite(F);
  Writeln(F,MessageText);
  TextClose(F);
  close(F)
end;

{ Log transfer using xferlist.upl and xferlist.dnl. }
procedure LogTransfer(FileName, OtherUser: MStr; Bytes: LongInt;
  CPS: Word; Upload: Boolean);
var
  F: File of XferListRec;  { File opened using Setup.Data_Dir }
  Count, I: Integer;  { Count and i for LogTransfer }
  Entry: XferListRec;  { Data read from F }
  Error: Word;  { Error from ResetFile }
begin
  if Upload then Assign(F,Setup.Data_Dir+'xferlist.upl')
  else Assign(F,Setup.Data_Dir+'xferlist.dnl');
  Error:=ResetFile(File(F),SizeOf(Entry),2);
  if Error=2 then Rewrite(F)
  else if Error<>0 then begin
    close(F);
    Exit
  end;
  Count:=FileSize(F);
  if Count>500 then begin
    for I:=50 to FileSize(F) do begin
      Seek(F,I);
      Read(F,Entry);
      Seek(F,I-50);
      Write(F,Entry)
    end;
    Seek(F,FileSize(F)-50);
    Truncate(F)
  end;
  Entry.Size:=Bytes;
  Entry.UserName:=OnlineName;
  Entry.UploadedBy:=OtherUser;
  Entry.When:=now;
  Entry.FileName:=FileName;
  Entry.CPS:=CPS;
  Seek(F,FileSize(F));
  Write(F,Entry);
  close(F)
end;

{ Update Line and Position during EchoLog. }
procedure EchoLog(Menu, Subcommand: Integer; Parameter: UpStr);
type
  PrintLogSetup = packed record
    Prefix: array[1..1148] of Byte;  { +0x00 Prefix entries in PrintLogSetup }
    Target: String[30];  { +0x47C Target in PrintLogSetup }
    Tail: array[1..SizeOf(SetupType)-1148-31] of Byte;  { +0x49B Tail entries in PrintLogSetup }
  end;
var
  Position: Integer;  { Position for EchoLog }
  Line: String;  { Line from LogText }

  { Print log line and update Target. }
  procedure PrintLogLine(Line: String);
  var
    Target: String;  { Target from UpString }
    F: Text;  { File opened using PrintLogSetup }
  begin
    {2.04 stores the configured printer or file name in an old setup field.}
    Target:=UpString(PrintLogSetup(Setup).Target);
    if Pos(':',Target)>0 then begin
      Assign(F,PrintLogSetup(Setup).Target);
      Rewrite(F)
    end else begin
      Assign(F,Setup.Node_Dir+PrintLogSetup(Setup).Target);
      if exist(Setup.Node_Dir+PrintLogSetup(Setup).Target) then Append(F)
      else Rewrite(F)
    end;
    Writeln(F,Line);
    TextClose(F);
    close(F)
  end;

begin
  Line:=LogText(Menu,Subcommand);
  Position:=Pos('%',Line);
  if Position<>0 then Line:=Copy(Line,1,Position-1)+Parameter+Copy(Line,Position+1,255);
  if (Menu=0) and (Subcommand=0) then
    Line:=#13+datestr(now)+' '+timestr(now)+': '+Line;
  case Setup.PrintUserLog of
    0: ;
    1: if Menu=0 then PrintLogLine(Line);
    2: if Byte(Menu) in [0..2,5,12,15..19] then PrintLogLine(Line);
    3: PrintLogLine(Line)
  end
end;

{ Write system log and update Entry.Menu. }
procedure WriteSystemLog(Menu, Subcommand: Integer; Parameter: UpStr);
var
  Error: Word;  { Error from ResetFile }
  Entry: LogRec;  { Data written to SystemLogFile }
begin
  Entry.Menu:=Menu;
  Entry.Subcommand:=Subcommand;
  Entry.When:=now;
  Entry.Param:=Parameter;
  repeat
    close(SystemLogFile);
    Error:=ResetFile(File(SystemLogFile),SizeOf(Entry),2);
    if Error=2 then Rewrite(SystemLogFile)
  until (Error=0) or hungupon;
  Seek(SystemLogFile,FileSize(SystemLogFile));
  Write(SystemLogFile,Entry);
  close(SystemLogFile);
  EchoLog(Menu,Subcommand,Parameter)
end;

{ Translate an I/O error code into text. }
function IOErrorText(Code: Integer): CallerLine;
var Reserved: array[1..424] of Byte;  { Reserved storage }
begin
  case Code of
    0: IOErrorText:='';
    1: IOErrorText:='Invalid function number';
    2: IOErrorText:='File not found';
    3: IOErrorText:='Path not found';
    4: IOErrorText:='Too many open files';
    5: IOErrorText:='File access denied';
    6: IOErrorText:='Invalid file handle';
    162: IOErrorText:='Sharing conflict';
    243: IOErrorText:='Out of files';
    else IOErrorText:='Unknown:'+StrInt(Code)
  end
end;

{ Log error using Error.Log. }
procedure LogError(ErrorText, ProcName, Parameter: CallerLine);
var
  Position, Error: Integer;  { Position and error for LogError }
  Placeholder: Char;  { Placeholder for LogError }
  F: Text;  { File opened using Setup.Data_Dir }
begin
  Error:=IOResult;
  repeat
    Position:=Pos('%',ErrorText);
    if Position<>0 then begin
      Placeholder:=ErrorText[Position+1];
      Delete(ErrorText,Position,2);
      case UpCase(Placeholder) of
        '1': Insert(Parameter,ErrorText,Position);
        'P': Insert(ProcName,ErrorText,Position);
        'I': Insert(IOErrorText(IOCode),ErrorText,Position)
      end
    end
  until Position=0;
  Assign(F,Setup.Data_Dir+'Error.Log');
  Append(F);
  if IOResult<>0 then begin
    close(F);
    Rewrite(F);
    Writeln(F,'Error Log reset at ',datestr(now),' ',timestr(now));
    Writeln(F,'컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴�');
    Writeln(F)
  end;
  if OnlineName='' then
    Writeln(F,'Someone was logging in on ',datestr(now),
      ' at ',timestr(now),' when:')
  else
    Writeln(F,OnlineName,' was On-Line on ',datestr(now),
      ' at ',timestr(now),' when:');
  Writeln(F,ErrorText);
  Writeln(F);
  TextClose(F);
  close(F);
  Error:=IOResult;
  WriteSystemLog(0,4,ErrorText);
  Write(ErrorText)
end;

{ Log file error using LogError. }
procedure LogFileError(ProcName, FileName: MStr);
begin
  LogError('%I accessing %1 in %P',ProcName,FileName)
end;

{ Append error log using error.log. }
procedure AppendErrorLog(MessageText: String);
var F: Text;  { File opened using Setup.Data_Dir }
begin
  Assign(F,Setup.Data_Dir+'error.log');
  Append(F);
  if IOResult<>0 then Rewrite(F);
  Writeln(F,MessageText);
  TextClose(F);
  close(F)
end;

{ Log new user using newuser.dat. }
procedure LogNewUser(User: UserRec);
type
  NewUserLogRec = record
    Stamp: LongInt;  { +0x00 Stamp in NewUserLogRec }
    User: UserRec;  { User in NewUserLogRec }
  end;
var
  Entry: NewUserLogRec;  { Data written to F }
  F: File of NewUserLogRec;  { File opened using Setup.Data_Dir }
  Error: Word;  { Error from ResetFile }
begin
  Entry.Stamp:=now;
  Entry.User:=User;
  Assign(F,Setup.Data_Dir+'newuser.dat');
  repeat
    close(F);
    Error:=ResetFile(File(F),SizeOf(Entry),2);
    if Error=2 then Rewrite(F)
  until (Error=0) or hungupon;
  Seek(F,FileSize(F));
  Write(F,Entry);
  close(F)
end;

begin
end.
