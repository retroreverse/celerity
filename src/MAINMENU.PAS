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

{ Show auto message using printfile. }
procedure ShowAutoMsg;
begin
  printfile(Setup.Data_Dir+'auto.msg')
end;

{ Write auto message and update Source. }
procedure WriteAutoMsg;
var Source: String;  { Source from EditMessageFile }
    Copied: Boolean;  { Copied from copyfile }
begin
  if CurrentUser.Level>=Setup.AutoMsgLvl then begin
    Write(Txt(2910));
    if GetYN(True) then begin
      Source:=EditMessageFile(False,True,0,0,'','');
      if Source<>'' then Copied:=copyfile(Source,Setup.Data_Dir+'auto.msg',True,False)
    end
  end
end;

{ Update DTTT.AllowCD and LastInput during UploadAutoMsg. }
procedure UploadAutoMsg;
var Reserved: Word;  { Reserved storage }
    RetCode: Integer;  { Ret code for UploadAutoMsg }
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

{ Call printfile and disconnect from offtcs. }
procedure offtcs;
var I: Byte;
    Reserved: array[1..164] of Byte;  { Reserved storage }
begin
  Write(Txt2(2920,Setup.LongName,Setup.ShortName));
  InputLimit:=1;
  writestr(Txt(2922)+'@');
  if UpCase(LastInput[1])='Y' then begin
    Write(Txt(2925));
    printfile(Setup.Display_Dir+'GoodBye');
    for I:=0 to 255 do Write(#0);
    disconnect(False)
  end else Write(Txt(2928))
end;

{ List users and update Line. }
procedure listusers;
var I, First, Last, Line, Reserved: Integer;  { I, first, last, line and reserved for listusers }
    U: UserRec;  { Data read from UFile }
begin
  if CurrentUser.Level<Setup.ListUserLvl then Exit;
  Write(Txt(2940));
  parserange(NumUsers,First,Last);
  if First=0 then Exit;
  Write(Txt(2942));
  Line:=WhereY;
  if UserBreak then Exit;
  Reset(UFile);
  for I:=First to Last do begin
    Seek(UFile,I);
    Read(UFile,U);
    if Line mod (CurrentUser.DisplayLen-1)=0 then begin
      Write(Txt(2943));
      Line:=1
    end;
    if (Length(U.Handle)>0) and ((U.Level>0) or issysop(3)) then begin
      Inc(Line);
      if Pos(Copy(U.PhoneNum,1,3),Setup.LocalCodes)>0 then
        Write(Txt10(2944,StrInt(I),U.Handle,Copy(U.PhoneNum+'   ',1,3),
          datestr(U.LastOn),StrInt(U.Level),U.Note,U.PrivNote,U.InterNetName,U.DataPhone,U.PhoneNum))
      else
        Write(Txt10(2945,StrInt(I),U.Handle,Copy(U.PhoneNum+'   ',1,3),
          datestr(U.LastOn),StrInt(U.Level),U.Note,U.PrivNote,U.InterNetName,U.DataPhone,U.PhoneNum));
      if UserBreak then begin
        close(UFile);
        Exit
      end
    end
  end;
  close(UFile);
  Write(Txt(2948))
end;

{ Remove the error log. }
procedure delerrlog;
begin
  Write(Txt(2950));
  if not GetYN(True) then Exit;
  killfile(Setup.Node_Dir+'error.log');
  WriteSystemLog(2,2,'');
  Write(Txt(2952))
end;

{ Read errlog using Error.log. }
procedure readerrlog;
begin
  if exist(Setup.Node_Dir+'Error.log') then printfile(Setup.Node_Dir+'Error.log')
  else Write(Txt(2954));
  delerrlog
end;

{ Update LastTime and Position during viewsyslog. }
procedure viewsyslog;
label Finished, NextGroup;

var Position: Integer;  { Record position for F }
    Status: Word;  { Status from ResetFile }
    Entry: LogRec;  { Data read from F }
    EndOfGroup: Boolean;  { End of group flag for viewsyslog }
    NextPosition: Integer;  { Next position for viewsyslog }
    F: File of LogRec;  { File opened using Setup.Data_Dir }
    LastTime: String;  { Last time for viewsyslog }

  { Check IsGroupStart for the caller. }
  function IsGroupStart: Boolean;
  begin
    IsGroupStart:=(Entry.Menu=0) and (Entry.Subcommand in [0])
  end;

  { Find group start and update Position. }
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

  { Show log entry and update Text. }
  procedure ShowLogEntry(First: Boolean);
  var Text: String[80];  { Text from LogText }
      Marker: Integer;  { Marker for ShowLogEntry }
      TimeText: String;  { Time text from timestr }
  begin
    Text:=LogText(Entry.Menu,Entry.Subcommand);
    Marker:=Pos('%',Text);
    if Marker<>0 then
      Text:=Copy(Text,1,Marker-1)+Entry.Param+Copy(Text,Marker+1,255);
    TimeText:=timestr(Entry.When);
    if First then
      Write(Txt5(2962,Text,datestr(Entry.When),timestr(Entry.When),'',''))
    else if LastTime<>TimeText then begin
      LastTime:=TimeText;
      Write(Txt5(2961,Text,datestr(Entry.When),TimeText,'',''))
    end else
      Write(Txt5(2960,Text,datestr(Entry.When),TimeText,'',''))
  end;

begin
  LastTime:='';
  Write(Txt(2964));
  WriteSystemLog(2,6,'');
  Position:=Setup.BbsNode;
  if Setup.BbsNode<>0 then begin
    writestr(Txt1(2965,StrInt(Setup.BbsNode))+'*');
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
    Write(Txt(2968));
    if not GetYN(False) then Exit;
    Rewrite(F);
    close(F);
    Write(Txt(2969));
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
    writestr(Txt(2966)+'*');
    OutputLineCount:=0;
    if LastInput[1]='?' then Write(Txt(2967));
    if UpCase(LastInput[1])='R' then Position:=NextPosition;
  until (UpCase(LastInput[1])<>'?') or hungupon;
  if UpCase(LastInput[1])='Q' then Position:=0;
  if not xpressed and not hungupon then goto NextGroup;
  close(F);
  Write(Txt(2968));
  if not GetYN(False) then Exit;
  Rewrite(F);
  close(F);
  Write(Txt(2969));
  WriteSystemLog(2,7,OnlineName);
Finished:
end;

{ Show history using HISTORY.DAT. }
procedure ShowHistory;
var First, I: Integer;  { First and i for ShowHistory }
    Status: Word;  { Status from ResetFile }
    F: File of SystemHistoryRec;  { File opened using Setup.Data_Dir }
    History: SystemHistoryRec;  { Data read from F }
begin
  if CurrentUser.Level<Setup.SysHistLvl then Exit;
  Write(Txt(2970));
  Assign(F,Setup.Data_Dir+'HISTORY.DAT');
  I:=0;
  Status:=ResetFile(File(F),SizeOf(History),2);
  if Status=5 then repeat
    Inc(I);
    Delay(10);
    close(F);
    Status:=ResetFile(File(F),SizeOf(History),2)
  until (Status=0) or (I>3000);
  writestr(Txt1(2972,StrInt(FileSize(F)))+'*');
  if (valu(LastInput)=0) or (UpCase(LastInput[1])='Q') then begin
    close(F);
    Exit
  end;
  First:=FileSize(F)-valu(LastInput)+1;
  if First<0 then First:=0;
  if First>=FileSize(F)-1 then First:=FileSize(F)-1;
  Write(Txt(2974));
  for I:=FileSize(F) downto First do begin
    Seek(F,I-1);
    Read(F,History);
    Write(Txt10(2976,StrInt(History.DayNumber),History.Date,StrInt(History.Calls),
      StrInt(History.Posts),StrInt(History.Email),StrInt(History.Uploads),
      StrInt(History.Downloads),StrInt(History.NewUsers),StrInt(History.Temp1),StrInt(History.Temp2)))
  end;
  close(F);
  Write(Txt(2978));
  Writeln
end;

{ Show systemstatus. }
procedure showsystemstatus;
begin
  Reset(UFile);
  Write(Txt1(1468,StrInt(FileSize(UFile)-1)));
  close(UFile);
  Write(Txt1(1469,strlong(GetTotalCalls)));
  Write(Txt2(1470,timestr(now),datestr(now)));
  Write(Txt(1474))
end;

{ Set calls and update Status.TotalCalls. }
procedure SetCalls;
var Status: SystemCallsRec;  { Working SystemCallsRec record }
begin
  if not issysop(4) then Exit;
  if not ReadStatus(Status,0) then Exit;
  writestr(Txt1(2980,strlong(Status.TotalCalls))+'*');
  if LastInput<>'' then Status.TotalCalls:=longvalu(LastInput);
  WriteStatus(Status,0)
end;

{ Set days up and update Status.TotalDaysUp. }
procedure SetDaysUp;
var Status: SystemCallsRec;  { Working SystemCallsRec record }
begin
  if not ReadStatus(Status,0) then Exit;
  if not issysop(4) then Exit;
  writestr(Txt1(2982,strlong(Status.TotalDaysUp))+'*');
  if longvalu(LastInput)>0 then begin
    Status.TotalDaysUp:=longvalu(LastInput);
    WriteStatus(Status,0)
  end
end;

{ Call Truncate from TruncUsers. }
procedure TruncUsers;
begin
  if not issysop(4) then Exit;
  Reset(UFile);
  writestr(Txt1(2984,strlong(FileSize(UFile)))+'*');
  if valu(LastInput)>0 then begin
    Seek(UFile,valu(LastInput)+1);
    Truncate(UFile);
    Write(Txt1(2986,strlong(FileSize(UFile))))
  end;
  close(UFile)
end;

{ Set time and update Minutes. }
procedure settime;
var Minutes: Integer;  { Minutes for settime }
    R: Registers;  { R for settime }
    DT: DateTime;  { Dt for settime }
begin
  if not issysop(4) then Exit;
  Write(Txt2(2990,timestr(now),datestr(now)));
  writestr(Txt(2992)+'*');
  if LastInput<>'' then begin
    Minutes:=TimeLeft;
    UnpackTime(timeval(LastInput),DT);
    R.CH:=DT.Hour;
    R.CL:=DT.Min;
    R.DH:=0;
    R.DL:=0;
    R.AH:=45;
    Intr($21,R);
    if R.AL=$FF then Write(Txt(2994));
    settimeleft(Minutes)
  end;
  writestr(Txt(2996)+'*');
  if LastInput<>'' then begin
    UnpackTime(dateval(LastInput),DT);
    R.DL:=DT.Day;
    R.DH:=DT.Month;
    R.CX:=DT.Year;
    R.AH:=43;
    Intr($21,R);
    if R.AL=$FF then Write(Txt(2998))
  end;
  WriteSystemLog(2,4,'');
  Write(Txt2(2990,timestr(now),datestr(now)))
end;

{ Update DriveText and TotalText during DriveLine. }
procedure DriveLine(Drive: Byte; Total, Used, Free: Real);
var DriveText, TotalText, UsedText, FreeText: String[15];  { Drive text, total text, used text and free text for DriveLine }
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
  Write(Txt5(2753,DriveText,TotalText,UsedText,FreeText,''))
end;

{ Access cheat.dat. }
procedure diskcalcs;
type DiskEntry = record
       Total, Used: Real  { +0x00 Total and used in DiskEntry }
     end;
var I: Integer;
    Search: SearchRec;  { Working SearchRec record }
    Total, Used, Free, GrandTotal, GrandUsed, GrandFree: Real;  { Total through grand free for diskcalcs }
    Drives: array[2..24] of DiskEntry;  { Drives table for diskcalcs }
    Reserved: LongInt;  { Reserved storage }
    F: Text;  { File opened using Setup.Main_Dir }
    Line: String[80];  { Line for diskcalcs }
    Drive: Byte;  { Drive for diskcalcs }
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
  Write(Txt(2759));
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
  Write(Txt(2762))
end;

{ Update StatusRead and CallsPerDay during SystemInfo. }
procedure SystemInfo;
var Status: SystemCallsRec;  { Working SystemCallsRec record }
    History: SystemHistoryRec;  { Working SystemHistoryRec record }
    BaseAddress, Error: Integer;  { Base address and error for SystemInfo }
    CallsPerDay: Real;  { Calls per day for SystemInfo }
    StatusRead: Boolean;  { Status read from ReadStatus }
begin
  StatusRead:=ReadStatus(Status,0);
  ReadHistory(History);
  if Status.TotalDaysUp>0 then CallsPerDay:=Status.TotalCalls div Status.TotalDaysUp
  else CallsPerDay:=Status.TotalCalls;
  Writeln;
  Write(Txt(2770));
  Write(Txt5(2773,systemname,'2.04R',LongDate('05/17/96'),'',''));
  Write(Txt5(2776,'0.60','CelToScn','0.0',Setup.NetNode,StrInt(Setup.HubNum)));
  Write(Txt2(2779,timestr(now),datestr(now)));
  Write(Txt2(2783,RegisteredSysop,RegistrationNumber));
  if Setup.BbsNode>0 then
    Write(Txt2(2786,StrInt(Setup.BbsNode),Setup.NodeName));
  Write(Txt2(2789,StrInt(History.Calls),strlong(Status.TotalCalls)));
  Write(Txt2(2792,StrInt(Status.TotalDaysUp),streal(CallsPerDay)));
  if Setup.BaseAddr[1]<>'$' then Setup.BaseAddr:='$'+Setup.BaseAddr;
  Val(Setup.BaseAddr,BaseAddress,Error);
  Write(Txt1(2795,'Async Professional'));
  Write(Txt5(2798,UartTypeString[ClassifyUart(BaseAddress,True)],
    strlong(Setup.InBuffer),strlong(Setup.OutBuffer),
    strlong(SentBytes),strlong(ReceivedBytes)))
end;

begin
end.
