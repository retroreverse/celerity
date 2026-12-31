{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit GENSUBS;
{General string, date, file, and session helpers.}

interface

uses Crt, Dos, Vars;

type upstr = string[128];

function strint(Value : Integer) : String;
function strword(Value: Word): String;
function streal(Value: Real): String;
function strlong(Value: LongInt): String;
function PipeLength(S: String): Byte;
function valu(S: String): Integer;
function longvalu(S: String): LongInt;
function now: LongInt;

function timestr(Stamp: LongInt): String;
function timestr24(Stamp: LongInt): String;
function timeval(S: String): LongInt;
function datestr(Stamp: LongInt): String;
function dateval(S: String): LongInt;

function datepart(Stamp: LongInt): LongInt;
function withintime(StartTime, EndTime: String): Boolean;
function upstring (s:upstr):upstr;

function lowcasechar(C: Char): Char;

function lowcase(S: UpStr): UpStr;

type
  NodePath = String[79];

function capitalize(S: String): String;
function match(Left, Right: UpStr): Boolean;
function exist(Filename: String): Boolean;

function filetime(FileName: String): LongInt;
procedure addexitproc(P: Pointer);
procedure doneexitproc;

function BaudRate(Index : Integer) : LongInt;

function baudinmask(Baud: LongInt; Mask: Word): Boolean;

function baudallowed(Baud, LowMask, HighMask: LongInt): Boolean;

function dotline: String;

function blankline: String;
procedure changedir(Path: NodePath);
procedure killfile(FileName: String);
procedure killfiles(Path: String);

procedure killdir(Path: String);
function trim(S: String): String;

function stripctrl(S: String): String;

function rempipe(S: String): String;

function commastr(S: String): String;
function validfilename(Name: String): Boolean;

var
  ExitStack: array[1..25] of Pointer;  { Exit stack table }
  ExitStackDepth: Integer;  { Exit stack depth in GENSUBS }

function packdatetime(var DT: DateTime): LongInt;
function setbitl(Mask, Bit: LongInt; SetBit: Boolean): LongInt;
function timepart(Stamp: LongInt): LongInt;
procedure parse3(S: String; var First, Second, Third: Word);
function bitset(Mask, Bit: LongInt): Boolean;
procedure findfile(Path: DirStr; FileName: String; var FoundPath: DirStr);
function flagset(Bit, Mask: LongInt): Boolean;
function devicename(Name: String): Boolean;
procedure setflag(Bit: LongInt; SetBit: Boolean; var Mask: LongInt);
function padpipe(S: String; Width: Byte; Pad: Char): String;
function validtime(S: String): Boolean;
function baudbit(Baud: LongInt): LongInt;
function abbreviate(Title: String; Width: Byte): String;
function systemname: String;
function stripcomment(S: String): String;
function keyvalue(Key, Line: String): String;
function ResetFile(var f:file; size:word; mode:byte):word;
function timer: Integer;
function timeon : Integer;
function TimeLeft : Integer;
procedure settimeleft(Minutes: Integer);
function GetRatio: Integer;
function GetPCR: Integer;
function GetUDR: Integer;
function isdigit(C: Char): Boolean;
function parsepath(Path: String): String;
function direxist(Path: String): Boolean;
function sizeoffile(FileName: String): LongInt;
function timeontoday: Integer;
procedure copylog(S: String);
function getext(Path: String): String;
function copyfile(SourceName, DestName: String; ReplaceExisting, MoveFile: Boolean): Boolean;
procedure gensubsdummy;

const
  TimeSuffix: array[Boolean] of String[2] = ('am', 'pm');

const
  InvalidFileChars: set of Char = [#0..#32, #34, #42..#44, #47, #58..#63, #91..#93, #124, #127..#255];

implementation

{ Format an integer as text. }
function strint(Value : Integer) : String;
var S : String;
begin
  Str(Value,S);
  strint:=S
end;

{ Format an unsigned word as text. }
function strword(Value: Word): String;
var S: String;
begin
  Str(Value,S);
  strword:=S
end;

{ Format a real number as text. }
function streal(Value: Real): String;
var Text: String;  { Text for streal }
begin
  Str(Value:0:0,Text);
  streal:=Text
end;

{ Format a long integer as text. }
function strlong(Value: LongInt): String;
var
  Text: String;  { Text for strlong }
begin
  Str(Value,Text);
  strlong:=Text
end;

{ Compute the text length accounting for pipe codes. }
function PipeLength(S: String): Byte;
var Count, I: Word;  { Count and i for PipeLength }
begin
  Count:=0;
  for I:=1 to Length(S) do begin
    if S[I]<#28 then Dec(Count);
    if S[I]<>'|' then Inc(Count)
    else if (I<Length(S)) and (S[I+1]<>'|') then Dec(Count)
    else Inc(Count)
  end;
  PipeLength:=Count
end;

{ Parse a decimal integer from text. }
function valu(S: String): Integer;
var
  UnusedBefore: Integer;  { Reserved storage }
  Error: Integer;  { Error status }
  UnusedAfter: Integer;  { Reserved storage }
  Number: Real;  { Number for valu }
begin
  valu:=0;
  if S='' then Exit;
  if not (S[1] in ['-','0'..'9']) then Exit;
  if Length(S)>5 then Exit;
  Val(S,Number,Error);
  if Error<>0 then Exit;
  if (Number<=32767) and (Number>=-32767) then
    valu:=Round(Number)
end;

{ Parse a long integer from text. }
function longvalu(S: String): LongInt;
var Unused: array[1..8] of Byte;
    Error: Integer;  { Error status }
    Number: Real;  { Number for longvalu }
begin
  longvalu:=-1;
  if Length(S)=0 then Exit;
  if not (S[1] in ['-','0'..'9']) then Exit;
  if Length(S)>10 then Exit;
  Val(S,Number,Error);
  longvalu:=Round(Number);
  if Error<>0 then Exit;
  longvalu:=Round(Number)
end;

{ Return Stamp after calling PackTime. }
function packdatetime(var DT: DateTime): LongInt;
var Stamp: LongInt;  { Stamp for packdatetime }
begin
  PackTime(DT,Stamp);
  packdatetime:=Stamp
end;

{ Return PackedStamp after calling GetTime. }
function now: LongInt;
var
  Stamp: DateTime;  { Stamp for now }
  Ignored: Word;  { Ignored for now }
  PackedStamp: LongInt;  { Packed stamp for now }
begin
  GetTime(Stamp.Hour, Stamp.Min, Stamp.Sec, Ignored);
  GetDate(Stamp.Year, Stamp.Month, Stamp.Day, Ignored);
  PackTime(Stamp, PackedStamp);
  now := PackedStamp
end;

{ Format the time for display. }
function timestr(Stamp: LongInt): String;
var H: Integer;
    MinuteText: String;  { Minute text from strint }
    DT: DateTime;  { Dt for timestr }
    Suffix: String[2];  { Suffix for timestr }
begin
  UnpackTime(Stamp,DT);
  Suffix:=TimeSuffix[DT.Hour>11];
  H:=DT.Hour;
  if H=0 then H:=12
  else if H>12 then H:=H-12;
  MinuteText:=strint(DT.Min);
  if DT.Min<10 then MinuteText:='0'+MinuteText;
  timestr:=strint(H)+':'+MinuteText+' '+Suffix
end;

{ Update MinuteText during timestr24. }
function timestr24(Stamp: LongInt): String;
var H: Integer;
    MinuteText: String;  { Minute text from strint }
    DT: DateTime;  { Dt for timestr24 }
begin
  UnpackTime(Stamp,DT);
  H:=DT.Hour;
  MinuteText:=strint(DT.Min);
  if DT.Min<10 then MinuteText:='0'+MinuteText;
  timestr24:=strint(H)+':'+MinuteText
end;

{ Format the date for display. }
function datestr(Stamp: LongInt): String;
var DT: DateTime;  { Dt for datestr }

  { Format a two-digit date or time component. }
  function TwoDigits(S: String): String;
  begin
    if Length(S)=1 then S:='0'+S;
    TwoDigits:=S
  end;

begin
  UnpackTime(Stamp,DT);
  datestr:=TwoDigits(strint(DT.Month))+'/'+TwoDigits(strint(DT.Day))+'/'+strint(DT.Year-1900)
end;

{ Extract the time component of the timestamp. }
function timepart(Stamp: LongInt): LongInt;
begin
  timepart:=Stamp and $FFFF
end;

{ Extract the date component of the timestamp. }
function datepart(Stamp: LongInt): LongInt;
begin
  datepart:=Stamp and LongInt($FFFF0000)
end;

{ Update Position during parse3. }
procedure parse3(S: String; var First, Second, Third: Word);
var Position: Integer;  { Position for parse3 }

  { Read number and update Digits. }
  procedure ReadNumber(var Number: Word);
  var Digits: String;  { Digits for ReadNumber }
  begin
    Digits:='';
    while (Position<=Length(S)) and (S[Position] in ['0'..'9']) do begin
      Digits:=Digits+S[Position];
      Inc(Position)
    end;
    if Length(Digits)=0 then Number:=0 else Number:=valu(Digits);
    if Length(S)>Position then Position:=Position+1
  end;

begin
  Position:=1;
  ReadNumber(First);
  ReadNumber(Second);
  ReadNumber(Third)
end;

{ Update Suffix and DT.Hour during timeval. }
function timeval(S: String): LongInt;
var HourValue, Unused: Word;  { Hour value and unused for timeval }
    Suffix: Char;  { Suffix for timeval }
    DT: DateTime;  { Dt for timeval }
begin
  UnpackTime(0,DT);
  parse3(S,HourValue,DT.Min,Unused);
  Suffix:=UpCase(S[Length(S)-1]);
  DT.Hour:=HourValue;
  if DT.Hour=12 then begin
    if Suffix='P' then begin end else DT.Hour:=0
  end else if Suffix='P' then DT.Hour:=DT.Hour+12;
  if DT.Hour=24 then DT.Hour:=0;
  timeval:=timepart(packdatetime(DT))
end;

{ Update DT.Hour and DT.Min during dateval. }
function dateval(S: String): LongInt;
var DT: DateTime;  { Dt for dateval }
begin
  UnpackTime(0,DT);
  DT.Hour:=0;
  DT.Min:=0;
  DT.Sec:=0;
  parse3(S,DT.Month,DT.Day,DT.Year);
  if (DT.Year<100) and (DT.Year>0) then DT.Year:=DT.Year+1900;
  dateval:=datepart(packdatetime(DT))
end;

{ Update Current and First during withintime. }
function withintime(StartTime, EndTime: String): Boolean;
var Current, First, Last: Integer;  { Current, first and last for withintime }
begin
  Current:=timeval(timestr(now));
  First:=timeval(StartTime);
  Last:=timeval(EndTime);
  if First<=Last then withintime:=(Current>=First) and (Current<=Last)
  else withintime:=(Current>=Last) or (Current<=First)
end;

{ Convert letters in the supplied string to uppercase. }
function upstring (s:upstr):upstr;
var cnt:word;
begin
  for cnt:=1 to length(s) do s[cnt]:=upcase(s[cnt]);
  upstring:=s
end;

{ Convert one character to lowercase. }
function lowcasechar(C: Char): Char;
begin
  if (C>'@') and (C<'[') then lowcasechar:=Chr(Ord(C)+32)
  else lowcasechar:=C
end;

{ Convert the string to lowercase. }
function lowcase(S: UpStr): UpStr;
var I: Word;
begin
  for I:=1 to Length(S) do
    if (S[I]>'@') and (S[I]<'[') then S[I]:=Chr(Ord(S[I])+32);
  lowcase:=S
end;

{ Capitalize the supplied text. }
function capitalize(S: String): String;
var I: Integer;
begin
  S:=lowcase(S);
  S[1]:=UpCase(S[1]);
  for I:=Length(S) downto 2 do
    if S[I-1] in [' ', '-', '/', '\'] then S[I]:=UpCase(S[I]);
  capitalize:=S
end;

{ Evaluate match using UpString and Left. }
function match(Left, Right: UpStr): Boolean;
var Unused: Integer;
begin
  if UpString(Left)=UpString(Right) then match:=True
  else match:=False
end;

{ Call Intr from devicename. }
function devicename(Name: String): Boolean;
var F: File;  { File opened using Name }
    Handle: Integer absolute F;  { Handle for devicename }
    R: Registers;  { R for devicename }
begin
  devicename:=False;
  Assign(F,Name);
  Reset(F);
  if IOResult<>0 then Exit;
  R.BX:=Handle;
  R.AX:=17408;
  Intr($21,R);
  devicename:=(R.DX and 128)=128;
  Close(F)
end;

{ Check whether the named file exists. }
function exist(Filename: String): Boolean;
var
  Info: SearchRec;  { Working SearchRec record }
begin
  FindFirst(Filename, AnyFile, Info);
  exist := DosError = 0
end;

{ Return Info.Time after calling FindFirst. }
function filetime(FileName: String): LongInt;
var Info: SearchRec;  { Working SearchRec record }
begin
  FindFirst(FileName, AnyFile, Info);
  filetime:=Info.Time
end;

{ Add exitproc. }
procedure addexitproc(P: Pointer);
begin
  Inc(ExitStackDepth);
  if ExitStackDepth>25 then begin
    WriteLn('Too many exit procedures');
    Halt(255)
  end else begin
    ExitStack[ExitStackDepth]:=ExitProc;
    ExitProc:=P
  end
end;

{ Update ExitProc during doneexitproc. }
procedure doneexitproc;
begin
  ExitProc:=ExitStack[ExitStackDepth];
  Dec(ExitStackDepth)
end;

{ Return the current communication speed. }
function BaudRate(Index : Integer) : LongInt;
begin
  case Index of
    0: BaudRate:=115200;
    1: BaudRate:=57600;
    2: BaudRate:=38400;
    3: BaudRate:=19200;
    4: BaudRate:=9600;
    5: BaudRate:=4800;
    6: BaudRate:=2400;
    7: BaudRate:=1200;
    8: BaudRate:=300;
  end
end;

{ Map the baud rate to its flag bit. }
function baudbit(Baud: LongInt): LongInt;
begin
  baudbit:=65535;
  if Baud=300 then baudbit:=1;
  if Baud=1200 then baudbit:=2;
  if Baud=2400 then baudbit:=4;
  if Baud=4800 then baudbit:=8;
  if Baud=7200 then baudbit:=16;
  if Baud=9600 then baudbit:=32;
  if Baud=12000 then baudbit:=64;
  if Baud=14400 then baudbit:=128;
  if Baud=16800 then baudbit:=256;
  if Baud=19200 then baudbit:=512;
  if Baud=21600 then baudbit:=1024;
  if Baud=24000 then baudbit:=2048;
  if Baud=26400 then baudbit:=4096;
  if Baud=28800 then baudbit:=8192;
  if Baud=31200 then baudbit:=16384;
  if Baud=33600 then baudbit:=32768;
  if Baud=38400 then baudbit:=65536;
  if Baud=57600 then baudbit:=131072;
  if Baud=115200 then baudbit:=262144;
  if Baud=128000 then baudbit:=524288;
  if Baud=144000 then baudbit:=1048576;
  if Baud=230400 then baudbit:=2097152
end;

{ Update Baud during baudinmask. }
function baudinmask(Baud: LongInt; Mask: Word): Boolean;
begin
  if Baud=300 then Baud:=4096;
  if Baud=1200 then Baud:=2048;
  if Baud=2400 then Baud:=1024;
  if Baud=4800 then Baud:=512;
  if Baud=7200 then Baud:=256;
  if Baud=9600 then Baud:=128;
  if Baud=12000 then Baud:=64;
  if Baud=14400 then Baud:=32;
  if Baud=16800 then Baud:=16;
  if Baud=19200 then Baud:=8;
  if Baud=38400 then Baud:=4;
  if Baud=57600 then Baud:=2;
  if Baud=115200 then Baud:=1;
  baudinmask:=(Mask and (Mask and Baud))=Baud
end;

{ Update Mask and Baud during baudallowed. }
function baudallowed(Baud, LowMask, HighMask: LongInt): Boolean;
var Mask: LongInt;  { Mask for baudallowed }
begin
  Mask:=(HighMask shl 11) or LowMask;
  Baud:=baudbit(Baud);
  baudallowed:=((Baud and Mask) and Mask)=Baud
end;

{ Draw a dotted separator. }
function dotline: String;
var I: Integer;
    S: String;
begin
  S:='';
  for I:=1 to 80 do S:=S+'.';
  dotline:=S
end;

{ Output an empty line. }
function blankline: String;
var I: Integer;
    S: String;
begin
  S:='';
  for I:=1 to 80 do S:=S+' ';
  blankline:=S
end;

{ Change directory and update Path. }
procedure changedir(Path: NodePath);
begin
  if Path[Length(Path)]='\' then Path:=Copy(Path,1,Length(Path)-1);
  ChDir(Path)
end;

{ Remove the named file. }
procedure killfile(FileName: String);
var
  F: File;  { File opened using FileName }
begin
  if exist(FileName) then begin
    Assign(F,FileName);
    Erase(F)
  end
end;

{ Update Pattern during killfiles. }
procedure killfiles(Path: String);
var Info: SearchRec;  { Working SearchRec record }
    Pattern: String;  { Pattern for killfiles }
begin
  Pattern:=Path+'*.*';
  FindFirst(Pattern,$17,Info);
  if (DosError<>0) and (DosError<>18) then WriteLn('Error locating ',Path)
  else
    while DosError=0 do begin
      if Info.Attr and Directory=0 then killfile(Path+Info.Name);
      FindNext(Info)
    end
end;

{ Update Pattern during killdir. }
procedure killdir(Path: String);
var UnusedSearchData: array[1..20] of Byte;  { Reserved storage }
    Info: SearchRec;  { Working SearchRec record }
    Pattern: UpStr;  { Pattern for killdir }
    Unused, Count: Integer;  { Reserved storage }
    UnusedPath: String;  { Reserved storage }
begin
  WriteLn('Killing Directory ',Path);
  Pattern:=Path+'*.*';
  Count:=0;
  FindFirst(Pattern,AnyFile,Info);
  if (DosError<>0) and (DosError<>18) then WriteLn('Error locating ',Path)
  else
    while DosError=0 do begin
      if (Info.Attr=Directory) and (Info.Name<>'.') and (Info.Name<>'..') then begin
        killdir(Path+Info.Name+'\');
        RmDir(Path+Info.Name)
      end else if Info.Attr and Directory=0 then killfile(Path+Info.Name);
      FindNext(Info)
    end
end;

{ Remove surrounding spaces. }
function trim(S: String): String;
var I, First, Last: Integer;  { I, first and last for trim }
begin
  I:=1;
  while S[I]=' ' do Inc(I);
  First:=I;
  I:=Length(S);
  while S[I]=' ' do Dec(I);
  Last:=I;
  trim:=Copy(S,First,Last-First+1)
end;

{ Return ResultText. }
function stripctrl(S: String): String;
var I: Integer;
    ResultText: String;  { Result text for stripctrl }
begin
  ResultText:='';
  for I:=1 to Length(S) do
    if S[I]>#27 then ResultText:=ResultText+S[I];
  stripctrl:=ResultText
end;

{ Return ResultText. }
function rempipe(S: String): String;
var I: Integer;
    ResultText: String;  { Result text for rempipe }
begin
  ResultText:='';
  for I:=1 to Length(S) do
    if S[I]<>'|' then ResultText:=ResultText+S[I]
    else Inc(I);
  rempipe:=ResultText
end;

{ Return ResultText. }
function commastr(S: String): String;
var ResultText: String;  { Result text for commastr }
    GroupSize, I: Integer;  { Group size and i for commastr }
begin
  ResultText:='';
  GroupSize:=0;
  for I:=Length(S) downto 1 do begin
    Inc(GroupSize);
    ResultText:=S[I]+ResultText;
    if GroupSize=3 then begin
      GroupSize:=0;
      if I<>1 then ResultText:=','+ResultText
    end
  end;
  commastr:=ResultText
end;

{ Update Dot during validfilename. }
function validfilename(Name: String): Boolean;
var I, Unused: Integer;  { I and unused for validfilename }
    C: Char;
    Dot: Boolean;  { Dot flag for validfilename }
begin
  validfilename:=False;
  Dot:=False;
  if (Length(Name)>12) or (Length(Name)<1) then Exit;
  for I:=1 to Length(Name) do begin
    C:=UpCase(Name[I]);
    if C in InvalidFileChars then Exit;
    if C='.' then begin
      if Dot then Exit;
      Dot:=True;
      if (I<Length(Name)-3) or (I=1) then Exit
    end
  end;
  if Length(Copy(Name,1,Pos('.',Name)-1))>8 then Exit;
  if (Pos('.',Name)=0) and (Length(Name)>8) then Exit;
  validfilename:=not devicename(Name);
  if UpString(Name)='USERS' then validfilename:=False;
  if Pos('$CLOCK',UpString(Name))>0 then validfilename:=False;
  if Name[1]='-' then validfilename:=False
end;

{ Return Mask. }
function setbitl(Mask, Bit: LongInt; SetBit: Boolean): LongInt;
begin
  if SetBit then Mask:=(LongInt(1) shl Bit) or Mask
  else Mask:=(-1-(LongInt(1) shl Bit)) and Mask;
  setbitl:=Mask
end;

{ Update Bit during bitset. }
function bitset(Mask, Bit: LongInt): Boolean;
begin
  Bit:=LongInt(1) shl Bit;
  bitset:=((Bit and Mask) and Mask)=Bit
end;

{ Find file using FindFirst. }
procedure findfile(Path: DirStr; FileName: String; var FoundPath: DirStr);
var Info: SearchRec;  { Working SearchRec record }
begin
  if Length(FoundPath)=0 then Exit;
  FindFirst(Path+'*.*',AnyFile,Info);
  while DosError=0 do begin
    if (Info.Attr=Directory) and (Info.Name<>'.') and (Info.Name<>'..') then
      findfile(Path+Info.Name+'\',FileName,FoundPath)
    else if UpString(Info.Name)=UpString(FileName) then begin
      FoundPath:=Path;
      Exit
    end;
    FindNext(Info)
  end
end;

{ Update Bit during flagset. }
function flagset(Bit, Mask: LongInt): Boolean;
begin
  Bit:=LongInt(1) shl (Bit-1);
  flagset:=((Mask and Bit) and Mask)=Bit
end;

{ Set flag and update Mask. }
procedure setflag(Bit: LongInt; SetBit: Boolean; var Mask: LongInt);
begin
  if SetBit then Mask:=(LongInt(1) shl (Bit-1)) or Mask
  else Mask:=(-1-(LongInt(1) shl (Bit-1))) and Mask
end;

{ Return ResultText. }
function padpipe(S: String; Width: Byte; Pad: Char): String;
var ResultText, Unused: String;  { Result text and unused for padpipe }
begin
  ResultText:=S;
  while PipeLength(ResultText)<Width do ResultText:=ResultText+Pad;
  if PipeLength(ResultText)>Width then
    while PipeLength(ResultText)>Width do
      ResultText:=Copy(ResultText,1,Length(ResultText)-1);
  padpipe:=ResultText
end;

{ Test for a decimal digit. }
function isdigit(C: Char): Boolean;
begin
  isdigit:=C in ['0'..'9']
end;

{ Check the time format. }
function validtime(S: String): Boolean;
var First, Second: Char;  { First and second for validtime }

  { Fetch the next character. }
  function NextChar: Char;
  begin
    if Length(S)=0 then NextChar:='?'
    else begin
      NextChar:=S[1];
      Delete(S,1,1)
    end
  end;

begin
  validtime:=False;
  First:=NextChar;
  Second:=NextChar;
  if not isdigit(First) then Exit;
  if Second='/' then begin
    if First='0' then Exit
  end else begin
    if First>'1' then Exit;
    if not isdigit(Second) then Exit;
    if (Second>'2') and (First='1') then Exit;
    Second:=NextChar;
    if Second<>'/' then Exit
  end;
  First:=NextChar;
  Second:=NextChar;
  if Second='/' then begin
    if First='0' then Exit
  end else begin
    if First>'3' then Exit;
    if not isdigit(Second) then Exit;
    if (First='3') and (Second>'1') then Exit;
    Second:=NextChar;
    if Second<>'/' then Exit
  end;
  if isdigit(NextChar) and isdigit(NextChar) then validtime:=True
end;

{ Shorten text for display. }
function abbreviate(Title: String; Width: Byte): String;
var S: String;
    Count: Byte;  { Index into Words }
    Words: array[1..10] of String[20];  { Words table for abbreviate }
    I, Unused, J: Byte;  { I, unused and j for abbreviate }
begin
  abbreviate:='';
  FillChar(Words,SizeOf(Words),0);
  Count:=0;
  S:=Title+' ';
  repeat
    Inc(Count);
    Words[Count]:=Copy(S,1,Pos(' ',S)-1);
    Delete(S,1,Pos(' ',S))
  until (Length(S)=0) or (Count=10);
  for I:=1 to Count do begin
    S:=Words[I];
    Words[I]:='';
    for J:=1 to Length(S) do
      if ((S[J]>'@') and (S[J]<'[')) or
         ((S[J]>'`') and (S[J]<'{')) or
         ((S[J]>'/') and (S[J]<':')) then Words[I]:=Words[I]+S[J]
  end;
  S:='';
  for I:=1 to Count do S:=S+Words[I];
  if Length(S)>Width then begin
    S:='';
    J:=(Width+Count-1) div Count;
    for I:=1 to Count do S:=S+Copy(Words[I],1,J);
    if Length(S)>Width then S:=Copy(S,1,Width)
  end;
  abbreviate:=S
end;

{ Return the system name. }
function systemname: String;
begin
  case Setup.SystemType of
    0: systemname:='Celerity';
    1: systemname:='CAE';
    2: systemname:='CAE/TAC';
    3: systemname:='Alacrity'
  end
end;

{ Return ResultText. }
function stripcomment(S: String): String;
var I: Integer; ResultText: String;
begin
  S:=trim(S);
  if Pos(';',S)<>0 then S:=Copy(S,1,Pos(';',S)-1);
  ResultText:='';
  for I:=1 to Length(S) do
    if S[I]<>#9 then ResultText:=ResultText+S[I];
  stripcomment:=ResultText
end;

{ Update Key and Start during keyvalue. }
function keyvalue(Key, Line: String): String;
var Start, I: Byte;  { Start and i for keyvalue }
    Value: String;  { Value for keyvalue }
begin
  Key:=UpString(Key);
  Start:=Pos(Key,Line);
  if (Start<>0) and (Length(Line)>Length(Key)) then I:=Start+Length(Key)
  else begin
    keyvalue:='';
    Exit
  end;
  Value:='';
  while (Line[I]<>',') and (I<=Length(Line)) do begin
    Value:=Value+Line[I];
    Inc(I)
  end;
  keyvalue:=trim(Value)
end;

{ Reset file and update oldmode. }
function ResetFile(var f:file; size:word; mode:byte):word;
var cnt:word;
    oldmode:byte;  { Mode to restore }
    e:word;
begin
  oldmode:=FileMode;
  FileMode:=mode;
  e:=IOResult;
  if size=0 then Reset(f,128)
  else Reset(f,size);
  e:=IOResult;
  cnt:=0;
  while (e=5) and (cnt<300) do begin
    Close(f);
    if size=0 then Reset(f,128)
    else Reset(f,size);
    e:=IOResult;
    Inc(cnt);
    Delay(100)
  end;
  FileMode:=oldmode;
  ResetFile:=e
end;

{ Call Intr from timer. }
function timer: Integer;
var Reg: Registers;  { Reg for timer }
begin
  Reg.AX:=$2C00;
  Intr($21, Reg);
  timer:=(Reg.CX shr 8)*60+(Reg.CX and $FF)
end;

{ Determine how long the caller has been online. }
function timeon : Integer;
begin
  timeon := (BiosTicks^ - LogonTime) div 1092;
end;

{ Compute AllowedTime - timeon for the caller. }
function TimeLeft : Integer;
begin
  TimeLeft := AllowedTime - timeon;
end;

{ Set timeleft and update AllowedTime. }
procedure settimeleft(Minutes: Integer);
begin
  AllowedTime:=timeon+Minutes
end;

{ Return Posts. }
function GetPCR: Integer;
var Posts, Calls: LongInt;  { Posts and calls for GetPCR }
begin
  Posts:=CurrentUser.Posts_all;
  Posts:=Posts*100;
  Calls:=CurrentUser.NumCalls;
  if Calls>0 then Posts:=Posts div Calls else Posts:=100;
  if Posts>999 then Posts:=999;
  GetPCR:=Posts
end;

{ Return Uploaded. }
function GetUDR: Integer;
var Uploaded, Downloaded: LongInt;  { Uploaded and downloaded for GetUDR }
begin
  Uploaded:=CurrentUser.SpareLongs[16];
  Downloaded:=CurrentUser.SpareLongs[17] div 100;
  if Downloaded>0 then Uploaded:=Uploaded div Downloaded else Uploaded:=100;
  if Uploaded>999 then Uploaded:=999;
  GetUDR:=Uploaded
end;

{ Retrieve ratio. }
function GetRatio: Integer;
begin
  GetRatio:=Abs((GetPCR+GetUDR) div 2)
end;

{ Update Directory during parsepath. }
function parsepath(Path: String): String;
var Directory, Name, Extension: String;  { Directory, name and extension for parsepath }
begin
  FSplit(Path,Directory,Name,Extension);
  Directory:=UpString(Directory);
  parsepath:=Directory+Name+Extension;
  if Copy(Directory,1,Pos(':\',Directory)-1)='MAINDIR' then
    parsepath:=Setup.Main_Dir+
      Copy(Directory,Pos(':\',Directory)+2,Length(Directory)-Pos(':',Directory))+Name+Extension;
  if Copy(Directory,1,Pos(':\',Directory)-1)='TEMPDIR' then
    parsepath:=Setup.Temp_Dir+
      Copy(Directory,Pos(':\',Directory)+2,Length(Directory)-Pos(':',Directory))+Name+Extension;
  if Copy(Directory,1,Pos(':\',Directory)-1)='NODEDIR' then
    parsepath:=Setup.Node_Dir+
      Copy(Directory,Pos(':\',Directory)+2,Length(Directory)-Pos(':',Directory))+Name+Extension;
  if Copy(Directory,1,Pos(':\',Directory)-1)='MULTIDIR' then
    parsepath:=Setup.Multi_Dir+
      Copy(Directory,Pos(':\',Directory)+2,Length(Directory)-Pos(':',Directory))+Name+Extension;
  if Copy(Directory,1,Pos(':\',Directory)-1)='CONFDIR' then
    parsepath:=Setup.Conf_Dir+
      Copy(Directory,Pos(':\',Directory)+2,Length(Directory)-Pos(':',Directory))+Name+Extension;
  if Copy(Directory,1,Pos(':\',Directory)-1)='DATADIR' then
    parsepath:=Setup.Data_Dir+
      Copy(Directory,Pos(':\',Directory)+2,Length(Directory)-Pos(':',Directory))+Name+Extension;
  if Copy(Directory,1,Pos(':\',Directory)-1)='DISPLAYDIR' then
    parsepath:=Setup.Display_Dir+
      Copy(Directory,Pos(':\',Directory)+2,Length(Directory)-Pos(':',Directory))+Name+Extension;
  if Copy(Directory,1,Pos(':\',Directory)-1)='CELNETDIR' then
    parsepath:=Setup.CelNet_Dir+
      Copy(Directory,Pos(':\',Directory)+2,Length(Directory)-Pos(':',Directory))+Name+Extension;
  if Copy(Directory,1,Pos(':\',Directory)-1)='DOORDIR' then
    parsepath:=Setup.Door_Dir+
      Copy(Directory,Pos(':\',Directory)+2,Length(Directory)-Pos(':',Directory))+Name+Extension;
  if Copy(Directory,1,Pos(':\',Directory)-1)='AUDIODIR' then
    parsepath:=Setup.Audio_Dir+
      Copy(Directory,Pos(':\',Directory)+2,Length(Directory)-Pos(':',Directory))+Name+Extension;
  if Copy(Directory,1,Pos(':\',Directory)-1)='ARTDIR' then
    parsepath:=Setup.Art_Dir+
      Copy(Directory,Pos(':\',Directory)+2,Length(Directory)-Pos(':',Directory))+Name+Extension;
  if Copy(Directory,1,Pos(':\',Directory)-1)='LANGUAGEDIR' then
    parsepath:=Setup.Language_Dir+
      Copy(Directory,Pos(':\',Directory)+2,Length(Directory)-Pos(':',Directory))+Name+Extension;
  if Copy(Directory,1,Pos(':\',Directory)-1)='NEWUSERDIR' then
    parsepath:=Setup.NUU_Dir+
      Copy(Directory,Pos(':\',Directory)+2,Length(Directory)-Pos(':',Directory))+Name+Extension;
  if Copy(Directory,1,Pos(':\',Directory)-1)='MAILDIR' then
    parsepath:=Setup.Mail_Dir+
      Copy(Directory,Pos(':\',Directory)+2,Length(Directory)-Pos(':',Directory))+Name+Extension;
  if Copy(Directory,1,Pos(':\',Directory)-1)='SWAPDIR' then
    parsepath:=Setup.Swap_Dir+
      Copy(Directory,Pos(':\',Directory)+2,Length(Directory)-Pos(':',Directory))+Name+Extension
end;

{ Test whether DosError = 0. }
function direxist(Path: String): Boolean;
var Info: SearchRec;  { Working SearchRec record }
begin
  if Path[Length(Path)]='\' then Dec(Path[0]);
  FindFirst(Path, AnyFile, Info);
  direxist:=DosError=0
end;

{ Leave the caller state unchanged in this empty hook. }
procedure copylog(S: String);
var UnusedFile: File;  { Binary file handle for copylog }
    UnusedStatus: Integer;  { Reserved storage }
begin
end;

{ Return Info.Size after calling FindFirst. }
function sizeoffile(FileName: String): LongInt;
var Info: SearchRec;  { Working SearchRec record }
begin
  FindFirst(FileName, AnyFile, Info);
  if DosError=0 then sizeoffile:=Info.Size
  else sizeoffile:=-1
end;

{ Calculate today's accumulated online time. }
function timeontoday: Integer;
var
  T: Integer;
begin
  T := (BiosTicks^ - LogonTime) div 1092;
  if T < -100 then T:=T+1440;
  timeontoday:=T
end;

{ Retrieve extension using FSplit. }
function getext(Path: String): String;
var Dir, Name, Ext: String;  { Directory, name and extension for getext }
begin
  FSplit(Path,Dir,Name,Ext);
  getext:=Ext
end;

{ Copy file and update SourceName. }
function copyfile(SourceName, DestName: String; ReplaceExisting, MoveFile: Boolean): Boolean;
var SourceFile, DestFile: File;  { Binary file handle for copyfile }
    SourceSize, TotalWritten, Stamp: LongInt;  { Source size, total written and stamp for copyfile }
    BytesRead, BytesWritten: Word;  { Bytes read and bytes written for copyfile }
    Buffer: array[1..8098] of Byte;  { Data read from SourceFile }
    Dir, Name, Ext, UnusedPath: String;  { Directory, name, extension and unused path for copyfile }
    Error: Integer;  { Error status }
    Retries: Word;  { Retries for copyfile }
    OldMode: Byte;  { Mode to restore }
begin
  FSplit(SourceName,Dir,Name,Ext);
  SourceName:=Dir+Name+Ext;
  FSplit(DestName,Dir,Name,Ext);
  DestName:=Dir+Name+Ext;
  copyfile:=False;
  if UpString(SourceName)=UpString(DestName) then Exit;
  if not exist(SourceName) then Exit;
  if MoveFile and (UpCase(SourceName[1])=UpCase(DestName[1])) then begin
    Assign(SourceFile,SourceName);
    Rename(SourceFile,DestName);
    killfile(SourceName);
    copyfile:=True;
    copylog(DestName);
    Exit
  end;
  Assign(SourceFile,SourceName);
  Assign(DestFile,DestName);
  OldMode:=FileMode;
  FileMode:=2;
  Error:=IOResult;
  Reset(SourceFile,1);
  Error:=IOResult;
  Retries:=0;
  while (Error=5) and (Retries<300) do begin
    Close(SourceFile);
    Error:=IOResult;
    FileMode:=$22;
    Reset(SourceFile,1);
    Error:=IOResult;
    if Error<>0 then begin
      Close(SourceFile);
      Error:=IOResult;
      FileMode:=0;
      Reset(SourceFile,1);
      Error:=IOResult
    end;
    Delay(100);
    Inc(Retries)
  end;
  if Error<>0 then begin
    WriteLn(Usr,'Failed to open ',SourceName,' error ',Error);
    Exit
  end;
  FileMode:=OldMode;
  Rewrite(DestFile,1);
  SourceSize:=FileSize(SourceFile);
  TotalWritten:=0;
  if not ReplaceExisting then Write(#20'Copying ',SourceSize,' bytes...');
  repeat
    Write(Usr,#177#8);
    BlockRead(SourceFile,Buffer,SizeOf(Buffer),BytesRead);
    Write(Usr,#178#8);
    BlockWrite(DestFile,Buffer,BytesRead,BytesWritten);
    TotalWritten:=BytesWritten+TotalWritten
  until (BytesRead=0) or (BytesWritten<>BytesRead);
  GetFTime(SourceFile,Stamp);
  Close(SourceFile);
  WriteLn(Usr,' Done!');
  if FileSize(DestFile)=SourceSize then begin
    copyfile:=True;
    if MoveFile then killfile(SourceName);
    SetFTime(DestFile,Stamp);
    Close(DestFile);
    copylog(DestName)
  end else begin
    copyfile:=False;
    Close(DestFile);
    Erase(DestFile)
  end
end;

{ Provide a placeholder entry point for GENSUBS. }
procedure gensubsdummy;
var Unused: Integer;
begin
  Unused:=0
end;

begin
  ExitStackDepth:=0
end.
