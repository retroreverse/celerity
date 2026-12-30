{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit XFERUTIL;
{File transfer policy, upload metadata, and conference file lookup.}

interface

uses EditTyp, Records;

type
  TTransferPath = String[80];
  TUploadName = String[30];
  PFailedDownload = ^TFailedDownload;
  TFailedDownload = record
    FileName: TTransferPath;
    Next: PFailedDownload
  end;

var
  FileLookupFailed: Boolean;
  FailedDownloadTail, FailedDownloadHead: PFailedDownload;

procedure AddFailed(FileName: String);
function IsFailed(FileName: String): Boolean;
function TimeAllowed(FileBytes: LongInt): Boolean;
function PointsAllowed(Points: Integer): Boolean;
function KbAllowed(KBytes: LongInt): Boolean;
procedure ProcessFiles(var Entry: Records.FileRec; SlowDrive: Boolean);
function MakePath(Directory: TTransferPath; FileName: TUploadName): TTransferPath;
procedure SetFileCost(var Entry: Records.FileRec);
procedure ValidateUpload(var Entry: Records.FileRec);
procedure CheckDataFiles;
function AutoLogoff: Boolean;
procedure ShowUploadItem(Entry: Records.FileRec; Choice: Byte);
procedure ShowUploadScreen(var Entry: Records.FileRec);
procedure EditUploadItem(var Entry: Records.FileRec; Choice: Byte);
procedure EditUploadData(var Entry: Records.FileRec);
procedure GetPrivateFor(var Entry: Records.FileRec);
procedure GetFilePassword(var Entry: Records.FileRec);
function WriteDescFile(Description: MessageBuffer; FileName: TTransferPath): Word;
procedure GetUploadInfo(var Entry: Records.FileRec);
procedure GetDescription(var Entry: Records.FileRec; Edit: Boolean);
procedure ExtDescDummy(var Entry: Records.FileRec);
function ISOName(FileName: String): String;
function SameName(Left, Right: String): Boolean;
function DupeInArea(AreaFile, Name: String; Allowed: Boolean): Boolean;
function DupeInConf(ConfFile: EditorPath; Name: String; CheckAccess: Boolean): Boolean;
function DupeCheck(FileName: TTransferPath): Boolean;
procedure DeductUpload(var User: UserRec; Entry: Records.FileRec);
procedure CreditUpload(var User: UserRec; Entry: Records.FileRec);
procedure CreditDownload(var User: UserRec; Entry: Records.FileRec);

implementation

uses ACS, ANSIEDIT, CALLOG, CRT, Dos, GENSUBS, LANGTEXT, LINEEDIT, MAINCORE, MODEM, MODEMCMD, MSGBASE, SUBS1, VARS, WINTTT5;

procedure AddFailed(FileName: String);
var Entry: PFailedDownload;
begin
  WriteLn('Adding file ',FileName,' to failed list.');
  New(Entry);
  FileName:=UpString(FileName);
  Entry^.FileName:=FileName;
  Entry^.Next:=nil;
  if FailedDownloadTail=nil then FailedDownloadHead:=Entry
  else FailedDownloadTail^.Next:=Entry;
  FailedDownloadTail:=Entry
end;

function IsFailed(FileName: String): Boolean;
var
  Entry: PFailedDownload;
begin
  IsFailed:=False;
  FileName:=UpString(FileName);
  Entry:=FailedDownloadHead;
  while Entry<>nil do begin
    if Entry^.FileName=FileName then begin
      IsFailed:=True;
      WriteLn('Found failed file ',FileName)
    end;
    Entry:=Entry^.Next
  end
end;

function TimeAllowed(FileBytes: LongInt): Boolean;
var
  TooLong: Boolean;
  Rate: LongInt;
begin
  if IsAuthor or LocalCall then begin
    TimeAllowed:=False;
    Exit
  end;
  Rate:=CurrentUser.LastCPS;
  if (Rate>StatusBaud div 8) or (Rate<1) then Rate:=StatusBaud div 8;
  TooLong:=False;
  if (FileBytes/Rate)/60>TimeLeft then begin
    Write(Txt($EF2));
    TooLong:=True
  end else if timetillevent<Trunc((FileBytes/Rate)/60) then begin
    Write(Txt($EF4));
    TooLong:=True
  end;
  TimeAllowed:=TooLong
end;

function PointsAllowed(Points: Integer): Boolean;
var Denied: Boolean;
begin
  if IsAuthor then begin
    PointsAllowed:=False;
    Exit
  end;
  if not Setup.UseFPS then begin
    PointsAllowed:=False;
    Exit
  end;
  if Setup.FreeDownloads or CurrentUser.Exempt[5] or ActiveArea.FreeArea then begin
    PointsAllowed:=False;
    Exit
  end;
  Denied:=False;
  if (Points>CurrentUser.UdPoints) and (Points>0) then begin
    Denied:=True;
    Write(Txt($EF6));
    if (CurrentUser.UdLevel>Setup.LoanLev-1) and
       (Setup.MaxLoan+CurrentUser.UdPoints>Points) then begin
      Write(Txt1($EF8,StrInt(Setup.MaxLoan+CurrentUser.UdPoints)));
      Denied:=False
    end else begin
      Write(Txt($EFA));
      Denied:=True
    end
  end;
  if not Setup.UseFPS then Denied:=False;
  PointsAllowed:=Denied
end;

function KbAllowed(KBytes: LongInt): Boolean;
begin
  if KBytes+CurrentUser.KToday>DailyDownloadLimit then begin
    Write(Txt1($EFC,strlong(DailyDownloadLimit)));
    KbAllowed:=True
  end else KbAllowed:=False
end;

procedure ProcessFiles(var Entry: Records.FileRec; SlowDrive: Boolean);
var
  Directory: TTransferPath;
  BaseName, Extension: String[15];
  Work: Word;
  Info: file of Records.FileRec;

  procedure ProcessFile(var Entry: Records.FileRec);
  var Info: file of Records.FileRec;
  begin
    if not exist(Setup.Temp_Dir+'fileinfo.dir') then Exit;
    Assign(Info,Setup.Temp_Dir+'fileinfo.dir');
    Reset(Info);
    Read(Info,Entry);
    close(Info);
    Erase(Info)
  end;

begin
  Write(Txt2($FDC,Entry.Path,Entry.FileName));
  if hungupon then begin
    SetOffHook(False);
    Write(TxtUsr1($4B,Entry.Path+Entry.FileName))
  end;
  SaveScreen(1);
  FSplit(Entry.Path+Entry.FileName,Directory,BaseName,Extension);
  Directory:=UpString(Directory);
  BaseName:=UpString(BaseName);
  Extension:=UpString(Copy(Extension,2,Length(Extension)-1));
  Assign(Info,Setup.Temp_Dir+'Filerec.dir');
  Rewrite(Info);
  Write(Info,Entry);
  close(Info);
  if SlowDrive then
    swapexecute(Setup.Main_Dir+'slowcmnt.BAT',' '+Directory+BaseName+' '+Extension+' '+
      Setup.Temp_Dir+'filerec.dir'+StrInt(Setup.BbsNode)+' '+strlong(CurrentUser.UserID),0)
  else
    swapexecute(Setup.Main_Dir+'comment.BAT',' '+Directory+BaseName+' '+Extension+' '+
      Setup.Temp_Dir+'filerec.dir '+StrInt(Setup.BbsNode)+' '+strlong(CurrentUser.UserID),0);
  ProcessFile(Entry);
  killfile(Setup.Temp_Dir+'filerec.dir');
  RestoreScreen(1);
  DisposeScreen(1);
  Write(Txt($FDD))
end;

function MakePath(Directory: TTransferPath; FileName: TUploadName): TTransferPath;
var FullPath: TTransferPath;
begin
  FullPath:=Directory;
  if (FullPath<>'') and not (FullPath[Length(FullPath)] in [':','\']) then FullPath:=FullPath+'\';
  FullPath:=FullPath+FileName;
  MakePath:=FullPath
end;

procedure SetFileCost(var Entry: Records.FileRec);
var Choice: Char;
begin
  if Setup.PointVal<>0 then begin
    Entry.Points:=(Entry.FileSize div 1024) div Setup.PointVal;
    Write(Txt5($FF0,StrInt(Entry.Points),StrInt(Entry.Points*2),
      StrInt(Entry.Points div 2),StrInt(Entry.Points div 4),''));
    if Entry.FileSize>$500000 then Choice:='Q'
    else if Entry.FileSize>$180000 then Choice:='H'
    else Choice:='N';
    writestr(Txt1($FF2,Choice)+'*');
    if LastInput='' then Choice:=Choice else Choice:=UpCase(LastInput[1]);
    case Choice of
      'N': Entry.Points:=Entry.Points;
      'D': Entry.Points:=Entry.Points*2;
      'H': Entry.Points:=Entry.Points div 2;
      'Q': Entry.Points:=Entry.Points div 4;
      'O': Entry.Points:=1;
      'F': Entry.Points:=0;
    else
      Entry.Points:=Entry.Points
    end
  end
end;

procedure ValidateUpload(var Entry: Records.FileRec);
var Work: Word;
begin
  Entry.NewFile:=False;
  Entry.WhenRated:=now;
  if Setup.PointVal=0 then Entry.Points:=0
  else begin
    Entry.Points:=(Entry.FileSize div 1024) div Setup.PointVal;
    Entry.PtsGiven:=Entry.Points*Setup.UploadFactor;
    CurrentUser.UdPoints:=Entry.PtsGiven+CurrentUser.UdPoints;
    Write(Txt2($FF4,Entry.FileName,StrInt(Entry.PtsGiven)));
    if Setup.UserDLcost then SetFileCost(Entry)
  end
end;

procedure CheckDataFiles;
var
  Index: Word;
  Area: AreaRec;
  Created: file of AreaRec;
  FoundDir, SearchBase: TTransferPath;
  SplitDir, BaseName, Extension: String;
  Error: Integer;
  Areas: file of AreaRec absolute FileAreaData;
begin
  Write(Txt($FF6));
  Error:=ResetFile(FileAreaData,SizeOf(AreaRec),2);
  if Error<>0 then begin
    close(FileAreaData);
    LogError('Error %I reading area in VerifyTransferAreas','','');
    Exit
  end;
  for Index:=0 to FileSize(Areas)-1 do begin
    Seek(Areas,Index);
    Read(Areas,Area);
    if not exist(Area.DataName+'.dir') then begin
      writestr(Txt2($FF8,Area.DataName,Area.Name)+'*');
      case UpCase(LastInput[1]) of
        'C': begin
               Assign(Created,Area.DataName+'.dir');
               Rewrite(Created);
               if IOResult<>0 then Write(Txt1($FFA,StrInt(IOResult)));
               close(Created)
             end;
        'R': begin
               writestr(Txt($FFC)+'*');
               if LastInput<>'' then Area.DataName:=LastInput;
               Write(Areas,Area)
             end;
        'S': begin
               writestr(Txt($FFE)+'*');
               if LastInput='' then Exit;
               FoundDir:='';
               FSplit(Area.DataName+'.DIR',SplitDir,BaseName,Extension);
               findfile(LastInput[1]+':\',BaseName+Extension,FoundDir);
               if FoundDir<>'' then begin
                 Write(Txt2($1000,BaseName+Extension,FoundDir));
                 if GetYN(True) then Area.DataName:=FoundDir+SearchBase;
                 Write(Areas,Area)
               end
             end
      end
    end
  end;
  close(FileAreaData)
end;

function AutoLogoff: Boolean;
var
  Key: Char;
  Seconds: Integer;
begin
  AutoLogoff:=False;
  AbortOutput:=False;
  while KeyPressed do Key:=ReadKey;
  while NumChars>0 do Key:=GetChar;
  Write(Txt($1002));
  for Seconds:=9 downto 1 do begin
    Write(Txt1($1003,StrInt(Seconds)));
    Delay(1000);
    if KeyPressed or (NumChars>0) then Exit;
    if UserBreak or xpressed then Exit;
    if UserBreak then Exit
  end;
  AutoLogoff:=True
end;

procedure ShowUploadItem(Entry: Records.FileRec; Choice: Byte);
var
  Work: Byte;
  Lines: Byte;
  OptionLetter: Char;
begin
  OptionLetter:=Chr(Choice+Ord('@'));
  case Choice of
    0: if Entry.FileSize>0 then
         Write(Txt2($1036,Entry.FileName,strlong(Entry.FileSize)))
       else Write(Txt2($1036,Entry.FileName,'Unknown'));
    1: if Setup.Files_Private then
         if Entry.Private<>'' then Write(Txt2($103B,OptionLetter,Entry.Private))
         else Write(Txt2($103B,OptionLetter,'No'));
    2: ;
    3: if Setup.Files_Password then
         if Entry.DlPw<>'' then Write(Txt2($1041,OptionLetter,Entry.DlPw))
         else Write(Txt2($1041,OptionLetter,'None'));
    4: if Setup.Files_Descript then begin
         Write(Txt1($1044,OptionLetter));
         Lines:=Entry.DescSize;
         if Lines>7 then Lines:=7;
         if Entry.DescSize>0 then
           ShowDesc(Entry.DescSize,Entry.DescOffset,Setup.Data_Dir+'$$Upload.des',
                         WINTTT5.WhereX-1,0,Lines)
       end;
    5: if Setup.Files_ExtDesc then
         if Entry.ExtDescSize>0 then Write(Txt2($1046,OptionLetter,'Yes'))
         else Write(Txt2($1046,OptionLetter,'No'))
  end
end;

procedure ShowUploadScreen(var Entry: Records.FileRec);
var Choice: Byte;
begin
  Write(Txt($104A));
  ShowUploadItem(Entry,0);
  for Choice:=1 to 5 do ShowUploadItem(Entry,Choice)
end;

procedure EditUploadItem(var Entry: Records.FileRec; Choice: Byte);
begin
  case Choice of
    1: if Setup.Files_Private then begin
         Write(Txt($103C));
         if GetYN(False) then begin
           InputLimit:=20;
           writestr(Txt($103D)+'_');
           Entry.Private:=LastInput
         end
       end;
    3: if Setup.Files_Password then begin
         Write(Txt($1042));
         if GetYN(False) then begin
           InputLimit:=15;
           writestr(Txt($1043)+'*');
           Entry.DlPw:=LastInput
         end
       end;
    4: if Setup.Files_Descript then GetDescription(Entry,False);
    5: if Setup.Files_ExtDesc then begin
         Write(Txt($1047));
         if GetYN(False) then ExtDescDummy(Entry)
       end
  end
end;

procedure EditUploadData(var Entry: Records.FileRec);
var
  Done: Boolean;
  Key: Char;
  Work: UserRec;
begin
  UserBreak:=False;
  AbortOutput:=True;
  ShowUploadScreen(Entry);
  Done:=False;
  for Key:='A' to 'E' do begin
    EditUploadItem(Entry,Ord(Key)-Ord('@'));
    if (Key='D') or (Key='E') then ShowUploadScreen(Entry)
    else ShowUploadItem(Entry,Ord(Key)-Ord('@'))
  end;
  repeat
    writestr(Txt($104C)+'@');
    Key:=UpCase(LastInput[1]);
    case Key of
      'A'..'E': EditUploadItem(Entry,Ord(Key)-Ord('@'));
      'Q','S',#27: Done:=True;
      '?': ShowUploadScreen(Entry)
    end;
    if (Key='D') or (Key='E') then ShowUploadScreen(Entry)
    else ShowUploadItem(Entry,Ord(Key)-Ord('@'))
  until hungupon or Done
end;

procedure GetPrivateFor(var Entry: Records.FileRec);
begin
  InputLimit:=1;
  Write(Txt1($1061,Entry.FileName));
  if GetYN(False) then begin
    InputLimit:=30;
    writestr(Txt1($1062,Entry.FileName)+'_');
    Entry.Private:=LastInput
  end else Entry.Private:=''
end;

procedure GetFilePassword(var Entry: Records.FileRec);
begin
  if Setup.Files_Password then begin
    InputLimit:=15;
    writestr(Txt1($1063,Entry.FileName)+'_');
    Entry.DlPw:=LastInput;
    if Length(LastInput)<2 then Entry.DlPw:=''
  end else Entry.DlPw:=''
end;

function WriteDescFile(Description: MessageBuffer; FileName: TTransferPath): Word;
type TWordBytes = array[0..1] of Byte;
var
  Dest: Text;
  LineNo: Word;
  Written: Byte;
begin
  WriteDescFile:=0;
  Written:=0;
  if TWordBytes(Setup.SupportedRates)[1]<1 then TWordBytes(Setup.SupportedRates)[1]:=1;
  Assign(Dest,FileName);
  Rewrite(Dest);
  for LineNo:=1 to Description.NumLines do
    if Length(Description.Text[LineNo])>2 then begin
      Inc(Written);
      if Written>TWordBytes(Setup.SupportedRates)[1] then begin
        TextClose(Dest);
        close(Dest);
        WriteDescFile:=Written;
        Exit
      end;
      if Written>1 then WriteLn(Dest);
      Write(Dest,Description.Text[LineNo])
    end;
  TextClose(Dest);
  close(Dest);
  WriteDescFile:=Written
end;

procedure GetDescription(var Entry: Records.FileRec; Edit: Boolean);
var
  Info: MsgIndexRec;
  Position, InitialOffset, OldOffset: LongInt;
  Work: array[1..4] of Byte;
  Lines: Word;
  Original: Records.FileRec;
  Reserved: Word;
  Description: MessageBuffer;
begin
  Position:=0;
  Lines:=0;
  Entry.DescLength:=0;
  OldOffset:=InitialOffset;
  Write(Txt($1045));
  Write(Txt2($1064,Entry.FileName,StrInt(47)));
  FillChar(Description,SizeOf(Description),0);
  Description.NumLines:=0;
  Original:=Entry;
  if Entry.DescOffset<0 then Entry.DescOffset:=0;
  if Entry.DescSize<0 then Entry.DescSize:=0;
  if Entry.DescSize>0 then
    LoadMsg(Entry.DescOffset,Entry.DescSize,ActiveArea.dataname+'.DES',Description,True);
  if Description.NumLines>=98 then begin
    Write(Txt($1295));
    Entry:=Original;
    Exit
  end;
  if not CurrentUser.UseFSE then begin
    if linereedit(Description,0,0,'','',44) then
      Entry.DescLength:=WriteDescFile(Description,Setup.Node_Dir+'msgtmp')
    else begin
      Entry:=Original;
      Exit
    end
  end else begin
    if ansireedit(Description,0,0,'','',44) then
      Entry.DescLength:=WriteDescFile(Description,Setup.Node_Dir+'msgtmp')
    else begin
      Entry:=Original;
      Exit
    end
  end;
  if Edit then SaveMsg(Info,Position,Setup.Node_Dir+'msgtmp',ActiveArea.dataname+'.DES')
  else SaveMsg(Info,Position,Setup.Node_Dir+'msgtmp',Setup.Data_Dir+'$$upload.des');
  Entry.DescSize:=Info.Size;
  Entry.DescOffset:=Info.Offset
end;

procedure ExtDescDummy(var Entry: Records.FileRec);
var Work: array[1..1032] of Byte;
begin
  Exit
end;

procedure GetUploadInfo(var Entry: Records.FileRec);
begin
  with Entry do begin
    SentBy:=OnlineName;
    When:=now;
    FileSize:=sizeoffile(Entry.Path+Entry.FileName);
    DlPw:='';
    SystemNote:='';
    DescLength:=0;
    DescOffset:=0;
    DescSize:=0;
    ExtDescOffset:=0;
    ExtDescSize:=0;
    Downloaded:=0;
    ProgName:='';
    OfWhat1:=0;
    OfWhat2:=0;
    Private:=''
  end;
  if TerminalEmulation>1 then EditUploadData(Entry)
  else begin
    GetDescription(Entry,False);
    GetPrivateFor(Entry);
    GetFilePassword(Entry)
  end
end;

function ISOName(FileName: String): String;
var I: Byte;
begin
  for I:=1 to Length(FileName) do
    if not (FileName[I] in ['.','0'..'9','A'..'Z','_','a'..'z']) then FileName[I]:='_';
  ISOName:=FileName
end;

function SameName(Left, Right: String): Boolean;
begin
  SameName:=False;
  Right:=UpString(trim(Right));
  Left:=UpString(trim(Left));
  {The v2.00 Records declaration calls the $CC91 flag AllowDoors.}
  if Setup.AllowDoors then begin
    Right:=ISOName(Right);
    Left:=ISOName(UpString(Left))
  end;
  if Left=Right then SameName:=True
end;

function DupeInArea(AreaFile, Name: String; Allowed: Boolean): Boolean;
var
  AreaIndex: Integer;
  Areas: file of AreaRec;
  RawAreas: File absolute Areas;
  Error: Integer;
  Found: Boolean;
  Area: AreaRec;
  Entry: Records.FileRec;
  DirFile: File;
  Entries: array[1..15] of Records.FileRec;
  BytesRead: Word;
  Done: Boolean;
  Work: Byte;
  EntryIndex: Integer;
begin
  DupeInArea:=False;
  Done:=False;
  Found:=False;
  AreaIndex:=0;
  Assign(Areas,AreaFile);
  Error:=ResetFile(RawAreas,SizeOf(AreaRec),2);
  if Error<>0 then begin
    close(Areas);
    Exit
  end;
  while (AreaIndex<FileSize(Areas)) and not Done do begin
    Inc(AreaIndex);
    Seek(Areas,AreaIndex-1);
    Read(Areas,Area);
    if Area.ScanThisArea then begin
      if not (check_ACS(CurrentUser,StatusBaud,Setup.BbsNode,TimeLeft,Area.AccessCode) and Allowed) then
        Write(Txt1($CE4,Name))
      else Write(Txt2($CE6,Name,Area.Name));
      EntryIndex:=0;
      Assign(DirFile,Area.DataName+'.dir');
      Error:=ResetFile(DirFile,1,2);
      repeat
        BlockRead(DirFile,Entries,SizeOf(Entries),BytesRead);
        EntryIndex:=0;
        repeat
          Entry:=Entries[EntryIndex+1];
          if SameName(Name,Entry.FileName) then begin
            if check_ACS(CurrentUser,StatusBaud,Setup.BbsNode,TimeLeft,Area.AccessCode) then
              Write(Txt1($CE8,Area.Name))
            else Write(Txt1($CE8,''));
            Done:=True;
            Found:=True
          end;
          Inc(EntryIndex)
        until Done or (EntryIndex*SizeOf(Records.FileRec)>=BytesRead) or (EntryIndex=15)
      until (BytesRead=0) or Done;
      close(DirFile);
      Write(Txt($CEA))
    end
  end;
  DupeInArea:=Found;
  close(Areas)
end;

function DupeInConf(ConfFile: EditorPath; Name: String; CheckAccess: Boolean): Boolean;
var
  Saved, Entry: ConferenceRec;
  Count, Index, Error: Integer;
  Work: Word;
  Done: Boolean;
  SearchWork: array[1..$33F] of Byte; {Unused space in the original stack frame}
  SavedCurrent: ConferenceRec;
  WorkOffset: LongInt;
  Found: Boolean;
begin
  Done:=False;
  DupeInConf:=False;
  Found:=False;
  Saved:=SavedCurrent;
  Count:=NumConfItems(ConfFile);
  Index:=0;
  while (Index<Count) and not Done do begin
    Error:=ReadConfItem(Entry,Index,ConfFile);
    if Entry.DataType=2 then begin
      SavedCurrent:=Entry;
      CurrentAreaPath:=SavedCurrent.DataFile;
      Found:=Found or DupeInArea(SavedCurrent.DataFile,Name,CheckAccess and
        check_ACS(CurrentUser,StatusBaud,Setup.BbsNode,TimeLeft,Entry.ReadAccess))
    end else if Entry.DataType=3 then
      Found:=Found or DupeInConf(Entry.DataFile,Name,CheckAccess and
        check_ACS(CurrentUser,StatusBaud,Setup.BbsNode,TimeLeft,Entry.ReadAccess));
    Inc(Index);
    if Found then Done:=True
  end;
  SavedCurrent:=Saved;
  DupeInConf:=Found
end;

function DupeCheck(FileName: TTransferPath): Boolean;
var
  SearchState: array[1..$114] of Byte;
  InitialFlag: Boolean;
  SearchWork: array[1..$104F] of Byte; {Unused space in the original stack frame}
  Started: LongInt;
  Found: Boolean;
begin
  DupeCheck:=False;
  InitialFlag:=False;
  Found:=False;
  FileName:=UpString(trim(FileName));
  if Setup.AllowDoors then FileName:=ISOName(FileName);
  Started:=now;
  if UpString(CurrentConferenceName)='CAE.CNF' then
    Found:=DupeInConf(Setup.Conf_Dir+'cae.cnf',FileName,True)
  else Found:=DupeInConf(Setup.Conf_Dir+'xfer.cnf',FileName,True)
    or DupeInConf(Setup.Conf_Dir+'main.cnf',FileName,True)
    or DupeInConf(Setup.Conf_Dir+'gfile.cnf',FileName,True)
    or DupeInConf(Setup.Conf_Dir+'private.cnf',FileName,True);
  Started:=now-Started;
  Write(Txt1($CEC,StrInt(Started)));
  DupeCheck:=Found;
  if not Found then FileLookupFailed:=True
end;

procedure DeductUpload(var User: UserRec; Entry: Records.FileRec);
begin
  Dec(User.LastUps);
  Dec(User.Uploads_All);
  User.UpBytes_All:=User.UpBytes_All-Entry.FileSize div 1024;
  User.SpareLongs[16]:=User.SpareLongs[16]-Entry.FileSize div 1024;
  User.UdPoints:=User.UdPoints-Entry.PtsGiven;
  Write(Txt2($746,strlong(Entry.FileSize),
    strlong(Entry.Points*Setup.UploadFactor)))
end;

procedure CreditUpload(var User: UserRec; Entry: Records.FileRec);
begin
  Inc(User.Uploads_All);
  User.UpBytes_All:=Entry.FileSize div 1024+User.UpBytes_All;
  User.SpareLongs[16]:=Entry.FileSize div 1024+User.SpareLongs[16]
end;

procedure CreditDownload(var User: UserRec; Entry: Records.FileRec);
begin
  Inc(User.Dnloads_All);
  User.KToday:=User.KToday+Entry.FileSize div 1024;
  User.DnBytes_All:=Entry.FileSize div 1024+User.DnBytes_All;
  User.SpareLongs[17]:=Entry.FileSize div 1024+User.SpareLongs[17]
end;

begin
  FileLookupFailed:=False
end.
