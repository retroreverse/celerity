{$A-,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit ERRMSGS;
{ERRMSGS 1.20, copyright (c) 1989 by C.B. Falconer.
 The exit hook follows Forum EXITPROC.PAS. Celerity also logs the visible
 screen and a timestamp.}

interface

uses Dos;

const
  UnknownError: String[13] = 'Unknown error';
  Error1: String[25] = 'Invalid DOS function code';
  Error2: String[14] = 'File not found';
  Error3: String[14] = 'Path not found';
  Error4: String[19] = 'Too many open files';
  Error5: String[18] = 'File access denied';
  Error6: String[19] = 'Invalid file handle';
  Error8: String[17] = 'Not enough memory';
  Error10: String[19] = 'Invalid environment';
  Error11: String[14] = 'Invalid format';
  Error12: String[24] = 'Invalid file access code';
  Error15: String[20] = 'Invalid drive number';
  Error16: String[31] = 'Cannot remove current directory';
  Error17: String[27] = 'Cannot rename across drives';
  Error18: String[13] = 'No more files';
  Error48: String[15] = 'Program aborted';
  Error100: String[15] = 'Disk read error';
  Error101: String[16] = 'Disk write error';
  Error102: String[17] = 'File not assigned';
  Error103: String[13] = 'File not open';
  Error104: String[23] = 'File not open for input';
  Error105: String[24] = 'File not open for output';
  Error106: String[22] = 'Invalid numeric format';
  Error150: String[20] = 'Disk write protected';
  Error151: String[12] = 'Unknown unit';
  Error152: String[15] = 'Drive not ready';
  Error153: String[15] = 'Unknown command';
  Error154: String[14] = 'Data CRC error';
  Error155: String[24] = 'Bad drv rq structure lgh';
  Error156: String[15] = 'Disk seek error';
  Error157: String[18] = 'Unknown media type';
  Error158: String[16] = 'Sector not found';
  Error159: String[20] = 'Printer out of paper';
  Error160: String[18] = 'Device write fault';
  Error161: String[17] = 'Device read fault';
  Error162: String[16] = 'Hardware failure';
  Error200: String[16] = 'Division by zero';
  Error201: String[17] = 'Range check error';
  Error202: String[14] = 'Stack overflow';
  Error203: String[13] = 'Heap overflow';
  Error204: String[25] = 'Invalid pointer operation';
  Error205: String[23] = 'Floating point overflow';
  Error206: String[24] = 'Floating point underflow';
  Error207: String[32] = 'Invalid floating point operation';
  Error208: String[29] = 'Overlay manager not installed';
  Error209: String[23] = 'Overlay file read error';
  Meridiem: array[Boolean] of String[2] = ('am','pm');

var
  SavedExit: Pointer;  { Pointer to saved exit storage }
  ErrorMessage: ^String;  { Pointer to error message storage }

procedure DumpScreen;
function NowPacked: LongInt;
function TimeStr(Stamp: LongInt): String;
procedure LogCrash(MessageText: String);
procedure ErrorHandler;
function ErrMsgVersion(Verbose: Boolean): Integer;

implementation

type
  ScreenLine = array[1..160] of Char;

{ Access CRASH.LOG. }
procedure DumpScreen;
var
  VideoLine: ^ScreenLine;  { Pointer to video line storage }
  Row, Column: Byte;  { Row and column for DumpScreen }
  Log: Text;  { Text stream for DumpScreen }
  Line: ScreenLine;  { Line for DumpScreen }
  Unstyled: String;  { Unstyled for DumpScreen }
  Unused: Word;
begin
  for Row:=0 to 24 do begin
    VideoLine:=Ptr($B800,Row*160);
    Move(VideoLine^,Line,160);
    Unstyled:='';
    for Column:=1 to 160 do begin
      Unstyled:=Unstyled+Line[Column];
      Inc(Column)
    end;
    Assign(Log,'CRASH.LOG');
    Append(Log);
    if IOResult<>0 then Rewrite(Log);
    Writeln(Log,Unstyled);
    Close(Log)
  end
end;

{ Return Stamp after calling GetTime. }
function NowPacked: LongInt;
var
  D: DateTime;  { D for NowPacked }
  Ignored: Word;  { Ignored for NowPacked }
  Stamp: LongInt;  { Stamp for NowPacked }
begin
  GetTime(D.Hour,D.Min,D.Sec,Ignored);
  GetDate(D.Year,D.Month,D.Day,Ignored);
  PackTime(D,Stamp);
  NowPacked:=Stamp
end;

{ Format the time for display. }
function TimeStr(Stamp: LongInt): String;
var
  Hour: Integer;  { Hour for TimeStr }
  Minutes, TimeText: String;  { Minutes and time text for TimeStr }
  D: DateTime;  { D for TimeStr }
  AMPM: String[2];  { Ampm for TimeStr }
begin
  UnpackTime(Stamp,D);
  AMPM:=Meridiem[D.Hour>11];
  Hour:=D.Hour;
  if Hour=0 then Hour:=12
  else if Hour>12 then Hour:=Hour-12;
  Str(D.Min,Minutes);
  if D.Min<10 then Minutes:='0'+Minutes;
  Str(Hour,TimeText);
  TimeText:=TimeText+':'+Minutes+' '+AMPM;
  TimeStr:=TimeText
end;

{ Log crash using CRASH.log. }
procedure LogCrash(MessageText: String);
var
  Log: Text;  { Text stream for LogCrash }
begin
  DumpScreen;
  Assign(Log,'CRASH.log');
  Append(Log);
  if IOResult<>0 then Rewrite(Log);
  Writeln(Log,MessageText,' at ',TimeStr(NowPacked));
  Writeln(Log,'--------------------------------');
  Close(Log)
end;

{ Update ExitProc and ErrorMessage during ErrorHandler. }
procedure ErrorHandler;
begin
  ExitProc:=SavedExit;
  ErrorMessage:=@UnknownError;
  if ErrorAddr<>nil then begin
    case ExitCode of
      1: ErrorMessage:=@Error1;
      2: ErrorMessage:=@Error2;
      3: ErrorMessage:=@Error3;
      4: ErrorMessage:=@Error4;
      5: ErrorMessage:=@Error5;
      6: ErrorMessage:=@Error6;
      8: ErrorMessage:=@Error8;
      10: ErrorMessage:=@Error10;
      11: ErrorMessage:=@Error11;
      12: ErrorMessage:=@Error12;
      15: ErrorMessage:=@Error15;
      16: ErrorMessage:=@Error16;
      17: ErrorMessage:=@Error17;
      18: ErrorMessage:=@Error18;
      48: ErrorMessage:=@Error48;
      100: ErrorMessage:=@Error100;
      101: ErrorMessage:=@Error101;
      102: ErrorMessage:=@Error102;
      103: ErrorMessage:=@Error103;
      104: ErrorMessage:=@Error104;
      105: ErrorMessage:=@Error105;
      106: ErrorMessage:=@Error106;
      150: ErrorMessage:=@Error150;
      151: ErrorMessage:=@Error151;
      152: ErrorMessage:=@Error152;
      153: ErrorMessage:=@Error153;
      154: ErrorMessage:=@Error154;
      155: ErrorMessage:=@Error155;
      156: ErrorMessage:=@Error156;
      157: ErrorMessage:=@Error157;
      158: ErrorMessage:=@Error158;
      159: ErrorMessage:=@Error159;
      160: ErrorMessage:=@Error160;
      161: ErrorMessage:=@Error161;
      162: ErrorMessage:=@Error162;
      200: ErrorMessage:=@Error200;
      201: ErrorMessage:=@Error201;
      202: ErrorMessage:=@Error202;
      203: ErrorMessage:=@Error203;
      204: ErrorMessage:=@Error204;
      205: ErrorMessage:=@Error205;
      206: ErrorMessage:=@Error206;
      207: ErrorMessage:=@Error207;
      208: ErrorMessage:=@Error208;
      209: ErrorMessage:=@Error209;
    end;
    LogCrash(ErrorMessage^)
  end
end;

{ Write output for ErrMsgVersion. }
function ErrMsgVersion(Verbose: Boolean): Integer;
begin
  ErrMsgVersion:=120;
  if Verbose then begin
    Write('ERRMSGS  module Version ',1:1,'.');
    Writeln(20,'.',' Copyright (c) 1989 by C.B. Falconer')
  end
end;

begin
  SavedExit:=ExitProc;
  ExitProc:=@ErrorHandler;
  if ErrMsgVersion(False)<>120 then Halt
end.
