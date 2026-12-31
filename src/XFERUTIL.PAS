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
    FileName: TTransferPath;  { +0x00 File name in TFailedDownload }
    Next: PFailedDownload  { Next in TFailedDownload }
  end;

var
  FileLookupFailed: Boolean;  { File lookup failed flag }
  FailedDownloadTail, FailedDownloadHead: PFailedDownload;  { Failed download tail and failed download head }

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

{ Add failed and update FileName. }
procedure AddFailed(FileName: String);
var Entry: PFailedDownload;  { Entry for AddFailed }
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

{ Check IsFailed for the caller and update FileName. }
function IsFailed(FileName: String): Boolean;
var
  Entry: PFailedDownload;  { Entry for IsFailed }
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

{ Return TooLong. }
function TimeAllowed(FileBytes: LongInt): Boolean;
var
  TooLong: Boolean;  { Too long flag for TimeAllowed }
  Rate: LongInt;  { Rate for TimeAllowed }
begin
  if IsAuthor or LocalCall then begin
    TimeAllowed:=False;
    Exit
  end;
  Rate:=CurrentUser.LastCPS;
  if (Rate>StatusBaud div 8) or (Rate<1) then Rate:=StatusBaud div 8;
  TooLong:=False;
  if (FileBytes/Rate)/60>TimeLeft then begin
    Write(Txt(3826));
    TooLong:=True
  end else if timetillevent<Trunc((FileBytes/Rate)/60) then begin
    Write(Txt(3828));
    TooLong:=True
  end;
  TimeAllowed:=TooLong
end;

{ Return Denied. }
function PointsAllowed(Points: Integer): Boolean;
var Denied: Boolean;  { Denied flag for PointsAllowed }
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
    Write(Txt(3830));
    if (CurrentUser.UdLevel>Setup.LoanLev-1) and
       (Setup.MaxLoan+CurrentUser.UdPoints>Points) then begin
      Write(Txt1(3832,StrInt(Setup.MaxLoan+CurrentUser.UdPoints)));
      Denied:=False
    end else begin
      Write(Txt(3834));
      Denied:=True
    end
  end;
  if not Setup.UseFPS then Denied:=False;
  PointsAllowed:=Denied
end;

{ Write output for KbAllowed. }
function KbAllowed(KBytes: LongInt): Boolean;
begin
  if KBytes+CurrentUser.KToday>DailyDownloadLimit then begin
    Write(Txt1(3836,strlong(DailyDownloadLimit)));
    KbAllowed:=True
  end else KbAllowed:=False
end;

{ Process files using Filerec.dir and slowcmnt.BAT. }
procedure ProcessFiles(var Entry: Records.FileRec; SlowDrive: Boolean);
var
  Directory: TTransferPath;  { Directory from UpString }
  BaseName, Extension: String[15];  { Base name and extension for ProcessFiles }
  Work: Word;  { Work for ProcessFiles }
  Info: file of Records.FileRec;  { File opened using Setup.Temp_Dir }

  { Process file using fileinfo.dir. }
  procedure ProcessFile(var Entry: Records.FileRec);
  var Info: file of Records.FileRec;  { File opened using Setup.Temp_Dir }
  begin
    if not exist(Setup.Temp_Dir+'fileinfo.dir') then Exit;
    Assign(Info,Setup.Temp_Dir+'fileinfo.dir');
    Reset(Info);
    Read(Info,Entry);
    close(Info);
    Erase(Info)
  end;

begin
  Write(Txt2(4060,Entry.Path,Entry.FileName));
  if hungupon then begin
    SetOffHook(False);
    Write(TxtUsr1(75,Entry.Path+Entry.FileName))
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
  Write(Txt(4061))
end;

{ Return FullPath. }
function MakePath(Directory: TTransferPath; FileName: TUploadName): TTransferPath;
var FullPath: TTransferPath;  { Directory and file name }
begin
  FullPath:=Directory;
  if (FullPath<>'') and not (FullPath[Length(FullPath)] in [':','\']) then FullPath:=FullPath+'\';
  FullPath:=FullPath+FileName;
  MakePath:=FullPath
end;

{ Set file cost and update Entry.Points. }
procedure SetFileCost(var Entry: Records.FileRec);
var Choice: Char;  { Selected option }
begin
  if Setup.PointVal<>0 then begin
    Entry.Points:=(Entry.FileSize div 1024) div Setup.PointVal;
    Write(Txt5(4080,StrInt(Entry.Points),StrInt(Entry.Points*2),
      StrInt(Entry.Points div 2),StrInt(Entry.Points div 4),''));
    if Entry.FileSize>$500000 then Choice:='Q'
    else if Entry.FileSize>$180000 then Choice:='H'
    else Choice:='N';
    writestr(Txt1(4082,Choice)+'*');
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

{ Validate upload and update Entry.NewFile. }
procedure ValidateUpload(var Entry: Records.FileRec);
var Work: Word;  { Work for ValidateUpload }
begin
  Entry.NewFile:=False;
  Entry.WhenRated:=now;
  if Setup.PointVal=0 then Entry.Points:=0
  else begin
    Entry.Points:=(Entry.FileSize div 1024) div Setup.PointVal;
    Entry.PtsGiven:=Entry.Points*Setup.UploadFactor;
    CurrentUser.UdPoints:=Entry.PtsGiven+CurrentUser.UdPoints;
    Write(Txt2(4084,Entry.FileName,StrInt(Entry.PtsGiven)));
    if Setup.UserDLcost then SetFileCost(Entry)
  end
end;

{ Check data files and update Error. }
procedure CheckDataFiles;
var
  Index: Word;  { Record position for Areas }
  Area: AreaRec;  { Data read from Areas }
  Created: file of AreaRec;  { File opened using Area.DataName }
  FoundDir, SearchBase: TTransferPath;  { Found directory and search base for CheckDataFiles }
  SplitDir, BaseName, Extension: String;  { Split directory, base name and extension for CheckDataFiles }
  Error: Integer;  { Error from ResetFile }
  Areas: file of AreaRec absolute FileAreaData;  { File of AreaRec absolute FileAreaData records }
begin
  Write(Txt(4086));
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
      writestr(Txt2(4088,Area.DataName,Area.Name)+'*');
      case UpCase(LastInput[1]) of
        'C': begin
               Assign(Created,Area.DataName+'.dir');
               Rewrite(Created);
               if IOResult<>0 then Write(Txt1(4090,StrInt(IOResult)));
               close(Created)
             end;
        'R': begin
               writestr(Txt(4092)+'*');
               if LastInput<>'' then Area.DataName:=LastInput;
               Write(Areas,Area)
             end;
        'S': begin
               writestr(Txt(4094)+'*');
               if LastInput='' then Exit;
               FoundDir:='';
               FSplit(Area.DataName+'.DIR',SplitDir,BaseName,Extension);
               findfile(LastInput[1]+':\',BaseName+Extension,FoundDir);
               if FoundDir<>'' then begin
                 Write(Txt2(4096,BaseName+Extension,FoundDir));
                 if GetYN(True) then Area.DataName:=FoundDir+SearchBase;
                 Write(Areas,Area)
               end
             end
      end
    end
  end;
  close(FileAreaData)
end;

{ Update AbortOutput and Key during AutoLogoff. }
function AutoLogoff: Boolean;
var
  Key: Char;  { Key for AutoLogoff }
  Seconds: Integer;
begin
  AutoLogoff:=False;
  AbortOutput:=False;
  while KeyPressed do Key:=ReadKey;
  while NumChars>0 do Key:=GetChar;
  Write(Txt(4098));
  for Seconds:=9 downto 1 do begin
    Write(Txt1(4099,StrInt(Seconds)));
    Delay(1000);
    if KeyPressed or (NumChars>0) then Exit;
    if UserBreak or xpressed then Exit;
    if UserBreak then Exit
  end;
  AutoLogoff:=True
end;

{ Show upload item and update OptionLetter. }
procedure ShowUploadItem(Entry: Records.FileRec; Choice: Byte);
var
  Work: Byte;  { Work for ShowUploadItem }
  Lines: Byte;  { Lines for ShowUploadItem }
  OptionLetter: Char;  { Option letter for ShowUploadItem }
begin
  OptionLetter:=Chr(Choice+Ord('@'));
  case Choice of
    0: if Entry.FileSize>0 then
         Write(Txt2(4150,Entry.FileName,strlong(Entry.FileSize)))
       else Write(Txt2(4150,Entry.FileName,'Unknown'));
    1: if Setup.Files_Private then
         if Entry.Private<>'' then Write(Txt2(4155,OptionLetter,Entry.Private))
         else Write(Txt2(4155,OptionLetter,'No'));
    2: ;
    3: if Setup.Files_Password then
         if Entry.DlPw<>'' then Write(Txt2(4161,OptionLetter,Entry.DlPw))
         else Write(Txt2(4161,OptionLetter,'None'));
    4: if Setup.Files_Descript then begin
         Write(Txt1(4164,OptionLetter));
         Lines:=Entry.DescSize;
         if Lines>7 then Lines:=7;
         if Entry.DescSize>0 then
           ShowDesc(Entry.DescSize,Entry.DescOffset,Setup.Data_Dir+'$$Upload.des',
                         WINTTT5.WhereX-1,0,Lines)
       end;
    5: if Setup.Files_ExtDesc then
         if Entry.ExtDescSize>0 then Write(Txt2(4166,OptionLetter,'Yes'))
         else Write(Txt2(4166,OptionLetter,'No'))
  end
end;

{ Show upload screen and update Choice. }
procedure ShowUploadScreen(var Entry: Records.FileRec);
var Choice: Byte;
begin
  Write(Txt(4170));
  ShowUploadItem(Entry,0);
  for Choice:=1 to 5 do ShowUploadItem(Entry,Choice)
end;

{ Edit upload item and update Entry.Private. }
procedure EditUploadItem(var Entry: Records.FileRec; Choice: Byte);
begin
  case Choice of
    1: if Setup.Files_Private then begin
         Write(Txt(4156));
         if GetYN(False) then begin
           InputLimit:=20;
           writestr(Txt(4157)+'_');
           Entry.Private:=LastInput
         end
       end;
    3: if Setup.Files_Password then begin
         Write(Txt(4162));
         if GetYN(False) then begin
           InputLimit:=15;
           writestr(Txt(4163)+'*');
           Entry.DlPw:=LastInput
         end
       end;
    4: if Setup.Files_Descript then GetDescription(Entry,False);
    5: if Setup.Files_ExtDesc then begin
         Write(Txt(4167));
         if GetYN(False) then ExtDescDummy(Entry)
       end
  end
end;

{ Edit upload data and update UserBreak. }
procedure EditUploadData(var Entry: Records.FileRec);
var
  Done: Boolean;  { Signals completion of the loop }
  Key: Char;
  Work: UserRec;  { Working UserRec record }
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
    writestr(Txt(4172)+'@');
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

{ Retrieve private for and update Entry.Private. }
procedure GetPrivateFor(var Entry: Records.FileRec);
begin
  InputLimit:=1;
  Write(Txt1(4193,Entry.FileName));
  if GetYN(False) then begin
    InputLimit:=30;
    writestr(Txt1(4194,Entry.FileName)+'_');
    Entry.Private:=LastInput
  end else Entry.Private:=''
end;

{ Retrieve file password and update Entry.DlPw. }
procedure GetFilePassword(var Entry: Records.FileRec);
begin
  if Setup.Files_Password then begin
    InputLimit:=15;
    writestr(Txt1(4195,Entry.FileName)+'_');
    Entry.DlPw:=LastInput;
    if Length(LastInput)<2 then Entry.DlPw:=''
  end else Entry.DlPw:=''
end;

{ Return Written. }
function WriteDescFile(Description: MessageBuffer; FileName: TTransferPath): Word;
type TWordBytes = array[0..1] of Byte;
var
  Dest: Text;  { File opened using FileName }
  LineNo: Word;  { Index into Text }
  Written: Byte;  { Written for WriteDescFile }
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

{ Retrieve description and update Position. }
procedure GetDescription(var Entry: Records.FileRec; Edit: Boolean);
var
  Info: MsgIndexRec;  { Working MsgIndexRec record }
  Position, InitialOffset, OldOffset: LongInt;  { Position, initial offset and old offset for GetDescription }
  Work: array[1..4] of Byte;  { Work table for GetDescription }
  Lines: Word;  { Lines for GetDescription }
  Original: Records.FileRec;  { Working Records.FileRec record }
  Reserved: Word;  { Reserved storage }
  Description: MessageBuffer;  { Description for GetDescription }
begin
  Position:=0;
  Lines:=0;
  Entry.DescLength:=0;
  OldOffset:=InitialOffset;
  Write(Txt(4165));
  Write(Txt2(4196,Entry.FileName,StrInt(47)));
  FillChar(Description,SizeOf(Description),0);
  Description.NumLines:=0;
  Original:=Entry;
  if Entry.DescOffset<0 then Entry.DescOffset:=0;
  if Entry.DescSize<0 then Entry.DescSize:=0;
  if Entry.DescSize>0 then
    LoadMsg(Entry.DescOffset,Entry.DescSize,ActiveArea.dataname+'.DES',Description,True);
  if Description.NumLines>=98 then begin
    Write(Txt(4757));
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

{ Provide a placeholder entry point for XFERUTIL. }
procedure ExtDescDummy(var Entry: Records.FileRec);
var Work: array[1..1032] of Byte;  { Work table for ExtDescDummy }
begin
  Exit
end;

{ Retrieve upload info and update SentBy. }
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

{ Return FileName. }
function ISOName(FileName: String): String;
var I: Byte;
begin
  for I:=1 to Length(FileName) do
    if not (FileName[I] in ['.','0'..'9','A'..'Z','_','a'..'z']) then FileName[I]:='_';
  ISOName:=FileName
end;

{ Update Right and Left during SameName. }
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

{ Search this file area for a duplicate. }
function DupeInArea(AreaFile, Name: String; Allowed: Boolean): Boolean;
var
  AreaIndex: Integer;  { Record position for Areas }
  Areas: file of AreaRec;  { File opened using AreaFile }
  RawAreas: File absolute Areas;  { Raw areas for DupeInArea }
  Error: Integer;  { Error from ResetFile }
  Found: Boolean;  { Indicates a matching entry }
  Area: AreaRec;  { Data read from Areas }
  Entry: Records.FileRec;  { Working Records.FileRec record }
  DirFile: File;  { File opened using Area.DataName }
  Entries: array[1..15] of Records.FileRec;  { Data read from DirFile }
  BytesRead: Word;  { Bytes read for DupeInArea }
  Done: Boolean;  { Signals completion of the loop }
  Work: Byte;  { Work for DupeInArea }
  EntryIndex: Integer;  { Entry index for DupeInArea }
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
        Write(Txt1(3300,Name))
      else Write(Txt2(3302,Name,Area.Name));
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
              Write(Txt1(3304,Area.Name))
            else Write(Txt1(3304,''));
            Done:=True;
            Found:=True
          end;
          Inc(EntryIndex)
        until Done or (EntryIndex*SizeOf(Records.FileRec)>=BytesRead) or (EntryIndex=15)
      until (BytesRead=0) or Done;
      close(DirFile);
      Write(Txt(3306))
    end
  end;
  DupeInArea:=Found;
  close(Areas)
end;

{ Search the conference for a duplicate. }
function DupeInConf(ConfFile: EditorPath; Name: String; CheckAccess: Boolean): Boolean;
var
  Saved, Entry: ConferenceRec;  { Working ConferenceRec record }
  Count, Index, Error: Integer;  { Count, index and error for DupeInConf }
  Work: Word;  { Work for DupeInConf }
  Done: Boolean;  { Signals completion of the loop }
  SearchWork: array[1..831] of Byte; {Unused space in the original stack frame}
  SavedCurrent: ConferenceRec;  { Working ConferenceRec record }
  WorkOffset: LongInt;  { Work offset for DupeInConf }
  Found: Boolean;  { Indicates a matching entry }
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

{ Check for a duplicate file. }
function DupeCheck(FileName: TTransferPath): Boolean;
var
  SearchState: array[1..276] of Byte;  { Search state table for DupeCheck }
  InitialFlag: Boolean;  { Initial flag flag for DupeCheck }
  SearchWork: array[1..4175] of Byte; {Unused space in the original stack frame}
  Started: LongInt;  { Started for DupeCheck }
  Found: Boolean;  { Found from DupeInConf }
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
  Write(Txt1(3308,StrInt(Started)));
  DupeCheck:=Found;
  if not Found then FileLookupFailed:=True
end;

{ Update User.UpBytes_All and User.UdPoints during DeductUpload. }
procedure DeductUpload(var User: UserRec; Entry: Records.FileRec);
begin
  Dec(User.LastUps);
  Dec(User.Uploads_All);
  User.UpBytes_All:=User.UpBytes_All-Entry.FileSize div 1024;
  User.SpareLongs[16]:=User.SpareLongs[16]-Entry.FileSize div 1024;
  User.UdPoints:=User.UdPoints-Entry.PtsGiven;
  Write(Txt2(1862,strlong(Entry.FileSize),
    strlong(Entry.Points*Setup.UploadFactor)))
end;

{ Update User.UpBytes_All during CreditUpload. }
procedure CreditUpload(var User: UserRec; Entry: Records.FileRec);
begin
  Inc(User.Uploads_All);
  User.UpBytes_All:=Entry.FileSize div 1024+User.UpBytes_All;
  User.SpareLongs[16]:=Entry.FileSize div 1024+User.SpareLongs[16]
end;

{ Update User.KToday and User.DnBytes_All during CreditDownload. }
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
