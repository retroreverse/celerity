{ New user questionnaire and account setup. }
{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit NEWUSER;

interface

uses Records;

type FormHandle = String[30];
     PhoneNumber = String[15];

var SysopApplication: Boolean;  { Sysop application flag }

procedure ShowInfAnswers(Form: Byte; Handle: FormHandle);
procedure ViewInfAnswers(Form: Byte; Handle: FormHandle);
function InfAnswered(Form: Byte; Handle: FormHandle): Boolean;
procedure DeleteInfAnswers(Form: Byte; Handle: String);
procedure DoInfoForm(Form: Byte);
procedure InfoFormMenu;
function validphone(Number: PhoneNumber): Boolean;
procedure HangupFile(Name: PhoneNumber);
function NumVoters(Votes: NuvSet): Integer;
procedure ShowNuvStatus(Handle: FormHandle);
procedure RequiredForms;
procedure ValidationUpload;
function ValidRealName(RealName: FormHandle): Boolean;
function GetGender: Boolean;
function UserAge: Byte;
function GetBirthDate: LongInt;
function GetRealName: FormHandle;
procedure AddToNuv(Handle: FormHandle; UserID: LongInt);
function inblacklist(Handle: FormHandle): Boolean;
function validusername(Handle: FormHandle): Boolean;
procedure RequiredFeedback;
procedure OfferDocs;
function GetNewUser: Boolean;
procedure DoNewUser;
procedure CreateUser;

implementation

uses Crt, Vars, SUBS1, GENSUBS, LANGTEXT, MAINCORE, USERRET, CALLOG,
     EMAIL, PROTOCOL, ARCLIST, INFOSCR, SYSAVAIL, ABOUT, TERMIO, INIT, MODEM;

type ApplicationSettings = packed record
  Prefix: array[1..5076] of Byte;  { +0x00 Prefix entries in ApplicationSettings }
  ApplicationPassword: String[30];  { +0x13D4 Application password in ApplicationSettings }
  Reserved: array[1..2291] of Byte;  { +0x13F3 Reserved space in ApplicationSettings }
  LowSpeedMask, HighSpeedMask: Word  { +0x1CE6 Low speed mask and high speed mask in ApplicationSettings }
end;

var ApplicationSetup: ApplicationSettings absolute Setup;  { Application setup in NEWUSER }

{ Show inf answers and update EndOfAnswers. }
procedure ShowInfAnswers(Form: Byte; Handle: FormHandle);
var
  Script: File;  { File opened using Setup.Display_Dir }
  I, Count: Word;  { I and count for ShowInfAnswers }
  Buffer: array[1..256] of Char;  { Data read from Script }
  Answers: Text;  { File opened using Setup.Display_Dir }
  Line: String;  { Line for ShowInfAnswers }
  Spare: Word;  { Spare for ShowInfAnswers }
  EndOfAnswers: Boolean;  { End of answers flag for ShowInfAnswers }
begin
  clearbreak;
  EndOfAnswers:=False;
  Assign(Answers,Setup.Display_Dir+'INFO'+StrInt(Form)+'.ANW');
  Reset(Answers);
  repeat
    Readln(Answers,Line);
  until Eof(Answers) or (UpString(Line)=UpString('<* '+Handle+' *>')) or hungupon;
  if UpString(Line)=UpString('<* '+Handle+' *>') then begin
    Readln(Answers,Line);
    Assign(Script,Setup.Display_Dir+'INFO'+StrInt(Form)+'.IDF');
    Reset(Script,1);
    IOCode:=IOResult;
    if IOCode<>0 then begin
      close(Script);
      TextClose(Answers);
      close(Answers);
      Write(TxtUsr1(70,'Infoscript Display'));
      Exit
    end;
    repeat
      BlockRead(Script,Buffer,SizeOf(Buffer),Count);
      AbortOutput:=True;
      for I:=1 to Count do
        if (Buffer[I]=#96) and not EndOfAnswers then begin
          Readln(Answers,Line);
          if UpString(Line)='<* EOA *>' then EndOfAnswers:=True
          else Write(Line)
        end else Write(Buffer[I])
    until (Count=0) or UserBreak or hungupon
  end;
  TextClose(Answers);
  close(Answers);
  close(Script);
  Write('|1')
end;

{ View inf answers using ShowInfAnswers. }
procedure ViewInfAnswers(Form: Byte; Handle: FormHandle);
var
  Answers: Text;  { File opened using Setup.Display_Dir }
  Line: String;  { Line for ViewInfAnswers }
  Spare: Word;  { Spare for ViewInfAnswers }
begin
  if not InfAnswered(Form,Handle) then Exit;
  Write(Txt2(2340,StrInt(Form),Handle));
  if exist(Setup.Display_Dir+'INFO'+StrInt(Form)+'.IDF') then
    ShowInfAnswers(Form,Handle)
  else begin
    Assign(Answers,Setup.Display_Dir+'INFO'+StrInt(Form)+'.ANW');
    Reset(Answers);
    repeat
      Readln(Answers,Line)
    until Eof(Answers) or (UpString(Line)=UpString('<* '+Handle+' *>')) or hungupon;
    if UpString(Line)=UpString('<* '+Handle+' *>') then begin
      Readln(Answers,Line);
      repeat
        Readln(Answers,Line);
        Writeln(Line)
      until (UpString(Line)='<* EOA *>') or hungupon or Eof(Answers)
    end;
    TextClose(Answers);
    close(Answers)
  end
end;

{ Use Assign for InfAnswered. }
function InfAnswered;
var
  Answers: Text;  { File opened using Setup.Display_Dir }
  Line: String;  { Line for InfAnswered }
begin
  InfAnswered:=False;
  Assign(Answers,Setup.Display_Dir+'INFO'+StrInt(Form)+'.ANW');
  Reset(Answers);
  repeat
    Readln(Answers,Line)
  until Eof(Answers) or (UpString(Line)=UpString('<* '+Handle+' *>')) or hungupon;
  if UpString(Line)=UpString('<* '+Handle+' *>') then InfAnswered:=True;
  TextClose(Answers);
  close(Answers)
end;

{ Delete inf answers using Erase. }
procedure DeleteInfAnswers(Form: Byte; Handle: String);
var
  Answers, Temp: Text;  { Text stream for DeleteInfAnswers }
  Line: String;  { Line for DeleteInfAnswers }
begin
  Assign(Answers,Setup.Display_Dir+'INFO'+StrInt(Form)+'.ANW');
  Assign(Temp,Setup.Display_Dir+'INFO'+StrInt(Form)+'.TMP');
  Reset(Answers);
  if IOResult<>0 then begin
    close(Answers);
    Exit
  end;
  Rewrite(Temp);
  repeat
    Readln(Answers,Line);
    if UpString(Line)=UpString('<* '+Handle+' *>') then
      repeat
        Readln(Answers,Line)
      until (UpString(Line)='<* EOA *>') or hungupon or Eof(Answers)
    else Writeln(Temp,Line)
  until Eof(Answers);
  TextClose(Answers);
  close(Answers);
  Erase(Answers);
  TextClose(Temp);
  close(Temp);
  Rename(Temp,Setup.Display_Dir+'INFO'+StrInt(Form)+'.ANW')
end;

{ Call DeleteInfAnswers and Infoscript from DoInfoForm. }
procedure DoInfoForm(Form: Byte);
var Spare: Word;  { Spare for DoInfoForm }
    SpareBuffer: String;  { Spare buffer for DoInfoForm }
begin
  if IOResult<>0 then;
  if not exist(Setup.Display_Dir+'INFO'+StrInt(Form)+'.inf') then Exit;
  DeleteInfAnswers(Form,CurrentUser.Handle);
  Infoscript(Setup.Display_Dir+'INFO'+StrInt(Form));
  CurrentUser.InfoForms[Form]:=1
end;

{ Update Required and LastInput during InfoFormMenu. }
procedure InfoFormMenu;
var
  Required, Selection: Byte;  { Required and selection for InfoFormMenu }
  Done: Boolean;  { Signals completion of the loop }

  { List forms using exist. }
  procedure ListForms;
  var I: Byte;
  begin
    Write(Txt(2342));
    for I:=1 to 5 do
      if (Setup.InfoMax[I]>=CurrentUser.Level) and (Setup.InfoLvl[I]<=CurrentUser.Level) and
         (Length(Setup.InfoName[I])<>0) and
         exist(Setup.Display_Dir+'Info'+StrInt(I)+'.INF') then begin
        Write(Txt2(2345,StrInt(I),Setup.InfoName[I]));
        if InfAnswered(I,CurrentUser.Handle) then Write(Txt(2346))
        else Write(Txt(2347));
        if Setup.ForceForm[I] then Write(Txt(2348))
        else Write(Txt(2349));
        Write(Txt(2350))
      end;
    Write(Txt(2351))
  end;

  { Count the required entries. }
  function CountRequired(Quiet: Boolean): Byte;
  var
    I, Count: Byte;  { I and count for CountRequired }
    First: Boolean;  { First flag for CountRequired }
    Spare: Word;  { Spare for CountRequired }
  begin
    First:=True;
    Count:=0;
    for I:=1 to 5 do
      if (Setup.InfoMax[I]>=CurrentUser.Level) and (Setup.InfoLvl[I]<=CurrentUser.Level) and
         (Length(Setup.InfoName[I])<>0) and exist(Setup.Display_Dir+'Info'+StrInt(I)+'.INF') then
        if Setup.ForceForm[I] and not InfAnswered(I,CurrentUser.Handle) then begin
          if First then begin
            if not Quiet then Write(Txt($930));
            First:=False
          end;
          if not Quiet then Write(Txt1($931,StrInt(I)));
          Inc(Count)
        end;
    if (Count>0) and not Quiet then Write(Txt($932));
    CountRequired:=Count
  end;

begin
  ListForms;
  Done:=False;
  repeat
    Required:=CountRequired(False);
    LastInput:='?';
    writestr(Txt(2357)+'*');
    Selection:=valu(LastInput);
    if Selection>5 then Selection:=0;
    if UpCase(LastInput[1])='Q' then Selection:=20;
    if UpCase(LastInput[1])='V' then begin
      for Selection:=1 to 5 do ViewInfAnswers(Selection,CurrentUser.Handle);
      Selection:=0
    end;
    if UpCase(LastInput[1])='?' then ListForms;
    if Selection=20 then begin
      if CountRequired(True)<1 then Done:=True
      else Write(Txt(2358))
    end else if Selection<>0 then DoInfoForm(Selection)
  until Done or hungupon
end;

{ Check the telephone number format. }
function validphone(Number: PhoneNumber): Boolean;
var Unused: Integer;
    Spare: array[1..6] of Byte;  { Spare table for validphone }
begin
  validphone:=False;
  Unused:=1;
  if not Setup.StrictPhone then begin
    validphone:=True;
    Exit
  end;
  if (Number[1]='+') and (Length(Number)>6) then begin
    Write(Txt(2370));
    validphone:=True;
    Exit
  end;
  if Length(Number)<>12 then begin
    Write(Txt(2371));
    Exit
  end;
  if (Number[2] in ['2'..'9']) or (Number[1] in ['0'..'1']) or
     (Number[5] in ['0'..'1']) or (Number[4]<>'-') or
     ((Number[6]='1') and (Number[7]='1')) or
     (Pos('555',Copy(Number,5,3))>0) then
    Write(Txt(2372))
  else
    validphone:=True
end;

{ Update UNum during HangupFile. }
procedure HangupFile(Name: PhoneNumber);
begin
  printfile(Setup.Display_Dir+Name);
  UNum:=-1;
  Delay(1000);
  disconnect(False)
end;

{ Count voters for this topic. }
function NumVoters(Votes: NuvSet): Integer;
var
  I: Integer;
  Spare: Integer;  { Spare for NumVoters }
  Count: Byte;  { Count for NumVoters }
begin
  Count:=0;
  for I:=1 to 100 do
    if Votes[I]>0 then Inc(Count);
  NumVoters:=Count
end;

{ Show nuv status using USERVOTE.DAT. }
procedure ShowNuvStatus(Handle: FormHandle);
var
  I: Integer;
  F: File of NewUserVoteRec;  { File opened using Setup.Data_Dir }
  Vote: NewUserVoteRec;  { Data read from F }
  Found: Boolean;  { Indicates a matching entry }
begin
  if not exist(Setup.Data_Dir+'USERVOTE.DAT') then Exit;
  Assign(F,Setup.Data_Dir+'USERVOTE.DAT');
  Reset(F);
  I:=0;
  Found:=False;
  repeat
    Read(F,Vote);
    if Vote.Handle=Handle then Found:=True;
    Inc(I)
  until Found or (I>=FileSize(F));
  close(F);
  if not Found then Exit;
  Write(Txt5(3020,StrInt(NumVoters(Vote.VoteYes)),
      StrInt(NumVoters(Vote.VoteNo)),StrInt(Setup.YesVote),StrInt(Setup.NoVote),''))
end;

{ Update Required during RequiredForms. }
procedure RequiredForms;
var
  Required: Boolean;  { Required flag for RequiredForms }
  I: Byte;

  { Evaluate RequiredForm using Setup and InfoName. }
  function RequiredForm(Form: Byte): Boolean;
  begin
    RequiredForm:=False;
    if Length(Setup.InfoName[Form])=0 then Exit;
    if Setup.InfoLvl[Form]>CurrentUser.Level then Exit;
    if Setup.InfoMax[Form]<CurrentUser.Level then Exit;
    if not exist(Setup.Display_Dir+'Info'+StrInt(Form)+'.INF') then Exit;
    if InfAnswered(Form,CurrentUser.Handle) then Exit;
    if CurrentUser.InfoForms[Form]=-3 then Exit;
    if CurrentUser.InfoForms[Form]=-1 then CurrentUser.InfoForms[Form]:=-3;
    RequiredForm:=True
  end;

begin
  Required:=False;
  for I:=1 to 5 do
    if RequiredForm(I) then Required:=True;
  if Required then InfoFormMenu
end;

{ Access FILE.LST and File.lst. }
procedure ValidationUpload;
var
  Spare: array[1..110] of Byte;  { Spare table for ValidationUpload }
  Name: PhoneNumber;  { Name for ValidationUpload }
  Received: Boolean;  { Received from UploadFile }
  SourceName, Description: String[80];  { Source name and description for ValidationUpload }
  F: Text;  { File opened using Setup.Node_Dir }
  Uploaded, Moved: Boolean;  { Uploaded and moved flag for ValidationUpload }
begin
  Uploaded:=False;
  repeat
    if LocalCall then Exit;
    if exist(Setup.NUU_Dir+'UPL-'+strlong(CurrentUser.UserID)) then
      killfile(Setup.NUU_Dir+'UPL-'+strlong(CurrentUser.UserID));
    Write(Txt(3022));
    if hungupon then Exit;
    repeat
      writestr(Txt(3024)+'*');
      Name:=LastInput
    until validfilename(Name) or hungupon;
    writestr(Txt(3026)+'*');
    if Length(LastInput)>5 then Description:=LastInput
    else Description:='<No Description>';
    Received:=UploadFile('?',Setup.Temp_Dir,Name);
    if not exist(Setup.Temp_Dir+Name) then begin
      Write(Txt(3028));
      if GetYN(True) then Uploaded:=False
      else Exit
    end else Uploaded:=True;
    if exist(Setup.Node_Dir+'FILE.LST') then killfile(Setup.Node_Dir+'File.lst');
    if Uploaded then begin
      ListArchive(Setup.Temp_Dir+Name);
      if exist(Setup.Node_Dir+'FILE.LST') then begin
        Assign(F,Setup.Node_Dir+'FILE.LST');
        Append(F);
        Writeln(F,#13);
        Writeln(F,Description);
        TextClose(F);
        close(F)
      end;
      SourceName:=Setup.NUU_Dir+'UPL-'+strlong(CurrentUser.UserID);
      Moved:=copyfile(Setup.Node_Dir+'FILE.LST',SourceName,True,True);
      SourceName:=Setup.Temp_Dir+Name+' '+Setup.NUU_Dir+Name;
      if Setup.CopyNewUserUpload then
        Moved:=copyfile(Setup.Temp_Dir+Name,Setup.NUU_Dir+Name,True,True);
      killfile(Setup.Temp_Dir+Name)
    end
  until Uploaded or hungupon
end;

{ Validate the supplied real name. }
function ValidRealName(RealName: FormHandle): Boolean;
var Spare: Integer;  { Spare for ValidRealName }
begin
  ValidRealName:=True;
  if Length(RealName)<6 then ValidRealName:=False
end;

{ Return the result of capitalize. }
function GetRealName: FormHandle;
begin
  repeat
    writestr(Txt(3030)+'*')
  until ValidRealName(LastInput) or hungupon;
  GetRealName:=capitalize(LastInput)
end;

{ Compute the caller's age. }
function UserAge: Byte;
begin
  UserAge:=(now-CurrentUser.BirthDate) div $2000000
end;

{ Read the gender selection. }
function GetGender: Boolean;
var Gender: Char;  { Gender for GetGender }
begin
  InputLimit:=1;
  writestr(Txt(3034)+'*');
  InputLimit:=80;
  Gender:=UpCase(LastInput[1]);
  if Gender='F' then GetGender:=True
  else GetGender:=False
end;

{ Return Date. }
function GetBirthDate: LongInt;
var Date: LongInt;  { Date from dateval }
begin
  repeat
    writestr(Txt1(3036,datestr(now))+'*');
    Date:=dateval(LastInput);
    if now-$A000000<=Date then Write(Txt(3037))
  until (now-$A000000>Date) or hungupon;
  GetBirthDate:=Date
end;

{ Access USERVOTE.DAT and uservote.dat. }
procedure AddToNuv(Handle: FormHandle; UserID: LongInt);
var
  Position, I: Integer;  { Position and i for AddToNuv }
  F: File of NewUserVoteRec;  { File opened using Setup.Data_Dir }
  Vote: NewUserVoteRec;  { Data written to F }
  Found: Boolean;  { Indicates a matching entry }
begin
  if not exist(Setup.Data_Dir+'USERVOTE.DAT') then begin
    Assign(F,Setup.Data_Dir+'uservote.dat');
    Rewrite(F);
    Seek(F,0);
    FillChar(Vote,SizeOf(Vote),0);
    Vote.Handle:='';
    Write(F,Vote);
    close(F)
  end;
  Assign(F,Setup.Data_Dir+'USERVOTE.DAT');
  Reset(F);
  Position:=-1;
  Found:=False;
  repeat
    Inc(Position);
    Read(F,Vote);
    if Length(Vote.Handle)=0 then Found:=True
  until Found or (Position=FileSize(F)-1);
  if not Found then Inc(Position);
  FillChar(Vote,SizeOf(Vote),0);
  Vote.Handle:=Handle;
  Vote.UserID:=UserID;
  FillChar(Vote.VoteYes,SizeOf(Vote.VoteYes),0);
  FillChar(Vote.VoteNo,SizeOf(Vote.VoteNo),0);
  for I:=1 to 20 do Vote.Comment[I]:='';
  Seek(F,Position);
  Write(F,Vote);
  close(F)
end;

{ Search the blacklist for a match. }
function inblacklist(Handle: FormHandle): Boolean;
var
  F: Text;  { File opened using Setup.Display_Dir }
  Line: String[80];  { Line for inblacklist }
  Found: Boolean;  { Indicates a matching entry }
begin
  inblacklist:=False;
  Found:=False;
  if not exist(Setup.Display_Dir+'Blacklst') then Exit;
  Assign(F,Setup.Display_Dir+'Blacklst');
  Reset(F);
  repeat
    Readln(F,Line);
    if match(Handle,Line) then Found:=True;
    if (Line[1]='*') and
       (Pos(Copy(UpString(Line),2,Length(Line)-1),UpString(Handle))>0) then Found:=True
  until Eof(F) or Found;
  inblacklist:=Found
end;

{ Access Blacklst.BBS. }
function validusername(Handle: FormHandle): Boolean;
var Spare: Integer;  { Spare for validusername }
begin
  validusername:=True;
  if Length(Handle)<1 then validusername:=False
  else if inblacklist(Handle) then begin
    if exist(Setup.Display_Dir+'Blacklst.BBS') then
      printfile(Setup.Display_Dir+'Blacklst.BBS')
    else Write(Txt(3038));
    validusername:=False;
    disconnect(True)
  end;
  if (Handle='?') or (Handle='#') or (Handle='/') or (Handle='*') or (Handle=':') or
     match(UpString(Handle),'NEW') or match(UpString(Handle),'Q') then begin
    validusername:=False;
    Write(Txt(3040));
    Exit
  end else
    if (valu(Handle)=0) and (Length(Handle)>0) then validusername:=True
end;

{ Access Feedback.BBS. }
procedure RequiredFeedback;
begin
  if exist(Setup.Display_Dir+'Feedback.BBS') then
    printfile(Setup.Display_Dir+'Feedback.BBS')
  else Write(Txt(3042));
  NewUserFeedback
end;

{ Access DOCS.ZIP. }
procedure OfferDocs;
var Sent: Boolean;  { Sent from DownloadFile }
begin
  if not exist(Setup.Main_Dir+Copy(Setup.Acronym+'____',1,4)+'DOCS.ZIP') then Exit;
  Write(Txt(3044));
  if not GetYN(True) then Exit;
  Sent:=DownloadFile('?',Setup.Main_Dir,Copy(Setup.Acronym+'____',1,4)+'DOCS.ZIP')
end;

{ Retrieve new user and update CurrentUser.SavedTermEmul. }
function GetNewUser: Boolean;
var
  Existing, I: Integer;  { Existing and i for GetNewUser }
  Spare: array[1..86] of Byte;  { Spare table for GetNewUser }
  Status: SystemCallsRec;  { Working SystemCallsRec record }
  History: SystemHistoryRec;  { Working SystemHistoryRec record }
begin
  if Setup.Private and not SysopApplication then begin
    GetNewUser:=False;
    Exit
  end;
  GetNewUser:=False;
  FillChar(CurrentUser,SizeOf(CurrentUser),0);
  CurrentUser.SavedTermEmul:=TerminalEmulation;
  CurrentUser.UseColor:=True;
  UNum:=0;
  Existing:=0;
  repeat
    OnlineName:='';
    if Length(OnlineName)=0 then begin
      if Setup.AllowHandles then writestr(Txt(3046)+'*')
      else writestr(Txt(3048)+'*');
      OnlineName:=LastInput;
      if not validusername(OnlineName) then Existing:=1
    end;
    if hungupon then Exit;
    if Length(OnlineName)=0 then Existing:=0
    else if not validusername(OnlineName) then Existing:=1
    else begin
      Existing:=LookupUser(OnlineName);
      if Existing<>0 then Write(Txt(3050))
    end
  until Existing=0;
  if Length(OnlineName)=0 then begin
    UNum:=0;
    Write(Txt(3052));
    OnlineName:='';
    CurrentUser.Level:=-1;
    Exit
  end;
  if OnlineName<>capitalize(OnlineName) then begin
    InputLimit:=1;
    writestr(Txt2(3054,OnlineName,capitalize(OnlineName))+'*');
    if LastInput[1]='2' then OnlineName:=capitalize(OnlineName)
  end;
  CurrentUser.Handle:=OnlineName;
  NodeStatus.UserName:=OnlineName;
  setnodestatus(10);
  WriteSystemLog(21,12,OnlineName);
  InputLimit:=1;
  writestr(Txt(3056)+'*');
  case UpCase(LastInput[1]) of
    '1': CurrentUser.SavedTermEmul:=4;
    '2': CurrentUser.SavedTermEmul:=5;
    '3': CurrentUser.SavedTermEmul:=1;
    '4': CurrentUser.SavedTermEmul:=2;
    'N': CurrentUser.SavedTermEmul:=0;
    '5': CurrentUser.SavedTermEmul:=3
  end;
  TerminalEmulation:=CurrentUser.SavedTermEmul;
  if ReadStatus(Status,0) then;
  Status.TotalSystemIDs:=HighestUserID;
  Inc(Status.TotalSystemIDs);
  WriteStatus(Status,0);
  CurrentUser.UserID:=Status.TotalSystemIDs;
  CurrentUser.UDLevel:=Setup.DefUDLevel;
  CurrentUser.UDPoints:=Setup.DefUDPoint;
  CurrentUser.Note:=Setup.NewUserNote;
  CurrentUser.Signature:='';
  { The third entry is the first macro in the packed user record. }
  for I:=1 to 3 do CurrentUser.Address[I]:='';
  CurrentUser.Level:=Setup.NewUserLvl;
  CurrentUser.SingleKey:=False;
  CurrentUser.LastCPS:=1000;
  case Word(StatusBaud) of
    300: CurrentUser.LastCPS:=30;
    1200: CurrentUser.LastCPS:=120;
    2400: CurrentUser.LastCPS:=240;
    4800: CurrentUser.LastCPS:=480;
    7200: CurrentUser.LastCPS:=780;
    9600: CurrentUser.LastCPS:=1050;
    12000: CurrentUser.LastCPS:=1350;
    14400: CurrentUser.LastCPS:=1650;
    16800: CurrentUser.LastCPS:=1900;
    19200: CurrentUser.LastCPS:=1650;
    21600: CurrentUser.LastCPS:=2550;
    24000: CurrentUser.LastCPS:=2850;
    26400: CurrentUser.LastCPS:=3175;
    28800: CurrentUser.LastCPS:=3400;
    31200: CurrentUser.LastCPS:=3700;
    else if StatusBaud=33600 then CurrentUser.LastCPS:=4000
  end;
  CurrentUser.CPSTimes:=1;
  CurrentUser.Color[1]:=Setup.Color1;
  CurrentUser.Color[2]:=Setup.Color2;
  CurrentUser.Color[3]:=Setup.Color3;
  CurrentUser.Color[4]:=Setup.Color4;
  CurrentUser.Color[5]:=Setup.Color5;
  CurrentUser.Color[6]:=Setup.Color6;
  CurrentUser.Color[7]:=Setup.Color7;
  CurrentUser.Color[8]:=Setup.Color8;
  CurrentUser.LastMessages:=0;
  CurrentUser.LastUps:=0;
  CurrentUser.LastOn:=now;
  CurrentUser.DefProto:='Z';
  for I:=1 to 3 do CurrentUser.FileList[I]:=0;
  CurrentUser.FileList[1]:=566;
  CurrentUser.CurList:=1;
  if Length(Setup.NewUserNote)>0 then CurrentUser.Note:=Setup.NewUserNote
  else CurrentUser.Note:='New User';
  CurrentUser.PrivNote:='(none)';
  CurrentUser.AutoChatCall:=False;
  CurrentUser.UserPCR:=0;
  CurrentUser.UserUDR:=0;
  CurrentUser.UserGenR:=0;
  for I:=1 to 5 do CurrentUser.InfoForms[I]:=-1;
  for I:=1 to 5 do CurrentUser.InfoScrOffset[I]:=0;
  for I:=1 to 5 do CurrentUser.InfoScrSize[I]:=0;
  CurrentUser.LangSelect:=1;
  CurrentUser.MenuSelect:=1;
  CurrentUser.NumCalls:=1;
  CurrentUser.Posts_Month:=0;
  CurrentUser.Posts_All:=0;
  CurrentUser.Uploads_Month:=0;
  CurrentUser.Uploads_All:=0;
  CurrentUser.Dnloads_Month:=0;
  CurrentUser.Dnloads_All:=0;
  CurrentUser.UpBytes_Month:=0;
  CurrentUser.UpBytes_All:=0;
  CurrentUser.DnBytes_Month:=0;
  CurrentUser.DnBytes_All:=0;
  CurrentUser.PBytes_All:=0;
  CurrentUser.PBytes_Month:=0;
  for I:=1 to 4 do CurrentUser.TermCharacter:=setbitl(CurrentUser.TermCharacter,I,True);
  CurrentUser.TermCharacter:=setbitl(CurrentUser.TermCharacter,3,False);
  CurrentUser.DisplayLen:=24;
  CurrentUser.ScanNet:=True;
  CurrentUser.RemainingTimeCredit:=Setup.UserTime[Setup.NewUserLvl div 10];
  if CurrentUser.RemainingTimeCredit<10 then CurrentUser.RemainingTimeCredit:=10;
  CurrentUser.SpecialAccess:=False;
  CurrentUser.NoNet:=False;
  for I:=1 to 5 do CurrentUser.Exempt[I]:=False;
  CurrentUser.HelpLevel:=Setup.DefHelpLevel;
  CurrentUser.Expiration:=dateval('12/31/99');
  CurrentUser.KPerDay:=0;
  CurrentUser.KToday:=0;
  CurrentUser.Naplps:=False;
  CurrentUser.RIP:=True;
  CurrentUser.QWKPacker:=#0;
  CurrentUser.UseYesNo:=True;
  CurrentUser.PermitPaging:=True;
  CurrentUser.UseFloatPrompt:=True;
  CurrentUser.UseColor:=True;
  CurrentUser.UseSignature:=False;
  CurrentUser.UseFSE:=False;
  CurrentUser.SkipTopTen:=False;
  CurrentUser.AccountCreated:=now;
  CurrentUser.SysopFlags:=0;
  CurrentUser.AreaAccess:=0;
  for I:=1 to 8 do CurrentUser.SpareLongs[I]:=0;
  LastInput:='000';
  if not SysopApplication then repeat
    Write(Txt(3058));
    writestr(Txt(3060)+'*')
  until validphone(LastInput) or hungupon;
  CurrentUser.PhoneNum:=LastInput;
  if not SysopApplication then repeat
    Write(Txt(3062));
    writestr(Txt(3064)+'*')
  until (Length(LastInput)=0) or validphone(LastInput) or hungupon;
  CurrentUser.DataPhone:=LastInput;
  if not SysopApplication then repeat
    Write(Txt(3066));
    writestr(Txt(3068)+'*')
  until (Length(LastInput)=0) or validphone(LastInput) or hungupon;
  CurrentUser.FaxPhone:=LastInput;
  repeat
    Write(Txt(3070))
  until getpassword or hungupon;
  if SysopApplication then begin
    CurrentUser.RealName:='';
    CurrentUser.Age:=0;
    UNum:=AddUser(CurrentUser);
    GetNewUser:=True;
    Exit
  end else begin
    if Setup.AllowHandles then CurrentUser.RealName:=GetRealName
    else CurrentUser.RealName:=CurrentUser.Handle;
    CurrentUser.BirthDate:=GetBirthDate;
    CurrentUser.Age:=UserAge;
    CurrentUser.UserSex:=GetGender
  end;
  if not SysopApplication and Setup.UseAddress then repeat
    InputLimit:=30;
    writestr(Txt(3072)+'*');
    InputLimit:=30;
    CurrentUser.Address[1]:=LastInput;
    InputLimit:=30;
    writestr(Txt(3074)+'*');
    CurrentUser.Address[2]:=LastInput;
    Write(Txt5(3076,CurrentUser.RealName,CurrentUser.Address[1],CurrentUser.Address[2],'',''))
  until GetYN(False) or hungupon;
  if Setup.LocalLockout and (Pos(Copy(CurrentUser.PhoneNum,1,3),Setup.LocalCodes)>0) and
     (LocalUserPercent>=Setup.LocalPercent) and not SysopApplication then begin
    Write(Txt(3049));
    CurrentUser.Handle:='';
    Exit
  end;
  if hungupon then begin
    UNum:=0;
    Exit
  end;
  ansicls;
  for I:=1 to 5 do DeleteInfAnswers(I,CurrentUser.Handle);
  RequiredForms;
  if Setup.RequireFeedback then RequiredFeedback;
  ansicls;
  UNum:=AddUser(CurrentUser);
  GetNewUser:=True;
  if UNum<1 then begin
    Write(Txt(3078));
    if not SysopApplication then disconnect(False);
    Exit
  end;
  Write(Txt5(3080,OnlineName,CurrentUser.Password,CurrentUser.RealName,
    strlong(CurrentUser.UserID),CurrentUser.PhoneNum));
  settimeleft(CurrentUser.RemainingTimeCredit);
  if TimeLeft<5 then settimeleft(10);
  LogCaller('New: '+CurrentUser.Handle);
  if ReadStatus(Status,Setup.BBSNode) then begin
    Inc(Status.TotalNewUsers);
    WriteStatus(Status,Setup.BBSNode)
  end;
  ReadHistory(History);
  Inc(History.NewUsers);
  WriteHistory(History);
  if Setup.NewUserVoting then AddToNuv(OnlineName,CurrentUser.UserID);
  OfferDocs;
  if Setup.RequireUpload then begin
    ValidationUpload;
    writeprompt
  end;
  WriteURec;
  UNum:=0
end;

{ Access Private.BBS and Newuser.Bye. }
procedure DoNewUser;
begin
  WriteSystemLog(21,11,'');
  if Carrier and not baudallowed(StatusBaud,ApplicationSetup.LowSpeedMask,ApplicationSetup.HighSpeedMask) then begin
    CheckSysopPw:=True;
    writestr(Txt(3082)+'*');
    CheckSysopPw:=False;
    if UpString(LastInput)=UpString(Setup.LowSpeedNewUserPass) then Write(Txt(3084))
    else begin
      Write(Txt(3086));
      WriteSystemLog(21,7,LastInput);
      Exit
    end
  end;
  if Setup.Private then begin
    HangupFile('Private.BBS');
    Exit
  end;
  setnodestatus(10);
  SysopApplication:=False;
  resettimeout;
  if NumUsers>NodeTimeout then begin
    Write(Txt(3088));
    WriteSystemLog(21,8,'');
    Exit
  end;
  if exist(Setup.Display_Dir+'Newuser') then printfile(Setup.Display_Dir+'Newuser')
  else Write(Txt(3090));
  if Length(ApplicationSetup.ApplicationPassword)>0 then begin
    CheckSysopPw:=True;
    writestr(Txt(3092)+'*');
    CheckSysopPw:=False;
    if not match(LastInput,ApplicationSetup.ApplicationPassword) then begin
      WriteSystemLog(21,9,LastInput);
      Exit
    end
  end;
  if hungupon then begin
    CurrentUser.Handle:='';
    WriteURec;
    WriteSystemLog(21,10,'');
    Exit
  end;
  if GetNewUser then;
  if SysopApplication then Exit;
  if Length(CurrentUser.Handle)=0 then begin
    WriteURec;
    WriteSystemLog(21,10,'');
    Exit
  end;
  if hungupon then begin
    CurrentUser.Handle:='';
    WriteSystemLog(21,10,'');
    WriteURec;
    Exit
  end;
  WriteSystemLog(21,6,CurrentUser.Handle);
  LogNewUser(CurrentUser);
  killfile(Setup.Mail_Dir+strlong(CurrentUser.UserID)+'.not');
  if Setup.NewUserVoting then Write(Txt(3094));
  if Setup.HangNewUsers then begin
    if exist(Setup.Display_Dir+'Newuser.Bye') then printfile(Setup.Display_Dir+'Newuser.Bye')
    else Write(Txt(3096));
    disconnect(False)
  end;
  if CurrentUser.Level>=Setup.LogonLvl then Write(Txt(3098))
end;

{ Create user and update SavedUser. }
procedure CreateUser;
var SavedUser: Integer;  { Saved user for CreateUser }
begin
  Write(Txt(3100));
  WriteURec;
  SavedUser:=UNum;
  SysopApplication:=True;
  if not GetNewUser then begin
    UNum:=SavedUser;
    ReadURec;
    Exit
  end;
  Write(Txt(3102));
  repeat
    writestr(Txt(3104)+'*');
    CurrentUser.Level:=valu(LastInput)
  until ((CurrentUser.Level<101) and (CurrentUser.Level>-10)) or hungupon;
  repeat
    writestr(Txt(3106)+'*');
    CurrentUser.UDLevel:=valu(LastInput)
  until ((CurrentUser.UDLevel<101) and (CurrentUser.UDLevel>-10)) or hungupon;
  writestr(Txt(3108)+'*');
  CurrentUser.UDPoints:=valu(LastInput);
  CurrentUser.LastOn:=0;
  WriteURec;
  WriteSystemLog(2,8,CurrentUser.Handle);
  UNum:=SavedUser;
  ReadURec
end;

begin
end.
