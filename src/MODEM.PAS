{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit MODEM;
{The Forum MODEM interface adapted to the APro port layer used by Celerity.}

interface

uses ApPort, ApPort2, ApMisc, ApUart, Crt, Vars, ERRTEXT, TASKER;

var
  P : PortRecPtr;  { P in MODEM }
  ModemExitSave : Pointer;  { Pointer to modem exit save storage }
  ReceivedBytes, SentBytes : LongInt;  { Received bytes and sent bytes }

procedure ModemDelay(Milliseconds : Word);
procedure SendChar(K : Char);
procedure SendAnsiChar(K : Char);
function NumChars : Integer;
function GetChar : Char;
procedure Hangup;
function GetBaseAddr : Word;
procedure SetParam(ComNum : Byte; Baud : LongInt; Parity : Boolean);
procedure SetBaud(Baud : LongInt);
function Carrier : Boolean;
procedure SetTerminalReady(B : Boolean);
procedure SetRequestToSend(B : Boolean);
procedure EnableFIFO(B : Boolean);
procedure ModemExitProc;

implementation

{ Handle ModemDelay using InDos and TaskYield. }
procedure ModemDelay(Milliseconds : Word);
begin
  if InDos^ = 0 then TaskYield;
  Delay(Milliseconds);
end;

{ Send one character to the output stream. }
procedure SendChar(K : Char);
var I : Word;
begin
  Inc(SentBytes);
  if Setup.UseCom = 0 then Exit;
  repeat
    PutChar(P, K);
  until AsyncStatus = 0;
end;

{ Send ANSI character using SendChar. }
procedure SendAnsiChar(K : Char);
begin
  SendChar(K);
end;

{ Count waiting input characters. }
function NumChars : Integer;
begin
  if Setup.UseCom = 0 then NumChars := 0
  else if CharReady(P) then NumChars := 1
  else NumChars := 0;
end;

{ Read a character from the input stream. }
function GetChar : Char;
var K : Char;
begin
  if Setup.UseCom = 0 then GetChar := ' '
  else begin
    if CharReady(P) then begin
      ApPort2.GetChar(P, K);
      if AsyncStatus <> 0 then FlushInBuffer(P)
      else GetChar := K;
    end;
    Inc(ReceivedBytes);
  end;
end;

{ Disconnect the modem. }
procedure Hangup;
var I : Word;
begin
  if Setup.UseCom = 0 then Exit;
  if not Carrier then Exit;
  for I:=1 to 500 do Write(Output, #0:0);
  ModemDelay(20);
  SetDTR(P,False);
  ModemDelay(1000);
  SetDTR(P,True);
  for I:=1 to Length(Setup.ModemHangupStr) do
    SendChar(Setup.ModemHangupStr[I]);
end;

{ Retrieve base address and update Setup.BaseAddr. }
function GetBaseAddr : Word;
var N : Word;
    E : Integer;
begin
  if Setup.BaseAddr[1] <> '$' then Setup.BaseAddr := '$' + Setup.BaseAddr;
  Val(Setup.BaseAddr,N,E);
  GetBaseAddr := N;
end;

{ Set param using SetUart. }
procedure SetParam(ComNum : Byte; Baud : LongInt; Parity : Boolean);
var Com : ComNameType;  { Serial for SetParam }
begin
  if ComNum = 0 then Exit;
  case ComNum of
    1: Com := Com1;
    2: Com := Com2;
    3: Com := Com3;
    4: Com := Com4;
    5: Com := Com5;
    6: Com := Com6;
    7: Com := Com7;
    8: Com := Com8;
    9: Com := Com9;
    10: Com := Com10;
    11: Com := Com11;
    12: Com := Com12;
    13: Com := Com13;
    14: Com := Com14;
    15: Com := Com15;
    16: Com := Com16;
    17: Com := Com17;
    18: Com := Com18;
    19: Com := Com19;
    20: Com := Com20;
    21: Com := Com21;
    22: Com := Com22;
    23: Com := Com23;
    24: Com := Com24;
    25: Com := Com25;
    26: Com := Com26;
    27: Com := Com27;
    28: Com := Com28;
    29: Com := Com29;
    30: Com := Com30;
    31: Com := Com31;
    32: Com := Com32;
    33: Com := Com33;
    34: Com := Com34;
    35: Com := Com35;
    36: Com := Com36;
  end;
  if Setup.ComPortSelect = 4 then begin
    PS2DetectMode := PS2Ignore;
    SetUart(Com,GetBaseAddr,Setup.IRQ,Setup.IRQ+8);
  end;
  InitPort(P,Com,Baud,NoParity,8,1,Setup.InBuffer,Setup.OutBuffer,DefPortOptions);
  if AsyncStatus = 0 then begin
    SetModem(P,True,True);
    ptOptionsOff(P,ptDropModemOnClose);
  end;
  if AsyncStatus <> 0 then begin
    Writeln(Output,'Error ',AsyncStatus,' initializing COM',ComNum,
            '.  Address: ',Setup.BaseAddr,'  IRQ: ',Setup.IRQ,'  Vector: ',Setup.ComInt);
    ErrorMessage(AsyncStatus);
    Halt(2);
  end;
  SetDTR(P,True);
  SetRTS(P,True);
  HWFlowEnable(P,Setup.OutBuffer - Setup.OutBuffer div 5, Setup.OutBuffer div 5, 10);
end;

{ Set baud using ChangeBaud. }
procedure SetBaud(Baud : LongInt);
begin
  if Setup.UseCom = 0 then Exit;
  ChangeBaud(P,Baud);
end;

{ Check the modem carrier signal. }
function Carrier : Boolean;
var B : Word;
begin
  if Setup.UseCom = 0 then Carrier := False
  else Carrier := CheckDCD(P);
end;

{ Set terminal ready using SetDTR. }
procedure SetTerminalReady(B : Boolean);
begin
  if Setup.UseCom = 0 then Exit;
  SetDTR(P,B);
end;

{ Set request to send using SetRTS. }
procedure SetRequestToSend(B : Boolean);
begin
  if Setup.UseCom = 0 then Exit;
  SetRTS(P,B);
end;

{ Enable fifo and update Setup.BaseAddr. }
procedure EnableFIFO(B : Boolean);
var N : Word;
begin
  if Setup.UseCom = 0 then Exit;
  if Setup.BaseAddr[1] <> '$' then Setup.BaseAddr := '$' + Setup.BaseAddr;
  Val(Setup.BaseAddr,N,N);
  SetFifoBuffering(N,B,7);
end;

{ Update ExitProc during ModemExitProc. }
procedure ModemExitProc;
begin
  if Setup.UseCom = 0 then Exit;
  DonePort(P);
  ExitProc := ModemExitSave;
end;

begin
  ModemExitSave := ExitProc;
  ExitProc := @ModemExitProc;
end.
