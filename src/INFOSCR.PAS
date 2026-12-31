{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit INFOSCR;
{Celerity infoscript input, formatting, and answer-file handling.}

interface

type ScriptNames = array[1..4] of String[12];
     ScriptPositions = array[1..4] of LongInt;

var
  ScriptFiles: ScriptNames;  { Script files in INFOSCR }
  ReturnPositions: ScriptPositions;  { Return positions in INFOSCR }
  ReturnLabels: array[1..6] of String[20];  { Return labels table }
  IncludeDepth, ReturnDepth, LoopDepth: Byte;  { Include depth, return depth and loop depth }
  ScriptFile: File;  { Binary file handle }
  ScriptError: Boolean;  { Script error flag }
  ScriptBuffer: array[1..512] of Char;  { Script buffer table }
  BufferCount, BufferIndex: Integer;  { Buffer count and buffer index }
  NextPosition: LongInt;  { Next position in INFOSCR }

procedure FillInfBuffer;
function InfMatch(Left, Right: String): Boolean;
function OpenInfAnswers(Path: String; CreateIfMissing: Boolean): Boolean;
procedure ShowInfFile(Path: String);
function InfKey: Char;
function InfInput(Mask: String): String;
function NextInfToken: String;
function FindInfLabel(LabelName: String): Boolean;
procedure InfCommand(Command: String);
procedure InitInf;
function PushInf(Path: String): Boolean;
procedure RunInf;
procedure Infoscript(Path: String);

implementation

uses Crt, Dos, Vars, GenSubs, Subs1, MainCore, LangText, TermIO;

{ Fill inf buffer and update Status. }
procedure FillInfBuffer;
var Status: Word;  { Status from ResetFile }
begin
  Status:=ResetFile(ScriptFile,1,2);
  if Status<>0 then begin
    ScriptError:=True;
    Exit
  end else begin
    Seek(ScriptFile,NextPosition);
    BufferCount:=0;
    BlockRead(ScriptFile,ScriptBuffer,SizeOf(ScriptBuffer),BufferCount);
    BufferIndex:=0;
    NextPosition:=FilePos(ScriptFile);
    close(ScriptFile)
  end
end;

{ Evaluate InfMatch using Left and UpCase. }
function InfMatch(Left, Right: String): Boolean;
var I: Byte;
begin
  for I:=1 to Length(Left) do Left[I]:=UpCase(Left[I]);
  for I:=1 to Length(Right) do Right[I]:=UpCase(Right[I]);
  if Left=Right then InfMatch:=True
  else InfMatch:=False
end;

{ Test whether IOResult = 0. }
function OpenInfAnswers(Path: String; CreateIfMissing: Boolean): Boolean;
var
  F: File;  { File opened using Path }
  Status: Integer;  { Status for OpenInfAnswers }
begin
  Status:=IOResult;
  Assign(F,Path);
  Reset(F,128);
  Status:=IOResult;
  if Status<>0 then begin
    OpenInfAnswers:=False;
    if CreateIfMissing then begin
      Rewrite(F,1);
      WriteLn('File ',Path,' dos not exist. Attempting to create.');
      OpenInfAnswers:=IOResult=0
    end
  end else OpenInfAnswers:=True;
  close(F)
end;

{ Show inf file using CelTextFile. }
procedure ShowInfFile(Path: String);
var Reserved: array[1..130] of Byte;  { Reserved storage }
begin
  CelTextFile(Path,0)
end;

{ Evaluate InfKey using waitforchar. }
function InfKey: Char;
var Ch: Char;
begin
  Ch:=waitforchar;
  if Ch=#27 then Ch:=#0;
  InfKey:=Ch
end;

{ Update Last and Capitalize during InfInput. }
function InfInput(Mask: String): String;
var
  Last, Index: Byte;  { Last and index for InfInput }
  Ch: Char;
  Answer: String;  { Answer for InfInput }
  Capitalize: Boolean;  { Capitalize flag for InfInput }

  { Write output for InfInput. }
  procedure InfBackspace(Position: Integer);
  begin
    if Position=0 then begin
      Write(#7);
      Exit
    end else begin
      Dec(Index);
      Write(#8);
      Write(' ');
      Write(#8)
    end
  end;

  { Handle editing using InfBackspace. }
  function HandleEditing(Key: Char): Boolean;
  begin
    if Key=#13 then begin
      Answer[0]:=Chr(Index-1);
      Index:=Last;
      HandleEditing:=True
    end else if Key=#8 then begin
      if Index>0 then Index:=Index-1;
      InfBackspace(Index);
      HandleEditing:=True
    end else HandleEditing:=False
  end;

begin
  Last:=Length(Mask);
  Capitalize:=True;
  for Index:=1 to Last do begin
    if Index=Last then begin
      Answer[0]:=Chr(Index-1);
      Ch:=InfKey;
      if hungupon then begin
        InfInput:='<< Carrier Lost >>';
        Exit
      end;
      if Ch=#8 then begin
        if HandleEditing(#8) then
      end else if Ch<>#13 then begin
        Index:=Index-1;
        Write(#7)
      end
    end else
      case Mask[Index] of
        '!': begin
          Ch:=InfKey;
          if not HandleEditing(Ch) and (Ch<>#8) then begin
            Answer[Index]:=Ch;
            Write(Ch)
          end
        end;
        '$': begin
          Ch:=InfKey;
          Ch:=UpCase(Ch);
          if not HandleEditing(Ch) and (Ch<>#8) then begin
            Answer[Index]:=Ch;
            Write(Ch)
          end
        end;
        '%': begin
          Ch:=InfKey;
          if Capitalize and (Ch<>' ') then begin
            Ch:=UpCase(Ch);
            Capitalize:=False
          end;
          if (Ch=' ') and not Capitalize then Capitalize:=True;
          if not HandleEditing(Ch) and (Ch<>#8) then begin
            Answer[Index]:=Ch;
            Write(Ch)
          end
        end;
        '&': begin
          Ch:=InfKey;
          if not HandleEditing(Ch) then
            if Ch in [' ','-'..'.',':'..';','A'..'Z','a'..'z'] then begin
              Answer[Index]:=Ch;
              Write(Ch)
            end else begin
              Index:=Index-1;
              Write(#7)
            end
        end;
        '#': begin
          Ch:=InfKey;
          if not HandleEditing(Ch) then
            if Ch in [' ','+','-'..'9'] then begin
              Answer[Index]:=Ch;
              Write(Ch)
            end else begin
              Index:=Index-1;
              Write(#7)
            end
        end;
        '@': begin
          Ch:=InfKey;
          if not HandleEditing(Ch) then
            if Ch in [' ','-'..'.','0'..';','A'..'Z','a'..'z'] then begin
              Answer[Index]:=Ch;
              Write(Ch)
            end else begin
              Index:=Index-1;
              Write(#7)
            end
        end
      end
  end;
  InfInput:=Answer
end;

{ Return Command. }
function NextInfToken: String;
var
  Command: String;  { Command being processed }
  Unused: Boolean;
begin
  Unused:=False;
  Command:='';
  repeat
    if BufferIndex=BufferCount then FillInfBuffer;
    Inc(BufferIndex);
    if ScriptBuffer[BufferIndex]<>'`' then Command:=Command+ScriptBuffer[BufferIndex]
  until hungupon or (ScriptBuffer[BufferIndex]='`') or
        ((BufferCount<512) and (BufferIndex=BufferCount));
  NextInfToken:=Command
end;

{ Find inf label and update NextPosition. }
function FindInfLabel(LabelName: String): Boolean;
var
  Ch: Char;
  Token, Name: String;  { Token and name for FindInfLabel }
  Found: Boolean;  { Indicates a matching entry }
begin
  Found:=False;
  NextPosition:=0;
  FillInfBuffer;
  repeat
    if BufferIndex=BufferCount then FillInfBuffer;
    repeat
      Inc(BufferIndex);
      Ch:=ScriptBuffer[BufferIndex];
      if Ch='`' then begin
        Token:=NextInfToken;
        if InfMatch(Copy(Token,1,5),'LABEL') then begin
          Name:=Copy(Token,Pos('<',Token)+1,Pos('>',Token)-Pos('<',Token)-1);
          if InfMatch(Name,LabelName) then Found:=True
        end
      end
    until hungupon or Found or (BufferIndex=BufferCount)
  until hungupon or (BufferCount=0) or Found;
  if Found then FindInfLabel:=True
  else FindInfLabel:=False
end;

{ Update Status and Width during InfCommand. }
procedure InfCommand(Command: String);
var
  Key: Char;  { Data written to TempText }
  Token, Mask: String;  { Token and mask for InfCommand }
  Index, Status, Unused: Integer;  { Index, status and unused for InfCommand }
  Question: String;  { Question for InfCommand }
  Width: Integer;  { Horizontal extent }
  Answer: String;  { Answer from InfInput }
  Number, NumberError: Integer;  { Number and number error for InfCommand }
  Yes: Boolean;  { Yes flag for InfCommand }
  LastAnswer: String;  { Last answer for InfCommand }
  TempText: Text;  { File opened using Setup.Node_Dir }
begin
  if IOResult=0 then;
  Assign(TempText,Setup.Node_Dir+'tempform.$$$');
  Append(TempText);
  Status:=IOResult;
  if IOResult<>0 then begin
    WriteLn('Error');
    Exit
  end;
  Width:=0;
  Question:='Question';
  Answer:='';
  Yes:=True;
  Token:=Command;
  case UpCase(Token[1]) of
    'I': case UpCase(Token[2]) of
      'P': begin
        if Pos('<',Token)>0 then begin
          Mask:=Copy(Token,Pos('<',Token)+1,Pos('>',Token)-Pos('<',Token)-1);
          Question:=Mask
        end;
        if Pos('=',Token)>0 then begin
          Mask:=Token[Pos('=',Token)+1];
          if Token[Pos('=',Token)+2] in ['+','-','0'..'9'] then Mask:=Mask+Token[Pos('=',Token)+1];
          Val(Mask,Width,Index)
        end;
        if Width>0 then begin
          Mask:='';
          for Index:=1 to Width+1 do Mask:=Mask+'#';
          Answer:=InfInput(Mask)
        end else begin
          Mask:='';
          for Index:=1 to 71 do Mask:=Mask+'#';
          Answer:=InfInput(Mask)
        end;
        if Token[Length(Token)]='!' then
        else WriteLn(TempText,Question,Answer);
        LastAnswer:=Answer
      end;
      'A': case UpCase(Token[3]) of
        'C': begin
          if Pos('<',Token)>0 then begin
            Mask:=Copy(Token,Pos('<',Token)+1,Pos('>',Token)-Pos('<',Token)-1);
            Question:=Mask
          end;
          if Pos('=',Token)>0 then begin
            Mask:=Token[Pos('=',Token)+1];
            if Token[Pos('=',Token)+2] in ['0'..'9'] then Mask:=Mask+Token[Pos('=',Token)+2];
            Val(Mask,Width,Index)
          end;
          if Width>0 then begin
            Mask:='';
            for Index:=1 to Width+1 do Mask:=Mask+'$';
            Answer:=InfInput(Mask)
          end else begin
            Mask:='';
            for Index:=1 to 71 do Mask:=Mask+'$';
            Answer:=InfInput(Mask)
          end;
          if Token[Length(Token)]='!' then
          else WriteLn(TempText,Question,Answer);
          LastAnswer:=Answer
        end;
        'P': begin
          if Pos('<',Token)>0 then begin
            Mask:=Copy(Token,Pos('<',Token)+1,Pos('>',Token)-Pos('<',Token)-1);
            Question:=Mask
          end;
          if Pos('=',Token)>0 then begin
            Mask:=Token[Pos('=',Token)+1];
            if Token[Pos('=',Token)+2] in ['0'..'9'] then Mask:=Mask+Token[Pos('=',Token)+2];
            Val(Mask,Width,Index)
          end;
          if Width>0 then begin
            Mask:='';
            for Index:=1 to Width+1 do Mask:=Mask+'%';
            Answer:=InfInput(Mask)
          end else begin
            Mask:='';
            for Index:=1 to 71 do Mask:=Mask+'%';
            Answer:=InfInput(Mask)
          end;
          if Token[Length(Token)]='!' then
          else WriteLn(TempText,Question,Answer);
          LastAnswer:=Answer
        end;
      else
        if Pos('<',Token)>0 then begin
          Mask:=Copy(Token,Pos('<',Token)+1,Pos('>',Token)-Pos('<',Token)-1);
          Question:=Mask
        end;
        if Pos('=',Token)>0 then begin
          Mask:=Token[Pos('=',Token)+1];
          if Token[Pos('=',Token)+2] in ['0'..'9'] then Mask:=Mask+Token[Pos('=',Token)+2];
          Val(Mask,Width,Index)
        end;
        if Width>0 then begin
          Mask:='';
          for Index:=1 to Width+1 do Mask:=Mask+'!';
          Answer:=InfInput(Mask)
        end else begin
          Mask:='';
          for Index:=1 to 71 do Mask:=Mask+'!';
          Answer:=InfInput(Mask)
        end;
        if Token[Length(Token)]='!' then
        else WriteLn(TempText,Question,Answer);
        LastAnswer:=Answer
      end;
      'N': if UpCase(Token[3])='T' then begin
        if Pos('<',Token)>0 then begin
          Mask:=Copy(Token,Pos('<',Token)+1,Pos('>',Token)-Pos('<',Token)-1);
          Question:=Mask
        end;
        if Pos('=',Token)>0 then begin
          Mask:=Token[Pos('=',Token)+1];
          if Token[Pos('=',Token)+2] in ['0'..'9'] then Mask:=Mask+Token[Pos('=',Token)+2];
          Val(Mask,Width,Index)
        end;
        if Width>0 then begin
          Mask:='';
          for Index:=1 to Width+1 do Mask:=Mask+'@';
          Answer:=InfInput(Mask)
        end else begin
          Mask:='';
          for Index:=1 to 71 do Mask:=Mask+'@';
          Answer:=InfInput(Mask)
        end;
        if Token[Length(Token)]='!' then
        else WriteLn(TempText,Question,Answer);
        LastAnswer:=Answer
      end else begin
        if Pos('<',Token)>0 then begin
          Mask:=Copy(Token,Pos('<',Token)+1,Pos('>',Token)-Pos('<',Token)-1);
          Question:=Mask
        end;
        if Pos('=',Token)>0 then begin
          Mask:=Token[Pos('=',Token)+1];
          if Token[Pos('=',Token)+2] in ['0'..'9'] then Mask:=Mask+Token[Pos('=',Token)+2];
          Val(Mask,Width,Index)
        end;
        if Width>0 then begin
          Mask:='';
          for Index:=1 to Width+1 do Mask:=Mask+'#';
          Answer:=InfInput(Mask)
        end else begin
          Mask:='';
          for Index:=1 to 71 do Mask:=Mask+'#';
          Answer:=InfInput(Mask)
        end;
        if Token[Length(Token)]='!' then
        else WriteLn(TempText,Question,Answer);
        LastAnswer:=Answer
      end;
      'T': begin
        if Pos('<',Token)>0 then begin
          Mask:=Copy(Token,Pos('<',Token)+1,Pos('>',Token)-Pos('<',Token)-1);
          Question:=Mask
        end;
        if Pos('=',Token)>0 then begin
          Mask:=Token[Pos('=',Token)+1];
          if Token[Pos('=',Token)+2] in ['0'..'9'] then Mask:=Mask+Token[Pos('=',Token)+2];
          Val(Mask,Width,Index)
        end;
        if Width>0 then begin
          Mask:='';
          for Index:=1 to Width+1 do Mask:=Mask+'&';
          Answer:=InfInput(Mask)
        end else begin
          Mask:='';
          for Index:=1 to 71 do Mask:=Mask+'&';
          Answer:=InfInput(Mask)
        end;
        if Token[Length(Token)]='!' then
        else WriteLn(TempText,Question,Answer);
        LastAnswer:=Answer
      end;
      'Y': begin
        if UpCase(Token[4])='N' then begin
          Write('NO/yes?');
          Yes:=False
        end else begin
          Write('YES/no?');
          Yes:=True
        end;
        if Pos('<',Token)>0 then begin
          Mask:=Copy(Token,Pos('<',Token)+1,Pos('>',Token)-Pos('<',Token)-1);
          Question:=Mask
        end;
        repeat
          Key:=UpCase(waitforchar);
          if (Key<>#13) and (Key<>'Y') and (Key<>'N') then
            if Yes then begin
              Write(#8#8#8#8#8#8#8'NO/yes?');
              Yes:=False
            end else begin
              Write(#8#8#8#8#8#8#8'YES/no?');
              Yes:=True
            end
        until (Key=#13) or (Key='Y') or (Key='N') or hungupon;
        if Key='Y' then Yes:=True
        else if Key='N' then Yes:=False;
        if Yes then Write(#8#8#8#8#8#8#8'YES/no?')
        else Write(#8#8#8#8#8#8#8'NO/yes?');
        if Yes then LastAnswer:='YES'
        else LastAnswer:='NO';
        if Token[Length(Token)]='!' then
        else WriteLn(TempText,Question,LastAnswer)
      end;
      'F': case UpCase(Token[3]) of
        'Y': begin
          Mask:=Copy(Token,6,256);
          if InfMatch(LastAnswer,'YES') then InfCommand(Mask)
        end;
        'N': if UpCase(Token[4])='S' then begin
          Mask:=Copy(Token,Pos('(',Token)+1,Pos(')',Token)-Pos('(',Token)-1);
          Question:=Copy(Token,Pos('>',Token)+1,Length(Token));
          if InfMatch(Mask,LastAnswer) then InfCommand(Question)
        end else begin
          Mask:=Copy(Token,6,256);
          if InfMatch(LastAnswer,'NO') then InfCommand(Mask)
        end;
        'G': begin
          Mask:=Copy(Token,Pos('(',Token),Pos(')',Token));
          Question:=Copy(Token,Pos('>',Token)+1,Length(Token));
          Val(Mask,Width,Index);
          Val(LastAnswer,Number,NumberError);
          if (Index=0) and (NumberError=0) and (Number>Width) then InfCommand(Question)
        end;
        'L': begin
          Mask:=Copy(Token,Pos('(',Token),Pos(')',Token));
          Question:=Copy(Token,Pos('>',Token)+1,Length(Token));
          Val(Mask,Width,Index);
          Val(LastAnswer,Number,NumberError);
          if (Index=0) and (NumberError=0) and (Number<Width) then InfCommand(Question);
          InfCommand(Question)
        end;
        'C': begin
          Mask:=Copy(Token,Pos('(',Token),Pos(')',Token));
          Question:=Copy(Token,Pos('>',Token)+1,Length(Token));
          if Mask=LastAnswer then InfCommand(Mask)
        end
      end
    end;
    'F': case UpCase(Token[2]) of
      'Q': ScriptError:=True;
      'W': begin
        Mask:=Copy(Token,Pos('"',Token)+1,Length(Token)-1-Pos('"',Token));
        WriteLn(TempText,Mask)
      end
    end;
    'G': case UpCase(Token[3]) of
      'T': begin
        Mask:=Copy(Token,Pos('=',Token)+1,Length(Token));
        ReturnPositions[ReturnDepth+1]:=FilePos(ScriptFile)+BufferIndex-BufferCount;
        if not FindInfLabel(Mask) then NextPosition:=ReturnPositions[ReturnDepth+1]
      end;
      'S': begin
        Mask:=Copy(Token,Pos('=',Token)+1,Length(Token));
        Inc(ReturnDepth);
        ReturnPositions[ReturnDepth]:=NextPosition+BufferIndex-BufferCount;
        ReturnLabels[ReturnDepth]:=Mask;
        if not FindInfLabel(Mask) then begin
          NextPosition:=ReturnPositions[ReturnDepth];
          Dec(ReturnDepth)
        end
      end
    end
  end;
  if InfMatch(Copy(Token,1,5),'LABEL') then
    Mask:=Copy(Token,Pos('<',Token)+1,Pos('>',Token)-Pos('<',Token)-1);
  if InfMatch(Copy(Token,1,6),'RETURN') then begin
    NextPosition:=ReturnPositions[ReturnDepth];
    FillInfBuffer;
    Dec(ReturnDepth)
  end;
  if InfMatch(Copy(Token,1,2),'CR') then begin
    Write(Setup.PauseString);
    Mask:=InfInput('!')
  end;
  if InfMatch(Copy(Token,1,4),'POS=') then
    ansigotoxy(valu(Copy(Token,5,2)),valu(Copy(Token,8,2)));
  if InfMatch(Copy(Token,1,3),'CLS') then ansicls;
  if InfMatch(Copy(Token,1,5),'XPOS=') then gotox(valu(Copy(Token,6,2)));
  if InfMatch(Copy(Token,1,5),'YPOS=') then gotoy(valu(Copy(Token,6,2)));
  if InfMatch(Copy(Token,1,6),'SPYSNO') then begin
    repeat
      Key:=waitforchar
    until (UpCase(Key)='Y') or (UpCase(Key)='N') or hungupon;
    if UpCase(Key)='Y' then LastAnswer:='YES'
    else LastAnswer:='NO';
    if Token[Length(Token)]='!' then
    else WriteLn(TempText,Question,LastAnswer)
  end;
  if InfMatch(Copy(Token,1,6),'INPUT1') then begin
    Key:=waitforchar;
    LastAnswer:=UpCase(Key);
    if Token[Length(Token)]='!' then
    else WriteLn(TempText,Question,LastAnswer)
  end;
  if InfMatch(Copy(Token,1,2),'IQ') then begin
    Key:=waitforchar;
    Write(Key);
    LastAnswer:=UpCase(Key);
    if Token[Length(Token)]='!' then
    else Write(TempText,Key)
  end;
  if InfMatch(Copy(Token,1,7),'DISPLAY') then begin
    Mask:=Copy(Token,Pos('=',Token)+1,Length(Token));
    ShowInfFile(Mask)
  end;
  if InfMatch(Copy(Token,1,4),'BEEP') then WriteLn(#7);
  if InfMatch(Copy(Token,1,6),'DELAY=') then begin
    Delete(Token,1,6);
    Delay(valu(Token)*1000)
  end;
  if InfMatch(Copy(Token,1,7),'SYSBEEP') then begin
    for Index:=1 to 10 do begin
      Sound(1000);
      Delay(200);
      Sound(500);
      Delay(200)
    end;
    NoSound
  end;
  if InfMatch(Copy(Token,1,10),'WHOSTHEMAN') then begin
    WriteLn;
    Write('Who dunit? ');
    if InfMatch(InfInput(Mask),'The Butler Did It') then begin
      WriteLn;
      Write('컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴�');
      WriteLn('Infoscripts for Celerity written by Robert Enquist');
      WriteLn('Celerity is the supreme god! Submit or be laughed at!');
      WriteLn('Ugpd vya doep wlajksd kiu tuueiop capso!');
      Write('컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴�')
    end
  end;
  if InfMatch(Copy(Token,1,8),'DOWNLOAD') then
    Mask:=Copy(Token,Pos('<',Token)+1,Pos('>',Token)-Pos('<',Token)-1);
  if InfMatch(Copy(Token,1,6),'UPLOAD') then
    Mask:=Copy(Token,Pos('<',Token)+1,Pos('>',Token)-Pos('<',Token)-1);
  if InfMatch(Copy(Token,1,7),'EXECUTE') then begin
    Mask:=Copy(Token,Pos('<',Token)+1,Pos('>',Token)-Pos('<',Token)-1);
    Exec(GetEnv('COMSPEC'),Mask)
  end;
  TextClose(TempText);
  close(TempText)
end;

{ Initialize inf and update IncludeDepth. }
procedure InitInf;
begin
  FillChar(ScriptFiles,SizeOf(ScriptFiles),0);
  FillChar(ReturnPositions,SizeOf(ReturnPositions),0);
  FillChar(ReturnLabels,SizeOf(ReturnLabels),0);
  IncludeDepth:=0;
  ReturnDepth:=0;
  LoopDepth:=0;
  ScriptError:=False
end;

{ Push inf and update Status. }
function PushInf(Path: String): Boolean;
var Status: Integer;  { Status from ResetFile }
begin
  if IOResult<>0 then;
  if IncludeDepth=4 then begin
    WriteLn('This INF Exceeds The maximum allowable number of INF allowed in the stack.');
    WriteLn('Aborting...');
    PushInf:=False;
    Exit
  end;
  if not OpenInfAnswers(Path+'.INF',False) then begin
    WriteLn('The INF File, ',Path,' DOES NOT EXIST! Check your paths!');
    WriteLn('Aborting...');
    PushInf:=False;
    Exit
  end;
  Inc(IncludeDepth);
  if IncludeDepth=1 then begin
    Assign(ScriptFile,Path+'.inf');
    Status:=ResetFile(ScriptFile,1,2);
    ScriptFiles[1]:=Path+'.inf'
  end else begin
    ReturnPositions[IncludeDepth-1]:=FilePos(ScriptFile);
    close(ScriptFile);
    Assign(ScriptFile,Path+'.inf');
    Status:=ResetFile(ScriptFile,1,2);
    ScriptFiles[IncludeDepth]:=Path+'.inf'
  end;
  if (IOResult<>0) or (Status<>0) then begin
    WriteLn('Error Opening INF File!');
    WriteLn('Aborting...');
    PushInf:=False;
    close(ScriptFile)
  end else begin
    close(ScriptFile);
    NextPosition:=0;
    PushInf:=True
  end
end;

{ Run inf using FillInfBuffer. }
procedure RunInf;
var Reserved: array[1..514] of Byte;  { Reserved storage }
begin
  repeat
    FillInfBuffer;
    repeat
      Inc(BufferIndex);
      if ScriptBuffer[BufferIndex]='`' then InfCommand(NextInfToken)
      else Write(ScriptBuffer[BufferIndex])
    until hungupon or (BufferIndex=BufferCount) or ScriptError
  until (BufferCount<512) or ScriptError or hungupon
end;

{ Update Status during Infoscript. }
procedure Infoscript(Path: String);
var
  UnusedFile: File;  { Binary file handle for Infoscript }
  Status: Integer;  { Status from ResetFile }
  TempFile, Answers: File;  { Binary file handle for Infoscript }
  TempText: Text;  { File opened using Setup.Node_Dir }
begin
  InitInf;
  if not PushInf(Path) then begin
    WriteLn('Problem opening inf');
    Exit
  end;
  if IOResult=0 then;
  Assign(TempText,Setup.Node_Dir+'tempform.$$$');
  Rewrite(TempText);
  Status:=IOResult;
  if IOResult<>0 then begin
    WriteLn('Error');
    Exit
  end;
  WriteLn(TempText,'<* '+UpString(CurrentUser.Handle)+' *>');
  WriteLn(TempText);
  TextClose(TempText);
  close(TempText);
  RunInf;
  Append(TempText);
  Status:=IOResult;
  if IOResult<>0 then begin
    WriteLn('Error');
    Exit
  end;
  WriteLn(TempText,'<* EOA *>');
  TextClose(TempText);
  close(TempText);
  close(ScriptFile);
  Assign(TempFile,Setup.Node_Dir+'tempform.$$$');
  if IOResult=0 then;
  Status:=ResetFile(TempFile,1,2);
  if Status<>0 then begin
    WriteLn('FATAL ERROR!',Status,'  ','tempform.$$$');
    close(TempFile);
    Exit
  end;
  if hungupon then begin
    close(TempFile);
    Erase(TempFile);
    Exit
  end;
  Assign(Answers,Path+'.ANW');
  if not exist(Path+'.ANW') then begin
    Rewrite(Answers,128);
    close(Answers)
  end;
  Status:=ResetFile(Answers,1,18);
  while (Status<>0) and not hungupon do begin
    close(Answers);
    Delay(100);
    Status:=ResetFile(Answers,1,18)
  end;
  Seek(Answers,FileSize(Answers));
  repeat
    BlockRead(TempFile,ScriptBuffer,SizeOf(ScriptBuffer),BufferCount);
    BlockWrite(Answers,ScriptBuffer,BufferCount)
  until BufferCount=0;
  close(TempFile);
  close(Answers);
  Erase(TempFile)
end;

end.
