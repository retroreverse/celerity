{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit ARTGAL;
{Art Gallery, using ArtRecord from Celerity RECORDS.PAS.}

interface

uses Records;

type ArtPath = String[80];

procedure PlayArt(Number: Word; FileName: ArtPath);
procedure ListArt(FileName: ArtPath);
procedure DeleteArt(FileName: ArtPath);
procedure AddArtEntry(var Entry: ArtRecord; FileName: ArtPath);
procedure UploadArt(FileName: ArtPath);
procedure DownloadArt(Number: Word; FileName: ArtPath);
procedure InitializeArt(FileName: ArtPath);

implementation

uses Vars, PROTOCOL, CALLOG, SUBS1, GENSUBS, MAINCORE, LANGTEXT, TERMIO, DirTTT5;

{ Update Error and Number during PlayArt. }
procedure PlayArt(Number: Word; FileName: ArtPath);
var
  Entry: ArtRecord;  { Data read from F }
  F: File of ArtRecord;  { File opened using FileName }
  Error, Reserved: Word;  { Error and reserved for PlayArt }
begin
  Assign(F,FileName);
  Reset(F);
  Error:=IOResult;
  if Error<>0 then begin
    close(F);
    Exit
  end;
  if Number<1 then begin
    writestr(Txt(1350)+'*');
    Number:=valu(LastInput);
    if Number<1 then begin
      close(F);
      Exit
    end
  end;
  {$I+}
  if Number>FileSize(F) then begin
    Write(Txt(1352));
    close(F);
    Exit
  end;
  Seek(F,Number-1);
  Read(F,Entry);
  Inc(Entry.TimesViewed);
  Seek(F,Number-1);
  Write(F,Entry);
  {$I-}
  close(F);
  ansicls;
  printfile(Setup.Art_Dir+Entry.FileName)
end;

{ List art and update AbortOutput. }
procedure ListArt(FileName: ArtPath);
var
  I, Count, First, Last: Integer;  { I, count, first and last for ListArt }
  F: File of ArtRecord;  { File opened using FileName }
  Reserved: Byte;  { Reserved storage }
  Entry: ArtRecord;  { Data read from F }
  ListFlags: Byte;  { List flags for ListArt }
begin
  WriteSystemLog(11,1,'');
  {$I+}
  Write(Txt(1355));
  {$I-}
  AbortOutput:=False;
  Assign(F,FileName);
  Reset(F);
  if IOResult<>0 then begin
    close(F);
    Exit
  end;
  Count:=FileSize(F);
  parserange(Count,First,Last);
  for I:=First to Last do begin
    Seek(F,I-1);
    Read(F,Entry);
    case Entry.ArtType of
      0: Write(Txt2(1356,StrInt(I),Entry.Descript));
      1: Write(Txt2(1363,StrInt(I),Entry.Descript));
      2: Write(Txt2(1364,StrInt(I),Entry.Descript));
      3: Write(Txt2(1365,StrInt(I),Entry.Descript));
    else
      Write(Txt2(1356,StrInt(I),Entry.Descript))
    end
  end;
  close(F);
  Write(Txt(1353))
end;

{ Delete art and update Number. }
procedure DeleteArt(FileName: ArtPath);
var
  Entry: ArtRecord;  { Data read from F }
  F: File of ArtRecord;  { File opened using FileName }
  I, Number: Integer;  { I and number for DeleteArt }
begin
  Assign(F,FileName);
  Reset(F);
  if IOResult<>0 then begin
    close(F);
    Exit
  end;
  repeat
    writestr(Txt1(1357,StrInt(FileSize(F)))+'*');
    Number:=valu(LastInput);
    if LastInput[1]='?' then ListArt(FileName)
  until (LastInput<>'?') or hungupon;
  if (UpCase(LastInput[1])='Q') or (LastInput='') then Exit;
  if Number<1 then begin
    close(F);
    Exit
  end;
  if Number>FileSize(F) then begin
    Write(Txt(1352));
    close(F);
    Exit
  end;
  Seek(F,Number-1);
  Read(F,Entry);
  if not issysop(10) and (Entry.Author<>OnlineName) then begin
    Write(Txt(1360));
    close(F);
    Exit
  end;
  case Entry.ArtType of
    0: Write(Txt2(1356,StrInt(Number),Entry.Descript));
    1: Write(Txt2(1363,StrInt(Number),Entry.Descript));
    2: Write(Txt2(1364,StrInt(Number),Entry.Descript));
    3: Write(Txt2(1365,StrInt(Number),Entry.Descript));
  else
    Write(Txt2(1356,StrInt(Number),Entry.Descript))
  end;
  Write(Txt(1362));
  if GetYN(True) then begin
    WriteSystemLog(11,2,Entry.FileName);
    for I:=Number to FileSize(F) do begin
      Seek(F,I);
      Read(F,Entry);
      Seek(F,I-1);
      Write(F,Entry)
    end;
    Seek(F,FileSize(F)-1);
    Truncate(F);
    Write(Txt(1358))
  end;
  close(F)
end;

{ Add art entry using WriteSystemLog. }
procedure AddArtEntry(var Entry: ArtRecord; FileName: ArtPath);
var F: File of ArtRecord;  { File opened using FileName }
begin
  Assign(F,FileName);
  Reset(F);
  if IOResult<>0 then Rewrite(F);
  Seek(F,FileSize(F));
  Write(F,Entry);
  close(F);
  WriteSystemLog(11,3,Entry.FileName)
end;

{ Update Entry.FileName and Entry.Descript during UploadArt. }
procedure UploadArt(FileName: ArtPath);
var
  Entry: ArtRecord;  { Entry for UploadArt }
  Reserved: array[1..110] of Byte;  { Reserved storage }
  DirectoryResult: Integer;  { Directory result for UploadArt }
begin
  if CurrentUser.Level<Setup.ArtGalleryLvl then Exit;
  if not LocalCall then begin
    writestr(Txt(1370)+'*');
    Entry.FileName:=LastInput;
    if Entry.FileName='' then Exit;
    writestr(Txt1(1372,Entry.FileName)+'*');
    Entry.Descript:=LastInput;
    writestr(Txt(1373)+'*');
    Entry.ArtType:=valu(LastInput);
    if not UploadFile('?',Setup.Art_Dir,Entry.FileName) then Exit
  end else begin
    DTTT.AllowCD:=False;
    LastInput:=Display_Directory(Setup.Art_Dir+'*.*',DirectoryResult);
    if LastInput='' then Exit;
    while Pos('\',LastInput)>0 do
      LastInput:=Copy(LastInput,Pos('\',LastInput)+1,Length(LastInput)-Pos('\',LastInput));
    Entry.FileName:=LastInput;
    writestr(Txt1(1372,Entry.FileName)+'*');
    Entry.Descript:=LastInput;
    writestr(Txt(1373)+'*');
    Entry.ArtType:=valu(LastInput)
  end;
  if (Entry.FileName='') or (Entry.Descript='') then Exit;
  Entry.Author:=OnlineName;
  Entry.When:=now;
  Entry.TimesViewed:=0;
  Entry.Unused:=0;
  Entry.Origin:=Setup.ShortName;
  AddArtEntry(Entry,FileName)
end;

{ Update Error and Number during DownloadArt. }
procedure DownloadArt(Number: Word; FileName: ArtPath);
var
  Entry: ArtRecord;  { Data read from F }
  F: File of ArtRecord;  { File opened using FileName }
  Successful: Boolean;  { Successful from DownloadFile }
  Error: Word;  { Error status }
begin
  if LocalCall then Exit;
  Assign(F,FileName);
  Reset(F);
  Error:=IOResult;
  if Error<>0 then begin
    close(F);
    Exit
  end;
  if Number<1 then begin
    writestr(Txt(1351)+'*');
    Number:=valu(LastInput);
    if Number<1 then begin
      close(F);
      Exit
    end
  end;
  if Number>FileSize(F) then begin
    Write(Txt(1352));
    close(F);
    Exit
  end;
  Seek(F,Number-1);
  Read(F,Entry);
  Inc(Entry.TimesViewed);
  Seek(F,Number-1);
  Write(F,Entry);
  close(F);
  Successful:=DownloadFile('?',Setup.Art_Dir,Entry.FileName)
end;

{ Initialize art using CELERITY.AD. }
procedure InitializeArt(FileName: ArtPath);
var
  F: File of ArtRecord;  { File opened using FileName }
  Entry: ArtRecord;  { Data written to F }
  Error: Word;  { Error status }
begin
  Assign(F,FileName);
  Reset(F);
  Error:=IOResult;
  if (Error<>0) or (FileSize(F)=0) then begin
    Rewrite(F);
    Entry.Author:='System';
    Entry.When:=now;
    Entry.Origin:=Setup.ShortName;
    Entry.FileName:='CELERITY.AD';
    Entry.Descript:='An ad for Celerity';
    Write(F,Entry)
  end;
  close(F)
end;

begin
end.
