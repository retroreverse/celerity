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

procedure LogCaller(Name: MStr);
var
  F: File of CallerLogRec;
  Caller: CallerLogRec;
  Reserved: array[1..140] of Byte;
  Count, I, Error: Word;
  ListFile: Text;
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

function getlastcaller(Position: Byte): CallerLine;
var
  F: File of CallerLogRec;
  Caller: CallerLogRec;
  Reserved: array[1..144] of Byte;
  Error: Word;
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

procedure NotifyUserID(MessageText: String; UserID: LongInt);
var F: Text;
begin
  Assign(F,Setup.Mail_Dir+strlong(UserID)+'.not');
  Append(F);
  if IOResult<>0 then Rewrite(F);
  Writeln(F,MessageText);
  TextClose(F);
  close(F)
end;

procedure NotifyUser(MessageText, UserName: String);
var F: Text;
begin
  Assign(F,Setup.Mail_Dir+strlong(FindUserID(UserName))+'.not');
  Append(F);
  if IOResult<>0 then Rewrite(F);
  Writeln(F,MessageText);
  TextClose(F);
  close(F)
end;

procedure LogTransfer(FileName, OtherUser: MStr; Bytes: LongInt;
  CPS: Word; Upload: Boolean);
var
  F: File of XferListRec;
  Count, I: Integer;
  Entry: XferListRec;
  Error: Word;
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

procedure EchoLog(Menu, Subcommand: Integer; Parameter: UpStr);
type
  PrintLogSetup = packed record
    Prefix: array[1..1148] of Byte;
    Target: String[30];
    Tail: array[1..SizeOf(SetupType)-1148-31] of Byte;
  end;
var
  Position: Integer;
  Line: String;

  procedure PrintLogLine(Line: String);
  var
    Target: String;
    F: Text;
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

procedure WriteSystemLog(Menu, Subcommand: Integer; Parameter: UpStr);
var
  Error: Word;
  Entry: LogRec;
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

function IOErrorText(Code: Integer): CallerLine;
var Reserved: array[1..424] of Byte;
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

procedure LogError(ErrorText, ProcName, Parameter: CallerLine);
var
  Position, Error: Integer;
  Placeholder: Char;
  F: Text;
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

procedure LogFileError(ProcName, FileName: MStr);
begin
  LogError('%I accessing %1 in %P',ProcName,FileName)
end;

procedure AppendErrorLog(MessageText: String);
var F: Text;
begin
  Assign(F,Setup.Data_Dir+'error.log');
  Append(F);
  if IOResult<>0 then Rewrite(F);
  Writeln(F,MessageText);
  TextClose(F);
  close(F)
end;

procedure LogNewUser(User: UserRec);
type
  NewUserLogRec = record
    Stamp: LongInt;
    User: UserRec;
  end;
var
  Entry: NewUserLogRec;
  F: File of NewUserLogRec;
  Error: Word;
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
