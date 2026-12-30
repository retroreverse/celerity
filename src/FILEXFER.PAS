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

procedure download(Area: Integer);
var
  N: Integer;
  PadA: array[1..107] of Byte;
  Full: TTransferPath;
  PadB: array[1..216] of Byte;
  Flag: Boolean;
  PadC: array[1..185] of Byte;
  Rec: FileRec;
  Entry: TXferEntry;
  Uploads: file of FileRec absolute UploadData;
begin
  if (Setup.SystemType=1) or (Setup.SystemType=2) then
    if withintime(Setup.TimeRestStart,Setup.TimeRestEnd) then begin
      Write(Txt2($652,Setup.TimeRestStart,Setup.TimeRestEnd));
      Exit
    end;
  if RatioCheck then Exit;
  if Area=0 then N:=getfilenum($654)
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
              Write(Txt1($CF4,strlong(
                Trunc(CurrentUser.SpareLongs[17]+
                  ((BatchSize+Rec.FileSize) div 1024)*(UploadDownloadRatio/100))-
                CurrentUser.SpareLongs[16])));
              Exit
            end
    end;
  Full:=MakePath(Rec.Path,Rec.FileName);
  if TimeAllowed(sizeoffile(Full)) then Exit;
  Write(Txt($CEE));
  Flag:=GetYN(False);
  killfile(DszLogPath);
  Write(Txt5($677,Rec.FileName,StrInt(Rec.Points),strlong(Rec.FileSize),
    XferTime(Rec.FileSize),StrInt(CurrentUser.LastCps)));
  if ActiveArea.slowdrive then begin
    Write(Txt($679));
    if copyfile(Rec.Path+Rec.FileName,Setup.Buffer_Dir+Rec.FileName,False,False) then
      Rec.Path:=Setup.Buffer_Dir
  end;
  Write(Txt($67A));
  Write(Txt($67E));
  clearbreak;
  Entry.Rec:=Rec;
  Entry.Base:=ActiveArea.dataname;
  Entry.Number:=N;
  Entry.Area:=CurArea;
  if DownloadFile('?',Rec.Path,Rec.FileName) then begin
    clearbreak;
    Write(Txt($67F));
    if ProcessResult(MakePath(Rec.Path,Rec.FileName),Entry) then begin
      WriteSystemLog(15,1,MakePath(Rec.Path,Rec.FileName));
      WriteURec
    end else begin
      Write(Txt($681));
      WriteSystemLog(15,6,MakePath(Rec.Path,Rec.FileName))
    end
  end;
  if Flag and AutoLogoff then disconnect(True);
  if ActiveArea.slowdrive then killfile(Setup.Buffer_Dir+Rec.FileName);
  killfile(DszLogPath)
end;

procedure upload;
var
  Rec: FileRec;
  Gap, Flag: Boolean;
  Pad1: array[1..6] of Byte;
  StartTime: Integer;
  Full: TTransferPath;
  Pad2: array[1..281] of Byte;
  Credit: Integer;
begin
  if not DownloadBaudAllowed then Exit;
  if timetillevent<30 then begin
    Write(Txt($688));
    Exit
  end;
  if not (ActiveArea.upload and
    check_ACS(CurrentUser,StatusBaud,Setup.BBSNode,TimeLeft,CurrentFileConference.PostAccess)) then begin
    Write(Txt($68B));
    Exit
  end;
  Write(Txt($67B));
  InputLimit:=12;
  writestr(Txt($68E)+'*');
  if LastInput='' then Exit;
  if not CheckBadFiles(Rec.FileName) then begin
    Write(Txt($D23));
    Exit
  end;
  if not validfilename(LastInput) then begin
    Write(Txt($690));
    Exit
  end;
  if DupeScan(LastInput,ActiveArea.ScanAllAreas) then begin
    Write(Txt($692));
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
  Write(Txt($CEE));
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
        Write(Txt2($6B0,StrInt(Credit),strlong(DailyDownloadLimit)))
      end
    end
  end;
  if Flag and AutoLogoff then disconnect(True)
  else ShowTransferStatistics
end;

function addfile(FileName: TTransferPath; LocalTransfer: Boolean): Byte;
var
  Rec: FileRec;
  PadE: array[1..82] of Byte;
  Cmd: Char;
  PadD: array[1..190] of Byte;
begin
  addfile:=0;
  SplitArchivePath(FileName,Rec.Path,Rec.FileName);
  if not DirAllowed(Rec.Path) then begin
    addfile:=3;
    Exit
  end;
  getfsize(Rec);
  Write(Txt5($69A,Rec.FileName,Rec.Path,strlong(Rec.FileSize),'',''));
  if LocalTransfer then begin
    repeat
      UserBreak:=False;
      LastInput:='N';
      writestr(Txt($69C)+'*');
      Cmd:=UpCase(LastInput[1]);
      case Cmd of
        '?': Write(Txt($69E));
        'T': printfile(Rec.Path+Rec.FileName);
        'D': if LocalCall then execcomcom
             else Write(Txt($25B));
        'V': swapexecute(Setup.GifView,Rec.Path+Rec.FileName,0);
        'N': begin
               addfile:=2;
               Exit
             end;
        'A': begin
               Write(Txt($6A0));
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
    if LocalTransfer then writestr(Txt1($6A7,OnlineName)+'*')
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
        writestr(Txt1($6A4,strlong(Rec.FileSize div 1024 div Setup.PointVal))+'*')
      else LastInput:='';
      if LastInput='' then
        LastInput:=strlong(Rec.FileSize div 1024 div Setup.PointVal)
    end else writestr(Txt1($6A4,'---'));
    Rec.Points:=valu(LastInput);
    if Rec.Points<0 then Rec.Points:=0
  end else Rec.Points:=0;
  Rec.PtsGiven:=0;
  Rec.When:=now;
  Rec.WhenRated:=Rec.When;
  Rec.Downloaded:=0;
  if LocalTransfer then begin
    Write(Txt($6A9));
    Rec.FreeFile:=GetYN(False)
  end else Rec.FreeFile:=False;
  Rec.NewFile:=False;
  if LocalTransfer then AddUploads(Rec,CurArea,False,1)
  else AddUploads(Rec,CurArea,False,2);
  addfile:=1
end;

procedure sysopadd;
var
  FileName: TTransferPath;
  Code: Integer;
begin
  if not LocalCall then
    Write(Txt($25B))
  else begin
    if TitleHeight>40 then DTTT.ZoomLine:=TitleHeight-1;
    FileName:=Display_Directory(ActiveArea.XmodemDir+'*.*',Code);
    if FileName='' then Exit;
    if exist(FileName) then begin
      Write(Txt1($6B4,FileName));
      if GetYN(True) then Code:=addfile(FileName,True)
    end
  end
end;

procedure addresidentfile;
var
  Path: TTransferPath;
  Directory: ArchiveName;
  Name: DosName;
  J: Integer;
  Unused: String[126];
  SR: SearchRec;
  SkipOwned, Ask, Flag: Boolean;
begin
  if not issysop(6) then begin
    Write(Txt($6B7));
    Exit
  end;
  Write(Txt($696));
  Write(Txt($6BC));
  Flag:=False;
  SkipOwned:=GetYN(True);
  if SkipOwned then begin
    Write(Txt($6BF));
    Ask:=GetYN(False)
  end else Ask:=False;
  writestr(Txt1($6C2,ActiveArea.XmodemDir)+'*');
  if LastInput='' then Path:=ActiveArea.XmodemDir
  else Path:=LastInput;
  if Path[Length(Path)]='\' then Path:=Path+'*.*';
  Write(Txt1($6C5,Path));
  SplitArchivePath(Path,Directory,Name);
  FindFirst(Path,$3F,SR);
  if DosError<>0 then begin
    Write(Txt($6C8));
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

procedure ExtractDownload;
var
  N: Integer;
  Rec, Rec2: FileRec;
  Done: Boolean;
  Name, Extracted, ZipName: TTransferPath;
  F: File;
  Dir, FName, Ext: String[13];
  Uploads: file of FileRec absolute UploadData;
begin
  N:=getfilenum($660);
  if N=0 then Exit;
  Reset(Uploads);
  Seek(Uploads,N-1);
  Read(Uploads,Rec);
  close(UploadData);
  if not CanDownload(Rec) then Exit;
  Write(Txt1($76C,Rec.FileName));
  Done:=False;
  repeat
    writestr(Txt1($76E,Rec.FileName)+'*');
    if LastInput='' then Exit;
    if LastInput='?' then ViewArchive(N)
    else Done:=True
  until Done or hungupon;
  Name:=UpString(LastInput);
  if (Pos('..',Name)>0) or (Pos('\',Name)>0) or
     (Pos(' ',Name)>0) or (Pos(':',Name)>0) or not validfilename(Name) then begin
    Write(Txt($744));
    WriteSystemLog(0,10,Name+' from '+Rec.FileName);
    Exit
  end;
  ExtractArchive(Name,MakePath(Rec.Path,Rec.FileName),Setup.Temp_Dir);
  Extracted:=MakePath(Setup.Temp_Dir,Name);
  if not exist(Extracted) then begin
    if UpString(Name)<>'Q' then Write(Txt1($770,Name));
    Exit
  end;
  FSplit(Name,Dir,FName,Ext);
  ZipName:=FName+'.zip';
  writestr(Txt($772)+'*');
  if UpCase(LastInput[1])='T' then begin
    printfile(Extracted);
    writeprompt;
    if Setup.UseFPS and not InBatch(Rec) and not ActiveArea.FreeArea then begin
      Assign(F,Extracted);
      if Setup.PointVal>0 then N:=FileSize(F) div 1024 div Setup.PointVal
      else N:=0;
      Write(Txt1($774,StrInt(N)));
      CurrentUser.UdPoints:=CurrentUser.UdPoints-N
    end
  end else begin
    Write(Txt($776));
    CreateZip(Setup.Temp_Dir+ZipName,Extracted);
    if not exist(Setup.Temp_Dir+ZipName) then begin
      Write(Txt1($778,ZipName));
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

procedure addmultiplefiles(AllAreas: Boolean);
var
  I, J: Integer;
  Cmd: Char;
  Pad: array[1..397] of Byte;
  Last, First: Byte;
  SR: SearchRec;
  Flag: Boolean;
begin
  Write(Txt($820));
  Flag:=False;
  Cmd:='A';
  if AllAreas then First:=1 else First:=CurArea;
  if AllAreas then Last:=NumAreas else Last:=CurArea;
  for I:=First to Last do begin
    setarea(I);
    Write(Txt2($826,StrInt(I),AreaTitle));
    FindFirst(ActiveArea.XmodemDir+'*.*',$3F,SR);
    if DosError<>0 then Write(Txt($829))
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

procedure DescScan;
var
  I, J: Integer;
  Rec: FileRec;
  Unused: String[127];
  All: Boolean;
  Gap: Boolean;
  First, Last: Byte;
  Uploads: file of FileRec absolute UploadData;
begin
  Write(Txt($D93));
  Write(Txt($D94));
  All:=GetYN(True);
  Write(Txt($D95));
  if not GetYN(True) then Exit;
  if All then First:=1 else First:=CurArea;
  if All then Last:=NumAreas else Last:=CurArea;
  for I:=First to Last do begin
    setarea(I);
    Write(Txt2($D96,StrInt(I),AreaTitle));
    for J:=1 to numuds do begin
      Reset(Uploads);
      Seek(Uploads,J-1);
      Read(Uploads,Rec);
      close(UploadData);
      Write(Txt2($D97,Rec.Path,Rec.FileName));
      if GetDiz(Rec,1) then begin
        Reset(Uploads);
        Seek(Uploads,J-1);
        Write(Uploads,Rec);
        close(UploadData)
      end
    end
  end
end;

procedure DownloadPath;
var
  Hold: String;
  Pad: array[1..14] of Byte;
  FileName: String[79];
  Dir, Name, Ext: String[129];
begin
  Write(Txt($82A));
  writestr(Txt($82D)+'*');
  FileName:=LastInput;
  FSplit(LastInput,Dir,Name,Ext);
  if not DirAllowed(Dir) then Exit;
  if not exist(FileName) then begin
    Write(Txt1($82F,FileName))
  end else if DownloadFile('?','',FileName) then begin
    Write(Txt($831));
    WriteSystemLog(16,15,FileName)
  end else begin
    Write(Txt($833));
    WriteSystemLog(16,16,FileName)
  end
end;

procedure yourudstatus;
begin
  ApplyUserNotices(CurrentUser);
  Write(Txt($834));
  if exist(Setup.Display_Dir+'xferstat') then
    ShowStatFile('xferstat')
  else begin
    ShowTransferStatistics;
    ShowTransferPolicy
  end
end;

procedure requestfile(Recipient: TTransferPath);
var
  N: Integer;
  Rec: FileRec;
  Msg: EmailText;
  Uploads: file of FileRec absolute UploadData;
begin
  if not Setup.AllowRequest then Exit;
  N:=getfilenum($661);
  if N=0 then Exit;
  FileInfo(N);
  Write(Txt($837));
  if not GetYN(True) then Exit;
  Reset(Uploads);
  Seek(Uploads,N-1);
  Read(Uploads,Rec);
  close(UploadData);
  if exist(Rec.Path+Rec.FileName) then begin
    Write(Txt($839));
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
  Write(Txt($83B))
end;

procedure ShowXferStats;
var Status: SystemCallsRec;
begin
  if not ReadStatus(Status,0) then Exit;
  Write(Txt5($840,
    strlong(GetTotalCalls),
    strlong(Status.TotalUps),
    strlong(Status.TotalUpK),
    strlong(Status.TotalDns),
    strlong(Status.TotalDnK)))
end;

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
      Write(Txt($843));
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

procedure filexferdummy;
var Unused: Integer;
begin
  Unused:=0
end;

begin
end.
