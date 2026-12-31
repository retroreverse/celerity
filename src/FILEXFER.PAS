{ File transfer processing. }
{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit FILEXFER;

interface

type TTransferPath = String[80];

procedure download(Area: Integer);
procedure upload;
function addfile(FileName: TTransferPath; LocalTransfer: Boolean): Byte;
procedure sysopadd;
procedure addresidentfile;
procedure ExtractDownload;
procedure DescScan;
procedure addmultiplefiles(AllAreas: Boolean);
procedure DownloadPath;
procedure yourudstatus;
procedure requestfile(Recipient: TTransferPath);
procedure ShowXferStats;
procedure udsection;
procedure CloseXfer;
procedure filexferdummy;

implementation

uses CRT, Dos, Records, Vars, STATMENU, SYSAVAIL, GENSUBS, LANGTEXT,
     DIRTTT5, MAINCORE, SUBS1, TOP10, TITLEPG, FILEAREA, PROTOCOL, CALLOG,
     CONFIGUR, TERMIO, INIT, DIRLIST, EMAIL, ARCLIST, XFERUTIL, FILEUTIL, ACS, USERRET, WINDOWS;

{ Update Full and Flag during download. }
procedure download(Area: Integer);
var
  N: Integer;  { Record position for Uploads }
  PadA: array[1..107] of Byte;  { Reserved storage }
  Full: TTransferPath;  { Full from MakePath }
  PadB: array[1..216] of Byte;  { Reserved storage }
  Flag: Boolean;  { Flag from GetYN }
  PadC: array[1..185] of Byte;  { Reserved storage }
  Rec: FileRec;  { Data read from Uploads }
  Entry: TXferEntry;  { Entry for download }
  Uploads: file of FileRec absolute UploadData;  { File of FileRec absolute UploadData records }
begin
  if (Setup.SystemType=1) or (Setup.SystemType=2) then
    if withintime(Setup.TimeRestStart,Setup.TimeRestEnd) then begin
      Write(Txt2(1618,Setup.TimeRestStart,Setup.TimeRestEnd));
      Exit
    end;
  if RatioCheck then Exit;
  if Area=0 then N:=getfilenum(1620)
  else N:=Area;
  if N=0 then Exit;
  Reset(Uploads);
  Seek(Uploads,N-1);
  Read(Uploads,Rec);
  close(UploadData);
  if not CanDownload(Rec) then Exit;
  if TimeAllowed(Rec.FileSize) then Exit;
  if not ActiveArea.FreeArea then
    if not InBatch(Rec) then begin
      if PointsAllowed(Rec.Points) then Exit;
      if KbAllowed(Rec.FileSize div 1024) then Exit;
      if CurrentUser.Level<Setup.UDExempt then
        if UploadDownloadRatio>0 then
          if not CurrentUser.Exempt[2] then
            if UploadDownloadRatio>FileCost(Rec) then begin
              Write(Txt1(3316,strlong(
                Trunc(CurrentUser.SpareLongs[17]+
                  ((BatchSize+Rec.FileSize) div 1024)*(UploadDownloadRatio/100))-
                CurrentUser.SpareLongs[16])));
              Exit
            end
    end;
  Full:=MakePath(Rec.Path,Rec.FileName);
  if TimeAllowed(sizeoffile(Full)) then Exit;
  Write(Txt(3310));
  Flag:=GetYN(False);
  killfile(DszLogPath);
  Write(Txt5(1655,Rec.FileName,StrInt(Rec.Points),strlong(Rec.FileSize),
    XferTime(Rec.FileSize),StrInt(CurrentUser.LastCps)));
  if ActiveArea.slowdrive then begin
    Write(Txt(1657));
    if copyfile(Rec.Path+Rec.FileName,Setup.Buffer_Dir+Rec.FileName,False,False) then
      Rec.Path:=Setup.Buffer_Dir
  end;
  Write(Txt(1658));
  Write(Txt(1662));
  clearbreak;
  Entry.Rec:=Rec;
  Entry.Base:=ActiveArea.dataname;
  Entry.Number:=N;
  Entry.Area:=CurArea;
  if DownloadFile('?',Rec.Path,Rec.FileName) then begin
    clearbreak;
    Write(Txt(1663));
    if ProcessResult(MakePath(Rec.Path,Rec.FileName),Entry) then begin
      WriteSystemLog(15,1,MakePath(Rec.Path,Rec.FileName));
      WriteURec
    end else begin
      Write(Txt(1665));
      WriteSystemLog(15,6,MakePath(Rec.Path,Rec.FileName))
    end
  end;
  if Flag and AutoLogoff then disconnect(True);
  if ActiveArea.slowdrive then killfile(Setup.Buffer_Dir+Rec.FileName);
  killfile(DszLogPath)
end;

{ Update Rec.FileName and Rec.Path during upload. }
procedure upload;
var
  Rec: FileRec;  { Working FileRec record }
  Gap, Flag: Boolean;  { Gap and flag flag for upload }
  Pad1: array[1..6] of Byte;  { Reserved storage }
  StartTime: Integer;  { Time at the start of the operation }
  Full: TTransferPath;  { Full from MakePath }
  Pad2: array[1..281] of Byte;  { Reserved storage }
  Credit: Integer;  { Credit for upload }
begin
  if not DownloadBaudAllowed then Exit;
  if timetillevent<30 then begin
    Write(Txt(1672));
    Exit
  end;
  if not (ActiveArea.upload and
    check_ACS(CurrentUser,StatusBaud,Setup.BBSNode,TimeLeft,CurrentFileConference.PostAccess)) then begin
    Write(Txt(1675));
    Exit
  end;
  Write(Txt(1659));
  InputLimit:=12;
  writestr(Txt(1678)+'*');
  if LastInput='' then Exit;
  if not CheckBadFiles(Rec.FileName) then begin
    Write(Txt(3363));
    Exit
  end;
  if not validfilename(LastInput) then begin
    Write(Txt(1680));
    Exit
  end;
  if DupeScan(LastInput,ActiveArea.ScanAllAreas) then begin
    Write(Txt(1682));
    Exit
  end;
  Rec.FileName:=LastInput;
  Rec.Path:=Setup.Temp_Dir;
  if Rec.Path[Length(Rec.Path)]<>'\' then Rec.Path:=Rec.Path+'\';
  Full:=MakePath(Rec.Path,Rec.FileName);
  Rec.SentBy:=OnlineName;
  Rec.When:=now;
  Rec.WhenRated:=now;
  Rec.Points:=0;
  Rec.PtsGiven:=0;
  Rec.Downloaded:=0;
  Rec.NewFile:=True;
  Rec.FreeFile:=False;
  Rec.DescSize:=0;
  Rec.DescOffset:=0;
  Rec.ExtDescSize:=0;
  Rec.ExtDescOffset:=0;
  Rec.DescLength:=0;
  FillChar(Rec.SystemNote,45,0);
  FillChar(Rec.Unused,15,0);
  getfsize(Rec);
  GetUploadInfo(Rec);
  Write(Txt(3310));
  Flag:=GetYN(False);
  StartTime:=timer;
  if TempSysop then begin
    CurrentUser.Level:=RegularLevel;
    CurrentUser.Udlevel:=RegularXferLevel;
    TempSysop:=False;
    WriteURec;
    BottomLine
  end;
  killfile(DszLogPath);
  if UploadFile('?',Setup.Temp_Dir,Rec.FileName) then begin
    AddUploads(Rec,CurArea,True,0);
    if Setup.ULpercent>0 then begin
      Credit:=Setup.ULpercent div 100*Rec.FileSize div 1024;
      if DailyDownloadLimit+Credit<65000 then begin
        DailyDownloadLimit:=DailyDownloadLimit+Credit;
        Write(Txt2(1712,StrInt(Credit),strlong(DailyDownloadLimit)))
      end
    end
  end;
  if Flag and AutoLogoff then disconnect(True)
  else ShowTransferStatistics
end;

{ Add file and update UserBreak. }
function addfile(FileName: TTransferPath; LocalTransfer: Boolean): Byte;
var
  Rec: FileRec;  { Working FileRec record }
  PadE: array[1..82] of Byte;  { Reserved storage }
  Cmd: Char;  { Command for addfile }
  PadD: array[1..190] of Byte;  { Reserved storage }
begin
  addfile:=0;
  SplitArchivePath(FileName,Rec.Path,Rec.FileName);
  if not DirAllowed(Rec.Path) then begin
    addfile:=3;
    Exit
  end;
  getfsize(Rec);
  Write(Txt5(1690,Rec.FileName,Rec.Path,strlong(Rec.FileSize),'',''));
  if LocalTransfer then begin
    repeat
      UserBreak:=False;
      LastInput:='N';
      writestr(Txt(1692)+'*');
      Cmd:=UpCase(LastInput[1]);
      case Cmd of
        '?': Write(Txt(1694));
        'T': printfile(Rec.Path+Rec.FileName);
        'D': if LocalCall then execcomcom
             else Write(Txt(603));
        'V': swapexecute(Setup.GifView,Rec.Path+Rec.FileName,0);
        'N': begin
               addfile:=2;
               Exit
             end;
        'A': begin
               Write(Txt(1696));
               if GetYN(False) then begin
                 addfile:=5;
                 Exit
               end
             end;
        'Q': begin
               addfile:=3;
               Exit
             end;
        'K': begin
               killfile(Rec.Path+Rec.FileName);
               addfile:=4;
               Exit
             end;
        'Z': ListArchive(Rec.Path+Rec.FileName)
      end
    until hungupon or (Cmd in ['A','Y']);
    getfsize(Rec);
    GetUploadInfo(Rec);
    if LocalTransfer then writestr(Txt1(1703,OnlineName)+'*')
    else LastInput:='';
    if LastInput='' then LastInput:=OnlineName;
    Rec.SentBy:=LastInput
  end else begin
    Rec.SentBy:=OnlineName;
    Rec.When:=filetime(Rec.Path+Rec.FileName);
    Rec.FileSize:=sizeoffile(Rec.Path+Rec.FileName);
    Rec.DlPw:='';
    Rec.SystemNote:='';
    Rec.DescLength:=0;
    Rec.DescOffset:=0;
    Rec.DescSize:=0;
    Rec.ExtDescOffset:=0;
    Rec.ExtDescSize:=0;
    Rec.Downloaded:=0;
    Rec.ProgName:='';
    Rec.OfWhat1:=0;
    Rec.OfWhat2:=0;
    Rec.Private:='';
    Rec.SentBy:=OnlineName;
    if not GetDiz(Rec,1) then
  end;
  if Setup.UseFPS then begin
    if Setup.PointVal>0 then begin
      if LocalTransfer then
        writestr(Txt1(1700,strlong(Rec.FileSize div 1024 div Setup.PointVal))+'*')
      else LastInput:='';
      if LastInput='' then
        LastInput:=strlong(Rec.FileSize div 1024 div Setup.PointVal)
    end else writestr(Txt1(1700,'---'));
    Rec.Points:=valu(LastInput);
    if Rec.Points<0 then Rec.Points:=0
  end else Rec.Points:=0;
  Rec.PtsGiven:=0;
  Rec.When:=now;
  Rec.WhenRated:=Rec.When;
  Rec.Downloaded:=0;
  if LocalTransfer then begin
    Write(Txt(1705));
    Rec.FreeFile:=GetYN(False)
  end else Rec.FreeFile:=False;
  Rec.NewFile:=False;
  if LocalTransfer then AddUploads(Rec,CurArea,False,1)
  else AddUploads(Rec,CurArea,False,2);
  addfile:=1
end;

{ Update DTTT.ZoomLine and FileName during sysopadd. }
procedure sysopadd;
var
  FileName: TTransferPath;  { File name from Display_Directory }
  Code: Integer;  { Code from addfile }
begin
  if not LocalCall then
    Write(Txt(603))
  else begin
    if TitleHeight>40 then DTTT.ZoomLine:=TitleHeight-1;
    FileName:=Display_Directory(ActiveArea.XmodemDir+'*.*',Code);
    if FileName='' then Exit;
    if exist(FileName) then begin
      Write(Txt1(1716,FileName));
      if GetYN(True) then Code:=addfile(FileName,True)
    end
  end
end;

{ Add residentfile and update Flag. }
procedure addresidentfile;
var
  Path: TTransferPath;  { Path for addresidentfile }
  Directory: ArchiveName;  { Directory for addresidentfile }
  Name: DosName;  { Name for addresidentfile }
  J: Integer;
  Unused: String[126];
  SR: SearchRec;  { Working SearchRec record }
  SkipOwned, Ask, Flag: Boolean;  { Skip owned, ask and flag flag for addresidentfile }
begin
  if not issysop(6) then begin
    Write(Txt(1719));
    Exit
  end;
  Write(Txt(1686));
  Write(Txt(1724));
  Flag:=False;
  SkipOwned:=GetYN(True);
  if SkipOwned then begin
    Write(Txt(1727));
    Ask:=GetYN(False)
  end else Ask:=False;
  writestr(Txt1(1730,ActiveArea.XmodemDir)+'*');
  if LastInput='' then Path:=ActiveArea.XmodemDir
  else Path:=LastInput;
  if Path[Length(Path)]='\' then Path:=Path+'*.*';
  Write(Txt1(1733,Path));
  SplitArchivePath(Path,Directory,Name);
  FindFirst(Path,$3F,SR);
  if DosError<>0 then begin
    Write(Txt(1736));
    Exit
  end;
  while DosError=0 do begin
    if hungupon then Exit;
    if SR.Attr and $10=0 then
      if not (SkipOwned and DupeScan(SR.Name,False)) then
        if not (Ask and (not Ask or DupeScan(SR.Name,Ask))) then begin
          case addfile(MakePath(Directory,SR.Name),not Flag) of
            3: Exit;
            5: begin
              Flag:=True;
              J:=addfile(MakePath(Directory,SR.Name),not Flag)
            end
          end
        end;
    FindNext(SR)
  end
end;

{ Extract download and update Name. }
procedure ExtractDownload;
var
  N: Integer;  { Record position for Uploads }
  Rec, Rec2: FileRec;  { Working FileRec record }
  Done: Boolean;  { Signals completion of the loop }
  Name, Extracted, ZipName: TTransferPath;  { Name, extracted and zip name for ExtractDownload }
  F: File;  { File opened using Extracted }
  Dir, FName, Ext: String[13];  { Directory, f name and extension for ExtractDownload }
  Uploads: file of FileRec absolute UploadData;  { File of FileRec absolute UploadData records }
begin
  N:=getfilenum(1632);
  if N=0 then Exit;
  Reset(Uploads);
  Seek(Uploads,N-1);
  Read(Uploads,Rec);
  close(UploadData);
  if not CanDownload(Rec) then Exit;
  Write(Txt1(1900,Rec.FileName));
  Done:=False;
  repeat
    writestr(Txt1(1902,Rec.FileName)+'*');
    if LastInput='' then Exit;
    if LastInput='?' then ViewArchive(N)
    else Done:=True
  until Done or hungupon;
  Name:=UpString(LastInput);
  if (Pos('..',Name)>0) or (Pos('\',Name)>0) or
     (Pos(' ',Name)>0) or (Pos(':',Name)>0) or not validfilename(Name) then begin
    Write(Txt(1860));
    WriteSystemLog(0,10,Name+' from '+Rec.FileName);
    Exit
  end;
  ExtractArchive(Name,MakePath(Rec.Path,Rec.FileName),Setup.Temp_Dir);
  Extracted:=MakePath(Setup.Temp_Dir,Name);
  if not exist(Extracted) then begin
    if UpString(Name)<>'Q' then Write(Txt1(1904,Name));
    Exit
  end;
  FSplit(Name,Dir,FName,Ext);
  ZipName:=FName+'.zip';
  writestr(Txt(1906)+'*');
  if UpCase(LastInput[1])='T' then begin
    printfile(Extracted);
    writeprompt;
    if Setup.UseFPS and not InBatch(Rec) and not ActiveArea.FreeArea then begin
      Assign(F,Extracted);
      if Setup.PointVal>0 then N:=FileSize(F) div 1024 div Setup.PointVal
      else N:=0;
      Write(Txt1(1908,StrInt(N)));
      CurrentUser.UdPoints:=CurrentUser.UdPoints-N
    end
  end else begin
    Write(Txt(1910));
    CreateZip(Setup.Temp_Dir+ZipName,Extracted);
    if not exist(Setup.Temp_Dir+ZipName) then begin
      Write(Txt1(1912,ZipName));
      Exit
    end;
    Rec2.FileName:=ZipName;
    Rec2.Path:=Setup.Temp_Dir;
    Rec2.DlPw:='';
    Rec2.SentBy:=Rec.SentBy;
    Rec2.When:=now;
    Rec2.WhenRated:=now;
    getfsize(Rec2);
    if Setup.UseFPS then Rec2.Points:=Rec2.FileSize div 1024 div Setup.PointVal
    else Rec2.Points:=0;
    Rec2.Downloaded:=0;
    Rec2.NewFile:=False;
    Rec2.FreeFile:=False;
    Rec2.Private:='';
    AppendFileRec(Rec2);
    download(numuds);
    DeleteFileRec(numuds);
    Assign(F,MakePath(Setup.Temp_Dir,ZipName));
    Erase(F)
  end;
  Assign(F,Extracted);
  Erase(F);
  WriteSystemLog(15,9,Name+' from '+Rec.FileName)
end;

{ Add multiplefiles and update Flag. }
procedure addmultiplefiles(AllAreas: Boolean);
var
  I, J: Integer;
  Cmd: Char;  { Command for addmultiplefiles }
  Pad: array[1..397] of Byte;  { Reserved storage }
  Last, First: Byte;  { Last and first for addmultiplefiles }
  SR: SearchRec;  { Working SearchRec record }
  Flag: Boolean;  { Flag flag for addmultiplefiles }
begin
  Write(Txt(2080));
  Flag:=False;
  Cmd:='A';
  if AllAreas then First:=1 else First:=CurArea;
  if AllAreas then Last:=NumAreas else Last:=CurArea;
  for I:=First to Last do begin
    setarea(I);
    Write(Txt2(2086,StrInt(I),AreaTitle));
    FindFirst(ActiveArea.XmodemDir+'*.*',$3F,SR);
    if DosError<>0 then Write(Txt(2089))
    else while DosError=0 do begin
      if not DupeScan(SR.Name,False) and (SR.Attr and $10=0) then begin
        displayfile(SR);
        case Cmd of
          'D': killfile(ActiveArea.XmodemDir+SR.Name);
          'A','C': begin
            case addfile(ActiveArea.XmodemDir+SR.Name,not Flag) of
              3: Exit;
              5: begin
                Flag:=True;
                J:=addfile(ActiveArea.XmodemDir+SR.Name,not Flag)
              end
            end
          end
        end
      end;
      FindNext(SR)
    end
  end
end;

{ Update All and First during DescScan. }
procedure DescScan;
var
  I, J: Integer;
  Rec: FileRec;  { Data read from Uploads }
  Unused: String[127];
  All: Boolean;  { All from GetYN }
  Gap: Boolean;  { Gap flag for DescScan }
  First, Last: Byte;  { First and last for DescScan }
  Uploads: file of FileRec absolute UploadData;  { File of FileRec absolute UploadData records }
begin
  Write(Txt(3475));
  Write(Txt(3476));
  All:=GetYN(True);
  Write(Txt(3477));
  if not GetYN(True) then Exit;
  if All then First:=1 else First:=CurArea;
  if All then Last:=NumAreas else Last:=CurArea;
  for I:=First to Last do begin
    setarea(I);
    Write(Txt2(3478,StrInt(I),AreaTitle));
    for J:=1 to numuds do begin
      Reset(Uploads);
      Seek(Uploads,J-1);
      Read(Uploads,Rec);
      close(UploadData);
      Write(Txt2(3479,Rec.Path,Rec.FileName));
      if GetDiz(Rec,1) then begin
        Reset(Uploads);
        Seek(Uploads,J-1);
        Write(Uploads,Rec);
        close(UploadData)
      end
    end
  end
end;

{ Update FileName during DownloadPath. }
procedure DownloadPath;
var
  Hold: String;  { Hold for DownloadPath }
  Pad: array[1..14] of Byte;  { Reserved storage }
  FileName: String[79];  { File name for DownloadPath }
  Dir, Name, Ext: String[129];  { Directory, name and extension for DownloadPath }
begin
  Write(Txt(2090));
  writestr(Txt(2093)+'*');
  FileName:=LastInput;
  FSplit(LastInput,Dir,Name,Ext);
  if not DirAllowed(Dir) then Exit;
  if not exist(FileName) then begin
    Write(Txt1(2095,FileName))
  end else if DownloadFile('?','',FileName) then begin
    Write(Txt(2097));
    WriteSystemLog(16,15,FileName)
  end else begin
    Write(Txt(2099));
    WriteSystemLog(16,16,FileName)
  end
end;

{ Call ApplyUserNotices and ShowStatFile from yourudstatus. }
procedure yourudstatus;
begin
  ApplyUserNotices(CurrentUser);
  Write(Txt(2100));
  if exist(Setup.Display_Dir+'xferstat') then
    ShowStatFile('xferstat')
  else begin
    ShowTransferStatistics;
    ShowTransferPolicy
  end
end;

{ Update Msg.LeftTo and Msg.Title during requestfile. }
procedure requestfile(Recipient: TTransferPath);
var
  N: Integer;  { Record position for Uploads }
  Rec: FileRec;  { Data read from Uploads }
  Msg: EmailText;  { Message for requestfile }
  Uploads: file of FileRec absolute UploadData;  { File of FileRec absolute UploadData records }
begin
  if not Setup.AllowRequest then Exit;
  N:=getfilenum(1633);
  if N=0 then Exit;
  FileInfo(N);
  Write(Txt(2103));
  if not GetYN(True) then Exit;
  Reset(Uploads);
  Seek(Uploads,N-1);
  Read(Uploads,Rec);
  close(UploadData);
  if exist(Rec.Path+Rec.FileName) then begin
    Write(Txt(2105));
    Exit
  end;
  Msg.LeftTo:=Recipient;
  Msg.Title:='File Request';
  Msg.Anon:=False;
  Msg.NumLines:=5;
  FillChar(Msg.Text,SizeOf(Msg.Text),0);
  Msg.Text[1]:='File request from '+CurrentUser.Handle;
  Msg.Text[2]:='';
  Msg.Text[3]:='User requests that '+Rec.FileName+' be placed online.';
  Msg.Text[4]:=Rec.FileName+' is in '+FileConfName+':'+StrInt(CurArea)+':'+StrInt(N)+'.';
  Msg.Text[5]:=Rec.FileName+' was uploaded on '+datestr(Rec.When)+' and resides in the '+Rec.Path+' directory.';
  SystemMail(Recipient,Msg);
  Write(Txt(2107))
end;

{ Show transfer stats using strlong. }
procedure ShowXferStats;
var Status: SystemCallsRec;  { Working SystemCallsRec record }
begin
  if not ReadStatus(Status,0) then Exit;
  Write(Txt5(2112,
    strlong(GetTotalCalls),
    strlong(Status.TotalUps),
    strlong(Status.TotalUpK),
    strlong(Status.TotalDns),
    strlong(Status.TotalDnK)))
end;

{ Update CurrentUser.CurList and QuietXfer during udsection. }
procedure udsection;
begin
  if Setup.SystemType<3 then CurrentUser.CurList:=1;
  if CurrentUser.FileList[CurrentUser.CurList]=0 then ListConfig;
  if Setup.SystemType<>1 then begin
    UpdateTopTen(3);
    UpdateTopTen(4);
    UpdateTopTen(5);
    UpdateTopTen(6);
    if QuietXfer and not SysopScan then begin
      Write(Txt(2115));
      QuietXfer:=not GetYN(False)
    end;
    if not QuietXfer and Setup.UseTopTen and
       (not CurrentUser.SkipTopTen or not Setup.UserTopTenDisable) then begin
      ansicls;
      ShowTopTen(3);
      ShowTopTen(5);
      if CurrentUser.DisplayLen<40 then begin
        writeprompt;
        ansicls
      end else Writeln;
      ShowTopTen(4);
      ShowTopTen(6);
      writeprompt;
      yourudstatus;
      QuietXfer:=True
    end
  end;
  if Setup.SystemType<>1 then begin
    if (CurrentUser.LastCps<25) or (CurrentUser.LastCps>5000) then begin
      CurrentUser.LastCps:=StatusBaud div 10;
      CurrentUser.CpsTimes:=1
    end;
    if CurrentUser.CpsTimes>10 then CurrentUser.CpsTimes:=1
  end;
  setarea(1)
end;

{ Close transfer using UpdateTopTen. }
procedure CloseXfer;
begin
  close(FileAreaData);
  if IOResult<>0 then begin
    Writeln('Somewhere areafile is getting left open!!!');
    Delay(4000)
  end;
  close(UploadData);
  if IOResult<>0 then begin
    Writeln('Somewhere udfile is getting left open!!!');
    Delay(4000)
  end;
  if SysopScan then Inc(ScanCount);
  UpdateTopTen(3);
  UpdateTopTen(4);
  UpdateTopTen(5);
  UpdateTopTen(6);
  setnodestatus(4)
end;

{ Provide a placeholder entry point for FILEXFER. }
procedure filexferdummy;
var Unused: Integer;
begin
  Unused:=0
end;

begin
end.
