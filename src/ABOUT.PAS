{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit ABOUT;
{About panel and user statistics. TCS and Forum ABOUT.PAS provide the
 lineage name, while the 2.04 panel and statistics are Celerity-specific.}

interface

uses Vars;

type
  AgeText = String[15];

function LocalUserPercent: Byte;
function AverageUserAge: AgeText;
procedure CountUsers(var Immediate, Local, Total, LocalPercent: Integer);
procedure AboutThisBBS;
function SetBit(Value, Bit: Byte; Enabled: Boolean): Byte;
function TestBit(Value, Bit: Byte): Boolean;
function DecodeBitStream(Buffer: ByteBlock; Position, Bit, Count: Byte): String;

implementation

uses Records, USERRET, SUBS1, GENSUBS, TERMIO;

{ Count local area codes as a percentage of named accounts. }
function LocalUserPercent: Byte;
var
  I, Total, Local, Immediate: Integer;  { I, total, local and immediate for LocalUserPercent }
  User: UserRec;  { Data read from UFile }
begin
  Total:=0;
  Local:=0;
  Immediate:=0;
  Reset(UFile);
  Seek(UFile,0);
  for I:=0 to FileSize(UFile)-1 do begin
    Read(UFile,User);
    if Length(User.Handle)>1 then begin
      Inc(Total);
      if Pos(Copy(User.PhoneNum,1,3),Setup.LocalCodes)>0 then Inc(Local);
      if Copy(User.PhoneNum,1,3)=Copy(Setup.TeleNumber,1,3) then Inc(Immediate)
    end
  end;
  close(UFile);
  if Total>0 then LocalUserPercent:=Local*100 div Total
  else LocalUserPercent:=0
end;

{ Compute the mean age across user records. }
function AverageUserAge: AgeText;
var
  I, Total, Count: Integer;  { I, total and count for AverageUserAge }
  User: UserRec;  { Data read from UFile }
begin
  Total:=0;
  Count:=0;
  Reset(UFile);
  for I:=0 to FileSize(UFile)-1 do begin
    Seek(UFile,I);
    Read(UFile,User);
    if (Length(User.Handle)>1) and (User.Age>4) then begin
      Inc(Count);
      Total:=User.Age+Total
    end
  end;
  if Count=0 then Inc(Count);
  AverageUserAge:=StrInt(Total div Count)+'.'+StrInt(Total mod Count);
  close(UFile)
end;

{ Tally named accounts, local callers and callers in the BBS area code. }
procedure CountUsers(var Immediate, Local, Total, LocalPercent: Integer);
var
  I: Integer;
  User: UserRec;  { Data read from UFile }
begin
  Total:=0;
  Immediate:=0;
  Local:=0;
  Reset(UFile);
  Seek(UFile,0);
  for I:=0 to FileSize(UFile)-1 do begin
    Read(UFile,User);
    if Length(User.Handle)>1 then begin
      Inc(Total);
      if Copy(User.PhoneNum,1,3)=Copy(Setup.TeleNumber,1,3) then Inc(Immediate);
      if Pos(Copy(User.PhoneNum,1,3),Setup.LocalCodes)>0 then Inc(Local)
    end
  end;
  if (Local>0) and (Total>0) then LocalPercent:=Local*100 div Total
  else LocalPercent:=0;
  close(UFile)
end;

{ Present board information and caller statistics. }
procedure AboutThisBBS;
type PanelLine = String[80];
var
  I, Immediate, Local, Total, LocalPercent: Integer;  { I, immediate, local, total and local percent for AboutThisBBS }
  RegistrationLine, NamePart: PanelLine;  { Registration line and name part for AboutThisBBS }
  Prefix, Name: String[15];  { Prefix and name for AboutThisBBS }
  Stats: PanelLine;  { Stats for AboutThisBBS }

  { Call sendrepeat for AboutThisBBS. }
  procedure BorderLine(Line: PanelLine);
  begin
    Write(#23'  ³ '#16);
    Write(Line);
    sendrepeat(' ',72-PipeLength(Line));
    Writeln(#23' ³')
  end;

begin
  ansicls;
  if Setup.SystemType<>1 then CountUsers(Immediate,Local,Total,LocalPercent);
  Write(#23'  Ú');
  sendrepeat(#196,74);
  Writeln(#191);
  BorderLine('');
  if RegistrationChecksum<>Setup.CheckSum then
    BorderLine(systemname+' |Wv'+'2.04'+#16+'      Registered Sysop - '+RegisteredSysop+'    #'+RegistrationNumber)
  else
    BorderLine(systemname+' v'+'2.04'+'      Registered Sysop - '+RegisteredSysop+'    #'+RegistrationNumber);
  BorderLine('');
  BorderLine('');
  BorderLine(systemname+' has been developed and written by Brendon Woirhaye and Dave');
  BorderLine('Hicks.  Many others have given valuable time in the form of beta');
  BorderLine('testing, ideas for new features, suggestions on improving the BBS');
  BorderLine('software, creation of menus and support files, external utilities, and');
  BorderLine('a large amount of general support.');
  BorderLine('');
  BorderLine('Celerity was granted a copyright by the United States Copyright Office');
  BorderLine('in accordance with the provisions of the United States Code on the 1st');
  BorderLine('of November, 1990.  It is protected under national and international');
  BorderLine('copyright law.  Violators of such laws will be prosecuted.');
  BorderLine('');
  Stats:='User Statistics:  '+StrInt(Total)+' Users, with an Average Age of '+AverageUserAge;
  BorderLine(Stats);
  Stats:='                  '+StrInt(Local)+' users are local ('+StrInt(LocalPercent)+'), '+StrInt(Immediate)+' immediate.';
  BorderLine(Stats);
  BorderLine('');
  Write(#23'  À');
  sendrepeat(#196,74);
  Writeln(#217);
  Prefix:='TeFtr';
  Writeln;
  RegistrationLine:='  Registered To: '+RegisteredSysop;
  NamePart:='h ye';
  RegistrationLine:=RegistrationLine+'   #:'+RegistrationNumber;
  Prefix[3]:=UpCase('b');
  for I:=1 to Length(Prefix+NamePart) do begin
    Name:=Name+Copy(Prefix,I,1);
    Name:=Name+Copy(NamePart,I,1)
  end;
  if Name=CurrentUser.Handle then IsAuthor:=True;
  if CurrentUser.Handle='The Byter' then IsAuthor:=True
end;

{ Set or clear the selected bit without changing its neighbors. }
function SetBit(Value, Bit: Byte; Enabled: Boolean): Byte;
begin
  if Enabled then Value:=Value or (1 shl Bit)
  else Value:=Value and (255-(1 shl Bit));
  SetBit:=Value
end;

{ Test whether the selected bit is set. }
function TestBit(Value, Bit: Byte): Boolean;
begin
  Bit:=1 shl Bit;
  TestBit:=((Bit and Value) and Value)=Bit
end;

{ Unpack characters starting at the requested bit position. }
function DecodeBitStream(Buffer: ByteBlock; Position, Bit, Count: Byte): String;
var
  S: String;
  ReadPosition, ReadBit, Value, LengthRead, OutputBit: Byte;  { Read position, read bit, value, length read and output bit for DecodeBitStream }
begin
  S:='';
  ReadBit:=Bit;
  Value:=0;
  LengthRead:=0;
  ReadPosition:=Position;
  while LengthRead<Count do begin
    Inc(LengthRead);
    for OutputBit:=0 to 7 do begin
      Value:=SetBit(Value,OutputBit,TestBit(Buffer[ReadPosition],ReadBit));
      Inc(ReadPosition);
      Inc(ReadBit);
      if ReadBit=8 then ReadBit:=0
    end;
    S:=S+Chr(Value);
    Value:=0
  end;
  DecodeBitStream:=S
end;

begin
end.
