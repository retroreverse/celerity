{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
{$S-,R-,V-,I-,B-,F+,O+,A-}
{$I APDEFINE.INC}

unit APPORT2;
{APro port housekeeping from the APPORT 1.12 donor.}

interface

uses ApPort, ApMisc, Dpmi, Dos;

function IsPS2 : Boolean;
function NoAbortProc : Boolean;
procedure eGotError(P : PortRecPtr; var StatusCode : Word);
procedure eInitPort(var P : PortRecPtr; ComName : ComNameType; Baud : LongInt; Parity : ParityType; DataBits : DataBitType;
                    StopBits : StopBitType; InSize, OutSize : Word; Options : Word);
procedure eInitPortKeep(var P : PortRecPtr; ComName : ComNameType; InSize, OutSize : Word);
procedure eDonePort(var P : PortRecPtr);
procedure eSetLine(P : PortRecPtr; Baud : LongInt; Parity : ParityType; DataBits : DataBitType; StopBits : StopBitType);
procedure eGetLine(P : PortRecPtr; var Baud : LongInt; var
                   Parity : ParityType; var DataBits : DataBitType; var StopBits : StopBitType; FromHardware : Boolean);
procedure eSetModem(P : PortRecPtr; SetDTR, SetRTS : Boolean);
procedure eGetModem(P : PortRecPtr; var DTR, RTS : Boolean);
procedure eGetChar(P : PortRecPtr; var C : Char);
procedure ePeekChar(P : PortRecPtr; var C : Char; PeekAhead : Word);
procedure ePutChar(P : PortRecPtr; C : Char);
procedure eStartTransmitter(P : PortRecPtr);
function eCharReady(P : PortRecPtr) : Boolean;
function eTransReady(P : PortRecPtr) : Boolean;
procedure eSendBreak(P : PortRecPtr);
procedure eActivatePort(P : PortRecPtr; Restore : Boolean);
procedure eDeactivatePort(P : PortRecPtr; Restore : Boolean);
procedure eSavePort(P : PortRecPtr; var PSR);
procedure eRestorePort(P : PortRecPtr; var PSR);
function eUpdateLineStatus(P : PortRecPtr) : Byte;
function eUpdateModemStatus(P : PortRecPtr) : Byte;
procedure eHWFlowSet(P : PortRecPtr; Enable : Boolean; BufferFull, BufferResume : Word; Options : Word);
function eHWFlowGet(P : PortRecPtr) : FlowState;
procedure eSWFlowSet(P : PortRecPtr; Enable : Boolean; BufferFull, BufferResume : Word; Options : Word);
function eSWFlowGet(P : PortRecPtr) : FlowState;
procedure eSWFlowCtl(P : PortRecPtr; OnChar, OffChar : Char; Resume : Boolean);
procedure eBufferStatus(P : PortRecPtr; var InFree, OutFree, InUsed, OutUsed : Word);
procedure eBufferFlush(P : PortRecPtr; FlushIn, FlushOut: Boolean);
procedure ActivateErrorStubs;
procedure eSetUart(ComName : ComNameType; NewBase : Word; NewIrq, NewVector : Byte);
procedure PortExitProc;

var
  {Array of active ports}
  ActiveComPort : array[1..MaxActivePort] of PortRecPtr;

  {$IFNDEF UseOOP}
  {Low-level procedure ptrs}
  InitPort         : InitPortProc;
  InitPortKeep     : InitPortKeepProc;
  DonePort         : DonePortProc;
  SetLine          : SetLineProc;
  GetLine          : GetLineProc;
  SetModem         : SetModemProc;
  GetModem         : GetModemProc;
  GetChar          : GetCharProc;
  PeekChar         : PeekCharProc;
  PutChar          : PutCharProc;
  StartTransmitter : StartTransmitterProc;
  CharReady        : CharReadyFunc;
  TransReady       : TransReadyFunc;
  SendBreak        : SendBreakProc;
  ActivatePort     : ActivatePortProc;
  DeactivatePort   : ActivatePortProc;
  SavePort         : SavePortProc;
  RestorePort      : SavePortProc;
  GotError         : GotErrorProc;

  {!!.11 new}
  {Procedure pointers needed by alternate device layers}
  UpdateLineStatus  : UpdateLineStatusFunc;
  UpdateModemStatus : UpdateModemStatusFunc;
  {$IFDEF UseHWFlow}
  HWFlowSet         : FlowSetProc;
  HWFlowGet         : FlowGetFunc;
  {$ENDIF}
  {$IFDEF UseSWFlow}
  SWFlowSet         : FlowSetProc;
  SWFlowGet         : FlowGetFunc;
  SWFlowCtl         : FlowCtlProc;
  {$ENDIF}
  BufferStatus      : BufferStatusProc;
  BufferFlush       : BufferFlushProc;

  {$ENDIF}
  SetUart          : SetUartProc;

  {Special procedure pointer for handling required ANSI responses}     {!!.02}
  AnsiOutput       : PutCharProc;                                      {!!.02}

  PortExitSave : Pointer;
  I : Integer;

const
  DefPortOptions : Word = DefPortOptionsSimple;
  BadPortOptions : Word = ptHiIrq;
  ParityString : array[ParityType] of String[5] = (
    'None', 'Odd', 'Even', 'Mark', 'Space');
  DefaultXonChar : Char = cXon;
  DefaultXoffChar : Char = cXoff;
  PS2DetectMode : PS2Mode = PS2Auto;
  DefaultLineOptions : LineOptionRecord =
   (Parity : NoParity;
    DataBits : 8;
    StopBits : 1;
    Options : DefPortOptionsSimple;
    InSize : 2048;
    OutSize : 2048 + 30);

implementation

function IsPS2 : Boolean;
  {-Returns True if the current machine is a PS/2}
type
  OS = record
    O : Word;
    S : Word;
  end;
  MachineID = record
    Length   : Word;
    Model    : Byte;
    SubModel : Byte;
  end;
var
  ID : ^MachineID;
  Regs : Registers;
  Model : ^Byte; {absolute $FFFF:$E;}                                  {!!.10}
  {$IFDEF DPMI}
  DRegs : DPMIRegisters;
  IDSel : Word;
  {$ENDIF}
begin
  IsPS2 := False;
  Model := Ptr(BiosSele, $FFFE);                                       {!!.10}

  {Exit if machine is pre-AT}
  if Model^ > $FC then                                                 {!!.02}
    Exit;

  {Get the location of the System Config Table}
  {$IFDEF DPMI}
  FillChar(DRegs, SizeOf(DRegs), 0);                                   {!!.10}
  with DRegs do begin
    AX := $C000;

    if SimulateRealModeInt($15, DRegs) = 0 then ;                      {!!.10}

    {Exit if carry set or ES:BX didn't change}                         {!!.10}
    if ((ES = 0) and (BX = 0)) or Odd(Flags) then                      {!!.10}
      Exit;                                                            {!!.10}

    OS(ID).S := ES;
    OS(ID).O := BX;
    if GetSelectorForRealMem(ID, SizeOf(MachineID), IDSel) = 0 then ;
    ID := Ptr(IDSel, 0);
  end;
  {$ELSE}
  with Regs do begin
    AX := $C000;

    {Initialize ES:BX to nil}                                          {!!.10}
    ES := 0;                                                           {!!.10}
    BX := 0;                                                           {!!.10}

    Intr($15, Regs);

    {Exit if carry set or ES:BX didn't change}                         {!!.10}
    if ((ES = 0) and (BX = 0)) or Odd(Flags) then                      {!!.10}
      Exit;                                                            {!!.10}

    OS(ID).S := ES;
    OS(ID).O := BX;
  end;
  {$ENDIF}

  {ID points to system config table}                                  {!!.02}
  with ID^ do begin                                                   {!!.02}
    {Check for BIOS's that set the high order submodel bit}           {!!.02}
    if (SubModel and $80) = $80 then                                  {!!.02}
      Exit;                                                           {!!.02}
    {Check for PS/2s}                                                 {!!.02}
    if (Model < $FC) or                                               {!!.02}
       ((Model = $FC) and (SubModel > $03)) then                      {!!.02}
      IsPS2 := True;                                                  {!!.02}
  end;                                                                {!!.02}

  {$IFDEF DPMI}                                                       {!!.10}
  if FreeLDTDescriptor(IDSel) = 0 then ;                              {!!.10}
  {$ENDIF}                                                            {!!.10}
end;

procedure eGotError(P : PortRecPtr; var StatusCode : Word);
  {-Error stub}
begin
end;

procedure eInitPort(var P : PortRecPtr; ComName : ComNameType;
                    Baud : LongInt;
                    Parity : ParityType; DataBits : DataBitType;
                    StopBits : StopBitType;
                    InSize, OutSize : Word;
                    Options : Word);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

procedure eInitPortKeep(var P : PortRecPtr; ComName : ComNameType;
                        InSize, OutSize : Word);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

procedure eDonePort(var P : PortRecPtr);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;


procedure eSetLine(P : PortRecPtr; Baud : LongInt; Parity : ParityType;
                  DataBits : DataBitType; StopBits : StopBitType);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

procedure eGetLine(P : PortRecPtr; var Baud : LongInt;
                  var Parity : ParityType;
                  var DataBits : DataBitType;
                  var StopBits : StopBitType;
                  FromHardware : Boolean);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

procedure eSetModem(P : PortRecPtr; SetDTR, SetRTS : Boolean);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

procedure eGetModem(P : PortRecPtr; var DTR, RTS : Boolean);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

procedure eGetChar(P : PortRecPtr; var C : Char);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

procedure ePeekChar(P : PortRecPtr; var C : Char; PeekAhead : Word);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

procedure ePutChar(P : PortRecPtr; C : Char);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

procedure eStartTransmitter(P : PortRecPtr);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

function eCharReady(P : PortRecPtr) : Boolean;
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
  eCharReady := False;
end;

function eTransReady(P : PortRecPtr) : Boolean;
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
  eTransReady := False;
end;

procedure eSendBreak(P : PortRecPtr);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

procedure eActivatePort(P : PortRecPtr; Restore : Boolean);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

procedure eDeactivatePort(P : PortRecPtr; Restore : Boolean);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

procedure eSavePort(P : PortRecPtr; var PSR);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

procedure eRestorePort(P : PortRecPtr; var PSR);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

{!!.11 new}
function eUpdateLineStatus(P : PortRecPtr) : Byte;
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
  eUpdateLineStatus := 0;
end;

{!!.11 new}
function eUpdateModemStatus(P : PortRecPtr) : Byte;
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
  eUpdateModemStatus := 0;
end;

{!!.11 new}
{$IFDEF UseHWFlow}
procedure eHWFlowSet(P : PortRecPtr; Enable : Boolean;
                     BufferFull, BufferResume : Word;
                     Options : Word);
begin
  AsyncStatus := ecNoDevice;
end;

{!!.11 new}
function eHWFlowGet(P : PortRecPtr) : FlowState;
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
  eHWFlowGet := fsOff;
end;
{$ENDIF}

{!!.11 new}
{$IFDEF UseSWFlow}
procedure eSWFlowSet(P : PortRecPtr; Enable : Boolean;
                     BufferFull, BufferResume : Word;
                     Options : Word);
begin
  AsyncStatus := ecNoDevice;
end;

{!!.11 new}
function eSWFlowGet(P : PortRecPtr) : FlowState;
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
  eSWFlowGet := fsOff;
end;

{!!.11 new}
procedure eSWFlowCtl(P : PortRecPtr; OnChar, OffChar : Char;
                     Resume : Boolean);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;
{$ENDIF}

{!!.11 new}
procedure eBufferStatus(P : PortRecPtr;
                        var InFree, OutFree, InUsed, OutUsed : Word);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

{!!.11 new}
procedure eBufferFlush(P : PortRecPtr; FlushIn, FlushOut: Boolean);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

procedure eSetUart(ComName : ComNameType; NewBase : Word;
                   NewIrq, NewVector : Byte);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

procedure ActivateErrorStubs;
  {-Activate the non-OOP error stubs}
begin
  {$IFNDEF UseOOP}
  InitPort := eInitPort;
  InitPortKeep := eInitPortKeep;
  DonePort := eDonePort;
  SetLine := eSetLine;
  GetLine := eGetLine;
  SetModem := eSetModem;
  GetModem := eGetModem;
  GetChar := eGetChar;
  PeekChar := ePeekChar;
  PutChar := ePutChar;
  StartTransmitter := eStartTransmitter;
  CharReady := eCharReady;
  TransReady := eTransReady;
  SendBreak := eSendBreak;
  ActivatePort := eActivatePort;
  DeactivatePort := eDeactivatePort;
  SavePort := eSavePort;
  RestorePort := eRestorePort;

  {!!.11 new}
  UpdateLineStatus := eUpdateLineStatus;
  UpdateModemStatus := eUpdateModemStatus;
  {$IFDEF UseHWFlow}
  HWFlowSet := eHWFlowSet;
  HWFlowGet := eHWFlowGet;
  {$ENDIF}
  {$IFDEF UseSWFlow}
  SWFlowSet := eSWFlowSet;
  SWFlowGet := eSWFlowGet;
  SWFlowCtl := eSWFlowCtl;
  {$ENDIF}
  BufferStatus := eBufferStatus;
  BufferFlush := eBufferFlush;

  {$ENDIF}
  SetUart := eSetUart;
end;

function NoAbortProc : Boolean;
  {-Empty abort function}
begin
  NoAbortProc := False;
end;

procedure PortExitProc;
  {-Exit procedure to close any open com ports}
var
  I : Byte;
begin
  ExitProc := PortExitSave;
  for I := 1 to MaxActivePort do
    if ActiveComPort[I] <> nil then
      ActiveComPort[I]^.DoneProc(ActiveComPort[I]);
end;

begin
  {Install error stubs}
  ActivateErrorStubs;

  {Init all ports as available}
  for I := 1 to MaxActivePort do
    ActiveComPort[I] := nil;

  {Setup exit procedure to close open com ports}
  PortExitSave := ExitProc;
  ExitProc := @PortExitProc;

  {Init ANSI hook}                                                     {!!.02}
  {$IFNDEF UseOOP}                                                     {!!.02}
  AnsiOutput := ePutChar;                                              {!!.02}
  {$ELSE}                                                              {!!.02}
  @AnsiOutput := nil                                                   {!!.02}
  {$ENDIF}                                                             {!!.02}
end.
