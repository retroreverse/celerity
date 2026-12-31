{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit STATMENU;
{System status and caller displays evolved from the Forum status menu.
 Uses Celerity's packaged history, caller log, user and language records.}

interface

uses Records, Vars, CALLOG, MAILRET, SUBS1, SYSAVAIL, GENSUBS,
     MAINCORE, LANGTEXT, TERMIO;

procedure ShowLoginStatistics;
procedure ShowTransferStatistics;
procedure ShowDefaultUserStats;
procedure ShowTransferPolicy;
procedure ShowStatFile(FileName: DisplayPath);
procedure ShowUserStatistics;
procedure ApplyUserNotices(var U: UserRec);

const
  MasterSearchFlag: Boolean = False; { DS:042A }

var
  TransferScore: LongInt;  { Transfer score in STATMENU }
  StatReserved: Word;  { Stat reserved in STATMENU }

implementation

{ Show login statistics and update ReadOK. }
procedure ShowLoginStatistics;
var
  PreviousCaller: String;  { Previous caller for ShowLoginStatistics }
  Total: LongInt;  { Total for ShowLoginStatistics }
  ReadOK: Boolean;  { Read ok from ReadStatus }
  Status: SystemCallsRec;  { Working SystemCallsRec record }
  History: SystemHistoryRec;  { Working SystemHistoryRec record }
begin
  ReadOK:=ReadStatus(Status,0);
  ReadHistory(History);
  Write(Txt10(3750,StrInt(Integer(LoginStat1)),StrInt(Integer(LoginStat2)),
    StrInt(Integer(LoginStat3)),strlong(LoginStat4),StrInt(CountUnvotedUsers),
    StrInt(GetNumMail(CurrentUser.Handle)),datestr(PreviousLogon),
    timestr(PreviousLogon),StrInt(LoginStat5),getlastcaller(1)))
end;

{ Show transfer statistics and update TransferScore. }
procedure ShowTransferStatistics;
var
  SavedUserStats: array[1..264] of Byte;  { Saved user stats table for ShowTransferStatistics }
begin
  TransferScore:=Integer(CurrentUser.Uploads_All);
  TransferScore:=TransferScore*100;
  CurrentUser.Uploads_All:=Abs(Integer(CurrentUser.Uploads_All));
  CurrentUser.UpBytes_All:=Abs(CurrentUser.UpBytes_All);
  CurrentUser.Dnloads_all:=Abs(Integer(CurrentUser.Dnloads_all));
  CurrentUser.DnBytes_All:=Abs(CurrentUser.DnBytes_All);
  Write(Txt(3755))
end;

{ Show default user stats. }
procedure ShowDefaultUserStats;
var
  SavedUserStats: array[1..260] of Byte;  { Saved user stats table for ShowDefaultUserStats }
begin
  Write(Txt(3765))
end;

{ Show transfer policy using StrInt. }
procedure ShowTransferPolicy;
begin
  if Setup.UseFPS and (Setup.Commission>0) then
    Write(Txt5(3770,StrInt(Setup.PointVal),StrInt(Setup.UploadFactor),
      StrInt(Setup.Commission),'',''))
  else if Setup.UseFPS then
    Write(Txt2(3775,StrInt(Setup.PointVal),StrInt(Setup.UploadFactor)))
  else Write(Txt(3780))
end;

{ Show stat file using showfile. }
procedure ShowStatFile(FileName: DisplayPath);
begin
  showfile(FileName)
end;

{ Show user statistics using ansicls. }
procedure ShowUserStatistics;
var
  SavedCursor: array[1..8] of Byte;  { Saved cursor table for ShowUserStatistics }
begin
  ansicls;
  if exist(Setup.Display_Dir+'yourstat') then ShowStatFile('yourstat')
  else ShowDefaultUserStats;
  movexy(1,19)
end;

{ Apply user notices and update FileName. }
procedure ApplyUserNotices(var U: UserRec);
var
  FileName, Line: String;  { File name and line for ApplyUserNotices }
  F: Text;  { File opened using FileName }
  Amount: LongInt;  { Amount from longvalu }
begin
  FileName:=Setup.Mail_Dir+strlong(U.UserID)+'.not';
  if not exist(FileName) then Exit;
  if U.ScanNet then Write(Txt(3518));
  Assign(F,FileName);
  Reset(F);
  repeat
    Readln(F,Line);
    case Line[1] of
      #1: begin
        Amount:=longvalu(Copy(Line,2,Length(Line)-1));
        Inc(U.Uploads_All);
        U.UpBytes_All:=Amount div 1024+U.UpBytes_All;
        U.SpareLongs[16]:=Amount div 1024+U.SpareLongs[16];
        if U.ScanNet then Write(Txt1(3250,strlong(Amount)))
      end;
      #2: begin
        Amount:=longvalu(Copy(Line,2,Length(Line)-1));
        U.UpBytes_All:=U.UpBytes_All-Amount div 1024;
        U.SpareLongs[16]:=U.SpareLongs[16]-Amount div 1024;
        if U.ScanNet then Write(Txt1(3251,strlong(Amount)))
      end;
      #3: begin
        Amount:=longvalu(Copy(Line,2,Length(Line)-1));
        U.UDPoints:=U.UDPoints+Amount;
        if Setup.UseFPS and U.ScanNet then
          Write(Txt1(3252,strlong(Amount)))
      end;
      #4: begin
        Amount:=longvalu(Copy(Line,2,Length(Line)-1));
        U.UDPoints:=U.UDPoints-Amount;
        if Setup.UseFPS and U.ScanNet then
          Write(Txt1(3253,strlong(Amount)))
      end;
      #5: begin
        Amount:=longvalu(Copy(Line,2,Length(Line)-1));
        U.UDPoints:=U.UDPoints+Amount;
        if Setup.UseFPS and U.ScanNet then
          Write(Txt1(3254,strlong(Amount)))
      end;
      #6: begin
        Params[1]:=Copy(Line,2,Pos(';',Line)-2);
        Delete(Line,1,Pos(';',Line));
        Params[2]:=Copy(Line,1,Pos(';',Line)-1);
        Delete(Line,1,Pos(';',Line));
        Params[3]:=Line;
        if U.ScanNet then Write(Txt(3255))
      end;
      #7: if U.ScanNet then Write(Txt1(3256,Copy(Line,2,Length(Line)-1)));
      #8: if U.ScanNet then Write(Txt1(3257,Copy(Line,2,Length(Line)-1)));
      #9: if U.ScanNet then Write(Txt1(3258,Copy(Line,2,Length(Line)-1)));
      #10: if U.ScanNet then Write(Txt1(3259,Copy(Line,2,Length(Line)-1)));
      else if U.ScanNet then Writeln(Line)
    end
  until Eof(F);
  TextClose(F);
  close(F);
  Erase(F);
  killfile(FileName);
  if U.ScanNet then Write(Txt(3520));
  writeprompt
end;

begin
end.
