{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit NEWS;
{News bulletins, using the authentic Celerity NewsRecord disk format.}

interface

uses Records;

type NewsPath = String[80];

procedure DisplayNewsEntry(Entry: NewsRecord);
procedure ScanNews(Since: LongInt; FileName: NewsPath; Pause: Boolean);
procedure ReadNews(Number: Word; FileName: NewsPath);
procedure ListNews(FileName: NewsPath);
procedure DeleteNews(FileName: NewsPath);
procedure AddNewsEntry(var Entry: NewsRecord; FileName: NewsPath);
procedure UploadNews(FileName: NewsPath);
procedure WriteNews(FileName: NewsPath);
procedure ChangeNews(FileName: NewsPath);

implementation

uses Dos, Vars, DirTTT5, MSGIO, PROTOCOL, CALLOG, SUBS1, ACS, GENSUBS, MAINCORE, LANGTEXT;

procedure DisplayNewsEntry(Entry: NewsRecord);
begin
  Write(Txt5($11A8,Entry.Author,Entry.Origin,
    datestr(Entry.When),timestr(Entry.When),Entry.Descript));
  AbortOutput:=True;
  showfile(Setup.Display_Dir+Entry.FileName);
  Write(Txt($11AA));
  WriteSystemLog(4,4,Entry.FileName)
end;

procedure ReadNews(Number: Word; FileName: NewsPath);
var
  Entry: NewsRecord;
  F: File of NewsRecord;
  Reserved1, Reserved2, Error: Word;
begin
  Assign(F,FileName);
  Error:=ResetFile(File(F),SizeOf(NewsRecord),2);
  if Error<>0 then begin
    close(F);
    Exit
  end;
  if Number<1 then begin
    writestr(Txt($1194)+'*');
    Number:=valu(LastInput);
    if Number<1 then begin
      close(F);
      Exit
    end
  end;
  if Number>FileSize(F) then begin
    Write(Txt($1196));
    close(F);
    Exit
  end;
  Seek(F,Number-1);
  Read(F,Entry);
  close(F);
  if check_ACS(CurrentUser,Integer(StatusBaud),Setup.BBSNode,TimeLeft,Entry.Access) then
    DisplayNewsEntry(Entry)
end;

procedure ScanNews(Since: LongInt; FileName: NewsPath; Pause: Boolean);
var
  Entry: NewsRecord;
  F: File of NewsRecord;
  I: Integer;
  Error: Word;
begin
  Pause:=True;
  Assign(F,FileName);
  Error:=ResetFile(File(F),SizeOf(NewsRecord),2);
  if Error<>0 then begin
    close(F);
    Exit
  end;
  for I:=1 to FileSize(F) do begin
    Read(F,Entry);
    if (Entry.When>Since) or Entry.AlwaysShow or (CurrentUser.NumCalls<4) then
      if check_ACS(CurrentUser,Integer(StatusBaud),Setup.BBSNode,TimeLeft,Entry.Access) then begin
        DisplayNewsEntry(Entry);
        if Pause then writeprompt
      end
  end;
  close(F)
end;

procedure ListNews(FileName: NewsPath);
var
  I, Count, First, Last: Integer;
  F: File of NewsRecord;
  Entry: NewsRecord;
  Reserved: Word;
  Error: Word;
  PathPart, NamePart, ExtPart: String;
begin
  FSplit(FileName,PathPart,NamePart,ExtPart);
  WriteSystemLog(4,2,FileName);
  if exist(PathPart+NamePart+'.BAL') then
    showfile(PathPart+NamePart+'.BAL')
  else begin
    Write(Txt($119A));
    AbortOutput:=False;
    Assign(F,FileName);
    Error:=ResetFile(File(F),SizeOf(NewsRecord),2);
    if Error<>0 then begin
      close(F);
      Exit
    end;
    Count:=FileSize(F);
    parserange(Count,First,Last);
    for I:=First to Last do begin
      Seek(F,I-1);
      Read(F,Entry);
      if check_ACS(CurrentUser,Integer(StatusBaud),Setup.BBSNode,TimeLeft,Entry.Access) then
        Write(Txt2($119C,StrInt(I),Entry.Descript))
    end;
    close(F);
    Write(Txt($1198))
  end
end;

procedure DeleteNews(FileName: NewsPath);
var
  Entry: NewsRecord;
  F: File of NewsRecord;
  I, Number: Integer;
begin
  Assign(F,FileName);
  Reset(F);
  if IOResult<>0 then begin
    close(F);
    Exit
  end;
  repeat
    writestr(Txt1($119E,StrInt(FileSize(F)))+'*');
    if LastInput[1]='?' then ListNews(FileName)
  until (LastInput<>'?') or hungupon;
  Number:=valu(LastInput);
  if (UpCase(LastInput[1])='Q') or (LastInput='') then Exit;
  if Number<1 then begin
    close(F);
    Exit
  end;
  if Number>FileSize(F) then begin
    Write(Txt($1196));
    close(F);
    Exit
  end;
  Seek(F,Number-1);
  Read(F,Entry);
  if not issysop(10) and (Entry.Author<>OnlineName) then begin
    Write(Txt($11A2));
    close(F);
    Exit
  end;
  Write(Txt2($119C,StrInt(Number),Entry.Descript));
  Write(Txt($11A4));
  if GetYN(True) then begin
    Write(Txt1($11A5,Entry.FileName));
    if GetYN(True) then killfile(Setup.Display_Dir+Entry.FileName);
    WriteSystemLog(4,3,Entry.FileName);
    for I:=Number to FileSize(F) do begin
      Seek(F,I);
      Read(F,Entry);
      Seek(F,I-1);
      Write(F,Entry)
    end;
    Seek(F,FileSize(F)-1);
    Truncate(F);
    Write(Txt($11A0))
  end;
  close(F)
end;

procedure AddNewsEntry(var Entry: NewsRecord; FileName: NewsPath);
var F: File of NewsRecord;
begin
  Assign(F,FileName);
  Reset(F);
  if IOResult<>0 then Rewrite(F);
  Seek(F,FileSize(F));
  Write(F,Entry);
  close(F);
  WriteSystemLog(4,1,Entry.FileName)
end;

procedure UploadNews(FileName: NewsPath);
var
  Entry: NewsRecord;
  Reserved: array[1..110] of Byte;
  DirectoryResult: Integer;
  PathPart, NamePart, ExtPart: String;
begin
  if not LocalCall then begin
    writestr(Txt($55A)+'*');
    Entry.FileName:=LastInput;
    if Entry.FileName='' then Exit;
    writestr(Txt($11A6)+'*');
    Entry.Descript:=LastInput;
    writestr(Txt($11AC)+'*');
    Entry.Access:=LastInput;
    if not UploadFile('?',Setup.Display_Dir,Entry.FileName) then Exit
  end else begin
    DTTT.AllowCD:=True;
    LastInput:=Display_Directory(Setup.Display_Dir+'*.*',DirectoryResult);
    while Pos('\',LastInput)>0 do
      LastInput:=Copy(LastInput,Pos('\',LastInput)+1,Length(LastInput)-Pos('\',LastInput));
    FSplit(LastInput,PathPart,NamePart,ExtPart);
    if UpString(PathPart)<>UpString(Setup.Display_Dir) then
      if not copyfile(LastInput,Setup.Display_Dir+NamePart+ExtPart,False,False) then begin
        Write(Txt($11B2));
        Exit
      end;
    Entry.FileName:=NamePart+ExtPart;
    writestr(Txt($11A6)+'*');
    Entry.Descript:=LastInput;
    writestr(Txt($11AC)+'*');
    Entry.Access:=LastInput
  end;
  if (Entry.FileName='') or (Entry.Descript='') then Exit;
  if UpString(FileName)='NEWS.BUL' then begin
    Write(Txt($11AE));
    Entry.AlwaysShow:=GetYN(False)
  end else Entry.AlwaysShow:=False;
  Entry.Author:=OnlineName;
  Entry.When:=now;
  Entry.Origin:=Setup.ShortName;
  AddNewsEntry(Entry,FileName)
end;

procedure WriteNews(FileName: NewsPath);
var
  Entry: NewsRecord;
  Reserved: array[1..112] of Byte;
  EditedFile: String;
begin
  writestr(Txt($11B0)+'*');
  Entry.FileName:=LastInput;
  if Entry.FileName='' then Exit;
  if exist(Setup.Display_Dir+Entry.FileName) then Exit;
  EditedFile:=EditMessageFile(False,True,0,0,'','');
  if EditedFile='' then Exit;
  if not copyfile(EditedFile,Setup.Display_Dir+Entry.FileName,False,True) then begin
    Write(Txt($11B2));
    Exit
  end;
  if Entry.FileName='' then Exit;
  writestr(Txt($11A6)+'*');
  Entry.Descript:=LastInput;
  writestr(Txt($11AC)+'*');
  Entry.Access:=LastInput;
  if Entry.Descript='' then Exit;
  Write(Txt($11AE));
  Entry.AlwaysShow:=GetYN(False);
  Entry.Author:=OnlineName;
  Entry.When:=now;
  Entry.Origin:=Setup.ShortName;
  AddNewsEntry(Entry,FileName)
end;

procedure ChangeNews(FileName: NewsPath);
var
  Entry: NewsRecord;
  F: File of NewsRecord;
  Number: Integer;
  Reserved1, Reserved2, Error: Word;
begin
  Assign(F,FileName);
  Error:=ResetFile(File(F),SizeOf(NewsRecord),2);
  if Error<>0 then begin
    close(F);
    Exit
  end;
  writestr(Txt($1199)+'*');
  Number:=valu(LastInput);
  if Number<1 then begin
    close(F);
    Exit
  end;
  if Number>FileSize(F) then begin
    Write(Txt($1196));
    close(F);
    Exit
  end;
  Seek(F,Number-1);
  Read(F,Entry);
  close(F);
  writestr(Txt($11A6)+'*');
  if LastInput<>'' then Entry.Descript:=LastInput;
  writestr(Txt($11AC)+'*');
  if LastInput<>'' then Entry.Access:=LastInput;
  Write(Txt($11AE));
  Entry.AlwaysShow:=GetYN(Entry.AlwaysShow);
  Write(Txt($11AD));
  if GetYN(True) then Entry.When:=now;
  Error:=ResetFile(File(F),SizeOf(NewsRecord),2);
  if Error<>0 then begin
    close(F);
    Exit
  end;
  Seek(F,Number-1);
  Write(F,Entry);
  close(F)
end;

begin
end.
