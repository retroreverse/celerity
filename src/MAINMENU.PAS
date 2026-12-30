{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit MAINMENU;

{Main-menu commands and system maintenance.}

interface

uses Vars, MAINCORE;

procedure ShowAutoMsg;
procedure WriteAutoMsg;
procedure UploadAutoMsg;
procedure offtcs;
procedure listusers;
procedure delerrlog;
procedure readerrlog;
procedure viewsyslog;
procedure ShowHistory;
procedure showsystemstatus;
procedure SetCalls;
procedure SetDaysUp;
procedure TruncUsers;
procedure settime;
procedure DriveLine(Drive: Byte; Total, Used, Free: Real);
procedure SystemInfo;
procedure diskcalcs;

implementation

uses Records, Subs1, SysAvail, GenSubs, LangText, MsgIO, Callog, TitlePg,
     UserRet, Protocol, DirTTT5, Crt, Dos, SysLog, ApUart, Modem;

procedure ShowAutoMsg;
begin
  printfile(Setup.Data_Dir+'auto.msg')
end;

procedure WriteAutoMsg;
var Source: String;
    Copied: Boolean;
begin
  if CurrentUser.Level>=Setup.AutoMsgLvl then begin
    Write(Txt($B5E));
    if GetYN(True) then begin
      Source:=EditMessageFile(False,True,0,0,'','');
      if Source<>'' then Copied:=copyfile(Source,Setup.Data_Dir+'auto.msg',True,False)
    end
  end
end;

procedure UploadAutoMsg;
var Reserved: Word;
    RetCode: Integer;
begin
  if CurrentUser.Level>=Setup.AutoMsgLvl then begin
    if not LocalCall then begin
      if not UploadFile('?',Setup.Temp_Dir,'auto.msg') then Exit
    end else begin
      DTTT.AllowCD:=False;
      LastInput:=Display_Directory(Setup.Data_Dir+'*.*',RetCode);
      if LastInput='' then Exit
    end;
    if not copyfile(LastInput,Setup.Data_Dir+'auto.msg',True,False) then Exit
  end
end;

procedure offtcs;
var I: Byte;
    Reserved: array[1..164] of Byte;
begin
  Write(Txt2($B68,Setup.LongName,Setup.ShortName));
  InputLimit:=1;
  writestr(Txt($B6A)+'@');
  if UpCase(LastInput[1])='Y' then begin
    Write(Txt($B6D));
    printfile(Setup.Display_Dir+'GoodBye');
    for I:=0 to 255 do Write(#0);
    disconnect(False)
  end else Write(Txt($B70))
end;

procedure listusers;
var I, First, Last, Line, Reserved: Integer;
    U: UserRec;
begin
  if CurrentUser.Level<Setup.ListUserLvl then Exit;
  Write(Txt($B7C));
  parserange(NumUsers,First,Last);
  if First=0 then Exit;
  Write(Txt($B7E));
  Line:=WhereY;
  if UserBreak then Exit;
  Reset(UFile);
  for I:=First to Last do begin
    Seek(UFile,I);
    Read(UFile,U);
    if Line mod (CurrentUser.DisplayLen-1)=0 then begin
      Write(Txt($B7F));
      Line:=1
    end;
    if (Length(U.Handle)>0) and ((U.Level>0) or issysop(3)) then begin
      Inc(Line);
      if Pos(Copy(U.PhoneNum,1,3),Setup.LocalCodes)>0 then
        Write(Txt10($B80,StrInt(I),U.Handle,Copy(U.PhoneNum+'   ',1,3),
          datestr(U.LastOn),StrInt(U.Level),U.Note,U.PrivNote,U.InterNetName,U.DataPhone,U.PhoneNum))
      else
        Write(Txt10($B81,StrInt(I),U.Handle,Copy(U.PhoneNum+'   ',1,3),
          datestr(U.LastOn),StrInt(U.Level),U.Note,U.PrivNote,U.InterNetName,U.DataPhone,U.PhoneNum));
      if UserBreak then begin
        close(UFile);
        Exit
      end
    end
  end;
  close(UFile);
  Write(Txt($B84))
end;

procedure delerrlog;
begin
  Write(Txt($B86));
  if not GetYN(True) then Exit;
  killfile(Setup.Node_Dir+'error.log');
  WriteSystemLog(2,2,'');
  Write(Txt($B88))
end;

procedure readerrlog;
begin
  if exist(Setup.Node_Dir+'Error.log') then printfile(Setup.Node_Dir+'Error.log')
  else Write(Txt($B8A));
  delerrlog
end;

procedure viewsyslog;
label Finished, NextGroup;

var Position: Integer;
    Status: Word;
    Entry: LogRec;
    EndOfGroup: Boolean;
    NextPosition: Integer;
    F: File of LogRec;
    LastTime: String;

  function IsGroupStart: Boolean;
  begin
    IsGroupStart:=(Entry.Menu=0) and (Entry.Subcommand in [0])
  end;

  procedure FindGroupStart;
  begin
    while Position<>0 do begin
      Position:=Position-1;
      Seek(F,Position);
      Read(F,Entry);
      if IsGroupStart then Exit
    end;
    Position:=-1
  end;

  procedure ShowLogEntry(First: Boolean);
  var Text: String[80];
      Marker: Integer;
      TimeText: String;
  begin
    Text:=LogText(Entry.Menu,Entry.Subcommand);
    Marker:=Pos('%',Text);
    if Marker<>0 then
      Text:=Copy(Text,1,Marker-1)+Entry.Param+Copy(Text,Marker+1,255);
    TimeText:=timestr(Entry.When);
    if First then
      Write(Txt5($B92,Text,datestr(Entry.When),timestr(Entry.When),'',''))
    else if LastTime<>TimeText then begin
      LastTime:=TimeText;
      Write(Txt5($B91,Text,datestr(Entry.When),TimeText,'',''))
    end else
      Write(Txt5($B90,Text,datestr(Entry.When),TimeText,'',''))
  end;

begin
  LastTime:='';
  Write(Txt($B94));
  WriteSystemLog(2,6,'');
  Position:=Setup.BbsNode;
  if Setup.BbsNode<>0 then begin
    writestr(Txt1($B95,StrInt(Setup.BbsNode))+'*');
    if valu(LastInput)<>0 then Position:=valu(LastInput);
    if LastInput='' then Position:=Setup.BbsNode
  end;
  Assign(F,Setup.Data_Dir+'syslog.'+StrInt(Position));
  repeat
    close(F);
    Status:=ResetFile(File(F),SizeOf(Entry),2);
    if Status=2 then Rewrite(F)
  until (Status=0) or hungupon;
  if IOResult<>0 then begin
    close(F);
    Exit
  end;
  Position:=FileSize(F);
NextGroup:
  clearbreak;
  FindGroupStart;
  if Position=-1 then begin
    close(F);
    Write(Txt($B98));
    if not GetYN(False) then Exit;
    Rewrite(F);
    close(F);
    Write(Txt($B99));
    WriteSystemLog(2,7,OnlineName);
    goto Finished
  end;
  Seek(F,Position);
  Read(F,Entry);
  ShowLogEntry(True);
  EndOfGroup:=False;
  while not Eof(F) and not UserBreak and not xpressed and not EndOfGroup do begin
    Read(F,Entry);
    EndOfGroup:=IsGroupStart;
    if not EndOfGroup then ShowLogEntry(False)
    else NextPosition:=Position+1
  end;
  repeat
    LastInput[1]:='-';
    LastInput[0]:=#0;
    writestr(Txt($B96)+'*');
    OutputLineCount:=0;
    if LastInput[1]='?' then Write(Txt($B97));
    if UpCase(LastInput[1])='R' then Position:=NextPosition;
  until (UpCase(LastInput[1])<>'?') or hungupon;
  if UpCase(LastInput[1])='Q' then Position:=0;
  if not xpressed and not hungupon then goto NextGroup;
  close(F);
  Write(Txt($B98));
  if not GetYN(False) then Exit;
  Rewrite(F);
  close(F);
  Write(Txt($B99));
  WriteSystemLog(2,7,OnlineName);
Finished:
end;

procedure ShowHistory;
var First, I: Integer;
    Status: Word;
    F: File of SystemHistoryRec;
    History: SystemHistoryRec;
begin
  if CurrentUser.Level<Setup.SysHistLvl then Exit;
  Write(Txt($B9A));
  Assign(F,Setup.Data_Dir+'HISTORY.DAT');
  I:=0;
  Status:=ResetFile(File(F),SizeOf(History),2);
  if Status=5 then repeat
    Inc(I);
    Delay(10);
    close(F);
    Status:=ResetFile(File(F),SizeOf(History),2)
  until (Status=0) or (I>3000);
  writestr(Txt1($B9C,StrInt(FileSize(F)))+'*');
  if (valu(LastInput)=0) or (UpCase(LastInput[1])='Q') then begin
    close(F);
    Exit
  end;
  First:=FileSize(F)-valu(LastInput)+1;
  if First<0 then First:=0;
  if First>=FileSize(F)-1 then First:=FileSize(F)-1;
  Write(Txt($B9E));
  for I:=FileSize(F) downto First do begin
    Seek(F,I-1);
    Read(F,History);
    Write(Txt10($BA0,StrInt(History.DayNumber),History.Date,StrInt(History.Calls),
      StrInt(History.Posts),StrInt(History.Email),StrInt(History.Uploads),
      StrInt(History.Downloads),StrInt(History.NewUsers),StrInt(History.Temp1),StrInt(History.Temp2)))
  end;
  close(F);
  Write(Txt($BA2));
  Writeln
end;

procedure showsystemstatus;
begin
  Reset(UFile);
  Write(Txt1($5BC,StrInt(FileSize(UFile)-1)));
  close(UFile);
  Write(Txt1($5BD,strlong(GetTotalCalls)));
  Write(Txt2($5BE,timestr(now),datestr(now)));
  Write(Txt($5C2))
end;

procedure SetCalls;
var Status: SystemCallsRec;
begin
  if not issysop(4) then Exit;
  if not ReadStatus(Status,0) then Exit;
  writestr(Txt1($BA4,strlong(Status.TotalCalls))+'*');
  if LastInput<>'' then Status.TotalCalls:=longvalu(LastInput);
  WriteStatus(Status,0)
end;

procedure SetDaysUp;
var Status: SystemCallsRec;
begin
  if not ReadStatus(Status,0) then Exit;
  if not issysop(4) then Exit;
  writestr(Txt1($BA6,strlong(Status.TotalDaysUp))+'*');
  if longvalu(LastInput)>0 then begin
    Status.TotalDaysUp:=longvalu(LastInput);
    WriteStatus(Status,0)
  end
end;

procedure TruncUsers;
begin
  if not issysop(4) then Exit;
  Reset(UFile);
  writestr(Txt1($BA8,strlong(FileSize(UFile)))+'*');
  if valu(LastInput)>0 then begin
    Seek(UFile,valu(LastInput)+1);
    Truncate(UFile);
    Write(Txt1($BAA,strlong(FileSize(UFile))))
  end;
  close(UFile)
end;

procedure settime;
var Minutes: Integer;
    R: Registers;
    DT: DateTime;
begin
  if not issysop(4) then Exit;
  Write(Txt2($BAE,timestr(now),datestr(now)));
  writestr(Txt($BB0)+'*');
  if LastInput<>'' then begin
    Minutes:=TimeLeft;
    UnpackTime(timeval(LastInput),DT);
    R.CH:=DT.Hour;
    R.CL:=DT.Min;
    R.DH:=0;
    R.DL:=0;
    R.AH:=$2D;
    Intr($21,R);
    if R.AL=$FF then Write(Txt($BB2));
    settimeleft(Minutes)
  end;
  writestr(Txt($BB4)+'*');
  if LastInput<>'' then begin
    UnpackTime(dateval(LastInput),DT);
    R.DL:=DT.Day;
    R.DH:=DT.Month;
    R.CX:=DT.Year;
    R.AH:=$2B;
    Intr($21,R);
    if R.AL=$FF then Write(Txt($BB6))
  end;
  WriteSystemLog(2,4,'');
  Write(Txt2($BAE,timestr(now),datestr(now)))
end;

procedure DriveLine(Drive: Byte; Total, Used, Free: Real);
var DriveText, TotalText, UsedText, FreeText: String[15];
begin
  DriveText:='???';
  TotalText:='???';
  UsedText:='???';
  FreeText:='???';
  if Total<1024.0 then TotalText:=strlong(Trunc(Total))+'K'
  else if Total<2147483647.0 then TotalText:=strlong(Trunc(Total/1024.0))+'M';
  if Used<1024.0 then UsedText:=strlong(Trunc(Used))+'K'
  else if Used<2147483647.0 then UsedText:=strlong(Trunc(Used/1024.0))+'M';
  if Free<1024.0 then FreeText:=strlong(Trunc(Free))+'K'
  else if Free<2147483647.0 then FreeText:=strlong(Trunc(Free/1024.0))+'M';
  DriveText:=Chr(Drive+Ord('A'));
  if Drive=$FF then DriveText:='All';
  Write(Txt5($AC1,DriveText,TotalText,UsedText,FreeText,''))
end;

procedure diskcalcs;
type DiskEntry = record
       Total, Used: Real
     end;
var I: Integer;
    Search: SearchRec;
    Total, Used, Free, GrandTotal, GrandUsed, GrandFree: Real;
    Drives: array[2..24] of DiskEntry;
    Reserved: LongInt;
    F: Text;
    Line: String[80];
    Drive: Byte;
    Unused: Real;
begin
  if CurrentUser.Level<Setup.SyStatLvl then Exit;
  for I:=2 to 24 do Drives[I].Total:=0.0;
  GrandTotal:=0.0;
  Unused:=0.0;
  GrandUsed:=0.0;
  GrandFree:=0.0;
  if exist(Setup.Main_Dir+'cheat.dat') then begin
    Assign(F,Setup.Main_Dir+'cheat.dat');
    Reset(F);
    repeat
      ReadLn(F,Line);
      if Length(Line)>0 then
        with Drives[valu(Copy(Line,1,2))] do begin
          Total:=longvalu(Copy(Line,Pos('S:',Line)+2,7));
          Used:=longvalu(Copy(Line,Pos('U:',Line)+2,7))
        end
    until Eof(F);
    TextClose(F);
    close(F)
  end;
  if (CurrentUser.Level<Setup.SyStatLvl) and not IsAuthor then Exit;
  Write(Txt($AC7));
  for I:=2 to 24 do
    if Drives[I].Total>0.0 then begin
      DriveLine(I,Drives[I].Total,Drives[I].Used,Drives[I].Total-Drives[I].Used);
      GrandTotal:=GrandTotal+Drives[I].Total;
      GrandUsed:=GrandUsed+Drives[I].Used;
      GrandFree:=GrandFree+Drives[I].Total-Drives[I].Used
    end else begin
      FindFirst(Chr(I+Ord('A'))+':\*.*',AnyFile,Search);
      if DosError=0 then begin
        Drive:=I;
        Total:=DiskSize(I+1)/1024.0;
        Free:=DiskFree(I+1)/1024.0;
        Used:=Total-Free;
        GrandTotal:=GrandTotal+Total;
        GrandFree:=GrandFree+Free;
        GrandUsed:=GrandUsed+Used;
        DriveLine(I,Total,Used,Free)
      end
    end;
  DriveLine($FF,GrandTotal,GrandUsed,GrandFree);
  Write(Txt($ACA))
end;

procedure SystemInfo;
var Status: SystemCallsRec;
    History: SystemHistoryRec;
    BaseAddress, Error: Integer;
    CallsPerDay: Real;
    StatusRead: Boolean;
begin
  StatusRead:=ReadStatus(Status,0);
  ReadHistory(History);
  if Status.TotalDaysUp>0 then CallsPerDay:=Status.TotalCalls div Status.TotalDaysUp
  else CallsPerDay:=Status.TotalCalls;
  Writeln;
  Write(Txt($AD2));
  Write(Txt5($AD5,systemname,'2.04R',LongDate('05/17/96'),'',''));
  Write(Txt5($AD8,'0.60','CelToScn','0.0',Setup.NetNode,StrInt(Setup.HubNum)));
  Write(Txt2($ADB,timestr(now),datestr(now)));
  Write(Txt2($ADF,RegisteredSysop,RegistrationNumber));
  if Setup.BbsNode>0 then
    Write(Txt2($AE2,StrInt(Setup.BbsNode),Setup.NodeName));
  Write(Txt2($AE5,StrInt(History.Calls),strlong(Status.TotalCalls)));
  Write(Txt2($AE8,StrInt(Status.TotalDaysUp),streal(CallsPerDay)));
  if Setup.BaseAddr[1]<>'$' then Setup.BaseAddr:='$'+Setup.BaseAddr;
  Val(Setup.BaseAddr,BaseAddress,Error);
  Write(Txt1($AEB,'Async Professional'));
  Write(Txt5($AEE,UartTypeString[ClassifyUart(BaseAddress,True)],
    strlong(Setup.InBuffer),strlong(Setup.OutBuffer),
    strlong(SentBytes),strlong(ReceivedBytes)))
end;

begin
end.
