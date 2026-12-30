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

function numuds: Integer;
begin
  Reset(TFileEntries(UploadData));
  numuds:=FileSize(TFileEntries(UploadData));
  close(UploadData)
end;

procedure assignud;
begin
  Assign(UploadData,ActiveArea.dataname+'.dir');
  Assign(StartupFiles[2],ActiveArea.dataname+'.bck')
end;

function NumAreas: Integer;
var Error: Word;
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

function EmptyArea: Boolean;
begin
  if numuds=0 then begin
    EmptyArea:=True;
    Write(Txt($6C8))
  end else EmptyArea:=False
end;

function IsImage(Name: TShortFileName): Boolean;
var Directory, Stem, Extension: String;
begin
  FSplit(Name,Directory,Stem,Extension);
  Extension:=UpString(Extension);
  IsImage:=(Extension='GIF') or (Extension='TGA') or (Extension='BMP')
end;

function ImageRes(FileName: TImagePath): MStr;
var
  F: file of Char;
  Ch: Char;
  I: LongInt;
  Header: String;
  Spare: Word;
  Bits, Colors, Width, Height: LongInt;
  ImageType: Byte;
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

procedure FileDetails(Entry: FileRec; ShowDescription: Boolean);
var
  Spare: array[1..768] of Byte;
  Lines: Byte;
begin
  Write(Txt10($6CC,Entry.FileName,'',StrInt(Entry.OfWhat1),StrInt(Entry.OfWhat2),
          strlong(Entry.FileSize),StrInt(Entry.Points),StrInt(Entry.Downloaded),
          Entry.SentBy,datestr(Entry.When),timestr(Entry.When)));
  if ShowDescription then
    Write(Txt5($6CE,Entry.Path,yesno(Entry.NewFile),yesno(Entry.FreeFile),'',''));
  if Length(Entry.Private)>0 then Write(Txt1($6D0,Entry.Private));
  if Setup.Files_Password and (Length(Entry.DlPw)>0) then Write(Txt1($6D1,Entry.DlPw));
  if IsImage(Entry.FileName) then
    Write(Txt1($6D3,ImageRes(Entry.Path+Entry.FileName)));
  if Setup.Files_Descript then begin
    Write(Txt($6D4));
    Lines:=Entry.DescSize;
    if Entry.DescSize>0 then
      ShowDesc(Entry.DescSize,Entry.DescOffset,ActiveArea.dataname+'.des',Crt.WhereX-1,0,Lines)
  end;
  Write(Txt($6D5))
end;

function listfile(Index: Word; Entry: FileRec): Byte;
var
  Dot: Byte;
  Value: String[15];
  Marked: Boolean;
  Spare: Byte;
  KBytes: LongInt;
  I, Lines: Byte;
begin
  listfile:=0;
  if bitset(CurrentUser.FileList[CurrentUser.CurList],3) and not ActiveArea.slowdrive
    and not exist(Entry.Path+Entry.FileName) then Exit;
  Marked:=False;
  for I:=1 to Byte(Ovl16Flag) do
    if (Entry.FileName=BatchFiles[I].Name) and (Entry.Path=BatchFiles[I].Path) then Marked:=True;
  if Marked then Write(Txt1($F15,StrInt(Index)))
  else Write(Txt1($F14,StrInt(Index)));
  Dot:=Pos('.',Entry.FileName);
  if bitset(CurrentUser.FileList[CurrentUser.CurList],1) then begin
    if Dot>0 then Value:=Copy(Entry.FileName,1,Dot-1) else Value:=Entry.FileName;
    if Marked then Write(Txt5($F19,Value,UpString(Value),lowcase(Value),'',''))
    else Write(Txt5($F16,Value,UpString(Value),lowcase(Value),'',''))
  end;
  if bitset(CurrentUser.FileList[CurrentUser.CurList],2) then begin
    if Pos('.',Entry.FileName)>0 then Value:=UpString(Copy(Entry.FileName,Pos('.',Entry.FileName)+1,3))
    else Value:='   ';
    Value:=padpipe(Value,3,' ');
    if Value='ZIP' then Write(Txt5($F18,Value,UpString(Value),lowcase(Value),'',''))
    else if Value='GIF' then Write(Txt5($F1A,Value,UpString(Value),lowcase(Value),'',''))
    else if Value='ARJ' then Write(Txt5($F1C,Value,UpString(Value),lowcase(Value),'',''))
    else if Value='LZH' then Write(Txt5($F1E,Value,UpString(Value),lowcase(Value),'',''))
    else if Value='LHA' then Write(Txt5($F20,Value,UpString(Value),lowcase(Value),'',''))
    else if Value='TXT' then Write(Txt5($F22,Value,UpString(Value),lowcase(Value),'',''))
    else if Value='DOC' then Write(Txt5($F24,Value,UpString(Value),lowcase(Value),'',''))
    else if Value='ARC' then Write(Txt5($F26,Value,UpString(Value),lowcase(Value),'',''))
    else if Value='NFO' then Write(Txt5($F28,Value,UpString(Value),lowcase(Value),'',''))
    else Write(Txt5($F2A,Value,UpString(Value),lowcase(Value),'',''))
  end;
  Write(Txt($F17));
  if bitset(CurrentUser.FileList[CurrentUser.CurList],4) then begin
    Marked:=True;
    if not ActiveArea.slowdrive then begin
      if exist(Entry.Path+Entry.FileName) then begin
        KBytes:=Entry.FileSize div 1024;
        Write(Txt2($F38,strlong(KBytes),strlong(Entry.FileSize)))
      end else Write(Txt($F3A))
    end else Write(Txt2($F38,strlong(Entry.FileSize div 1024),strlong(Entry.FileSize)))
  end;
  if bitset(CurrentUser.FileList[CurrentUser.CurList],5) then begin
    if Length(Entry.Private)>0 then
      if match(Entry.Private,OnlineName) then Write(Txt($F3C))
      else Write(Txt($F3E))
    else if Entry.NewFile then Write(Txt($F40))
    else if (Setup.UseFPS and (Entry.Points=0)) or CurrentUser.Exempt[5]
      or Setup.FreeDownloads or ActiveArea.FreeArea or Entry.FreeFile then Write(Txt($F44))
    else if not Setup.UseFPS then Write(Txt($F45))
    else Write(Txt1($F46,StrInt(Entry.Points)))
  end;
  if bitset(CurrentUser.FileList[CurrentUser.CurList],6) then Write(Txt1($F4A,Entry.SentBy));
  if bitset(CurrentUser.FileList[CurrentUser.CurList],7) then
    Write(Txt1($F48,datestr(Entry.When)));
  if bitset(CurrentUser.FileList[CurrentUser.CurList],8) then
    Write(Txt1($F4C,StrInt(Entry.Downloaded)));
  if bitset(CurrentUser.FileList[CurrentUser.CurList],9) then begin
    if Entry.ExtDescSize>0 then Write(Txt($F4E))
    else Write(Txt($F50));
    Lines:=Entry.DescSize;
    if Entry.DescSize>0 then
      ShowDesc(Entry.DescSize,Entry.DescOffset,ActiveArea.dataname+'.des',Crt.WhereX-1,0,Lines)
    else begin
      Lines:=1;
      if UpString(Entry.SentBy)=UpString(CurrentUser.Handle) then
        Write(Txt2($F53,Entry.SentBy,datestr(Entry.When)))
      else Write(Txt2($F55,Entry.SentBy,datestr(Entry.When)))
    end
  end else Lines:=1;
  Write(Txt($F52));
  if bitset(CurrentUser.FileList[CurrentUser.CurList],0) then begin
    Write(Txt($F54));
    Inc(Lines)
  end;
  listfile:=Lines
end;

procedure DashLine;
begin
  Write(Txt($F56))
end;

procedure ListHeader;
var Spare: array[1..82] of Byte;
begin
  Write(Txt1($F58,ActiveArea.Name));
  if bitset(CurrentUser.FileList[CurrentUser.CurList],1) then Write(Txt($F5A));
  if bitset(CurrentUser.FileList[CurrentUser.CurList],2) then Write(Txt($F5C));
  Write(Txt($F5D));
  if bitset(CurrentUser.FileList[CurrentUser.CurList],4) then Write(Txt($F62));
  if bitset(CurrentUser.FileList[CurrentUser.CurList],5) then Write(Txt($F64));
  if bitset(CurrentUser.FileList[CurrentUser.CurList],6) then Write(Txt($F68));
  if bitset(CurrentUser.FileList[CurrentUser.CurList],7) then Write(Txt($F66));
  if bitset(CurrentUser.FileList[CurrentUser.CurList],8) then Write(Txt($F6A));
  if bitset(CurrentUser.FileList[CurrentUser.CurList],9) then Write(Txt($F6C));
  Write(Txt1($F6E,ActiveArea.Name))
end;

procedure listfiles(First, Last: Integer; var Position: LongInt; Continuous: Boolean);
var
  I, Lines, BytesRead, Error: Word;
  Entry: FileRec;
  Buffer: array[1..15] of FileRec;
  F: File;
  Row: Byte;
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

procedure ShowArea(Mode: Boolean);
var
  Spare, Count, Limit, First, Last: Integer;
  Position: LongInt;
  Continuous: Boolean;
  Buffer: FileRec;
begin
  Reset(TFileEntries(UploadData));
  Count:=FileSize(TFileEntries(UploadData));
  close(UploadData);
  if Count=0 then Exit;
  Spare:=0;
  Continuous:=False;
  Limit:=Count;
  Write(Txt1($F78,StrInt(Limit)));
  parserange(Limit,First,Last);
  if First=0 then Exit;
  Position:=0;
  Dec(First);
  repeat
    listfiles(First+1,Last,Position,Continuous);
    First:=Position;
    if (Last>Position) and not Continuous then begin
      writestr(Txt($F7A)+'*');
      if UpCase(LastInput[1])='Q' then Exit;
      if UpCase(LastInput[1])='N' then Continuous:=True
    end
  until (Last<=Position) or (Limit<Position) or UserBreak or hungupon
end;

function NewscanAborted: Boolean;
begin
  if MasterSearchFlag then begin
    NewscanAborted:=True;
    Exit
  end;
  NewscanAborted:=xpressed or hungupon;
  if xpressed then begin
    MasterSearchFlag:=True;
    Write(Txt($EFE))
  end
end;

function FindFileName(Name: TShortFileName): Integer;
var
  Entry: FileRec;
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

function getfilenum(Prompt: Integer): Integer;
var
  Index: Integer;
  Spare: Word;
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
      Write(Txt($752));
      Exit
    end
  end;
  if (Index<1) or (numuds<Index) then Write(Txt($752))
  else getfilenum:=Index
end;

function GetRangeNum(Prompt: Integer): Integer;
var
  Index: Integer;
  Spare: Word;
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
      Write(Txt($752));
      Exit
    end
  end;
  if (Index<1) or (numuds<Index) then Write(Txt($752))
  else GetRangeNum:=Index
end;

procedure FileInfo(Area: Integer);
var
  Index, Count: Integer;
  Entry: FileRec;
  Spare: Word;
begin
  Write(Txt($FAA));
  Reset(TFileEntries(UploadData));
  Count:=FileSize(TFileEntries(UploadData));
  close(UploadData);
  if Count=0 then Exit;
  Index:=Area;
  if Index<1 then begin
    Index:=getfilenum($65A);
    if Index=0 then Exit
  end;
  Reset(TFileEntries(UploadData));
  Seek(TFileEntries(UploadData),Index-1);
  Read(TFileEntries(UploadData),Entry);
  close(UploadData);
  FileDetails(Entry,True);
  Write(Txt($FAC))
end;

function IsValidator: Boolean;
begin
  IsValidator:=check_ACS(CurrentUser,StatusBaud,Setup.BBSNode,TimeLeft,CurrentFileConference.AdminAccess)
                    or issysop(22)
end;

procedure typefile;
var
  Index: Integer;
  Entry: FileRec;
  FileName: String[80];
  F: File;
  Spare: Word;
  I, BytesRead: Word;
  Buffer: array[1..512] of Char;
  Directory, Stem, Extension: String;
begin
  Reset(TFileEntries(UploadData));
  Index:=FileSize(TFileEntries(UploadData));
  close(UploadData);
  if Index=0 then Exit;
  Index:=getfilenum($65C);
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
  Write(Txt5($FAE,Entry.FileName,Entry.SentBy,StrInt(Entry.Points),
          datestr(Entry.When),strlong(Entry.FileSize)));
  if IsImage(Entry.FileName) then
    Write(Txt1($FB0,ImageRes(Entry.Path+Entry.FileName)));
  Write(Txt($FB2));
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
  Write(Txt($FB4))
end;

function CanDownload(Rec: FileRec): Boolean;
var Spare: array[1..258] of Byte;
begin
  CanDownload:=True;
  if not exist(Rec.Path+Rec.FileName) then begin
    Write(Txt($F0A));
    CanDownload:=False;
    Exit
  end;
  if IsAuthor then begin
    CanDownload:=True;
    Exit
  end;
  if Rec.NewFile and not IsValidator and not issysop(27) then begin
    Write(Txt($F0C));
    CanDownload:=False;
    Exit
  end;
  if (Length(Rec.Private)>0) and not match(Rec.Private,CurrentUser.Handle) and not issysop(19) then begin
    Write(Txt($F12));
    CanDownload:=False;
    Exit
  end;
  if (Length(Rec.DlPw)>0) and Setup.Files_Password then begin
    CheckSysopPw:=True;
    writestr(Txt1($F10,Rec.FileName)+'*');
    CheckSysopPw:=False;
    CanDownload:=False;
    if LastInput='' then Exit
    else if not match(LastInput,Rec.DlPw) then Exit
    else CanDownload:=True
  end
end;

procedure PayUploader(Entry: FileRec; Points: Integer);
var
  User: UserRec;
  Index: Integer;
begin
  Index:=FindUserNumber(Entry.SentBy);
  if Index<1 then Write(Txt($D22))
  else begin
    Reset(UFile);
    Seek(UFile,Index);
    Read(UFile,User);
    User.CommPoints:=User.CommPoints+Points;
    Seek(UFile,Index);
    Write(UFile,User);
    close(UFile);
    Write(Txt2($D24,StrInt(Points),User.Handle));
    NotifyUserID(#6+OnlineName+';'+Entry.FileName+';'+datestr(now),User.UserID);
    NotifyUserID(#5+StrInt(Points),User.UserID)
  end
end;

procedure ViewArchive(Area: Integer);
var
  Index: Integer;
  Entry: FileRec;
  SparePath: String[127];
  FileName: String[80];
  Spare: array[1..8] of Byte;
  Format: Char;
  Directory, Stem, Extension: String;
begin
  Reset(TFileEntries(UploadData));
  Index:=FileSize(TFileEntries(UploadData));
  close(UploadData);
  if Index=0 then Exit;
  if Area<1 then begin
    Index:=getfilenum($659);
    if Index=0 then Exit
  end else Index:=Area;
  Reset(TFileEntries(UploadData));
  Seek(TFileEntries(UploadData),Index-1);
  Read(TFileEntries(UploadData),Entry);
  close(UploadData);
  if not IsValidator and (Length(Entry.Private)>1) and not match(Entry.Private,CurrentUser.Handle) then begin
    Write(Txt($FA0));
    Exit
  end;
  FileName:=Entry.Path+Entry.FileName;
  FSplit(UpString(FileName),Directory,Stem,Extension);
  Write(Txt($FA2));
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
    Write(Txt($FA4));
    if GetYN(True) then begin
      writestr(Txt($FA6)+'*');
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
  Write(Txt($FA8))
end;

function DirAllowed(Dir: TImagePath): Boolean;
var
  F: Text;
  Line: String;
  MatchSubdirectory, Found: Boolean;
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
          Write(Txt($F00))
        end
      end else if Line=Dir then begin
        Found:=True;
        Write(Txt($F00))
      end
    until Eof(F) or Found;
    close(F);
    TextClose(F);
    if Found then DirAllowed:=False
  end
end;

function AreaAllowed(Index: Byte): Boolean;
var
  Area: AreaRec;
  Error: Word;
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

procedure GetDestination(var Entry: TXferEntry; UseDefault: Boolean);
var
  Area: AreaRec;
  Directory: String[80];
  Stem: String[8];
  Extension: String[3];
  DefaultArea, Allowed, Index: Integer;
  Error: Word;
  Done: Boolean;

  procedure ListUploadAreas;
  var
    I: Integer;
    Error: Word;
    F: File;
    FileCount: Integer;
    Spare: Word;
  begin
    FSplit(CurrentFileConference.DataFile,Directory,Stem,Extension);
    if exist(Directory+Stem+'XAU') then printfile(Directory+Stem+'XAU')
    else begin
      Write(Txt($102C));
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
            Write(Txt5($102E,StrInt(I),Area.Name,StrInt(FileCount),'',''));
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
    writestr(Txt2($1031,Entry.Rec.FileName,StrInt(UploadArea))+'*');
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

procedure listareas;
var
  Area: AreaRec;
  I: Integer;
  Error: Word;
  F: File;
  FileCount: Integer;
  Spare: Byte;
  Listed: Byte;
  Detailed: Boolean;
  Directory, Stem, Extension: String;

  procedure ListHeading;
  begin
    if Detailed then Write(Txt($FBC))
    else Write(Txt($FBA))
  end;

  procedure ListSeparator;
  begin
    Write(Txt($FBE))
  end;

begin
  FSplit(CurrentFileConference.DataFile,Directory,Stem,Extension);
  if exist(Directory+Stem+'.XAL') then printfile(Directory+Stem+'.XAL')
  else begin
    Write(Txt($FB6));
    Write(Txt($FB8));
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
          Write(Txt5($100E,StrInt(I),Area.Name,StrInt(FileCount),'',''));
          if Area.Upload then Write(Txt($1010)) else Write(Txt($1011));
          if Area.Download then Write(Txt($1012)) else Write(Txt($1013));
          if Area.NoRatio then Write(Txt($1014)) else Write(Txt($1015));
          if Area.FreeArea then Write(Txt($1016)) else Write(Txt($1017));
          if IsValidator then begin
            if Area.SlowDrive then Write(Txt($1018)) else Write(Txt($1019));
            if Area.ScanThisArea then Write(Txt($101A)) else Write(Txt($101B));
            if Area.ScanAllAreas then Write(Txt($101C)) else Write(Txt($101D));
            if Area.ImportDiz then Write(Txt($101E)) else Write(Txt($101F));
            if Area.AskAboutDiz then Write(Txt($1020)) else Write(Txt($1021))
          end;
          Write(Txt($1022))
        end else begin
          Write(Txt5($1024,StrInt(I),Area.Name,StrInt(FileCount),'',''));
          if Listed mod 2=0 then Write(Txt($1025))
          else Write(Txt($1026))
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

function getareanum: Integer;
var
  Response: TShortFileName;
  Index: Integer;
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
      writestr(Txt1($FC0,StrInt(NumAreas))+'*');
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
    Write(Txt($FC2));
    if issysop(20) and makearea then getareanum:=NumAreas
  end
end;

procedure getarea;
var
  Index: Integer;
begin
  Index:=getareanum;
  if Index<>0 then setarea(Index);
  Write(Txt2($FC4,StrInt(CurArea),ActiveArea.Name))
end;

procedure EditArea(var Area: AreaRec);
var
  Draft: AreaRec;
  Done: Boolean;
  Choice: Char;
  Spare: array[1..768] of Byte;
  Error: Word;

  procedure ShowField(Field: Byte);
  var
    Letter: Char;
  begin
    if Field>5 then Exit;
    ansigotoxy(1,Field+8);
    ansiclreol;
    Letter:=Chr(Field+64);
    case Field of
      1: Write(Txt2($6EA,Letter,Draft.Name));
      2: if issysop(6) then Write(Txt2($6EC,Letter,Draft.XmodemDir))
         else Write(Txt2($6EC,Letter,'< Classified >'));
      3: Write(Txt2($6EE,Letter,Draft.DataName));
      4: Write(Txt2($6F2,Letter,Draft.AccessCode));
      5: begin
        Write(Txt1($6F6,Letter));
        if Draft.SlowDrive then Write(Txt($866));
        if Draft.Upload then Write(Txt($869));
        if Draft.Download then Write(Txt($86B));
        if Draft.NoRatio then Write(Txt($86E));
        if Draft.FreeArea then Write(Txt($871));
        if Draft.ScanThisArea then Write(Txt($874));
        if Draft.ScanAllAreas then Write(Txt($877));
        if Draft.ImportDiz then Write(Txt($87A));
        if Draft.AskAboutDiz then Write(Txt($87D))
      end
    end;
    Writeln
  end;

  procedure ShowEditor;
  var
    I: Byte;
  begin
    Write(Txt($6FE));
    for I:=1 to 7 do ShowField(I);
    Write(Txt1($6F8,'S'));
    Write(Txt1($6FA,'Q'))
  end;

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
              Write(Txt1($ED0,Draft.XmodemDir));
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
        Write(Txt($700));
        Draft.SlowDrive:=GetYN(Draft.SlowDrive);
        ansigotoxy(1,Field+12);
        ansiclreol;
        Write(Txt($702));
        Draft.Upload:=GetYN(Draft.Upload);
        ansigotoxy(1,Field+12);
        ansiclreol;
        Write(Txt($704));
        Draft.Download:=GetYN(Draft.Download);
        if Draft.Download then begin
          ansigotoxy(1,Field+12);
          ansiclreol;
          Write(Txt($706));
          Draft.NoRatio:=GetYN(Draft.NoRatio);
          ansigotoxy(1,Field+12);
          ansiclreol;
          Write(Txt($708));
          Draft.FreeArea:=GetYN(Draft.FreeArea)
        end else begin
          Draft.FreeArea:=False;
          Draft.NoRatio:=False
        end;
        ansigotoxy(1,Field+12);
        ansiclreol;
        Write(Txt($70A));
        Draft.ScanThisArea:=GetYN(Draft.ScanThisArea);
        if Draft.Upload then begin
          ansigotoxy(1,Field+12);
          ansiclreol;
          Write(Txt($70C));
          Draft.ScanAllAreas:=GetYN(Draft.ScanAllAreas)
        end else begin
          Draft.ScanAllAreas:=False;
          Draft.ImportDiz:=False;
          Draft.AskAboutDiz:=False
        end;
        ansigotoxy(1,Field+12);
        ansiclreol;
        Write(Txt($70E));
        Draft.ImportDiz:=GetYN(Draft.ImportDiz);
        if Draft.ImportDiz then begin
          ansigotoxy(1,Field+12);
          ansiclreol;
          Write(Txt($710));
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
    writestr(Txt($712)+'*');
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
        Write(Txt($714));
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

function makearea: Boolean;
var
  Index, Count: Integer;
  Error: Word;
  Spare: array[1..82] of Byte;
  Area: AreaRec;
  OriginalArea: Integer;
begin
  makearea:=False;
  Write(Txt($F02));
  if GetYN(False) then begin
    Index:=NumAreas+1;
    Count:=NumAreas;
    OriginalArea:=CurArea;
    CurArea:=Index;
    writestr(Txt($F04)+'*');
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
      Write(Txt1($ED0,Area.XmodemDir));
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
    if IOResult=0 then Write(Txt($F06))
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

procedure setarea(Mode: Integer);
var
  Error: Word;
  Area: AreaRec;
begin
  if (NumAreas<Mode) or (Mode<1) then begin
    Write(Txt($F08));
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
      Write(Txt($F08))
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

procedure fileareadummy;
var I: Integer;
begin
  I:=0
end;

end.
