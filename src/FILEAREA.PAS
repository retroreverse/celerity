{ File area selection and numbering. }
{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit FILEAREA;

interface

uses Crt, Dos, Records, Protocol, StatMenu;

type
  TShortFileName = String[15];
  TImagePath = String[128];


function numuds: Integer;
function EmptyArea: Boolean;
function NumAreas: Integer;
procedure assignud;
function IsImage(Name: TShortFileName): Boolean;
function ImageRes(FileName: TImagePath): MStr;
procedure FileDetails(Entry: FileRec; ShowDescription: Boolean);
procedure FileInfo(Area: Integer);
function getfilenum(Prompt: Integer): Integer;
function GetRangeNum(Prompt: Integer): Integer;
function listfile(Index: Word; Entry: FileRec): Byte;
procedure ListHeader;
procedure DashLine;
function FindFileName(Name: TShortFileName): Integer;
procedure listfiles(First, Last: Integer; var Position: LongInt; Continuous: Boolean);
function NewscanAborted: Boolean;
procedure ShowArea(Mode: Boolean);
procedure typefile;
function CanDownload(Rec: FileRec): Boolean;
procedure PayUploader(Entry: FileRec; Points: Integer);
procedure ViewArchive(Area: Integer);
procedure getarea;
procedure EditArea(var Area: AreaRec);
function AreaAllowed(Index: Byte): Boolean;
function makearea: Boolean;
function DirAllowed(Dir: TImagePath): Boolean;
procedure GetDestination(var Entry: TXferEntry; UseDefault: Boolean);
function IsValidator: Boolean;
procedure listareas;
function getareanum: Integer;
procedure setarea(Mode: Integer);
procedure fileareadummy;

implementation

uses ACS, ARCLIST, CALLOG, GENSUBS, LANGTEXT, MAINCORE,
     MSGBASE, SUBS1, TERMIO, USERRET, VARS, XFERUTIL;

type
  TFileEntries = file of FileRec;
  TAreaEntries = file of AreaRec;

{ Count file area entries. }
function numuds: Integer;
begin
  Reset(TFileEntries(UploadData));
  numuds:=FileSize(TFileEntries(UploadData));
  close(UploadData)
end;

{ Bind the file handle to the selected area. }
procedure assignud;
begin
  Assign(UploadData,ActiveArea.dataname+'.dir');
  Assign(StartupFiles[2],ActiveArea.dataname+'.bck')
end;

{ Count the available file areas. }
function NumAreas: Integer;
var Error: Word;  { Error from ResetFile }
begin
  Error:=ResetFile(FileAreaData,SizeOf(AreaRec),2);
  if Error<>0 then begin
    close(FileAreaData);
    LogError('Error %I reading area in NumAreas','','')
  end else begin
    NumAreas:=FileSize(TAreaEntries(FileAreaData));
    close(FileAreaData)
  end
end;

{ Check whether the selected area has entries. }
function EmptyArea: Boolean;
begin
  if numuds=0 then begin
    EmptyArea:=True;
    Write(Txt(1736))
  end else EmptyArea:=False
end;

{ Check IsImage for the caller and update Extension. }
function IsImage(Name: TShortFileName): Boolean;
var Directory, Stem, Extension: String;  { Directory, stem and extension for IsImage }
begin
  FSplit(Name,Directory,Stem,Extension);
  Extension:=UpString(Extension);
  IsImage:=(Extension='GIF') or (Extension='TGA') or (Extension='BMP')
end;

{ Update Header and ImageType during ImageRes. }
function ImageRes(FileName: TImagePath): MStr;
var
  F: file of Char;  { File opened using FileName }
  Ch: Char;  { Data read from F }
  I: LongInt;
  Header: String;  { Header for ImageRes }
  Spare: Word;  { Spare for ImageRes }
  Bits, Colors, Width, Height: LongInt;  { Bits, colors, width and height for ImageRes }
  ImageType: Byte;  { Image type for ImageRes }
begin
  ImageRes:='';
  Header:='';
  Assign(F,FileName);
  Reset(F);
  for I:=1 to 20 do begin
    Read(F,Ch);
    Header:=Header+Ch
  end;
  if Copy(Header,1,6)='GIF87a' then ImageType:=1
  else if Copy(Header,1,6)='GIF89a' then ImageType:=2
  else if (Header[2]=#0) and (Header[3]=#2) then ImageType:=3
  else if (Header[2]=#0) and (Header[3]=#16) then ImageType:=4
  else begin
    ImageRes:='Invalid GIF/TGA';
    close(F);
    Exit
  end;
  case ImageType of
    1,2: begin
      Width:=(Ord(Header[8]) shl 8)+Ord(Header[7]);
      Height:=(Ord(Header[10]) shl 8)+Ord(Header[9]);
      if ImageType=1 then Bits:=(Ord(Header[11]) and 7)+1
      else Bits:=(Ord(Header[11]) and 7)+1
    end;
    3,4: begin
      Width:=(Ord(Header[14]) shl 8)+Ord(Header[13]);
      Height:=(Ord(Header[16]) shl 8)+Ord(Header[15]);
      Bits:=(Ord(Header[18]) shl 8)+Ord(Header[17])
    end
  end;
  Colors:=1;
  for Ch:=#1 to Chr(Bits) do Colors:=Colors*2;
  ImageRes:=strlong(Width)+'x'+strlong(Height)+'-'+strlong(Colors);
  close(F)
end;

{ Update Lines during FileDetails. }
procedure FileDetails(Entry: FileRec; ShowDescription: Boolean);
var
  Spare: array[1..768] of Byte;  { Spare table for FileDetails }
  Lines: Byte;  { Lines for FileDetails }
begin
  Write(Txt10(1740,Entry.FileName,'',StrInt(Entry.OfWhat1),StrInt(Entry.OfWhat2),
          strlong(Entry.FileSize),StrInt(Entry.Points),StrInt(Entry.Downloaded),
          Entry.SentBy,datestr(Entry.When),timestr(Entry.When)));
  if ShowDescription then
    Write(Txt5(1742,Entry.Path,yesno(Entry.NewFile),yesno(Entry.FreeFile),'',''));
  if Length(Entry.Private)>0 then Write(Txt1(1744,Entry.Private));
  if Setup.Files_Password and (Length(Entry.DlPw)>0) then Write(Txt1($6D1,Entry.DlPw));
  if IsImage(Entry.FileName) then
    Write(Txt1(1747,ImageRes(Entry.Path+Entry.FileName)));
  if Setup.Files_Descript then begin
    Write(Txt(1748));
    Lines:=Entry.DescSize;
    if Entry.DescSize>0 then
      ShowDesc(Entry.DescSize,Entry.DescOffset,ActiveArea.dataname+'.des',Crt.WhereX-1,0,Lines)
  end;
  Write(Txt(1749))
end;

{ Return Lines after calling ShowDesc. }
function listfile(Index: Word; Entry: FileRec): Byte;
var
  Dot: Byte;  { Dot for listfile }
  Value: String[15];  { Value for listfile }
  Marked: Boolean;  { Marked flag for listfile }
  Spare: Byte;  { Spare for listfile }
  KBytes: LongInt;  { K bytes for listfile }
  I, Lines: Byte;  { I and lines for listfile }
begin
  listfile:=0;
  if bitset(CurrentUser.FileList[CurrentUser.CurList],3) and not ActiveArea.slowdrive
    and not exist(Entry.Path+Entry.FileName) then Exit;
  Marked:=False;
  for I:=1 to Byte(Ovl16Flag) do
    if (Entry.FileName=BatchFiles[I].Name) and (Entry.Path=BatchFiles[I].Path) then Marked:=True;
  if Marked then Write(Txt1(3861,StrInt(Index)))
  else Write(Txt1(3860,StrInt(Index)));
  Dot:=Pos('.',Entry.FileName);
  if bitset(CurrentUser.FileList[CurrentUser.CurList],1) then begin
    if Dot>0 then Value:=Copy(Entry.FileName,1,Dot-1) else Value:=Entry.FileName;
    if Marked then Write(Txt5(3865,Value,UpString(Value),lowcase(Value),'',''))
    else Write(Txt5(3862,Value,UpString(Value),lowcase(Value),'',''))
  end;
  if bitset(CurrentUser.FileList[CurrentUser.CurList],2) then begin
    if Pos('.',Entry.FileName)>0 then Value:=UpString(Copy(Entry.FileName,Pos('.',Entry.FileName)+1,3))
    else Value:='   ';
    Value:=padpipe(Value,3,' ');
    if Value='ZIP' then Write(Txt5(3864,Value,UpString(Value),lowcase(Value),'',''))
    else if Value='GIF' then Write(Txt5(3866,Value,UpString(Value),lowcase(Value),'',''))
    else if Value='ARJ' then Write(Txt5(3868,Value,UpString(Value),lowcase(Value),'',''))
    else if Value='LZH' then Write(Txt5(3870,Value,UpString(Value),lowcase(Value),'',''))
    else if Value='LHA' then Write(Txt5(3872,Value,UpString(Value),lowcase(Value),'',''))
    else if Value='TXT' then Write(Txt5(3874,Value,UpString(Value),lowcase(Value),'',''))
    else if Value='DOC' then Write(Txt5(3876,Value,UpString(Value),lowcase(Value),'',''))
    else if Value='ARC' then Write(Txt5(3878,Value,UpString(Value),lowcase(Value),'',''))
    else if Value='NFO' then Write(Txt5(3880,Value,UpString(Value),lowcase(Value),'',''))
    else Write(Txt5(3882,Value,UpString(Value),lowcase(Value),'',''))
  end;
  Write(Txt(3863));
  if bitset(CurrentUser.FileList[CurrentUser.CurList],4) then begin
    Marked:=True;
    if not ActiveArea.slowdrive then begin
      if exist(Entry.Path+Entry.FileName) then begin
        KBytes:=Entry.FileSize div 1024;
        Write(Txt2(3896,strlong(KBytes),strlong(Entry.FileSize)))
      end else Write(Txt(3898))
    end else Write(Txt2(3896,strlong(Entry.FileSize div 1024),strlong(Entry.FileSize)))
  end;
  if bitset(CurrentUser.FileList[CurrentUser.CurList],5) then begin
    if Length(Entry.Private)>0 then
      if match(Entry.Private,OnlineName) then Write(Txt(3900))
      else Write(Txt(3902))
    else if Entry.NewFile then Write(Txt(3904))
    else if (Setup.UseFPS and (Entry.Points=0)) or CurrentUser.Exempt[5]
      or Setup.FreeDownloads or ActiveArea.FreeArea or Entry.FreeFile then Write(Txt($F44))
    else if not Setup.UseFPS then Write(Txt($F45))
    else Write(Txt1(3910,StrInt(Entry.Points)))
  end;
  if bitset(CurrentUser.FileList[CurrentUser.CurList],6) then Write(Txt1(3914,Entry.SentBy));
  if bitset(CurrentUser.FileList[CurrentUser.CurList],7) then
    Write(Txt1(3912,datestr(Entry.When)));
  if bitset(CurrentUser.FileList[CurrentUser.CurList],8) then
    Write(Txt1(3916,StrInt(Entry.Downloaded)));
  if bitset(CurrentUser.FileList[CurrentUser.CurList],9) then begin
    if Entry.ExtDescSize>0 then Write(Txt(3918))
    else Write(Txt(3920));
    Lines:=Entry.DescSize;
    if Entry.DescSize>0 then
      ShowDesc(Entry.DescSize,Entry.DescOffset,ActiveArea.dataname+'.des',Crt.WhereX-1,0,Lines)
    else begin
      Lines:=1;
      if UpString(Entry.SentBy)=UpString(CurrentUser.Handle) then
        Write(Txt2(3923,Entry.SentBy,datestr(Entry.When)))
      else Write(Txt2(3925,Entry.SentBy,datestr(Entry.When)))
    end
  end else Lines:=1;
  Write(Txt(3922));
  if bitset(CurrentUser.FileList[CurrentUser.CurList],0) then begin
    Write(Txt(3924));
    Inc(Lines)
  end;
  listfile:=Lines
end;

{ Write output for DashLine. }
procedure DashLine;
begin
  Write(Txt(3926))
end;

{ List header. }
procedure ListHeader;
var Spare: array[1..82] of Byte;  { Spare table for ListHeader }
begin
  Write(Txt1(3928,ActiveArea.Name));
  if bitset(CurrentUser.FileList[CurrentUser.CurList],1) then Write(Txt(3930));
  if bitset(CurrentUser.FileList[CurrentUser.CurList],2) then Write(Txt(3932));
  Write(Txt(3933));
  if bitset(CurrentUser.FileList[CurrentUser.CurList],4) then Write(Txt(3938));
  if bitset(CurrentUser.FileList[CurrentUser.CurList],5) then Write(Txt(3940));
  if bitset(CurrentUser.FileList[CurrentUser.CurList],6) then Write(Txt(3944));
  if bitset(CurrentUser.FileList[CurrentUser.CurList],7) then Write(Txt(3942));
  if bitset(CurrentUser.FileList[CurrentUser.CurList],8) then Write(Txt(3946));
  if bitset(CurrentUser.FileList[CurrentUser.CurList],9) then Write(Txt(3948));
  Write(Txt1(3950,ActiveArea.Name))
end;

{ List files and update Lines. }
procedure listfiles(First, Last: Integer; var Position: LongInt; Continuous: Boolean);
var
  I, Lines, BytesRead, Error: Word;  { I, lines, bytes read and error for listfiles }
  Entry: FileRec;  { Working FileRec record }
  Buffer: array[1..15] of FileRec;  { Data read from F }
  F: File;  { File opened using ActiveArea.dataname }
  Row: Byte;  { Row for listfiles }
begin
  ListHeader;
  Lines:=Crt.WhereY;
  Row:=Crt.WhereY;
  if First<1 then Exit;
  Assign(F,ActiveArea.dataname+'.dir');
  repeat
    close(F);
    Error:=ResetFile(F,1,2)
  until (Byte(Error) in [0,2]) or hungupon;
  Position:=First;
  repeat
    Seek(F,(Position-1)*SizeOf(FileRec));
    BlockRead(F,Buffer,SizeOf(Buffer),BytesRead);
    I:=0;
    repeat
      Inc(I);
      Entry:=Buffer[I];
      if (Crt.WhereY<>Row) and not Continuous and (Entry.DescLength+Lines>=CurrentUser.DisplayLen-3) then begin
        DashLine;
        Position:=I+First-2;
        close(F);
        Exit
      end;
      if UserBreak or xpressed or hungupon then begin
        DashLine;
        Position:=I+First-2;
        close(F);
        Exit
      end;
      Lines:=listfile(I+First-1,Entry)+Lines;
      Inc(Position)
    until (I*SizeOf(FileRec)>=BytesRead) or (I>15) or (Last<=I+First-1);
    First:=First+I
  until (BytesRead=0) or hungupon or (not Continuous and (First>=Last));
  Dec(Position);
  close(F);
  DashLine
end;

{ Show area and update Continuous. }
procedure ShowArea(Mode: Boolean);
var
  Spare, Count, Limit, First, Last: Integer;  { Spare, count, limit, first and last for ShowArea }
  Position: LongInt;  { Position for ShowArea }
  Continuous: Boolean;  { Continuous flag for ShowArea }
  Buffer: FileRec;  { Working FileRec record }
begin
  Reset(TFileEntries(UploadData));
  Count:=FileSize(TFileEntries(UploadData));
  close(UploadData);
  if Count=0 then Exit;
  Spare:=0;
  Continuous:=False;
  Limit:=Count;
  Write(Txt1(3960,StrInt(Limit)));
  parserange(Limit,First,Last);
  if First=0 then Exit;
  Position:=0;
  Dec(First);
  repeat
    listfiles(First+1,Last,Position,Continuous);
    First:=Position;
    if (Last>Position) and not Continuous then begin
      writestr(Txt(3962)+'*');
      if UpCase(LastInput[1])='Q' then Exit;
      if UpCase(LastInput[1])='N' then Continuous:=True
    end
  until (Last<=Position) or (Limit<Position) or UserBreak or hungupon
end;

{ Compute xpressed or hungupon for the caller. }
function NewscanAborted: Boolean;
begin
  if MasterSearchFlag then begin
    NewscanAborted:=True;
    Exit
  end;
  NewscanAborted:=xpressed or hungupon;
  if xpressed then begin
    MasterSearchFlag:=True;
    Write(Txt(3838))
  end
end;

{ Find file name. }
function FindFileName(Name: TShortFileName): Integer;
var
  Entry: FileRec;  { Working FileRec record }
  I: Integer;
begin
  Name:=UpString(Name);
  Reset(TFileEntries(UploadData));
  for I:=1 to FileSize(TFileEntries(UploadData)) do begin
    Seek(TFileEntries(UploadData),I-1);
    Read(TFileEntries(UploadData),Entry);
    if DosNameMatches(Name,Entry.FileName) then begin
      FindFileName:=I;
      close(UploadData);
      Exit
    end
  end;
  FindFileName:=0;
  close(UploadData)
end;

{ Read the selected file number. }
function getfilenum(Prompt: Integer): Integer;
var
  Index: Integer;  { Index from valu }
  Spare: Word;  { Spare for getfilenum }
begin
  getfilenum:=0;
  if Length(LastInput)>1 then LastInput:=Copy(LastInput,2,255)
  else repeat
    writestr(Txt(Prompt)+'*');
    if hungupon or (LastInput='') then Exit;
    if LastInput='?' then begin
      ShowArea(False);
      Writeln;
      LastInput:=''
    end
  until LastInput<>'';
  Index:=valu(LastInput);
  if Index=0 then begin
    Index:=FindFileName(LastInput);
    if Index=0 then begin
      Write(Txt(1874));
      Exit
    end
  end;
  if (Index<1) or (numuds<Index) then Write(Txt($752))
  else getfilenum:=Index
end;

{ Parse the selected range endpoint. }
function GetRangeNum(Prompt: Integer): Integer;
var
  Index: Integer;  { Index from valu }
  Spare: Word;  { Spare for GetRangeNum }
begin
  GetRangeNum:=0;
  repeat
    writestr(Txt(Prompt)+'*');
    if hungupon or (LastInput='') then Exit;
    if LastInput='?' then begin
      ShowArea(False);
      Writeln;
      LastInput:=''
    end
  until LastInput<>'';
  Index:=valu(LastInput);
  if Index=0 then begin
    Index:=FindFileName(LastInput);
    if Index=0 then begin
      Write(Txt(1874));
      Exit
    end
  end;
  if (Index<1) or (numuds<Index) then Write(Txt($752))
  else GetRangeNum:=Index
end;

{ Call FileDetails from FileInfo. }
procedure FileInfo(Area: Integer);
var
  Index, Count: Integer;  { Index and count for FileInfo }
  Entry: FileRec;  { Working FileRec record }
  Spare: Word;  { Spare for FileInfo }
begin
  Write(Txt(4010));
  Reset(TFileEntries(UploadData));
  Count:=FileSize(TFileEntries(UploadData));
  close(UploadData);
  if Count=0 then Exit;
  Index:=Area;
  if Index<1 then begin
    Index:=getfilenum(1626);
    if Index=0 then Exit
  end;
  Reset(TFileEntries(UploadData));
  Seek(TFileEntries(UploadData),Index-1);
  Read(TFileEntries(UploadData),Entry);
  close(UploadData);
  FileDetails(Entry,True);
  Write(Txt(4012))
end;

{ Check IsValidator for the caller. }
function IsValidator: Boolean;
begin
  IsValidator:=check_ACS(CurrentUser,StatusBaud,Setup.BBSNode,TimeLeft,CurrentFileConference.AdminAccess)
                    or issysop(22)
end;

{ Update FileName and CurrentUser.UdPoints during typefile. }
procedure typefile;
var
  Index: Integer;  { Index from FileSize }
  Entry: FileRec;  { Working FileRec record }
  FileName: String[80];  { File name from UpString }
  F: File;  { File opened using FileName }
  Spare: Word;  { Spare for typefile }
  I, BytesRead: Word;  { I and bytes read for typefile }
  Buffer: array[1..512] of Char;  { Data read from F }
  Directory, Stem, Extension: String;  { Directory, stem and extension for typefile }
begin
  Reset(TFileEntries(UploadData));
  Index:=FileSize(TFileEntries(UploadData));
  close(UploadData);
  if Index=0 then Exit;
  Index:=getfilenum(1628);
  if Index=0 then Exit;
  Reset(TFileEntries(UploadData));
  Seek(TFileEntries(UploadData),Index-1);
  Read(TFileEntries(UploadData),Entry);
  close(UploadData);
  if not CanDownload(Entry) then Exit;
  FileName:=Entry.Path+Entry.FileName;
  FileName:=UpString(FileName);
  FSplit(FileName,Directory,Stem,Extension);
  if (Extension='.ZIP') or (Extension='.LZH') or (Extension='.ARJ') or (Extension='.DDD') or
     (Extension='.TD0') or (Extension='.LHA') or (Extension='.ARC') or (Extension='.PAK') or
     (Extension='.ZOO') then begin
    ViewArchive(Index);
    Exit
  end;
  if not exist(FileName) then begin
    LogFileError('Typefile',FileName);
    Exit
  end;
  Write(Txt5(4014,Entry.FileName,Entry.SentBy,StrInt(Entry.Points),
          datestr(Entry.When),strlong(Entry.FileSize)));
  if IsImage(Entry.FileName) then
    Write(Txt1(4016,ImageRes(Entry.Path+Entry.FileName)));
  Write(Txt(4018));
  if not GetYN(True) then Exit;
  if IsImage(Entry.FileName) and LocalCall then swapexecute(Setup.GifView,FileName,0)
  else begin
    Assign(F,FileName);
    Reset(F,1);
    clearbreak;
    repeat
      BlockRead(F,Buffer,SizeOf(Buffer),BytesRead);
      for I:=1 to BytesRead do
        if not UserBreak and not xpressed then Write(Buffer[I])
    until (BytesRead=0) or UserBreak or hungupon or xpressed;
    close(F)
  end;
  if (Setup.Commission>0) and (Entry.Points>0) then PayUploader(Entry,Entry.Points div Setup.Commission);
  if (Entry.Points>0) and not IsValidator and Setup.UseFPS then
    CurrentUser.UdPoints:=CurrentUser.UdPoints-Entry.Points;
  WriteURec;
  Write(Txt(4020))
end;

{ Check the download size and points against caller limits. }
function CanDownload(Rec: FileRec): Boolean;
var Spare: array[1..258] of Byte;  { Spare table for CanDownload }
begin
  CanDownload:=True;
  if not exist(Rec.Path+Rec.FileName) then begin
    Write(Txt(3850));
    CanDownload:=False;
    Exit
  end;
  if IsAuthor then begin
    CanDownload:=True;
    Exit
  end;
  if Rec.NewFile and not IsValidator and not issysop(27) then begin
    Write(Txt(3852));
    CanDownload:=False;
    Exit
  end;
  if (Length(Rec.Private)>0) and not match(Rec.Private,CurrentUser.Handle) and not issysop(19) then begin
    Write(Txt(3858));
    CanDownload:=False;
    Exit
  end;
  if (Length(Rec.DlPw)>0) and Setup.Files_Password then begin
    CheckSysopPw:=True;
    writestr(Txt1(3856,Rec.FileName)+'*');
    CheckSysopPw:=False;
    CanDownload:=False;
    if LastInput='' then Exit
    else if not match(LastInput,Rec.DlPw) then Exit
    else CanDownload:=True
  end
end;

{ Update User.CommPoints during PayUploader. }
procedure PayUploader(Entry: FileRec; Points: Integer);
var
  User: UserRec;  { Data read from UFile }
  Index: Integer;  { Record position for UFile }
begin
  Index:=FindUserNumber(Entry.SentBy);
  if Index<1 then Write(Txt(3362))
  else begin
    Reset(UFile);
    Seek(UFile,Index);
    Read(UFile,User);
    User.CommPoints:=User.CommPoints+Points;
    Seek(UFile,Index);
    Write(UFile,User);
    close(UFile);
    Write(Txt2(3364,StrInt(Points),User.Handle));
    NotifyUserID(#6+OnlineName+';'+Entry.FileName+';'+datestr(now),User.UserID);
    NotifyUserID(#5+StrInt(Points),User.UserID)
  end
end;

{ View archive and update FileName. }
procedure ViewArchive(Area: Integer);
var
  Index: Integer;  { Index from FileSize }
  Entry: FileRec;  { Working FileRec record }
  SparePath: String[127];  { Spare path for ViewArchive }
  FileName: String[80];  { File name for ViewArchive }
  Spare: array[1..8] of Byte;  { Spare table for ViewArchive }
  Format: Char;  { Format for ViewArchive }
  Directory, Stem, Extension: String;  { Directory, stem and extension for ViewArchive }
begin
  Reset(TFileEntries(UploadData));
  Index:=FileSize(TFileEntries(UploadData));
  close(UploadData);
  if Index=0 then Exit;
  if Area<1 then begin
    Index:=getfilenum(1625);
    if Index=0 then Exit
  end else Index:=Area;
  Reset(TFileEntries(UploadData));
  Seek(TFileEntries(UploadData),Index-1);
  Read(TFileEntries(UploadData),Entry);
  close(UploadData);
  if not IsValidator and (Length(Entry.Private)>1) and not match(Entry.Private,CurrentUser.Handle) then begin
    Write(Txt(4000));
    Exit
  end;
  FileName:=Entry.Path+Entry.FileName;
  FSplit(UpString(FileName),Directory,Stem,Extension);
  Write(Txt(4002));
  if Extension='.ZIP' then Format:='1'
  else if Extension='.LZH' then Format:='2'
  else if Extension='.LHA' then Format:='2'
  else if Extension='.ARJ' then Format:='3'
  else if Extension='.DDD' then Format:='4'
  else if Extension='.TD0' then Format:='5'
  else if Extension='.ARC' then Format:='6'
  else if Extension='.PAK' then Format:='7'
  else if Extension='.ZOO' then Format:='8'
  else begin
    Write(Txt(4004));
    if GetYN(True) then begin
      writestr(Txt(4006)+'*');
      Format:=UpCase(LastInput[1])
    end
  end;
  case Format of
    '1': ListZip(FileName);
    '2': ListLha(FileName);
    '3': ListArj(FileName);
    '4': ListDdd(FileName);
    '5': ListTd0(FileName);
    '6': ListArc(FileName);
    '7': ListPak(FileName);
    '8': ListZoo(FileName)
  end;
  Write(Txt(4008))
end;

{ Access SECURITY.DAT. }
function DirAllowed(Dir: TImagePath): Boolean;
var
  F: Text;  { File opened using Setup.Data_Dir }
  Line: String;  { Line from UpString }
  MatchSubdirectory, Found: Boolean;  { Match subdirectory and found flag for DirAllowed }
begin
  Dir:=UpString(Dir);
  Found:=False;
  DirAllowed:=True;
  if exist(Setup.Data_Dir+'SECURITY.DAT') then begin
    Assign(F,Setup.Data_Dir+'SECURITY.DAT');
    Reset(F);
    repeat
      Readln(F,Line);
      Line:=UpString(Line);
      if Line[Length(Line)]='+' then begin
        MatchSubdirectory:=True;
        Dec(Line[0])
      end else MatchSubdirectory:=False;
      if Line[Length(Line)]<>'\' then Line:=Line+'\';
      if MatchSubdirectory then begin
        if Pos(Line,Dir)>0 then begin
          Found:=True;
          Write(Txt(3840))
        end
      end else if Line=Dir then begin
        Found:=True;
        Write(Txt(3840))
      end
    until Eof(F) or Found;
    close(F);
    TextClose(F);
    if Found then DirAllowed:=False
  end
end;

{ Update Error during AreaAllowed. }
function AreaAllowed(Index: Byte): Boolean;
var
  Area: AreaRec;  { Working AreaRec record }
  Error: Word;  { Error from ResetFile }
begin
  if (Index<1) or (Index>NumAreas) then begin
    AreaAllowed:=False;
    Exit
  end;
  Error:=ResetFile(FileAreaData,SizeOf(AreaRec),2);
  if Error<>0 then begin
    close(FileAreaData);
    LogError('Error %I reading area in ValidUploadArea','','')
  end else begin
    Seek(TAreaEntries(FileAreaData),Index-1);
    Read(TAreaEntries(FileAreaData),Area);
    close(FileAreaData);
    AreaAllowed:=check_ACS(CurrentUser,StatusBaud,Setup.BBSNode,TimeLeft,Area.AccessCode)
      and check_ACS(CurrentUser,StatusBaud,Setup.BBSNode,TimeLeft,CurrentFileConference.PostAccess) and Area.Upload
  end
end;

{ Retrieve destination and update Allowed. }
procedure GetDestination(var Entry: TXferEntry; UseDefault: Boolean);
var
  Area: AreaRec;  { Working AreaRec record }
  Directory: String[80];  { Directory for GetDestination }
  Stem: String[8];  { Stem for GetDestination }
  Extension: String[3];  { File name suffix }
  DefaultArea, Allowed, Index: Integer;  { Default area, allowed and index for GetDestination }
  Error: Word;  { Error from ResetFile }
  Done: Boolean;  { Signals completion of the loop }

  { List upload areas and update Error. }
  procedure ListUploadAreas;
  var
    I: Integer;
    Error: Word;  { Error from ResetFile }
    F: File;  { File opened using Area.DataName }
    FileCount: Integer;  { File count from FileSize }
    Spare: Word;  { Spare for ListUploadAreas }
  begin
    FSplit(CurrentFileConference.DataFile,Directory,Stem,Extension);
    if exist(Directory+Stem+'XAU') then printfile(Directory+Stem+'XAU')
    else begin
      Write(Txt(4140));
      Error:=ResetFile(FileAreaData,SizeOf(AreaRec),2);
      if Error<>0 then begin
        close(FileAreaData);
        LogError('Error %I reading area in ListUploadAreas','','')
      end else begin
        Seek(TAreaEntries(FileAreaData),0);
        for I:=1 to FileSize(TAreaEntries(FileAreaData))-1 do begin
          Read(TAreaEntries(FileAreaData),Area);
          Assign(F,Area.DataName+'.dir');
          Reset(TFileEntries(F));
          FileCount:=FileSize(TFileEntries(F));
          close(F);
          if check_ACS(CurrentUser,StatusBaud,Setup.BBSNode,TimeLeft,Area.AccessCode) and
             check_ACS(CurrentUser,StatusBaud,Setup.BBSNode,TimeLeft,CurrentFileConference.PostAccess)
             and Area.Upload then begin
            Write(Txt5(4142,StrInt(I),Area.Name,StrInt(FileCount),'',''));
            if UserBreak then begin
              close(FileAreaData);
              Exit
            end
          end
        end;
        close(FileAreaData)
      end
    end
  end;

begin
  Allowed:=0;
  DefaultArea:=1;
  Error:=ResetFile(FileAreaData,SizeOf(AreaRec),2);
  if Error<>0 then begin
    close(FileAreaData);
    LogError('Error %I reading area in GetDestination','','');
    Exit
  end;
  Seek(TAreaEntries(FileAreaData),0);
  for Index:=1 to FileSize(TAreaEntries(FileAreaData)) do begin
    Read(TAreaEntries(FileAreaData),Area);
    if check_ACS(CurrentUser,StatusBaud,Setup.BBSNode,TimeLeft,Area.AccessCode) and
       check_ACS(CurrentUser,StatusBaud,Setup.BBSNode,TimeLeft,CurrentFileConference.PostAccess)
             and Area.Upload then begin
      Inc(Allowed);
      if Allowed=1 then DefaultArea:=Index
    end
  end;
  if Allowed=0 then begin
    Seek(TAreaEntries(FileAreaData),0);
    Read(TAreaEntries(FileAreaData),Area);
    Entry.Area:=DefaultArea;
    Entry.Base:=Area.DataName;
    close(FileAreaData);
    Exit
  end;
  if (UploadArea=0) and AreaAllowed(CurArea) then UploadArea:=CurArea;
  if (Allowed=1) or UseDefault then begin
    if AreaAllowed(UploadArea) then Seek(TAreaEntries(FileAreaData),UploadArea-1)
    else Seek(TAreaEntries(FileAreaData),DefaultArea-1);
    Read(TAreaEntries(FileAreaData),Area);
    Entry.Area:=UploadArea;
    Entry.Base:=Area.DataName;
    close(FileAreaData);
    Exit
  end;
  Done:=False;
  repeat
    writestr(Txt2(4145,Entry.Rec.FileName,StrInt(UploadArea))+'*');
    if LastInput[1]='?' then ListUploadAreas
    else if LastInput='' then Done:=True
    else if (valu(LastInput)>0) and AreaAllowed(valu(LastInput)) then begin
      UploadArea:=valu(LastInput);
      Done:=True
    end
  until Done or hungupon;
  if hungupon then begin
    Seek(TAreaEntries(FileAreaData),DefaultArea-1);
    Read(TAreaEntries(FileAreaData),Area);
    Entry.Area:=DefaultArea;
    Entry.Base:=Area.DataName;
    close(FileAreaData)
  end else begin
    Seek(TAreaEntries(FileAreaData),UploadArea-1);
    Read(TAreaEntries(FileAreaData),Area);
    close(FileAreaData);
    Entry.Area:=UploadArea;
    Entry.Base:=Area.DataName
  end
end;

{ Display the available file areas. }
procedure listareas;
var
  Area: AreaRec;  { Working AreaRec record }
  I: Integer;
  Error: Word;  { Error from ResetFile }
  F: File;  { File opened using Area.DataName }
  FileCount: Integer;  { File count from FileSize }
  Spare: Byte;  { Spare for listareas }
  Listed: Byte;  { Listed for listareas }
  Detailed: Boolean;  { Detailed from GetYN }
  Directory, Stem, Extension: String;  { Directory, stem and extension for listareas }

  { List heading. }
  procedure ListHeading;
  begin
    if Detailed then Write(Txt(4028))
    else Write(Txt(4026))
  end;

  { List separator. }
  procedure ListSeparator;
  begin
    Write(Txt(4030))
  end;

begin
  FSplit(CurrentFileConference.DataFile,Directory,Stem,Extension);
  if exist(Directory+Stem+'.XAL') then printfile(Directory+Stem+'.XAL')
  else begin
    Write(Txt(4022));
    Write(Txt(4024));
    Detailed:=GetYN(False);
    Error:=ResetFile(FileAreaData,SizeOf(AreaRec),2);
    if Error<>0 then begin
      close(FileAreaData);
      LogError('Error %I reading area in ListAreas','','');
      Exit
    end;
    Seek(TAreaEntries(FileAreaData),0);
    Listed:=0;
    ListHeading;
    ListSeparator;
    for I:=1 to FileSize(TAreaEntries(FileAreaData)) do begin
      Read(TAreaEntries(FileAreaData),Area);
      Assign(F,Area.DataName+'.dir');
      Reset(TFileEntries(F));
      FileCount:=FileSize(TFileEntries(F));
      close(F);
      if check_ACS(CurrentUser,StatusBaud,Setup.BBSNode,TimeLeft,Area.AccessCode) then begin
        Inc(Listed);
        if Detailed then begin
          Write(Txt5(4110,StrInt(I),Area.Name,StrInt(FileCount),'',''));
          if Area.Upload then Write(Txt(4112)) else Write(Txt(4113));
          if Area.Download then Write(Txt(4114)) else Write(Txt(4115));
          if Area.NoRatio then Write(Txt(4116)) else Write(Txt(4117));
          if Area.FreeArea then Write(Txt(4118)) else Write(Txt(4119));
          if IsValidator then begin
            if Area.SlowDrive then Write(Txt(4120)) else Write(Txt(4121));
            if Area.ScanThisArea then Write(Txt(4122)) else Write(Txt(4123));
            if Area.ScanAllAreas then Write(Txt(4124)) else Write(Txt(4125));
            if Area.ImportDiz then Write(Txt(4126)) else Write(Txt(4127));
            if Area.AskAboutDiz then Write(Txt(4128)) else Write(Txt(4129))
          end;
          Write(Txt(4130))
        end else begin
          Write(Txt5(4132,StrInt(I),Area.Name,StrInt(FileCount),'',''));
          if Listed mod 2=0 then Write(Txt(4133))
          else Write(Txt(4134))
        end;
        if UserBreak then begin
          close(FileAreaData);
          Exit
        end
      end
    end;
    if (Listed mod 2<>0) and not Detailed then Write(Txt($1025));
    ListSeparator;
    close(FileAreaData)
  end
end;

{ Read the requested file area number. }
function getareanum: Integer;
var
  Response: TShortFileName;  { Response for getareanum }
  Index: Integer;  { Index from valu }
begin
  getareanum:=0;
  if (Length(LastInput)>1) and (LastInput[2]<>'?') then Response:=Copy(LastInput,2,255)
  else begin
    if LastInput[2]='?' then begin
      listareas;
      LastInput[2]:='-';
      Exit
    end;
    if CurrentUser.HelpLevel>=2 then listareas;
    repeat
      writestr(Txt1(4032,StrInt(NumAreas))+'*');
      if LastInput='?' then begin
        listareas;
        LastInput:='?'
      end else Response:=LastInput
    until (LastInput<>'?') or hungupon
  end;
  if Response='' then Exit;
  Index:=valu(Response);
  if (Index>0) and (NumAreas>=Index) then getareanum:=Index
  else begin
    Write(Txt(4034));
    if issysop(20) and makearea then getareanum:=NumAreas
  end
end;

{ Retrieve area. }
procedure getarea;
var
  Index: Integer;  { Index for getarea }
begin
  Index:=getareanum;
  if Index<>0 then setarea(Index);
  Write(Txt2(4036,StrInt(CurArea),ActiveArea.Name))
end;

{ Edit area and update Draft. }
procedure EditArea(var Area: AreaRec);
var
  Draft: AreaRec;  { Working AreaRec record }
  Done: Boolean;  { Signals completion of the loop }
  Choice: Char;  { Selected option }
  Spare: array[1..768] of Byte;  { Spare table for EditArea }
  Error: Word;  { Error from ResetFile }

  { Show field and update Letter. }
  procedure ShowField(Field: Byte);
  var
    Letter: Char;  { Letter for ShowField }
  begin
    if Field>5 then Exit;
    ansigotoxy(1,Field+8);
    ansiclreol;
    Letter:=Chr(Field+64);
    case Field of
      1: Write(Txt2(1770,Letter,Draft.Name));
      2: if issysop(6) then Write(Txt2(1772,Letter,Draft.XmodemDir))
         else Write(Txt2(1772,Letter,'< Classified >'));
      3: Write(Txt2(1774,Letter,Draft.DataName));
      4: Write(Txt2(1778,Letter,Draft.AccessCode));
      5: begin
        Write(Txt1(1782,Letter));
        if Draft.SlowDrive then Write(Txt(2150));
        if Draft.Upload then Write(Txt(2153));
        if Draft.Download then Write(Txt(2155));
        if Draft.NoRatio then Write(Txt(2158));
        if Draft.FreeArea then Write(Txt(2161));
        if Draft.ScanThisArea then Write(Txt(2164));
        if Draft.ScanAllAreas then Write(Txt(2167));
        if Draft.ImportDiz then Write(Txt(2170));
        if Draft.AskAboutDiz then Write(Txt(2173))
      end
    end;
    Writeln
  end;

  { Show editor. }
  procedure ShowEditor;
  var
    I: Byte;
  begin
    Write(Txt(1790));
    for I:=1 to 7 do ShowField(I);
    Write(Txt1(1784,'S'));
    Write(Txt1(1786,'Q'))
  end;

  { Edit field using ansigotoxy. }
  procedure EditField(Field: Byte);
  begin
    if Field>5 then Exit;
    ansigotoxy(26,Field+8);
    ansiclreol;
    ansigotoxy(26,Field+8);
    if (Field=2) and not issysop(6) then Field:=0;
    case Field of
      1..4: begin
        case Field of
          1..3: InputLimit:=50;
          4: InputLimit:=50
        end;
        writestr('_');
        if LastInput<>'' then case Field of
          1: begin
            Draft.Name:=LastInput;
            if PipeLength(Draft.Name)>34 then repeat
              Dec(Draft.Name[0])
            until PipeLength(Draft.Name)<35
          end;
          2: begin
            if (LastInput<>'') and DirAllowed(LastInput) then Draft.XmodemDir:=LastInput;
            if Draft.XmodemDir[Length(Draft.XmodemDir)]<>'\' then Draft.XmodemDir:=Draft.XmodemDir+'\';
            if not direxist(Draft.XmodemDir) then begin
              Write(Txt1(3792,Draft.XmodemDir));
              if GetYN(True) then
                if not makedir(Draft.XmodemDir) then Write(Txt1($ED2,Draft.XmodemDir))
            end
          end;
          3: begin
            Draft.DataName:=LastInput;
            Draft.DataName:=UpString(Draft.DataName);
            if Draft.DataName[2]<>':' then Draft.DataName:=Setup.Data_Dir+Draft.DataName;
            if Pos('.',Draft.DataName)>0 then Draft.DataName:=Copy(Draft.DataName,1,Pos('.',Draft.DataName)-1)
          end;
          4: Draft.AccessCode:=LastInput
        end
      end;
      5: begin
        ansigotoxy(1,Field+12);
        ansiclreol;
        Write(Txt(1792));
        Draft.SlowDrive:=GetYN(Draft.SlowDrive);
        ansigotoxy(1,Field+12);
        ansiclreol;
        Write(Txt(1794));
        Draft.Upload:=GetYN(Draft.Upload);
        ansigotoxy(1,Field+12);
        ansiclreol;
        Write(Txt(1796));
        Draft.Download:=GetYN(Draft.Download);
        if Draft.Download then begin
          ansigotoxy(1,Field+12);
          ansiclreol;
          Write(Txt(1798));
          Draft.NoRatio:=GetYN(Draft.NoRatio);
          ansigotoxy(1,Field+12);
          ansiclreol;
          Write(Txt(1800));
          Draft.FreeArea:=GetYN(Draft.FreeArea)
        end else begin
          Draft.FreeArea:=False;
          Draft.NoRatio:=False
        end;
        ansigotoxy(1,Field+12);
        ansiclreol;
        Write(Txt(1802));
        Draft.ScanThisArea:=GetYN(Draft.ScanThisArea);
        if Draft.Upload then begin
          ansigotoxy(1,Field+12);
          ansiclreol;
          Write(Txt(1804));
          Draft.ScanAllAreas:=GetYN(Draft.ScanAllAreas)
        end else begin
          Draft.ScanAllAreas:=False;
          Draft.ImportDiz:=False;
          Draft.AskAboutDiz:=False
        end;
        ansigotoxy(1,Field+12);
        ansiclreol;
        Write(Txt(1806));
        Draft.ImportDiz:=GetYN(Draft.ImportDiz);
        if Draft.ImportDiz then begin
          ansigotoxy(1,Field+12);
          ansiclreol;
          Write(Txt(1808));
          Draft.AskAboutDiz:=GetYN(Draft.AskAboutDiz)
        end else Draft.AskAboutDiz:=False;
        ShowEditor
      end
    end
  end;

begin
  Draft:=Area;
  ShowEditor;
  Done:=False;
  repeat
    writestr(Txt(1810)+'*');
    Choice:=UpCase(LastInput[1]);
    if Choice<>#13 then begin
      EditField(Ord(Choice)-64);
      ShowField(Ord(Choice)-64)
    end;
    case Choice of
      'S': if Draft.XmodemDir<>'' then begin
        Area:=Draft;
        Done:=True
      end;
      'Q': begin
        Write(Txt(1812));
        if GetYN(False) then Done:=True
      end
    end
  until hungupon or Done;
  if Choice='S' then begin
    Error:=ResetFile(FileAreaData,SizeOf(AreaRec),2);
    if Error<>0 then begin
      close(FileAreaData);
      LogError('Error %I reading area in ChangeArea','','')
    end else begin
      Seek(TAreaEntries(FileAreaData),CurArea-1);
      Write(TAreaEntries(FileAreaData),Area);
      close(FileAreaData)
    end
  end
end;

{ Build area and update OriginalArea. }
function makearea: Boolean;
var
  Index, Count: Integer;  { Index and count for makearea }
  Error: Word;  { Error from ResetFile }
  Spare: array[1..82] of Byte;  { Spare table for makearea }
  Area: AreaRec;  { Working AreaRec record }
  OriginalArea: Integer;  { Original area for makearea }
begin
  makearea:=False;
  Write(Txt(3842));
  if GetYN(False) then begin
    Index:=NumAreas+1;
    Count:=NumAreas;
    OriginalArea:=CurArea;
    CurArea:=Index;
    writestr(Txt(3844)+'*');
    Area.Name:=LastInput;
    Area.Upload:=True;
    Area.Download:=True;
    Area.XmodemDir:='';
    Area.AccessCode:='';
    Area.DataName:=Setup.Data_Dir+abbreviate(LastInput,8);
    Area.SlowDrive:=False;
    EditArea(Area);
    if Area.XmodemDir='' then begin
      setarea(OriginalArea);
      Exit
    end;
    if not direxist(Area.XmodemDir) then begin
      Write(Txt1(3792,Area.XmodemDir));
      if GetYN(True) then
        if not makedir(Area.XmodemDir) then Write(Txt1($ED2,Area.XmodemDir))
    end;
    Error:=ResetFile(FileAreaData,SizeOf(AreaRec),2);
    if Error<>0 then begin
      close(FileAreaData);
      LogError('Error %I reading area in MakeArea','','');
      Exit
    end;
    Seek(TAreaEntries(FileAreaData),Index-1);
    Write(TAreaEntries(FileAreaData),Area);
    close(FileAreaData);
    ActiveArea:=Area;
    CurArea:=Index;
    assignud;
    Reset(TFileEntries(UploadData));
    if IOResult=0 then Write(Txt(3846))
    else Rewrite(TFileEntries(UploadData));
    Reset(TFileEntries(StartupFiles[2]));
    if IOResult<>0 then Rewrite(TFileEntries(StartupFiles[2]));
    close(StartupFiles[2]);
    makearea:=True;
    WriteSystemLog(16,12,Area.Name);
    close(UploadData)
  end else Exit;
  setarea(CurArea)
end;

{ Switch the current file area and optionally display it. }
procedure setarea(Mode: Integer);
var
  Error: Word;  { Error from ResetFile }
  Area: AreaRec;  { Working AreaRec record }
begin
  if (NumAreas<Mode) or (Mode<1) then begin
    Write(Txt(3848));
    if issysop(20) then begin
      if not makearea then Exit
    end else Exit
  end;
  Error:=ResetFile(FileAreaData,SizeOf(AreaRec),2);
  if Error<>0 then begin
    close(FileAreaData);
    LogError('Error %I reading area in SetArea','','')
  end else begin
    Seek(TAreaEntries(FileAreaData),Mode-1);
    Read(TAreaEntries(FileAreaData),Area);
    close(FileAreaData);
    if not check_ACS(CurrentUser,StatusBaud,Setup.BBSNode,TimeLeft,Area.AccessCode) then
      Write(Txt(3848))
    else begin
      ActiveArea:=Area;
      assignud;
      close(UploadData);
      Error:=ResetFile(UploadData,SizeOf(FileRec),2);
      if Error=2 then Rewrite(TFileEntries(UploadData));
      close(UploadData);
      CurArea:=Mode;
      CurAreaName:=ActiveArea.Name
    end
  end
end;

{ Provide a placeholder entry point for FILEAREA. }
procedure fileareadummy;
var I: Integer;
begin
  I:=0
end;

end.
