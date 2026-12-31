{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit SCRCHAT;

{Scripted chat: the sysop's "chat robot". A CHATSCR.<n> script holds
 S (greeting), T/T (word swap pairs), K (keyword) and R (response) lines,
 plus N/M/X fallback lines; the robot types its answers with typos.}

interface

uses Crt, Vars, LANGTEXT, MODEM, UTILLAUN, CALLOG, SUBS1, WINDOWS, TITLEPG, GENSUBS;

const
  UppercaseLetters: set of Char = ['A'..'Z'];
  LowercaseLetters: array['A'..'Z'] of Char = 'abcdefghijklmnopqrstuvwxyz';

var
  ChatScriptFile: Text;  { Text stream }
  ChatScriptPath: String[80];  { Chat script path in SCRCHAT }

procedure ListenHook1;
procedure ListenHook2;
procedure RunChatScript;
procedure ScriptedChat(ScriptNumber: Byte);

implementation

{ Leave the caller state unchanged in this empty hook. }
procedure ListenHook1;
begin
end;

{ Leave the caller state unchanged in this empty hook. }
procedure ListenHook2;
begin
end;

{ Run chat script and update MyLines.Last. }
procedure RunChatScript;
type
  ScriptLine = String[80];
  ScriptLinePtr = ^ScriptLine;
  KeywordLink = record
    Key: String[25];  { +0x00 Key in KeywordLink }
    Response: Integer;  { Response in KeywordLink }
  end;
  ResponseList = record
    Count: Integer;  { +0x00 Count in ResponseList }
    Last: Integer;  { Last in ResponseList }
    Lines: array[0..20] of ScriptLinePtr;  { Lines entries in ResponseList }
  end;
var
  Line: String;  { Line for RunChatScript }
  Done: Boolean;  { Signals completion of the loop }
  Keyword: String;  { Keyword for RunChatScript }
  Input: String;  { Input for RunChatScript }
  CurResponse: Integer;  { Current response for RunChatScript }
  I: Integer;
  LinkIndex: Integer;  { Link index for RunChatScript }
  Links: array[1..200] of KeywordLink;  { Links table for RunChatScript }
  Found: Boolean;  { Indicates a matching entry }
  LinkCount: Integer;  { Link count for RunChatScript }
  MatchPos: Integer;  { Index into Responses }
  MyLines: ResponseList;  { My lines for RunChatScript }
  Remembered: String;  { Remembered for RunChatScript }
  NoMatchLines: ResponseList;  { No match lines for RunChatScript }
  NoInput: Boolean;  { No input flag for RunChatScript }
  NoInputLines: ResponseList;  { No input lines for RunChatScript }
  Rest: String;  { Rest for RunChatScript }
  Punctuation: set of Char;  { Punctuation for RunChatScript }
  Pick: Integer;  { Pick for RunChatScript }
  Reply: String;  { Reply for RunChatScript }
  ResponseCount: Integer;  { Response count for RunChatScript }
  Responses: array[1..200] of ResponseList;  { Responses table for RunChatScript }
  Unused: Integer;
  StartLines: ResponseList;  { Start lines for RunChatScript }
  SwapCount: Integer;  { Swap count for RunChatScript }
  SwapFrom: array[1..24] of String[12];  { Swap from table for RunChatScript }
  SwapTo: array[1..24] of String[12];  { Swap to table for RunChatScript }
  RestLen: Byte;  { Rest length for RunChatScript }

  { Right-align text in the target field. }
  function Right(S: String; Count: Integer): String;
  begin
    Right:=Copy(S,Length(S)-Count+1,Count);
  end;

  { Update Key for RunChatScript. }
  procedure Say(S: String);
  var Unused2: Integer;  { Reserved storage }
      Key: Char;  { Key for Say }
      I: Integer;

    { Write output for Say. }
    procedure TypeChar(Ch: Char);
    begin
      Delay(Random(75)+130);
      if Ch in UppercaseLetters then Ch:=LowercaseLetters[Ch];
      Write(Ch)
    end;

  begin
    Write('|1');
    for I:=1 to Length(S) do begin
      if Length(S)>I then
        case S[I] of
          '%': S:=Copy(S,1,I)+CurrentUser.Handle+Copy(S,I+1,Length(S)-I);
          '~': S:=Copy(S,1,I)+getlastcaller(Random(10))+Copy(S,I+1,Length(S)-I);
        end;
      if Random(50)=0 then begin
        TypeChar(Chr(Random(26)+65));
        if Random(4)<3 then begin
          Delay(Random(100)+430);
          TypeChar(#8);
          TypeChar(S[I])
        end
      end else TypeChar(S[I]);
      if NumChars>0 then begin
        Key:=GetChar;
        Write('|2'+Key+'|1')
      end
    end;
    Delay(Random(40)+160);
    Writeln
  end;

  { Load script and update LineNumber. }
  procedure LoadScript;
  var Skip: Boolean;  { Skip flag for LoadScript }
      LineNumber: Integer;  { Line number for LoadScript }
      Command: Char;  { Command being processed }

    { Update LineNumber and Line for LoadScript. }
    procedure NextLine;
    begin
      repeat
        if not Eof(ChatScriptFile) then begin
          LineNumber:=LineNumber+1;
          Readln(ChatScriptFile,Line);
          if Line='' then Line:=';'
        end else Line:=#0
      until Line[1]<>';'
    end;

    { Add swap and update SwapCount. }
    procedure AddSwap;
    begin
      if SwapCount<>24 then begin
        SwapCount:=SwapCount+1;
        Line[0]:=Pred(Line[0]);
        SwapFrom[SwapCount]:=Line;
        NextLine;
        if Line[1]='T' then begin
          Delete(Line,1,1);
          Line[0]:=Pred(Line[0]);
          SwapTo[SwapCount]:=Line
        end else Done:=True
      end
    end;

    { Add link and update LinkCount. }
    procedure AddLink;
    begin
      if LinkCount<>200 then begin
        LinkCount:=LinkCount+1;
        Line[0]:=Pred(Line[0]);
        Links[LinkCount].Key:=Line;
        Links[LinkCount].Response:=CurResponse
      end else Done:=True
    end;

    { Add line. }
    procedure AddLine(var List: ResponseList);
    begin
      with List do
        if Count<=20 then begin
          New(Lines[Count]);
          Lines[Count]^:=Line;
          Count:=Count+1
        end else Done:=True
    end;

    { Add response and update ResponseCount. }
    procedure AddResponse;
    begin
      with Responses[CurResponse] do begin
        ResponseCount:=ResponseCount+1;
        Count:=0;
        while Command='R' do begin
          AddLine(Responses[CurResponse]);
          NextLine;
          Command:=Line[1];
          Delete(Line,1,1)
        end
      end;
      CurResponse:=CurResponse+1;
      Skip:=Command<>#0
    end;

  begin
    Assign(ChatScriptFile,ChatScriptPath);
    Reset(ChatScriptFile);
    LineNumber:=0;
    if IOResult<>0 then Done:=True
    else begin
      LinkCount:=0;
      SwapCount:=0;
      CurResponse:=1;
      MyLines.Count:=0;
      NoInputLines.Count:=0;
      NoMatchLines.Count:=0;
      StartLines.Count:=0;
      ResponseCount:=0;
      Skip:=False;
{$I+}
      while not Eof(ChatScriptFile) and not Done do begin
        if not Skip then begin
          NextLine;
          Command:=Line[1];
          Delete(Line,1,1)
        end;
        Skip:=False;
        case Command of
          'S': AddLine(StartLines);
          'T': AddSwap;
          'N': AddLine(NoInputLines);
          'M': AddLine(MyLines);
          'X': AddLine(NoMatchLines);
          'K': AddLink;
          'R': AddResponse;
        else
        end
      end;
      close(ChatScriptFile)
    end;
    if Done then Write(Usr,TxtUsr1(45,StrInt(LineNumber)))
  end;

  { Update Input and Leaving for RunChatScript. }
  procedure Listen;
  var J: Byte;
      Returns: Byte;  { Returns for Listen }
      Key: ChatKey;  { Key for Listen }
      Ch: Char;
      LocalKey: Boolean;  { Local key flag for Listen }
      Leaving: Boolean;  { Leaving flag for Listen }
      Finished: Boolean;  { Finished flag for Listen }
      Idle: Word;  { Idle for Listen }
      Typed: String[80];  { Typed for Listen }
  begin
    ListenHook1;
    ListenHook2;
    Input:='';
    Leaving:=False;
    Finished:=False;
    Typed:='';
    Idle:=0;
    Returns:=0;
    Write('|2');
    repeat
      LocalKey:=False;
      Ch:=#0;
      if keyhit then begin
        bioschatkey(Key);
        Ch:=Key.Code;
        LocalKey:=True
      end else if NumChars>0 then Ch:=GetChar
      else begin
        Ch:=#0;
        if Idle>0 then Inc(Idle)
      end;
      if Ch=#13 then Inc(Returns)
      else if Ch<>#0 then Returns:=0;
      if Ch<>#0 then Idle:=1;
      Delay(1);
      if Idle>1500 then Returns:=2;
      if LocalKey then begin
        if Key.Extended then
          case Ch of
            #59: Leaving:=True;
            #61: ;
            #62: Leaving:=True;
            #63,#60: ShowUtilityLauncher(CurrentUser);
            #64: ;
            #65: ;
            #66: ;
            #67: ;
            #68: ;
          end
        else
          case Ch of
            #8,#127,#14: Write(#8,' ',#8);
            #13: begin
                   Writeln;
                   BottomLine
                 end;
          else
            if not Carrier then begin
              Typed:=Typed+Ch;
              Input:=Input+Ch;
              Write(Ch)
            end else begin
              Write(Ch);
              Returns:=0;
              Idle:=0
            end
          end
      end else if Ch<>#0 then
        case Ch of
          #0: ;
          #8,#127: Write(#8,' ',#8);
          #13: begin
                 Writeln;
                 BottomLine
               end;
        else
          Write('|2');
          Input:=Input+Ch;
          Typed:=Typed+Ch;
          Write(Ch)
        end;
      if Returns>1 then Finished:=True;
      if Leaving then Input:='QUIT'
    until Finished or hungupon;
    Delay(Random(2500));
    Line:='';
    I:=0;
    for J:=1 to Length(Input) do
      if not (Input[J] in Punctuation) then begin
        I:=I+1;
        Line[I]:=UpCase(Input[J])
      end;
    Line[0]:=Chr(I);
    while Line[Length(Line)]=' ' do Line[0]:=Pred(Line[0]);
    while Line[1]=' ' do begin
      Line[1]:=#0;
      Delete(Line,1,1)
    end;
    NoInput:=Line='';
    Input:='  '+Line+'  ';
    if (Pos('QUIT',Input)>0) or (Pos('BYE',Input)>0) or (Pos('LATER',Input)>0) or (Pos('L8R',Input)>0) then begin
      Writeln;
      Say('I gotta run.. talk to ya later...');
      Done:=True
    end
  end;

  { Find keyword. }
  procedure FindKeyword;
  var P: Integer;
  begin
    Found:=False;
    Keyword:='';
    Rest:='';
    LinkIndex:=0;
    while not Found and (LinkIndex<>LinkCount) do begin
      LinkIndex:=LinkIndex+1;
      for P:=1 to Length(Input)-Length(Links[LinkIndex].Key)+1 do
        if Copy(Input,P,Length(Links[LinkIndex].Key))=upstring(Links[LinkIndex].Key) then begin
          Keyword:=Links[LinkIndex].Key;
          MatchPos:=P;
          Found:=True
        end
    end;
    if Found then
      Rest:=' '+Right(Input,Length(Input)-Length(Keyword)-MatchPos+1)+' '
  end;

  { Update MatchPos and Rest for RunChatScript. }
  procedure SwapWords;
  var T: Integer;
  begin
    MatchPos:=1;
    while Length(Rest)>=MatchPos do begin
      for T:=1 to SwapCount do
        if Copy(Rest,MatchPos,Length(SwapFrom[T]))=SwapFrom[T] then begin
          Rest:=Copy(Rest,1,MatchPos-1)+SwapTo[T]+Right(Rest,Length(Rest)-MatchPos-Length(SwapFrom[T])+1);
          MatchPos:=Length(SwapTo[T])+MatchPos-2
        end;
      MatchPos:=MatchPos+1
    end;
    while Rest[1]=' ' do begin
      Rest[1]:=#0;
      Delete(Rest,1,1)
    end;
    RestLen:=Length(Rest);
    while Rest[RestLen]=' ' do RestLen:=RestLen-1;
    Rest[0]:=Chr(RestLen);
    if Keyword='MY ' then Remembered:=Rest
  end;

  { Update Pick and Reply for RunChatScript. }
  procedure Respond(var List: ResponseList; var Subject: String);
  begin
    with List do begin
      Pick:=Random(Count);
      if Count>1 then
        while Pick=Last do Pick:=Random(Count);
      Reply:=Lines[Pick]^;
      Last:=Pick;
      I:=Pos('*',Reply);
      if I=0 then Say(Reply)
      else begin
        if Length(Reply)-1<>I then
          Line:=Copy(Reply,1,I-1)+' '+Subject+' '+Copy(Reply,I+1,Length(Reply)-I)
        else
          Line:=Copy(Reply,1,I-1)+' '+Subject+Reply[I+1];
        Say(Line)
      end;
      Writeln
    end
  end;

  { Update Line and CurResponse for RunChatScript. }
  procedure Answer;
  begin
    Writeln;
    if not Found then begin
      if (Remembered<>'') and (Random(5)=0) then Respond(MyLines,Remembered)
      else begin
        Line:='';
        if NoInput then Respond(NoInputLines,Line)
        else Respond(NoMatchLines,Line)
      end
    end else begin
      CurResponse:=Links[LinkIndex].Response;
      Respond(Responses[CurResponse],Rest)
    end
  end;

begin
  MyLines.Last:=-1;
  NoInputLines.Last:=-1;
  NoMatchLines.Last:=-1;
  for I:=1 to 200 do Responses[I].Last:=-1;
  Punctuation:=['!',',','.',';','?'];
  Remembered:='';
  Done:=False;
  Writeln;
  LoadScript;
  if not Done then begin
    I:=Random(StartLines.Count);
    Say(StartLines.Lines[I]^);
    Writeln;
    Listen;
    while not Done do begin
      FindKeyword;
      if Found then SwapWords;
      Answer;
      if not Done then Listen
    end
  end;
  for I:=1 to StartLines.Count do Dispose(StartLines.Lines[I-1]);
  for I:=1 to NoInputLines.Count do Dispose(NoInputLines.Lines[I-1]);
  for I:=1 to NoMatchLines.Count do Dispose(NoMatchLines.Lines[I-1]);
  for I:=1 to MyLines.Count do Dispose(MyLines.Lines[I-1]);
  for MatchPos:=1 to ResponseCount do
    with Responses[MatchPos] do
      for I:=1 to Count do Dispose(Lines[I-1])
end;

{ Update ModemInLock and ModemOutLock during ScriptedChat. }
procedure ScriptedChat(ScriptNumber: Byte);
var Unused: Byte;
    Key: Char;  { Key for ScriptedChat }
begin
  Randomize;
  ModemInLock:=True;
  ModemOutLock:=True;
  if ScriptNumber=0 then begin
    Writeln;
    Write(TxtUsr(48));
    repeat until KeyPressed;
    Key:=ReadKey;
    ScriptNumber:=valu(Key);
    if ScriptNumber=0 then ScriptNumber:=1
  end;
  ChatScriptPath:=Setup.Main_Dir+'CHATSCR.'+StrInt(ScriptNumber);
  ModemInLock:=False;
  ModemOutLock:=False;
  if not exist(ChatScriptPath) then begin
    Write(TxtUsr(47))
  end else begin
    Write(Txt1(1448,Setup.Appear));
    RunChatScript;
    Write(Txt1(1449,Setup.DisAppear))
  end
end;

{$I-}

begin
end.
