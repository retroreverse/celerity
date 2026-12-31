{ File record maintenance. }
{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit FILEUTIL;

interface

uses Dos, Records;

procedure AppendFileRec(Rec: FileRec);
procedure DeleteFileRec(Area: Integer);
procedure getfsize(var Rec: FileRec);
procedure MoveRange;
procedure DeleteRange;
procedure RangeCommand;
procedure ReassignPoints(AllAreas: Boolean);
procedure CleanOffline(AllAreas: Boolean);
procedure BackupOffline(AllAreas: Boolean);
procedure VerifyFiles(AllAreas: Boolean);
procedure DeleteOldFiles(AllAreas: Boolean);
procedure AreaDosCommand(AllAreas: Boolean);
procedure TouchFiles(AllAreas: Boolean);
procedure FindRepeats(AllAreas: Boolean);
procedure Recompress(AllAreas: Boolean);
procedure ConvertISO;
procedure ExportDescs;
procedure sortarea(AllAreas: Boolean);
procedure killarea;
procedure movefile;
procedure removefile;
procedure reorderareas;
procedure CheckIntegrity(Index: Integer);
procedure fileutildummy;

implementation

uses ARCLIST, CALLOG, EDITTYP, FILEAREA, GENSUBS, LANGTEXT, MAINCORE, MSGBASE,
     SUBS1, TASKER, USERRET, VARS, WINTTT5, XFERUTIL;

type
  TFileEntries = file of FileRec;
  TAreaEntries = file of AreaRec;

{ Append file record. }
procedure AppendFileRec(Rec: FileRec);
begin
  Reset(TFileEntries(UploadData));
  Seek(TFileEntries(UploadData),FileSize(TFileEntries(UploadData)));
  Write(TFileEntries(UploadData),Rec);
  close(UploadData)
end;

{ Delete file record using Truncate. }
procedure DeleteFileRec(Area: Integer);
var
  I: Integer;
  Entry: FileRec;  { Working FileRec record }
begin
  Reset(TFileEntries(UploadData));
  for I:=Area to FileSize(TFileEntries(UploadData)) do begin
    Seek(TFileEntries(UploadData),I);
    Read(TFileEntries(UploadData),Entry);
    Seek(TFileEntries(UploadData),I-1);
    Write(TFileEntries(UploadData),Entry)
  end;
  Seek(TFileEntries(UploadData),FileSize(TFileEntries(UploadData))-1);
  Truncate(TFileEntries(UploadData));
  close(UploadData)
end;

{ Look up the file size. }
procedure getfsize(var Rec: FileRec);
var F: File;  { File opened using MakePath }
begin
  Rec.FileSize:=-1;
  Assign(F,MakePath(Rec.Path,Rec.FileName));
  Reset(F,1);
  if IOResult<>0 then close(F)
  else begin
    Rec.FileSize:=FileSize(F);
    close(F)
  end
end;

{ Move range and update First. }
procedure MoveRange;
var
  First, Last, I, DestArea, OriginalArea: Integer;  { First, last, i, dest area and original area for MoveRange }
  SpareOriginal: Byte;  { Spare original for MoveRange }
  OriginalPath: String[128];  { Original path for MoveRange }
  SpareSource: Byte;  { Spare source for MoveRange }
  SourceName: String[128];  { Source name from MakePath }
  SparePath: Byte;  { Spare path for MoveRange }
  DestName: String[128];  { Dest name from MakePath }
  F: File;  { File opened using SourceName }
  SpareEntry: Byte;  { Spare entry for MoveRange }
  Entry: FileRec;  { Working FileRec record }
  Error: Word;  { Error from ResetFile }
  Copied, SpareFlag: Boolean;  { Copied and spare flag flag for MoveRange }
  SourceDescription: EditorPath;  { Source description for MoveRange }
begin
  setarea(CurArea);
  Write(Txt(1922));
  Write(Txt(1924));
  First:=GetRangeNum(1926);
  if First<1 then Exit;
  Last:=GetRangeNum(1928);
  if (First=0) or (Last=0) then Exit;
  if Last<First then Exit;
  OriginalArea:=CurArea;
  SourceDescription:=ActiveArea.dataname+'.des';
  DestArea:=5001;
  repeat
    writestr(Txt(1930)+'*');
    if LastInput='?' then listareas else DestArea:=valu(LastInput)
  until (DestArea<5001) or hungupon;
  if DestArea=0 then Exit;
  if (NumAreas<DestArea) or (DestArea<1) then Exit;
  setarea(OriginalArea);
  for I:=First to Last do begin
    repeat
      close(UploadData);
      Error:=ResetFile(UploadData,SizeOf(FileRec),18)
    until (Error=0) or hungupon;
    if hungupon then Exit;
    Seek(TFileEntries(UploadData),I-1);
    Read(TFileEntries(UploadData),Entry);
    close(UploadData);
    setarea(DestArea);
    SourceName:=MakePath(Entry.Path,Entry.FileName);
    DestName:=MakePath(ActiveArea.XmodemDir,Entry.FileName);
    OriginalPath:=Entry.Path;
    Entry.Path:=ActiveArea.XmodemDir;
    if exist(SourceName) then begin
      if (UpCase(SourceName[1])=UpCase(DestName[1])) and Setup.AllowFat then begin
        Write(Txt2(1846,SourceName,DestName));
        Assign(F,SourceName);
        Rename(F,DestName)
      end else begin
        Write(Txt2(1848,SourceName,DestName));
        Copied:=copyfile(SourceName,DestName,True,True);
        if Copied then killfile(SourceName)
        else begin
          Entry.Path:=OriginalPath;
          Write(Txt(1850))
        end
      end
    end else Write(Txt1(1932,SourceName));
    if Entry.DescSize>0 then
      CopyMsgData(Entry.DescSize,Entry.DescOffset,SourceDescription,ActiveArea.dataname+'.des');
    if Entry.ExtDescSize>0 then
      CopyMsgData(Entry.ExtDescSize,Entry.ExtDescOffset,SourceDescription,ActiveArea.dataname+'.des');
    Entry.DateMoved:=now;
    AppendFileRec(Entry);
    setarea(OriginalArea);
    WriteSystemLog(16,11,Entry.FileName)
  end;
  Write(Txt(1934));
  Reset(TFileEntries(UploadData));
  for I:=Last to FileSize(TFileEntries(UploadData)) do begin
    Seek(TFileEntries(UploadData),I);
    Read(TFileEntries(UploadData),Entry);
    Seek(TFileEntries(UploadData),I-Last+First-1);
    Write(TFileEntries(UploadData),Entry)
  end;
  Seek(TFileEntries(UploadData),FileSize(TFileEntries(UploadData))-(Last-First)-1);
  Truncate(TFileEntries(UploadData));
  close(UploadData)
end;

{ Delete range and update First. }
procedure DeleteRange;
var
  First, Last, I: Word;  { First, last and i for DeleteRange }
  Entry: FileRec;  { Working FileRec record }
  Error: Word;  { Error from ResetFile }
begin
  Write(Txt(1940));
  Write(Txt(1942));
  First:=GetRangeNum(1944);
  if First<1 then Exit;
  Last:=GetRangeNum(1946);
  if (First=0) or (Last=0) then Exit;
  if Last<First then Exit;
  repeat
    close(UploadData);
    Error:=ResetFile(UploadData,SizeOf(FileRec),18)
  until (Error=0) or hungupon;
  if hungupon then Exit;
  Write(Txt(1949));
  for I:=First to Last do begin
    Seek(TFileEntries(UploadData),I-1);
    Read(TFileEntries(UploadData),Entry);
    Write(Txt1(1948,Entry.FileName))
  end;
  close(UploadData);
  Write(Txt(1950));
  if not GetYN(True) then Exit;
  Reset(TFileEntries(UploadData));
  for I:=Last downto First do begin
    Seek(TFileEntries(UploadData),I-1);
    Read(TFileEntries(UploadData),Entry);
    killfile(MakePath(Entry.Path,Entry.FileName))
  end;
  for I:=Last+1 to FileSize(TFileEntries(UploadData)) do begin
    Seek(TFileEntries(UploadData),I-1);
    Read(TFileEntries(UploadData),Entry);
    Seek(TFileEntries(UploadData),First-1);
    Write(TFileEntries(UploadData),Entry);
    Inc(First)
  end;
  Seek(TFileEntries(UploadData),First-1);
  Truncate(TFileEntries(UploadData));
  close(UploadData)
end;

{ Handle RangeCommand using issysop and writestr. }
procedure RangeCommand;
begin
  if not issysop(22) then Exit;
  writestr(Txt(1952)+'*');
  case UpCase(LastInput[1]) of
    'M': MoveRange;
    'D': DeleteRange
  end
end;

{ Update KilobytesPerPoint and First during ReassignPoints. }
procedure ReassignPoints(AllAreas: Boolean);
var
  I, J: Integer;
  Spare: Byte;  { Spare for ReassignPoints }
  Entry: FileRec;  { Working FileRec record }
  SparePath: String[127];  { Spare path for ReassignPoints }
  First, Last: Byte;  { First and last for ReassignPoints }
  KilobytesPerPoint: LongInt;  { Kilobytes per point from longvalu }
begin
  Write(Txt(1954));
  writestr(Txt(1956)+'*');
  KilobytesPerPoint:=longvalu(LastInput);
  if KilobytesPerPoint<1 then Exit;
  if AllAreas then First:=1 else First:=CurArea;
  if AllAreas then Last:=NumAreas else Last:=CurArea;
  if KilobytesPerPoint=0 then Exit;
  writestr(Txt5(1958,StrInt(First),StrInt(Last),StrInt(KilobytesPerPoint),'','')+'*');
  if UpCase(LastInput[1])<>'C' then Exit;
  for I:=First to Last do begin
    Write(Txt1(1960,StrInt(I)));
    setarea(I);
    for J:=numuds downto 1 do begin
      Reset(TFileEntries(UploadData));
      Seek(TFileEntries(UploadData),J-1);
      Read(TFileEntries(UploadData),Entry);
      close(UploadData);
      if Entry.Points<>Entry.FileSize div (KilobytesPerPoint*1024) then begin
        Write(Txt5(1962,Entry.FileName,strlong(Entry.FileSize),
                StrInt(Entry.Points),strlong(Entry.FileSize div (KilobytesPerPoint*1024)),''));
        Entry.Points:=Entry.FileSize div (KilobytesPerPoint*1024);
        Reset(TFileEntries(UploadData));
        Seek(TFileEntries(UploadData),J-1);
        Write(TFileEntries(UploadData),Entry);
        close(UploadData)
      end
    end
  end;
  Write(Txt(1965))
end;

{ Update Choice and DeleteAll during CleanOffline. }
procedure CleanOffline(AllAreas: Boolean);
var
  I, J: Integer;
  Choice: Char;  { Selected option }
  Entry: FileRec;  { Working FileRec record }
  Spare: String[127];  { Spare for CleanOffline }
  DeleteAll: Boolean;  { Delete all flag for CleanOffline }
  Last, First: Byte;  { Last and first for CleanOffline }
  Unused: Byte;
begin
  Write(Txt(1970));
  writestr(Txt(1972)+'*');
  Choice:=UpCase(LastInput[1]);
  if Choice='Q' then Exit;
  if Choice<>'A' then DeleteAll:=False else DeleteAll:=True;
  if AllAreas then First:=1 else First:=CurArea;
  if AllAreas then Last:=NumAreas else Last:=CurArea;
  for I:=First to Last do begin
    setarea(I);
    Write(Txt2(1975,StrInt(I),AreaTitle));
    for J:=numuds downto 1 do begin
      Reset(TFileEntries(UploadData));
      Seek(TFileEntries(UploadData),J-1);
      Read(TFileEntries(UploadData),Entry);
      close(UploadData);
      if not exist(MakePath(Entry.Path,Entry.FileName)) then begin
        Write(Txt1(1978,Entry.FileName));
        if DeleteAll then begin
          Write(Txt(1980));
          DeleteFileRec(J)
        end else begin
          Write(Txt(1983));
          if GetYN(True) then DeleteFileRec(J);
          if UpCase(LastInput[1])='X' then Exit
        end
      end
    end
  end
end;

{ Update Choice and MoveAll during BackupOffline. }
procedure BackupOffline(AllAreas: Boolean);
var
  I, J: Integer;
  Choice: Char;  { Selected option }
  Entry: FileRec;  { Working FileRec record }
  Spare: String[127];  { Spare for BackupOffline }
  MoveAll: Boolean;  { Move all flag for BackupOffline }
  Last, First: Byte;  { Last and first for BackupOffline }
  Unused: Byte;
begin
  Reset(TFileEntries(StartupFiles[2]));
  if IOResult<>0 then Rewrite(TFileEntries(StartupFiles[2]));
  close(StartupFiles[2]);
  Write(Txt(1990));
  writestr(Txt(1993)+'*');
  Choice:=UpCase(LastInput[1]);
  if Choice='Q' then Exit;
  if Choice<>'A' then MoveAll:=False else MoveAll:=True;
  if AllAreas then First:=1 else First:=CurArea;
  if AllAreas then Last:=NumAreas else Last:=CurArea;
  for I:=First to Last do begin
    setarea(I);
    Write(Txt2(1996,StrInt(I),AreaTitle));
    for J:=numuds downto 1 do begin
      Reset(TFileEntries(UploadData));
      Seek(TFileEntries(UploadData),J-1);
      Read(TFileEntries(UploadData),Entry);
      close(UploadData);
      if not exist(MakePath(Entry.Path,Entry.FileName)) then begin
        Write(Txt1(1999,Entry.FileName));
        if MoveAll then begin
          Write(Txt(2002));
          Reset(TFileEntries(StartupFiles[2]));
          Seek(TFileEntries(StartupFiles[2]),FileSize(TFileEntries(StartupFiles[2])));
          Write(TFileEntries(StartupFiles[2]),Entry);
          close(StartupFiles[2]);
          DeleteFileRec(J)
        end else begin
          Write(Txt(2004));
          if GetYN(True) then begin
            Reset(TFileEntries(StartupFiles[2]));
            Seek(TFileEntries(StartupFiles[2]),FileSize(TFileEntries(StartupFiles[2])));
            Write(TFileEntries(StartupFiles[2]),Entry);
            close(StartupFiles[2]);
            DeleteFileRec(J)
          end;
          if UpCase(LastInput[1])='X' then Exit
        end
      end
    end
  end
end;

{ Update Choice and First during VerifyFiles. }
procedure VerifyFiles(AllAreas: Boolean);
var
  I, J: Integer;
  Error: Word;  { Error from ResetFile }
  ActualSize: LongInt;  { Actual size from FileSize }
  Choice: Char;  { Selected option }
  Entry: FileRec;  { Working FileRec record }
  F: File;  { File opened using Entry.Path }
  Spare, First, Last, Tail: Byte;  { Spare, first, last and tail for VerifyFiles }
begin
  Write(Txt(2010));
  writestr(Txt(2013)+'*');
  Choice:=UpCase(LastInput[1]);
  if Choice='Q' then Exit;
  if AllAreas then First:=1 else First:=CurArea;
  if AllAreas then Last:=NumAreas else Last:=CurArea;
  for I:=First to Last do begin
    setarea(I);
    Write(Txt2(2016,StrInt(I),AreaTitle));
    for J:=numuds downto 1 do begin
      Reset(TFileEntries(UploadData));
      Seek(TFileEntries(UploadData),J-1);
      Read(TFileEntries(UploadData),Entry);
      close(UploadData);
      Assign(F,Entry.Path+Entry.FileName);
      Error:=ResetFile(F,1,32);
      if Error=0 then ActualSize:=FileSize(F) else ActualSize:=0;
      close(F);
      if Error<>0 then begin
        Write(Txt1(2019,Entry.Path+Entry.FileName));
        if exist(MakePath(ActiveArea.XmodemDir,Entry.FileName)) then begin
          Write(Txt(2022));
          Entry.Path:=ActiveArea.XmodemDir;
          if Entry.Path[Length(Entry.Path)]<>'\' then Entry.Path:=Entry.Path+'\';
          Reset(TFileEntries(UploadData));
          Seek(TFileEntries(UploadData),J-1);
          Write(TFileEntries(UploadData),Entry);
          close(UploadData)
        end else if exist(MakePath(ActiveArea.XmodemDir,
                    Copy(Entry.FileName,1,Pos('.',Entry.FileName))+'ZIP')) then begin
          Write(Txt(2022));
          Entry.FileName:=Copy(Entry.FileName,1,Pos('.',Entry.FileName))+'ZIP';
          if Entry.Path[Length(Entry.Path)]<>'\' then Entry.Path:=Entry.Path+'\';
          Reset(TFileEntries(UploadData));
          Seek(TFileEntries(UploadData),J-1);
          Write(TFileEntries(UploadData),Entry);
          close(UploadData)
        end else Write(Txt(2025))
      end;
      if (ActualSize>0) and (ActualSize<>Entry.FileSize) then begin
        Write(Txt1(2019,Entry.Path+Entry.FileName));
        Write(Txt2(2028,strlong(Entry.FileSize),strlong(ActualSize)));
        Entry.FileSize:=ActualSize;
        Reset(TFileEntries(UploadData));
        Seek(TFileEntries(UploadData),J-1);
        Write(TFileEntries(UploadData),Entry);
        close(UploadData)
      end
    end
  end
end;

{ Delete old files and update Cutoff. }
procedure DeleteOldFiles(AllAreas: Boolean);
var
  I, J: Integer;
  Choice: Char;  { Selected option }
  Entry: FileRec;  { Working FileRec record }
  Spare: String[127];  { Spare for DeleteOldFiles }
  DeleteAll: Boolean;  { Delete all flag for DeleteOldFiles }
  First, Last: Byte;  { First and last for DeleteOldFiles }
  SpareByte: Byte;  { Spare byte for DeleteOldFiles }
  Cutoff: LongInt;  { Cutoff from GetScanDate }
begin
  Write(Txt(2030));
  Cutoff:=GetScanDate(now-$A00000);
  writestr(Txt1(2033,datestr(Cutoff))+'*');
  Choice:=UpCase(LastInput[1]);
  if Choice='Q' then Exit;
  if Choice<>'A' then DeleteAll:=False else DeleteAll:=True;
  if AllAreas then First:=1 else First:=CurArea;
  if AllAreas then Last:=NumAreas else Last:=CurArea;
  for I:=First to Last do begin
    setarea(I);
    Write(Txt2(2036,StrInt(I),AreaTitle));
    for J:=numuds downto 1 do begin
      Reset(TFileEntries(UploadData));
      Seek(TFileEntries(UploadData),J-1);
      Read(TFileEntries(UploadData),Entry);
      close(UploadData);
      if Cutoff>Entry.When then begin
        Write(Txt2(2039,Entry.FileName,datestr(Entry.When)));
        if DeleteAll then begin
          Write(Txt(2042));
          killfile(Entry.Path+Entry.FileName);
          DeleteFileRec(J)
        end else begin
          Write(Txt(2045));
          if GetYN(True) then begin
            killfile(Entry.Path+Entry.FileName);
            DeleteFileRec(J)
          end;
          if UpCase(LastInput[1])='X' then Exit
        end
      end
    end
  end
end;

{ Update Prefix and Suffix during AreaDosCommand. }
procedure AreaDosCommand(AllAreas: Boolean);
var
  I, J: Integer;
  Spare: Byte;  { Spare for AreaDosCommand }
  Entry: FileRec;  { Working FileRec record }
  SparePath: String[127];  { Spare path for AreaDosCommand }
  First, Last: Byte;  { First and last for AreaDosCommand }
  SparePrefix: Byte;  { Spare prefix for AreaDosCommand }
  Prefix: String[80];  { Prefix for AreaDosCommand }
  SpareSuffix: Byte;  { Spare suffix for AreaDosCommand }
  Suffix: String[80];  { Suffix for AreaDosCommand }
  SpareTail: Byte;  { Spare tail for AreaDosCommand }
begin
  Write(Txt(2050));
  writestr(Txt(2052)+'*');
  if LastInput='' then Exit;
  Prefix:=Copy(LastInput,1,Pos('%1',LastInput)-1);
  Suffix:=Copy(LastInput,Pos('%1',LastInput)+2,Length(LastInput)-Pos('%1',LastInput)-1);
  if AllAreas then First:=1 else First:=CurArea;
  if AllAreas then Last:=NumAreas else Last:=CurArea;
  for I:=First to Last do begin
    setarea(I);
    Write(Txt2(2055,StrInt(I),AreaTitle));
    for J:=1 to numuds do begin
      Reset(TFileEntries(UploadData));
      Seek(TFileEntries(UploadData),J-1);
      Read(TFileEntries(UploadData),Entry);
      close(UploadData);
      Write(Txt5(2058,Prefix,Entry.Path+Entry.FileName,Suffix,'',''));
      swapexecute(GetEnv('COMSPEC'),' /c '+Prefix+Entry.Path+Entry.FileName+Suffix,0)
    end
  end
end;

{ Update AllAreas and First during TouchFiles. }
procedure TouchFiles(AllAreas: Boolean);
var
  I, J: Integer;
  Entry: FileRec;  { Working FileRec record }
  F: File;  { File opened using Entry.Path }
  First, Last: Byte;  { First and last for TouchFiles }
begin
  Write(Txt(2060));
  Write(Txt(2063));
  AllAreas:=GetYN(True);
  Write(Txt(2067));
  if not GetYN(True) then Exit;
  if AllAreas then First:=1 else First:=CurArea;
  if AllAreas then Last:=NumAreas else Last:=CurArea;
  for I:=First to Last do begin
    setarea(I);
    Write(Txt2(2066,StrInt(I),AreaTitle));
    for J:=1 to numuds do begin
      Reset(TFileEntries(UploadData));
      Seek(TFileEntries(UploadData),J-1);
      Read(TFileEntries(UploadData),Entry);
      close(UploadData);
      Assign(F,Entry.Path+Entry.FileName);
      Write(Txt5(2069,Entry.Path,Entry.FileName,timestr(Entry.When),
              datestr(Entry.When),''));
      Reset(F);
      SetFTime(F,Entry.When);
      close(F)
    end
  end
end;

{ Find repeats and update First. }
procedure FindRepeats(AllAreas: Boolean);
var
  I, J: Integer;
  Entry, NextEntry, SavedEntry: FileRec;  { Working FileRec record }
  Spare: String[127];  { Spare for FindRepeats }
  First, Last: Byte;  { First and last for FindRepeats }
begin
  Write(Txt(2073));
  Write(Txt(2075));
  if AllAreas then First:=1 else First:=CurArea;
  if AllAreas then Last:=NumAreas else Last:=CurArea;
  for I:=First to Last do begin
    setarea(I);
    Write(Txt2(2077,StrInt(I),AreaTitle));
    for J:=numuds-1 downto 1 do begin
      if xpressed then Exit;
      Reset(TFileEntries(UploadData));
      Seek(TFileEntries(UploadData),J-1);
      Read(TFileEntries(UploadData),Entry);
      Read(TFileEntries(UploadData),NextEntry);
      close(UploadData);
      if UpString(trim(Entry.FileName))=UpString(trim(NextEntry.FileName)) then begin
        Write(Txt1(2079,Entry.FileName));
        if Entry.When>NextEntry.When then begin
          SavedEntry:=NextEntry;
          NextEntry:=Entry;
          Entry:=SavedEntry
        end;
        if Entry.Downloaded<>NextEntry.Downloaded then
          Entry.Downloaded:=Entry.Downloaded+NextEntry.Downloaded;
        Reset(TFileEntries(UploadData));
        Seek(TFileEntries(UploadData),J-1);
        Write(TFileEntries(UploadData),Entry);
        close(UploadData);
        DeleteFileRec(J+1)
      end
    end
  end
end;

{ Update First and Last during Recompress. }
procedure Recompress(AllAreas: Boolean);
var
  I, J: Integer;
  Entry: FileRec;  { Working FileRec record }
  First, Last: Byte;  { First and last for Recompress }
  Directory, Name, Extension, SourceExtension: String;  { Directory, name, extension and source extension for Recompress }
  BytesSaved: LongInt;  { Bytes saved for Recompress }
begin
  Write(Txt(2046));
  Write(Txt(2047));
  if AllAreas then First:=1 else First:=CurArea;
  if AllAreas then Last:=NumAreas else Last:=CurArea;
  writestr(Txt(2048)+'*');
  SourceExtension:=UpString(LastInput);
  if (Length(SourceExtension)>3) or (SourceExtension='') or (Pos('.',SourceExtension)>0) then Exit;
  SourceExtension:='.'+SourceExtension;
  BytesSaved:=0;
  for I:=First to Last do begin
    setarea(I);
    Write(Txt2(2077,StrInt(I),AreaTitle));
    for J:=numuds downto 1 do begin
      if xpressed then Exit;
      Reset(TFileEntries(UploadData));
      Seek(TFileEntries(UploadData),J-1);
      Read(TFileEntries(UploadData),Entry);
      close(UploadData);
      FSplit(Entry.Path+Entry.FileName,Directory,Name,Extension);
      if UpString(Extension)=SourceExtension then
        if exist(Entry.Path+Entry.FileName) then begin
          Write(Txt2(2049,SourceExtension,Entry.FileName));
          if exist(Directory+Name+'.ZIP') then
            Write(Txt1(2051,Directory+Name))
          else begin
            getfsize(Entry);
            BytesSaved:=BytesSaved+Entry.FileSize;
            if UpString(Extension)='.ARJ' then begin
              Write(Txt(2053));
              SaveScreen(1);
              swapexecute(Setup.Arj_Path,' x -y '+Directory+Name+Extension+' '+Setup.Archive_Dir,0);
              swapexecute(Setup.PKZip_Path,' '+Directory+Name+' '+Setup.Archive_Dir+'*.* -r -p -ex',0);
              killdir(Setup.Archive_Dir);
              RestoreScreen(1);
              DisposeScreen(1)
            end else if (UpString(Extension)='.LHA') or (UpString(Extension)='.LZH') then begin
              Write(Txt(2054));
              SaveScreen(1);
              swapexecute(Setup.Lha_Path,' x '+Directory+Name+Extension+' '+Setup.Archive_Dir,0);
              killfile(Setup.Archive_Dir+'!');
              swapexecute(Setup.PKZip_Path,' '+Directory+Name+' '+Setup.Archive_Dir+'*.* -r -p -ex',0);
              killdir(Setup.Archive_Dir);
              RestoreScreen(1);
              DisposeScreen(1)
            end else CreateZip(Directory+Name,Directory+Name+Extension);
            killfile(Directory+Name+Extension);
            Entry.FileName:=Name+'.ZIP';
            getfsize(Entry);
            BytesSaved:=BytesSaved-Entry.FileSize;
            Reset(TFileEntries(UploadData));
            Seek(TFileEntries(UploadData),J-1);
            Write(TFileEntries(UploadData),Entry);
            close(UploadData)
          end
        end
    end
  end;
  Write(Txt2(2056,strlong(BytesSaved),SourceExtension))
end;

{ Convert iso and update First. }
procedure ConvertISO;
var
  I, J: Integer;
  Entry: FileRec;  { Working FileRec record }
  First, Last: Byte;  { First and last for ConvertISO }
  Directory, Name, Extension: String;  { Directory, name and extension for ConvertISO }
  Spare: String[255];  { Spare for ConvertISO }
  Count: Word;  { Count for ConvertISO }
  NewName: String;  { New name from ISOName }
  F: File;  { File opened using Entry.Path }
begin
  Write(Txt(3480));
  Write(Txt(3481));
  if not GetYN(True) then Exit;
  First:=CurArea;
  Last:=CurArea;
  Count:=0;
  for I:=First to Last do begin
    setarea(I);
    Write(Txt2(2077,StrInt(I),AreaTitle));
    for J:=numuds downto 1 do begin
      if xpressed then Exit;
      Reset(TFileEntries(UploadData));
      Seek(TFileEntries(UploadData),J-1);
      Read(TFileEntries(UploadData),Entry);
      close(UploadData);
      FSplit(Entry.Path+Entry.FileName,Directory,Name,Extension);
      NewName:=ISOName(Name)+'.';
      if Length(Extension)>1 then
        NewName:=NewName+ISOName(Copy(Extension,2,Length(Extension)-1));
      if NewName<>Entry.FileName then begin
        Write(Txt2(3482,Entry.FileName,NewName));
        if not exist(Entry.Path+Entry.FileName) then
          Write(Txt2(3483,Entry.Path,Entry.FileName))
        else if exist(Entry.Path+NewName) then
          Write(Txt2(3485,Entry.Path,NewName))
        else begin
          Write(Txt2(3484,Entry.FileName,NewName));
          Assign(F,Entry.Path+Entry.FileName);
          Rename(F,Entry.Path+NewName);
          Entry.FileName:=NewName;
          Reset(TFileEntries(UploadData));
          Seek(TFileEntries(UploadData),J-1);
          Write(TFileEntries(UploadData),Entry);
          close(UploadData);
          Inc(Count)
        end
      end
    end
  end;
  Write(Txt1(3486,strlong(Count)))
end;

{ Export descs using files.bbs and descript.ion. }
procedure ExportDescs;
var
  I, J: Integer;
  Entry: FileRec;  { Working FileRec record }
  First, Last: Byte;  { First and last for ExportDescs }
  Spare: array[1..1024] of Byte;  { Spare table for ExportDescs }
  Count: Word;  { Count for ExportDescs }
  SpareTail: array[1..384] of Byte;  { Spare tail table for ExportDescs }
  Mode: Byte;  { Mode for ExportDescs }
  ListName: String;  { List name for ExportDescs }
  AllAreas: Boolean;  { All areas flag for ExportDescs }
  Unused: Byte;

  { Export description and update Line. }
  procedure ExportDescription(Item: FileRec);
  var
    F: Text;  { File opened using ListName }
    Line: String;  { Line from GetDescLine }
  begin
    Line:=GetDescLine(Item.DescSize,Item.DescOffset,ActiveArea.dataname+'.des',1);
    Line:=Item.FileName+' '+Line;
    Assign(F,ListName);
    Append(F);
    if IOResult<>0 then Rewrite(F);
    WriteLn(F,Line);
    TextClose(F);
    close(F)
  end;

begin
  Write(Txt(3490));
  writestr(Txt(3491)+'*');
  case UpCase(LastInput[1]) of
    'F': Mode:=1;
    'D': Mode:=2;
    'I': Mode:=3;
    'A': Mode:=5;
    else Mode:=4
  end;
  if Mode=0 then Exit;
  if Mode in [1..2] then begin
    case Mode of
      1: ListName:=Setup.NUU_Dir+'files.bbs';
      2: ListName:=Setup.NUU_Dir+'descript.ion'
    end;
    if Mode=1 then writestr(Txt1(3492,ListName)+'*')
    else writestr(Txt1(3493,ListName)+'*');
    if LastInput<>'' then ListName:=LastInput
  end;
  AllAreas:=Mode=5;
  if AllAreas then First:=1 else First:=CurArea;
  if AllAreas then Last:=NumAreas else Last:=CurArea;
  Count:=0;
  for I:=First to Last do begin
    setarea(I);
    Write(Txt2(2077,StrInt(I),AreaTitle));
    for J:=numuds downto 1 do begin
      if xpressed then Exit;
      Reset(TFileEntries(UploadData));
      Seek(TFileEntries(UploadData),J-1);
      Read(TFileEntries(UploadData),Entry);
      close(UploadData);
      case Mode of
        1: ;
        2: ExportDescription(Entry);
        3: ;
        5: begin
          ListName:=Entry.Path;
          if ListName[Length(ListName)]<>'\' then ListName:=ListName+'\';
          ListName:=ListName+'descript.ion';
          ExportDescription(Entry)
        end
      end;
      Inc(Count)
    end
  end;
  Write(Txt1(3494,strlong(Count)))
end;

{ Update OriginalArea and SortBy during sortarea. }
procedure sortarea(AllAreas: Boolean);
var
  Count, I, LeftIndex, RightIndex, Gap: Integer;  { Count, i, left index, right index and gap for sortarea }
  Error: Word;  { Error from ResetFile }
  Left, Right: FileRec;  { Working FileRec record }
  SortBy: Char;  { Sort by for sortarea }
  SpareKey: Byte;  { Spare key for sortarea }
  LeftKey, RightKey: String[15];  { Left key and right key for sortarea }
  Spare: array[1..32] of Byte;  { Spare table for sortarea }
  RandomWeight: Word;  { Random weight for sortarea }
  First, Last, Area, SpareArea, OriginalArea: Byte;  { First, last, area, spare area and original area for sortarea }

  { Pad the numeric fields to width. }
  function PadNumbers(Value: String): String;
  var
    Tail: String;  { Tail for PadNumbers }
    DigitIndex, Pad: Byte;  { Digit index and pad for PadNumbers }
  begin
    DigitIndex:=Length(Value);
    repeat
      if (Value[DigitIndex] in ['0'..'9']) and
         ((DigitIndex=1) or not (Value[DigitIndex-1] in ['0'..'9'])) then begin
        Tail:=Copy(Value,DigitIndex,Length(Value)-(DigitIndex-1));
        Value:=Copy(Value,1,DigitIndex-1);
        for Pad:=Length(Value+Tail) to 15 do Value:=Value+'0';
        Value:=Value+Tail
      end;
      Dec(DigitIndex)
    until DigitIndex=0;
    PadNumbers:=Value
  end;

  { Read pair and update Left.FileName. }
  procedure ReadPair(LeftIndex, RightIndex: Integer; var Left, Right: FileRec);
  begin
    Seek(TFileEntries(UploadData),LeftIndex-1);
    Read(TFileEntries(UploadData),Left);
    Seek(TFileEntries(UploadData),RightIndex-1);
    Read(TFileEntries(UploadData),Right);
    Left.FileName:=UpString(Left.FileName);
    Right.FileName:=UpString(Right.FileName)
  end;

  { Write pair. }
  procedure WritePair(LeftIndex, RightIndex: Integer; Left, Right: FileRec);
  begin
    Seek(TFileEntries(UploadData),LeftIndex-1);
    Write(TFileEntries(UploadData),Left);
    Seek(TFileEntries(UploadData),RightIndex-1);
    Write(TFileEntries(UploadData),Right)
  end;

begin
  OriginalArea:=CurArea;
  Write(Txt(1820));
  writestr(Txt(1822)+'*');
  SortBy:=UpCase(LastInput[1]);
  if LastInput='' then SortBy:='N';
  if not (SortBy in ['C'..'E','G','N','Q'..'U','W']) then SortBy:='N';
  if SortBy='Q' then Exit;
  Write(Txt(1824));
  Write(Txt(1826));
  case SortBy of
    'N': Write(Txt(2130));
    'D': Write(Txt(2133));
    'T': Write(Txt(2136));
    'S': Write(Txt(2139));
    'G': Write(Txt(2142));
    'C': Write(Txt(2145));
    'R': Write(Txt(2148));
    'E': Write(Txt(2149));
    'U': Write(Txt(2146))
  end;
  WriteSystemLog(16,6,'');
  Randomize;
  if SortBy='R' then RandomWeight:=Random(32767);
  if AllAreas then First:=1 else First:=CurArea;
  if AllAreas then Last:=NumAreas else Last:=CurArea;
  for Area:=First to Last do begin
    setarea(Area);
    repeat
      close(UploadData);
      Error:=ResetFile(UploadData,SizeOf(FileRec),2)
    until (Byte(Error) in [0,2]) or hungupon;
    Write(Txt2(1828,StrInt(Area),AreaTitle));
    Count:=FileSize(TFileEntries(UploadData));
    Write(Txt1(1830,StrInt(Count)));
    Gap:=Count div 2;
    while Gap>0 do begin
      Write(Txt1(1832,StrInt(Gap)));
      for I:=Gap+1 to Count do begin
        LeftIndex:=I-Gap;
        while LeftIndex>0 do begin
          RightIndex:=LeftIndex+Gap;
          ReadPair(LeftIndex,RightIndex,Left,Right);
          case SortBy of
            'C': begin
              LeftKey:=ImageRes(Left.Path+Left.FileName);
              RightKey:=ImageRes(Right.Path+Right.FileName);
              LeftKey:=Copy(LeftKey,Pos('-',LeftKey)+1,Length(LeftKey)-Pos('-',LeftKey));
              RightKey:=Copy(RightKey,Pos('-',RightKey)+1,Length(RightKey)-Pos('-',RightKey))
            end;
            'G': begin
              LeftKey:=ImageRes(Left.Path+Left.FileName);
              RightKey:=ImageRes(Right.Path+Right.FileName);
              LeftKey:=strlong(longvalu(Copy(LeftKey,1,Pos('x',LeftKey)-1))*
                       longvalu(Copy(LeftKey,Pos('x',LeftKey)+1,Pos('-',LeftKey)-Pos('x',LeftKey)-1)));
              RightKey:=strlong(longvalu(Copy(RightKey,1,Pos('x',RightKey)-1))*
                        longvalu(Copy(RightKey,Pos('x',RightKey)+1,Pos('-',RightKey)-Pos('x',RightKey)-1)))
            end;
            'N': begin
              LeftKey:=UpString(Left.FileName);
              RightKey:=UpString(Right.FileName)
            end;
            'U': begin
              LeftKey:=UpString(Left.SentBy);
              RightKey:=UpString(Right.SentBy)
            end;
            'E': begin
              LeftKey:=UpString(getext(Left.FileName));
              RightKey:=UpString(getext(Right.FileName))
            end;
            'D': begin
              LeftKey:=strlong(Left.When);
              RightKey:=strlong(Right.When)
            end;
            'T': begin
              LeftKey:=StrInt(Left.Downloaded);
              RightKey:=StrInt(Right.Downloaded)
            end;
            'W': begin
              LeftKey:=StrInt(Ord(Left.FileName[2])*Left.Downloaded+Ord(Left.SentBy[3]));
              RightKey:=StrInt(Ord(Right.FileName[2])*Right.Downloaded+Ord(Right.SentBy[3]))
            end;
            'R': begin
              LeftKey:=strlong(Ord(Left.FileName[1])*RandomWeight);
              RightKey:=strlong(Ord(Right.FileName[1])*RandomWeight)
            end;
            'S': begin
              LeftKey:=strlong(Left.FileSize);
              RightKey:=strlong(Right.FileSize)
            end
          end;
          if PadNumbers(LeftKey)<=PadNumbers(RightKey) then LeftIndex:=0
          else WritePair(LeftIndex,RightIndex,Right,Left);
          LeftIndex:=LeftIndex-Gap
        end
      end;
      Gap:=Gap div 2
    end;
    close(UploadData);
    if xpressed then begin
      setarea(OriginalArea);
      Exit
    end
  end;
  setarea(OriginalArea)
end;

{ Update Error during killarea. }
procedure killarea;
var
  Area: AreaRec;  { Working AreaRec record }
  I: Integer;
  SpareWord: Word;  { Spare word for killarea }
  Error: Word;  { Error from ResetFile }
  Spare: array[1..164] of Byte;  { Spare table for killarea }
begin
  Write(Txt2(1760,StrInt(CurArea),AreaTitle));
  if not GetYN(False) then Exit;
  WriteSystemLog(16,2,'');
  WriteURec;
  Write(Txt1(1762,ActiveArea.dataname));
  if GetYN(True) then begin
    killfile(ActiveArea.dataname+'.dir');
    killfile(ActiveArea.dataname+'.des');
    killfile(ActiveArea.dataname+'.bck')
  end;
  Error:=ResetFile(FileAreaData,SizeOf(AreaRec),2);
  if Error<>0 then begin
    close(FileAreaData);
    LogError('Error %I reading area in KillArea','','')
  end else begin
    for I:=CurArea to FileSize(TAreaEntries(FileAreaData))-1 do begin
      Seek(TAreaEntries(FileAreaData),I);
      Read(TAreaEntries(FileAreaData),Area);
      Seek(TAreaEntries(FileAreaData),I-1);
      Write(TAreaEntries(FileAreaData),Area)
    end;
    Seek(TAreaEntries(FileAreaData),FileSize(TAreaEntries(FileAreaData))-1);
    Truncate(TAreaEntries(FileAreaData));
    close(FileAreaData);
    setarea(1)
  end
end;

{ Move file and update SourceDescription. }
procedure movefile;
var
  SpareSource: Byte;  { Spare source for movefile }
  SourceName: String[128];  { Source name from MakePath }
  SpareDest: Byte;  { Spare dest for movefile }
  DestName: String[128];  { Dest name from MakePath }
  SparePath: Byte;  { Spare path for movefile }
  OriginalPath: String[128];  { Original path for movefile }
  Entry: FileRec;  { Working FileRec record }
  SpareEntry: array[1..20] of Byte;  { Spare entry table for movefile }
  Drive: Char;  { Drive for movefile }
  MoveDisk, Copied: Boolean;  { Move disk and copied flag for movefile }
  OriginalArea, DestArea, Index: Integer;  { Original area, dest area and index for movefile }
  UnitSize: Real;  { Unit size for movefile }
  SourceDescription: EditorPath;  { Source description for movefile }
  F: File;  { File opened using SourceName }
begin
  SourceDescription:=ActiveArea.dataname+'.des';
  OriginalArea:=CurArea;
  Index:=getfilenum(1630);
  if Index=0 then Exit;
  LastInput:='';
  DestArea:=getareanum;
  if DestArea=0 then Exit;
  Write(Txt(1707));
  MoveDisk:=GetYN(True);
  Reset(TFileEntries(UploadData));
  Seek(TFileEntries(UploadData),Index-1);
  Read(TFileEntries(UploadData),Entry);
  close(UploadData);
  WriteSystemLog(16,5,Entry.FileName);
  SourceName:=MakePath(Entry.Path,Entry.FileName);
  OriginalPath:=Entry.Path;
  setarea(DestArea);
  if not match(Entry.Path,ActiveArea.XmodemDir) then
    if MoveDisk then begin
      Entry.Path:=ActiveArea.XmodemDir;
      DestName:=MakePath(Entry.Path,Entry.FileName);
      Drive:=UpCase(DestName[1]);
      if not (systype in [3]) then
        if DiskFree(Ord(Drive)-64)<Entry.FileSize then begin
          Write(Txt1(1844,streal(Entry.FileSize-UnitSize)));
          Exit
        end else if DiskFree(Ord(Drive)-64)=-1 then begin
          Write(Txt(1840));
          Exit
        end;
      if UpCase(SourceName[1])=UpCase(DestName[1]) then begin
        Write(Txt2(1846,SourceName,DestName));
        Assign(F,SourceName);
        Rename(F,DestName)
      end else begin
        Write(Txt2(1848,SourceName,DestName));
        Copied:=copyfile(SourceName,DestName,True,True);
        if Copied then killfile(SourceName)
        else begin
          Entry.Path:=OriginalPath;
          Write(Txt(1850));
          Exit
        end
      end
    end;
  if Entry.DescSize>0 then
    CopyMsgData(Entry.DescSize,Entry.DescOffset,SourceDescription,ActiveArea.dataname+'.des');
  if Entry.ExtDescSize>0 then
    CopyMsgData(Entry.ExtDescSize,Entry.ExtDescOffset,SourceDescription,ActiveArea.dataname+'.des');
  Entry.DateMoved:=now;
  AppendFileRec(Entry);
  setarea(OriginalArea);
  DeleteFileRec(Index)
end;

{ Remove file and update FileName. }
procedure removefile;
var
  SpareIndex, Index: Integer;  { Spare index and index for removefile }
  SparePath: Byte;  { Spare path for removefile }
  FileName: String[80];  { File name from MakePath }
  Entry: FileRec;  { Working FileRec record }
  Spare: array[1..1024] of Byte;  { Spare table for removefile }
begin
  Index:=getfilenum(1629);
  if Index=0 then Exit;
  Reset(TFileEntries(UploadData));
  Seek(TFileEntries(UploadData),Index-1);
  Read(TFileEntries(UploadData),Entry);
  close(UploadData);
  FileName:=MakePath(Entry.Path,Entry.FileName);
  Write(Txt(1750));
  FileDetails(Entry,False);
  Write(Txt(1752));
  if not GetYN(True) then Exit;
  WriteSystemLog(16,7,FileName);
  DeleteFileRec(Index);
  WriteURec;
  Write(Txt(1754));
  if GetYN(True) then begin
    NotifyUser(#9+Entry.FileName,Entry.SentBy);
    if not Entry.NewFile then begin
      NotifyUser(#2+strlong(Entry.FileSize),Entry.SentBy);
      NotifyUser(#4+StrInt(Entry.PtsGiven),Entry.SentBy)
    end
  end;
  Write(Txt(1756));
  if not GetYN(True) then Exit;
  killfile(FileName)
end;

{ Update Other and Error during reorderareas. }
procedure reorderareas;
var
  Count, I, Other: Integer;  { Count, i and other for reorderareas }
  Error: Word;  { Error from ResetFile }
  Area, OtherArea: AreaRec;  { Working AreaRec record }
begin
  WriteSystemLog(16,9,'');
  Count:=NumAreas;
  Write(Txt1(1870,StrInt(Count)));
  for I:=0 to Count-2 do begin
    repeat
      writestr(Txt1(1872,StrInt(I+1))+'*');
      if LastInput='' then begin
        setarea(1);
        Exit
      end;
      if LastInput='?' then begin
        listareas;
        Other:=-1
      end else begin
        Other:=valu(LastInput)-1;
        if (Other<0) or (Other>Count) then begin
          Write(Txt(1874));
          Other:=-1
        end
      end
    until (Other>=0) or hungupon;
    Error:=ResetFile(FileAreaData,SizeOf(AreaRec),2);
    if Error<>0 then begin
      close(FileAreaData);
      LogError('Error %I reading area in ReorderAreas','','');
      Exit
    end;
    Seek(TAreaEntries(FileAreaData),I);
    Read(TAreaEntries(FileAreaData),Area);
    Seek(TAreaEntries(FileAreaData),Other);
    Read(TAreaEntries(FileAreaData),OtherArea);
    Seek(TAreaEntries(FileAreaData),I);
    Write(TAreaEntries(FileAreaData),OtherArea);
    Seek(TAreaEntries(FileAreaData),Other);
    Write(TAreaEntries(FileAreaData),Area);
    close(FileAreaData)
  end;
  setarea(1)
end;

{ Check integrity and update Failed. }
procedure CheckIntegrity(Index: Integer);
var
  Directory, Name, Extension, ArchiveName: String;  { Directory, name, extension and archive name for CheckIntegrity }
  Failed: Boolean;  { Failed from swapexecstatus }
  Entry: FileRec;  { Working FileRec record }
  Position: Integer;  { Position from getfilenum }
begin
  Failed:=False;
  if Index=0 then Position:=getfilenum(1622) else Position:=Index;
  if Position=0 then Exit;
  Reset(TFileEntries(UploadData));
  Seek(TFileEntries(UploadData),Position-1);
  Read(TFileEntries(UploadData),Entry);
  close(UploadData);
  SaveScreen(1);
  ArchiveName:=UpString(Entry.Path+Entry.FileName);
  FSplit(ArchiveName,Directory,Name,Extension);
  Write(Txt5(4064,Directory,Name,Copy(Extension,2,Length(Extension)-1),'',''));
  if Extension='.ZIP' then
    Failed:=swapexecstatus(Setup.PKUnzip_Path,ArchiveName+' -t')<>0
  else if Extension='.ARJ' then
    Failed:=swapexecstatus(Setup.Arj_Path,'t '+ArchiveName)<>0
  else if (Extension='.LHA') or (Extension='.LZH') then
    Failed:=swapexecstatus(Setup.Lha_Path,'t '+ArchiveName+' /m1')<>0
  else begin
    Write(Txt1(1642,Entry.FileName));
    Exit
  end;
  if Failed then Write(Txt1(1641,Entry.FileName))
  else Write(Txt1(1640,Entry.FileName));
  RestoreScreen(1);
  DisposeScreen(1)
end;

{ Provide a placeholder entry point for FILEUTIL. }
procedure fileutildummy;
var I: Integer;
begin
  I:=0
end;

begin
end.
