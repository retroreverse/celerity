{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit LANGTEXT;
{CelerityText index cache, command interpreter, and language and display output.}

interface

uses Crt, Records, Vars;

type
  TextBlock = array[1..512] of Char;
  TextCacheEntry = record
    MessageID: Integer;  { +0x00 Message ID in TextCacheEntry }
    DataLength, DataOffset: LongInt  { Data length and data offset in TextCacheEntry }
  end;
  TextCacheLocation = record
    DataLength, DataOffset: Integer  { +0x00 Data length and data offset in TextCacheLocation }
  end;

var
  CachedEntries: array[1..100] of TextCacheEntry;  { Cached entries table }
  CachedText: array[1..2048] of Char;  { Cached text table }
  CachedTextLocations: array[1..100] of TextCacheLocation;  { Cached text locations table }

function TextExists(MessageID: Integer): Boolean;
procedure GetTextIndex(MessageID: Integer; var DataLength, DataOffset: LongInt; var CacheIndex: Integer);
procedure PipeColor(Ch: Char);
procedure TextOut(Ch: Char; Destination: Byte);
procedure FormatParam(Value, Format: String; Destination: Byte);
function GetParam(Index: Byte): String;
procedure WaitKey;
function ParamValue(Value: String): Integer;
procedure TextCommand(var Command, Format: String; Destination: Byte);
procedure CacheText(Slot: Integer; Text: TextBlock; Size: Integer);
procedure CelText(MessageID: Integer; Destination: Byte);
procedure CelTextFile(Path: String; Destination: Byte);
function Txt(MessageID: Integer): String;
function TxtUsr(MessageID: Integer): String;
function Txt1(MessageID: Integer; P1: String): String;
function Txt2(MessageID: Integer; P1,P2: String): String;
function Txt5(MessageID: Integer; P1,P2,P3,P4,P5: String): String;
function Txt10(MessageID: Integer; P1,P2,P3,P4,P5,P6,P7,P8,P9,P10: String): String;
function TxtUsr1(MessageID: Integer; P1: String): String;
function MenuHelp(MessageID: Integer; Parameter: String; ReverseOrder: Boolean): Boolean;
procedure ClearTextCache;
procedure TextCacheReport;
procedure langtextdummy;

implementation

uses TitlePg, GenSubs, Subs1, Tasker, Modem, TermIO, ACS, Callog, MailRet, SysAvail;

{ Update Slot and Error during TextExists. }
function TextExists(MessageID: Integer): Boolean;
var
  Index: File of TextIndexRec;  { File opened using IndexName }
  Entry: TextIndexRec;  { Data read from Index }
  Error, Slot: Integer;  { Error and slot for TextExists }
  UnusedText: String;  {Preserves the original stack layout.}
  IndexName: String;  { Index name for TextExists }
  IndexID: Integer;  { Record position for Index }
begin
  TextExists:=False;
  Slot:=0;
  Error:=0;
  if MessageID<2 then Exit;
  repeat
    Inc(Slot);
    if CachedEntries[Slot].MessageID=MessageID then begin
      TextExists:=True;
      Exit
    end
  until Slot=100;

  if MessageID>4999 then IndexName:=MenuPath+'.DSI'
  else IndexName:=LanguagePath+'.LNI';
  IndexID:=MessageID;
  if IndexID>4999 then IndexID:=IndexID-5000;
  Assign(Index,IndexName);
  Error:=ResetFile(File(Index),SizeOf(TextIndexRec),2);
  if Error=5 then
    repeat
      close(IndexName);
      TimeSlice;
      Delay(100);
      Error:=ResetFile(File(Index),SizeOf(TextIndexRec),2)
    until hungupon or (Lo(Error) in [0,2]);
  if Error<>0 then begin
    close(Index);
    TextExists:=False
  end else
    if IndexID>FileSize(Index) then TextExists:=False
    else begin
      Seek(Index,IndexID);
      Read(Index,Entry);
      close(Index);
      if Entry.Size>0 then TextExists:=True
    end
end;

{ Retrieve text index using error.log. }
procedure GetTextIndex(MessageID: Integer; var DataLength, DataOffset: LongInt; var CacheIndex: Integer);
var
  Index: File of TextIndexRec;  { File opened using IndexName }
  Entry: TextIndexRec;  { Data written to Index }
  Error, Slot: Integer;  { Error and slot for GetTextIndex }
  Log: Text;  { File opened using Setup.Data_Dir }
  IndexName: String;  { Index name for GetTextIndex }
  IndexID: Integer;  { Record position for Index }
begin
  Slot:=0;
  Error:=0;
  CacheIndex:=0;
  if MessageID<2 then Exit;
  repeat
    Inc(Slot);
    if CachedEntries[Slot].MessageID=MessageID then begin
      DataLength:=CachedEntries[Slot].DataLength;
      DataOffset:=CachedEntries[Slot].DataOffset;
      Error:=MessageID;
      CacheIndex:=Slot;
      Exit
    end
  until (Slot=100) or (Error<>0);

  if MessageID>4999 then IndexName:=MenuPath+'.DSI'
  else IndexName:=LanguagePath+'.LNI';
  IndexID:=MessageID;
  if IndexID>4999 then IndexID:=IndexID-5000;
  Assign(Index,IndexName);
  Error:=ResetFile(File(Index),SizeOf(TextIndexRec),2);
  if Error=5 then
    repeat
      close(IndexName);
      TimeSlice;
      Delay(100);
      Error:=ResetFile(File(Index),SizeOf(TextIndexRec),2)
    until hungupon or (Lo(Error) in [0,2]);

  if Error<>0 then begin
    close(Index);
    Writeln(Usr,'<Error '+StrInt(Error)+':'+IndexName+'>');
    Assign(Log,Setup.Data_Dir+'error.log');
    Append(Log);
    if IOResult<>0 then Rewrite(Log);
    Writeln(Log,'<CelText Error '+StrInt(Error)+' reading '+IndexName+'>');
    TextClose(Log);
    close(Log)
  end else begin
    if IndexID>FileSize(Index) then begin
      Entry.Size:=0;
      Entry.Offset:=0;
      for Slot:=Integer(FileSize(Index)) to IndexID do begin
        Seek(Index,Slot);
        Write(Index,Entry)
      end
    end;
    Seek(Index,IndexID);
    Read(Index,Entry);
    close(Index);
    DataLength:=Entry.Size;
    DataOffset:=Entry.Offset;
    for Slot:=100 downto 2 do begin
      CachedEntries[Slot]:=CachedEntries[Slot-1];
      CachedTextLocations[Slot]:=CachedTextLocations[Slot-1]
    end;
    CachedEntries[1].MessageID:=MessageID;
    CachedEntries[1].DataLength:=DataLength;
    CachedEntries[1].DataOffset:=DataOffset;
    CachedTextLocations[1].DataLength:=0;
    CachedTextLocations[1].DataOffset:=0;
    CacheIndex:=1
  end
end;

{ Update PipeSeen and LastRemoteColor during PipeColor. }
procedure PipeColor(Ch: Char);
begin
  if (Ch='|') and not PipeSeen then PipeSeen:=True
  else if PipeSeen then begin
    flushrepeat;
    case Ch of
      '1': LastRemoteColor:=CurrentUser.Color[1];
      '2': LastRemoteColor:=CurrentUser.Color[2];
      '3': LastRemoteColor:=CurrentUser.Color[3];
      '4': LastRemoteColor:=CurrentUser.Color[4];
      '5': LastRemoteColor:=CurrentUser.Color[5];
      '6': LastRemoteColor:=CurrentUser.Color[6];
      '7': LastRemoteColor:=CurrentUser.Color[7];
      '8': LastRemoteColor:=CurrentUser.Color[8];
      '9': Writeln(Usr);
      'k': TextColor(0);
      'b': TextColor(1);
      'g': TextColor(2);
      'c': TextColor(3);
      'r': TextColor(4);
      'm': TextColor(5);
      'y': TextColor(6);
      'w': TextColor(7);
      'd','K': TextColor(8);
      'B': TextColor(9);
      'G': TextColor(10);
      'C': TextColor(11);
      'R': TextColor(12);
      'M': TextColor(13);
      'Y': TextColor(14);
      'W': TextColor(15);
      'S': if Integer((LastRemoteColor and $8F) shl 4)>128 then
             LastRemoteColor:=(LastRemoteColor and $8F) shl 4-128
           else LastRemoteColor:=(LastRemoteColor and $8F) shl 4;
      'H': ClrScr;
      '|': Write(Usr,'|')
    else
      Write(Usr,'|'+Ch)
    end;
    PipeSeen:=False;
    Exit
  end else if Ch<>#10 then Write(Usr,Ch)
end;

{ Write a line for TextOut. }
procedure TextOut(Ch: Char; Destination: Byte);
begin
  if Ch=#13 then
    case Destination of
      0: Writeln;
      1: Writeln(Usr);
      2: Writeln(DirectOut)
    end
  else
    case Destination of
      0: Write(Ch);
      1: PipeColor(Ch);
      2: Write(DirectOut,Ch)
    end
end;

{ Format param and update Width. }
procedure FormatParam(Value, Format: String; Destination: Byte);
var
  I, Padding, Width: Integer;  { I, padding and width for FormatParam }
  Pad: Char;  { Reserved storage }
begin
  Width:=valu(Copy(Format,2,2));
  if Length(Format)>3 then Pad:=Format[4] else Pad:=' ';
  case UpCase(Format[1]) of
    '-': ;
    'L': for I:=PipeLength(Value) to Width do Value:=Value+Pad;
    'C': begin
      Padding:=Width-PipeLength(Value);
      for I:=1 to Padding div 2 do Value:=Pad+Value;
      for I:=1 to Padding-Padding div 2+1 do Value:=Value+Pad
    end;
    'R': for I:=PipeLength(Value) to Width-1 do Value:=Pad+Value
  end;
  if (Width>0) and (PipeLength(Value)>Width) then
    repeat
      Dec(Byte(Value[0]))
    until (PipeLength(Value)=Width) or hungupon;
  for I:=1 to Length(Value) do TextOut(Value[I],Destination)
end;

{ Retrieve param. }
function GetParam(Index: Byte): String;
begin
  GetParam:=Params[Index]
end;

{ Wait for keyboard input. }
procedure WaitKey;
var
  Key: Char;  { Key for WaitKey }
  Deadline, NextWarning: Integer;  { Deadline and next warning for WaitKey }
begin
  while KeyPressed do Key:=ReadKey;
  while NumChars>0 do Key:=GetChar;
  Deadline:=timer+Setup.MinTimeout;
  if Deadline>=1440 then Deadline:=Deadline-1440;
  NextWarning:=timer+Setup.MinTimeout;
  Key:=#0;
  while (Key=#0) and not hungupon do begin
    if timer>NextWarning then begin
      Write('Timeout!'#7#7);
      if LocalCall then begin
        Sound(200);
        Delay(40);
        NoSound
      end;
      NextWarning:=timer+2
    end;
    if (timer=Deadline) and not issysop(7) then
      ForceHangup:=True;
    slicedelay(1);
    TimeSlice;
    if issysop(7) then Deadline:=timer+2;
    if (NumChars>0) or KeyPressed then begin
      Key:=GetChar;
      NextWarning:=timer+Setup.MinTimeout;
      Deadline:=NextWarning
    end
  end;
  while KeyPressed do Key:=ReadKey;
  while NumChars>0 do Key:=GetChar
end;

{ Extract the requested parameter value. }
function ParamValue(Value: String): Integer;
var
  Number: Integer;  { Number from valu }
begin
  if Value[1]='I' then Number:=AccessInputs[valu(Copy(Value,2,Length(Value)-1))]
  else Number:=valu(Value);
  ParamValue:=Number
end;

{ Update Expansion and Expression during TextCommand. }
procedure TextCommand(var Command, Format: String; Destination: Byte);
var
  I, Column: Integer;  { I and column for TextCommand }
  LeftValue, RightValue: LongInt;  { Left value and right value for TextCommand }
  Computed: Integer;  { Computed for TextCommand }
  Expression, LeftOperand, RightOperand: String;  { Expression, left operand and right operand for TextCommand }
  ReservedWord, OperatorPosition: Integer;  {The first word preserves the original stack layout.}
  Expansion: String;  { Expansion from StrInt }
begin
  flushrepeat;
  Expansion:='';
  if (Copy(Command,1,2)='IF') and (Pos('THEN',Command)>0) then begin
    Expression:=Copy(Command,4,Pos('THEN',Command)-4);
    if check_ACS(CurrentUser,Integer(StatusBaud),Setup.BBSNode,TimeLeft,Expression) then begin
      Delete(Command,1,Pos('THEN',Command)+4);
      if Pos('ELSE',Command)<>0 then
        Delete(Command,Pos('ELSE',Command)-1,Length(Command)-Pos('ELSE',Command)+3)
    end else
      if Pos('ELSE',Command)=0 then Exit
      else Delete(Command,1,Pos('ELSE',Command)+4)
  end;
  if Command='ACCESSLEVEL' then Expansion:=StrInt(CurrentUser.Level)
  else if Command='ABORTOFF' then AbortOutput:=True
  else if Command='ABORTON' then AbortOutput:=False
  else if Command='BBS' then Expansion:=Setup.LongName
  else if Command='BBSSHORT' then Expansion:=Setup.ShortName
  else if Command='BBSACRO' then Expansion:=Setup.Acronym
  else if Command='BBS2' then Expansion:=Setup.Sys2Name
  else if Command='BBS3' then Expansion:=Setup.Sys3Name
  else if Command='BOTTOMPOS' then ansigotoxy(1,CurrentUser.DisplayLen-1)
  else if Command='BOTTOMPOS2' then ansigotoxy(1,CurrentUser.DisplayLen-2)
  else if Command='BOTTOMPOS3' then ansigotoxy(1,CurrentUser.DisplayLen-3)
  else if Command='BOTTOMPOS4' then ansigotoxy(1,CurrentUser.DisplayLen-4)
  else if Command='BYTESLEFT' then Expansion:=strword(CurrentUser.KperDay-CurrentUser.KToday)
  else if Command='BYTESDN' then Expansion:=strlong(CurrentUser.DnBytes_All*1024)
  else if Command='BYTESUP' then Expansion:=strlong(CurrentUser.UpBytes_All*1024)
  else if Command='CEOL' then ansiclreol
  else if Command='CLS' then ansicls
  else if Command='COMMPOINTS' then begin
    if CurrentUser.CommPoints>0 then Expansion:=StrInt(CurrentUser.CommPoints)
    else Expansion:='None'
  end
  else if Command='CONNECTRATE' then Expansion:=strlong(StatusBaud)
  else if Command='CPSRATE' then Expansion:=StrInt(CurrentUser.LastCPS)
  else if Command='CURCONF' then Expansion:=CurrentConferenceItem
  else if Command='CURAREA' then Expansion:=CurAreaName
  else if Command='DATE' then Expansion:=datestr(now)
  else if Command='DATAPHONE' then Expansion:=CurrentUser.DataPhone
  else if Copy(Command,1,6)='DELAY=' then Delay(valu(Copy(Command,7,2))*100)
  else if Copy(Command,1,5)='DISP=' then begin
    Delete(Command,1,5);
    CelText(longvalu(Command),Destination)
  end
  else if Copy(Command,1,5)='EXEC=' then begin
    Delete(Command,1,5);
    runcommand(False,Command+':'+Format,Word(Computed))
  end
  else if Command='EXPIREDDATE' then Expansion:=datestr(CurrentUser.Expiration)
  else if Command='FAXPHONE' then Expansion:=CurrentUser.FaxPhone
  else if Command='FILEPOINTS' then Expansion:=strlong(CurrentUser.UDPoints)
  else if (Command='FIRST') or (Command='USER') or (Command='NAME') then Expansion:=CurrentUser.Handle
  else if Command='GENR' then Expansion:=StrInt(GetRatio)
  else if Command='HACKS' then Expansion:=StrInt(CurrentUser.Hack)
  else if Command='HANGUP' then ForceHangup:=True
  else if (Command[1]='I') and (Command[3]='=') then begin
    Computed:=AccessInputs[valu(Command[2])];
    Expression:=Command;
    Delete(Expression,1,3);
    if Copy(Expression,1,2)='++' then Inc(Computed)
    else if Copy(Expression,1,2)='--' then Dec(Computed)
    else if (Pos('+',Expression)>0) or (Pos('-',Expression)>0) or
            (Pos('/',Expression)>0) or (Pos('*',Expression)>0) then begin
      if Pos('+',Expression)>0 then OperatorPosition:=Pos('+',Expression);
      if Pos('-',Expression)>0 then OperatorPosition:=Pos('-',Expression);
      if Pos('*',Expression)>0 then OperatorPosition:=Pos('*',Expression);
      if Pos('/',Expression)>0 then OperatorPosition:=Pos('/',Expression);
      LeftOperand:=Copy(Expression,1,OperatorPosition-1);
      RightOperand:=Copy(Expression,OperatorPosition+1,Length(Expression)-OperatorPosition);
      LeftValue:=ParamValue(LeftOperand);
      RightValue:=ParamValue(RightOperand);
      case Expression[OperatorPosition] of
        '+': Computed:=LeftValue+RightValue;
        '-': Computed:=LeftValue-RightValue;
        '*': Computed:=LeftValue*RightValue;
        '/': if RightValue<>0 then Computed:=LeftValue div RightValue
             else Computed:=0
      end
    end
    else if Pos('WHEREX',Expression)>0 then Computed:=WhereX
    else if Pos('WHEREY',Expression)>0 then Computed:=WhereY
    else if Pos('LASTLINE',Expression)>0 then Computed:=CurrentUser.DisplayLen
    else if Pos('RANDOM(',Expression)>0 then begin
      Delete(Expression,Pos('RANDOM(',Expression),7);
      Delete(Expression,Pos(')',Expression),1);
      Computed:=Random(valu(Expression))
    end
    else if Pos('NODE',Expression)>0 then Computed:=Setup.BBSNode
    else if Pos('TIME',Expression)>0 then begin
      Expression:=timestr(now);
      if Expression[2]=':' then Expression:='0'+Expression;
      Computed:=valu(Copy(Expression,1,2))*100+valu(Copy(Expression,4,2));
      if (Pos('pm',Expression)>0) and (Computed<1200) then Computed:=Computed+1200
    end
    else Computed:=valu(Expression);
    AccessInputs[valu(Command[2])]:=Computed
  end
  else if Command[1]='I' then Expansion:=StrInt(AccessInputs[valu(Command[2])])
  else if Command='KBYTESUP' then Expansion:=strlong(CurrentUser.UpBytes_All)
  else if Command='KBYTESDN' then Expansion:=strlong(CurrentUser.DnBytes_All)
  else if Command='KBYTESDNR' then Expansion:=strlong(CurrentUser.SpareLongs[17])
  else if Command='KBYTESUPR' then Expansion:=strlong(CurrentUser.SpareLongs[16])
  else if Command='KPERDAY' then Expansion:=strlong(CurrentUser.KperDay div 1024)
  else if Command='KTODAY' then Expansion:=strlong(CurrentUser.KToday div 1024)
  else if Command='LASTLINE' then ansigotoxy(1,CurrentUser.DisplayLen)
  else if Command='LASTOND' then Expansion:=datestr(PreviousLogon)
  else if Command='LASTONT' then Expansion:=timestr(PreviousLogon)
  else if Command='LASTONAD' then Expansion:=datestr(CurrentUser.LastOn)
  else if Command='LASTONAT' then Expansion:=timestr(CurrentUser.LastOn)
  else if Command='LASTCALLER' then begin
    if issysop(9) then Expansion:=getlastcaller(0)
    else Expansion:=getlastcaller(1)
  end
  else if Command='MAILCOUNT' then Expansion:=StrInt(GetNumMail(CurrentUser.Handle))
  else if Command='MONTHKUP' then Expansion:=strlong(CurrentUser.UpBytes_All-CurrentUser.UpBytes_Month)
  else if Command='MONTHKDN' then Expansion:=strlong(CurrentUser.DnBytes_All-CurrentUser.DnBytes_Month)
  else if Command='MONTHUPS' then Expansion:=strlong(CurrentUser.Uploads_All-CurrentUser.Uploads_Month)
  else if Command='MONTHDNS' then Expansion:=strlong(CurrentUser.Dnloads_All-CurrentUser.Dnloads_Month)
  else if Command='MONTHPOSTS' then Expansion:=StrInt(CurrentUser.Posts_All-CurrentUser.Posts_Month)
  else if Command='NAPON' then begin
    SendChar(#27);
    SendChar('%');
    SendChar('A')
  end
  else if Command='NAPOFF' then begin
    SendChar(#27);
    SendChar('%');
    SendChar('@')
  end
  else if Command='NEWMESSAGES' then Expansion:=StrInt(Integer(LoginStat4))
  else if Command='NEWUPLOADS' then Expansion:=StrInt(Integer(LoginStat1))
  else if Command='NEWUSERS' then Expansion:=StrInt(CountUnvotedUsers)
  else if Command='NODE' then Expansion:=StrInt(Setup.BBSNode)
  else if Command='NOTE' then Expansion:=CurrentUser.Note
  else if Command='NUMCALLS' then Expansion:=StrInt(CurrentUser.NumCalls)
  else if Command='NUMDNS' then Expansion:=strlong(CurrentUser.Dnloads_All)
  else if Command='NUMUPS' then Expansion:=strlong(CurrentUser.Uploads_All)
  else if Command='NUMPOSTS' then Expansion:=StrInt(CurrentUser.Posts_All)
  else if Copy(Command,1,6)='PARAM=' then Expansion:=GetParam(valu(Command[7]))
  else if Copy(Command,1,2)='P=' then Expansion:=GetParam(valu(Command[3]))
  else if Command='PASSWORD' then Expansion:=CurrentUser.Password
  else if Command='PAUSE' then WaitKey
  else if Command='PCR' then Expansion:=StrInt(GetPCR)
  else if Command='PHONENUM' then Expansion:=CurrentUser.PhoneNum
  else if Copy(Command,1,4)='POS=' then
    ansigotoxy(ParamValue(Copy(Command,5,2)),ParamValue(Copy(Command,8,2)))
  else if Command='REALNAME' then Expansion:=CurrentUser.RealName
  else if Copy(Command,1,5)='REOL=' then begin
    Expression:='';
    for Column:=WhereX to 79 do Expression:=Expression+Command[6];
    Expansion:=Expression
  end
  else if Command='REQPCR' then begin
    if CurrentUser.Exempt[1] then Expansion:='N/A'
    else Expansion:=StrInt(PostCallRatio)
  end
  else if Command='REQUDR' then begin
    if CurrentUser.Exempt[2] then Expansion:='N/A'
    else Expansion:=StrInt(UploadDownloadRatio)
  end
  else if Command='REQGENR' then begin
    if CurrentUser.Exempt[3] then Expansion:='N/A'
    else Expansion:=StrInt(GeneralRatio)
  end
  else if Copy(Command,1,3)='RCP' then GotoXY(WhereX,WhereY)
  else if Copy(Command,1,3)='SCP' then begin
    SavedCursorX:=WhereX;
    SavedCursorY:=WhereY
  end
  else if Copy(Command,1,9)='SHOWFILE=' then begin
    Delete(Command,1,9);
    CelTextFile(Command+':'+Format,Destination)
  end
  else if Command='SOFTWARE' then Expansion:=systemname
  else if Command='SPACE=' then begin
    Expression:='';
    for Column:=1 to valu(Copy(Command,7,2)) do Expression:=Expression+' ';
    Expansion:=Expression
  end
  else if Command='SYSAVAIL' then begin
    if SysopIsAvail then Expansion:=Setup.AvailStr
    else Expansion:=Setup.NotAvailStr
  end
  else if Command='SYSOP' then Expansion:=RegisteredSysop
  else if Command='SYSOPNOTE' then Expansion:=CurrentUser.PrivNote
  else if Command='TIMELEFT' then begin
    if issysop(1) then Expansion:='Unlimited'
    else Expansion:=StrInt(TimeLeft)
  end
  else if Command='TIMEONLINE' then Expansion:=StrInt(timeon)
  else if Command='TIME' then Expansion:=timestr(now)
  else if Command='TOTALTIME' then Expansion:=strlong(CurrentUser.TotalTimeOnline)
  else if Command='USERNOTE' then Expansion:=CurrentUser.Note
  else if (Command='UDRATIO') or (Command='UDR') then Expansion:=strlong(GetUDR)
  else if Command='UDKRATIO' then Expansion:=strlong(GetUDR)
  else if Command='VERSION' then Expansion:='2.04R'
  else if Command='VERDATE' then Expansion:='05/17/96'
  else if Command='VALPOINTS' then begin
    if CurrentUser.ValPoints>0 then Expansion:=StrInt(CurrentUser.ValPoints)
    else Expansion:='None'
  end
  else if Command='XLEVEL' then Expansion:=strlong(CurrentUser.UDLevel)
  else if Copy(Command,1,5)='XPOS=' then gotox(ParamValue(Copy(Command,6,2)))
  else if Copy(Command,1,5)='YPOS=' then gotoy(ParamValue(Copy(Command,6,2)))
  else begin
    TextOut('@',Destination);
    for I:=1 to Length(Command) do TextOut(Command[I],Destination);
    if Format<>'' then begin
      TextOut(':',Destination);
      for I:=1 to Length(Format) do TextOut(Format[I],Destination)
    end;
    TextOut('@',Destination)
  end;
  FormatParam(Expansion,Format,Destination)
end;

{ Update Last and OldOffset during CacheText. }
procedure CacheText(Slot: Integer; Text: TextBlock; Size: Integer);
var
  Last, OldOffset, I, J: Integer;  { Last, old offset, i and j for CacheText }
  SavedText: array[1..2048] of Char;  { Saved text table for CacheText }
begin
  Last:=1;
  for I:=1 to 100 do
    if (CachedTextLocations[I].DataLength>0) and
       (CachedTextLocations[I].DataOffset>CachedTextLocations[Last].DataOffset) then
      Last:=I;
  if CachedTextLocations[Last].DataOffset+CachedTextLocations[Last].DataLength+Size<2048 then begin
    CachedTextLocations[Slot].DataOffset:=CachedTextLocations[Last].DataOffset+CachedTextLocations[Last].DataLength+1;
    CachedTextLocations[Slot].DataLength:=Size;
    for I:=1 to Size do CachedText[I+CachedTextLocations[Slot].DataOffset-1]:=Text[I]
  end else begin
    Move(CachedText,SavedText,SizeOf(CachedText));
    Last:=0;
    for I:=1 to 100 do
      if CachedTextLocations[I].DataLength>0 then begin
        OldOffset:=CachedTextLocations[I].DataOffset;
        if Last=0 then CachedTextLocations[I].DataOffset:=1
        else CachedTextLocations[I].DataOffset:=CachedTextLocations[Last].DataOffset+CachedTextLocations[Last].DataLength+1;
        Last:=I;
        for J:=0 to CachedTextLocations[I].DataLength-1 do
          CachedText[J+CachedTextLocations[I].DataOffset]:=SavedText[OldOffset+J]
      end else CachedTextLocations[I].DataOffset:=0
  end
end;

{ Access error.log. }
procedure CelText(MessageID: Integer; Destination: Byte);
var
  Remaining, Position: LongInt;  { Remaining and position for CelText }
  I, ReadCount: Word;  { I and read count for CelText }
  Buffer: TextBlock;  { Data read from F }
  F: File;  { File opened using BasePath }
  Header: MsgDataHeader;  { Data read from F }
  Log: Text;  { File opened using Setup.Data_Dir }
  Error, Separator: Integer;  { Error and separator for CelText }
  ChunkSize: LongInt;  { Chunk size for CelText }
  ReservedWord: Word;  { Reserved storage }
  Command: String;  { Command being processed }
  InCommand: Boolean;  { In command flag for CelText }
  Format: String;  { Format for CelText }
  ReservedSlot: Word;  { Reserved storage }
  Slot: Integer;  { Index into CachedTextLocations }
  BasePath: String;  { Base path for CelText }
begin
  if DebugText then Write('(',MessageID,')');
  InCommand:=False;
  Command:='';
  Format:='-';
  GetTextIndex(MessageID,Remaining,Position,Slot);
  if MessageID>4999 then BasePath:=MenuPath
  else BasePath:=LanguagePath;
  if CachedTextLocations[Slot].DataLength>0 then begin
    for I:=1 to CachedTextLocations[Slot].DataLength do
      Buffer[I]:=CachedText[I+CachedTextLocations[Slot].DataOffset-1];
    ReadCount:=CachedTextLocations[Slot].DataLength;
    for I:=1 to ReadCount do begin
      if InCommand and (Buffer[I]<>'@') then begin
        Command:=Command+UpCase(Buffer[I]);
        if Length(Command)>50 then begin
          Writeln(Usr,'CommandBuf Overrun in ',MessageID);
          TextOut('@',Destination);
          for Separator:=1 to Length(Command) do
            TextOut(Command[Separator],Destination);
          InCommand:=False;
          Command:='';
          Format:='-'
        end
      end;
      if Buffer[I]='@' then begin
        if InCommand then begin
          Separator:=Pos(':',Command);
          if (Separator>0) and (Copy(Command,1,9)<>'SHOWFILE=') then begin
            Format:=Copy(Command,Separator+1,Length(Command)-Separator);
            Delete(Command,Separator,Length(Command)-Separator+1)
          end;
          if Command='' then TextOut(Buffer[I],Destination)
          else TextCommand(Command,Format,Destination);
          InCommand:=False;
          Command:='';
          Format:='-'
        end else InCommand:=True
      end else if not InCommand then TextOut(Buffer[I],Destination)
    end
  end else if Remaining>0 then begin
    if MessageID>4999 then Assign(F,BasePath+'.DSP')
    else Assign(F,BasePath+'.LNG');
    Error:=ResetFile(F,1,2);
    if Error=5 then
      repeat
        close(F);
        TimeSlice;
        Delay(100);
        Error:=ResetFile(F,1,2)
      until hungupon or (Lo(Error) in [0,2]);
    if Error=0 then begin
      if FileSize(F)<Position then begin
        if DebugText or False then Writeln('[',MessageID,']');
        close(F);
        Assign(Log,Setup.Data_Dir+'error.log');
        Append(Log);
        if IOResult<>0 then Rewrite(Log);
        Writeln(Log,'<CelText Error with '+BasePath+' entry #',MessageID);
        TextClose(Log);
        close(Log);
        Exit
      end;
      Seek(F,Position);
      BlockRead(F,Header,9);
      Remaining:=Header.Size;
      repeat
        if Remaining>512 then begin
          ChunkSize:=512;
          Remaining:=Remaining-512
        end else begin
          ChunkSize:=Remaining;
          Remaining:=0
        end;
        BlockRead(F,Buffer,ChunkSize,ReadCount);
        if Header.Size<=64 then CacheText(Slot,Buffer,ReadCount);
        for I:=1 to ReadCount do begin
          if InCommand and (Buffer[I]<>'@') then begin
            Command:=Command+UpCase(Buffer[I]);
            if Length(Command)>50 then begin
              Writeln(Usr,'CommandBuf Overrun in ',MessageID);
              TextOut('@',Destination);
              for Separator:=1 to Length(Command) do
                TextOut(Command[Separator],Destination);
              InCommand:=False;
              Command:='';
              Format:='-'
            end
          end;
          if Buffer[I]='@' then begin
            if InCommand then begin
              Separator:=Pos(':',Command);
              if (Separator>0) and (Copy(Command,1,9)<>'SHOWFILE=') then begin
                Format:=Copy(Command,Separator+1,Length(Command)-Separator);
                Delete(Command,Separator,Length(Command)-Separator+1)
              end;
              if Command='' then TextOut(Buffer[I],Destination)
              else TextCommand(Command,Format,Destination);
              InCommand:=False;
              Command:='';
              Format:='-'
            end else InCommand:=True
          end else if not InCommand then TextOut(Buffer[I],Destination)
        end
      until Remaining=0
    end else if DebugText then Writeln('{',Error,'}');
    close(F)
  end else begin
    Assign(Log,Setup.Data_Dir+'error.log');
    Append(Log);
    if IOResult<>0 then Rewrite(Log);
    Writeln(Log,'<CelText Error with ',BasePath,' entry #'+strlong(MessageID)+' missing>');
    TextClose(Log);
    close(Log);
    if DebugText then Write('<',MessageID,'>')
  end;
  LastMessageID:=MessageID
end;

{ Update InCommand and Command during CelTextFile. }
procedure CelTextFile(Path: String; Destination: Byte);
var
  I, ReadCount: Word;  { I and read count for CelTextFile }
  Buffer: TextBlock;  { Data read from F }
  F: File;  { File opened using Path }
  Unused: array[1..266] of Byte;  {Preserves the original stack layout.}
  Error, Separator: Integer;  { Error and separator for CelTextFile }
  ChunkSize: LongInt;  { Chunk size for CelTextFile }
  ReservedWord: Word;  { Reserved storage }
  Command: String;  { Command being processed }
  InCommand: Boolean;  { In command flag for CelTextFile }
  Format: String;  { Format for CelTextFile }
  Remaining, Position: LongInt;  { Remaining and position for CelTextFile }
  ReservedCount: Word;  { Reserved storage }
begin
  InCommand:=False;
  Command:='';
  Format:='-';
  Path:=parsepath(Path);
  Assign(F,Path);
  Error:=ResetFile(F,1,2);
  if Error=5 then
    repeat
      close(F);
      TimeSlice;
      Delay(100);
      Error:=ResetFile(F,1,2)
    until hungupon or (Lo(Error) in [0,2]);
  if Error<>0 then Exit;
  Remaining:=FileSize(F);
  close(F);
  Position:=0;
  repeat
    if Remaining>512 then begin
      ChunkSize:=512;
      Remaining:=Remaining-512
    end else begin
      ChunkSize:=Remaining;
      Remaining:=0
    end;
    Error:=ResetFile(F,1,2);
    if Error=5 then
      repeat
        close(F);
        TimeSlice;
        Delay(100);
        Error:=ResetFile(F,1,2)
      until hungupon or (Lo(Error) in [0,2]);
    Seek(F,Position);
    BlockRead(F,Buffer,ChunkSize,ReadCount);
    Position:=ReadCount+Position;
    close(F);
    for I:=1 to ReadCount do begin
      if InCommand and (Buffer[I]<>'@') then begin
        Command:=Command+UpCase(Buffer[I]);
        if Length(Command)>50 then begin
          Writeln(Usr,'CommandBuf Overrun in ',Path);
          TextOut('@',Destination);
          for Separator:=1 to Length(Command) do
            TextOut(Command[Separator],Destination);
          InCommand:=False;
          Command:='';
          Format:='-'
        end
      end;
      if Buffer[I]='@' then begin
        if InCommand then begin
          Separator:=Pos(':',Command);
          if (Separator>0) and (Copy(Command,1,6)<>'SHOWFILE=') then begin
            Format:=Copy(Command,Separator+1,Length(Command)-Separator);
            Delete(Command,Separator,Length(Command)-Separator+1)
          end;
          if Command='' then TextOut(Buffer[I],Destination)
          else TextCommand(Command,Format,Destination);
          InCommand:=False;
          Command:='';
          Format:='-'
        end else InCommand:=True
      end else if not InCommand then TextOut(Buffer[I],Destination)
    end
  until (Remaining=0) or hungupon
end;

{ Retrieve the requested language string. }
function Txt(MessageID: Integer): String;
begin
  CelText(MessageID,0);
  Txt:=''
end;

{ Retrieve the requested language string. }
function TxtUsr(MessageID: Integer): String;
begin
  CelText(MessageID,1);
  TxtUsr:=''
end;

{ Retrieve the numbered language text for display. }
function Txt1(MessageID: Integer; P1: String): String;
begin
  Params[1]:=P1;
  CelText(MessageID,0);
  Txt1:=''
end;

{ Retrieve the numbered language text for display. }
function Txt2(MessageID: Integer; P1,P2: String): String;
begin
  Params[1]:=P1;
  Params[2]:=P2;
  CelText(MessageID,0);
  Txt2:=''
end;

{ Retrieve the numbered language text for display. }
function Txt5(MessageID: Integer; P1,P2,P3,P4,P5: String): String;
begin
  Params[1]:=P1;
  Params[2]:=P2;
  Params[3]:=P3;
  Params[4]:=P4;
  Params[5]:=P5;
  CelText(MessageID,0);
  Txt5:=''
end;

{ Retrieve the numbered language text for display. }
function Txt10(MessageID: Integer; P1,P2,P3,P4,P5,P6,P7,P8,P9,P10: String): String;
begin
  Params[1]:=P1;
  Params[2]:=P2;
  Params[3]:=P3;
  Params[4]:=P4;
  Params[5]:=P5;
  Params[6]:=P6;
  Params[7]:=P7;
  Params[8]:=P8;
  Params[9]:=P9;
  Params[0]:=P10;
  CelText(MessageID,0);
  Txt10:=''
end;

{ Retrieve the numbered language text for display. }
function TxtUsr1(MessageID: Integer; P1: String): String;
begin
  Params[1]:=P1;
  CelText(MessageID,1);
  TxtUsr1:=''
end;

{ Test whether EntryID <> 0. }
function MenuHelp(MessageID: Integer; Parameter: String; ReverseOrder: Boolean): Boolean;
var
  EntryID: Integer;  { Entry ID from FindHelpEntry }
  { Find help entry. }
  function FindHelpEntry(First, Second, Third, Fourth: Integer): Integer;
  begin
    if TextExists(EntryID+First) then FindHelpEntry:=EntryID+First
    else if TextExists(EntryID+Second) then FindHelpEntry:=EntryID+Second
    else if TextExists(EntryID+Third) then FindHelpEntry:=EntryID+Third
    else if TextExists(EntryID+Fourth) then FindHelpEntry:=EntryID+Fourth
    else FindHelpEntry:=0
  end;
begin
  EntryID:=MessageID;
  if TerminalEmulation<1 then EntryID:=EntryID+5;
  case CurrentUser.HelpLevel of
    0,1: EntryID:=FindHelpEntry(0,1,2,3);
    2: EntryID:=FindHelpEntry(1,0,2,3);
    3: EntryID:=FindHelpEntry(2,3,1,0);
    4: if ReverseOrder then EntryID:=FindHelpEntry(2,3,1,0)
       else EntryID:=FindHelpEntry(3,2,1,0)
  end;
  if (EntryID=0) and (TerminalEmulation<1) then begin
    EntryID:=MessageID;
    case CurrentUser.HelpLevel of
      0,1: EntryID:=FindHelpEntry(0,1,2,3);
      2: EntryID:=FindHelpEntry(1,0,2,3);
      3: EntryID:=FindHelpEntry(2,3,1,0);
      4: if ReverseOrder then EntryID:=FindHelpEntry(2,3,1,0)
         else EntryID:=FindHelpEntry(3,2,1,0)
    end
  end;
  if EntryID>0 then Write(Txt2(EntryID,Parameter,StrInt(EntryID)))
  else EntryID:=0;
  MenuHelp:=EntryID<>0
end;

{ Clear text cache. }
procedure ClearTextCache;
begin
  FillChar(CachedText,SizeOf(CachedText),0);
  FillChar(CachedTextLocations,SizeOf(CachedTextLocations),0);
  FillChar(CachedEntries,SizeOf(CachedEntries),0)
end;

{ Update UsedEntries and CachedCount during TextCacheReport. }
procedure TextCacheReport;
var
  SecondColumn: Boolean;  { Second column flag for TextCacheReport }
  I, UsedEntries, CachedCount, CacheUsed: Integer;  { I, used entries, cached count and cache used for TextCacheReport }
begin
  UsedEntries:=0;
  CachedCount:=0;
  CacheUsed:=0;
  Writeln('Ind  Entry  Size   Cache  Loc      Ind  Entry  Size   Cache  Loc');
  SecondColumn:=False;
  for I:=1 to 100 do
    if CachedEntries[I].MessageID<>0 then begin
      Inc(UsedEntries);
      Write(padpipe(StrInt(I),5,' '));
      Write(padpipe(StrInt(CachedEntries[I].MessageID),7,' '));
      Write(padpipe(StrInt(Integer(CachedEntries[I].DataLength)),7,' '));
      if CachedTextLocations[I].DataLength>0 then begin
        Inc(CachedCount);
        CacheUsed:=CacheUsed+CachedTextLocations[I].DataLength;
        Write(padpipe(StrInt(CachedTextLocations[I].DataLength),7,' '));
        Write(padpipe(StrInt(CachedTextLocations[I].DataOffset),9,' '))
      end else Write('                ');
      if SecondColumn then Writeln;
      SecondColumn:=not SecondColumn;
      if I mod (CurrentUser.DisplayLen-2)=0 then WaitKey
    end;
  if SecondColumn then Writeln;
  WaitKey;
  Writeln('Text Cache Report:');
  Writeln('Index Buffers: ',100,'   Maximum Cache Size: ',2048,'b  Maximum Entry Size: ',64,'b');
  Writeln('Total Indexes Used: ',UsedEntries,'  Total Cached: ',CachedCount,'  Total Cache Used: ',CacheUsed);
  WaitKey;
  Writeln('Integer Variables: ');
  for I:=0 to 9 do Writeln('I',I,' = ',AccessInputs[I]);
  Writeln(#13#13)
end;

{ Provide a placeholder entry point for LANGTEXT. }
procedure langtextdummy;
var
  Counter: Integer;  { Counter for langtextdummy }
begin
  Counter:=0
end;

end.
