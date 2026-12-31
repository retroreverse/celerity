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
  ActiveComPort : array[1..MaxActivePort] of PortRecPtr;  { Active serial port table }

  {$IFNDEF UseOOP}
  {Low-level procedure ptrs}
  InitPort         : InitPortProc;  { Init port in APPORT2 }
  InitPortKeep     : InitPortKeepProc;  { Init port keep in APPORT2 }
  DonePort         : DonePortProc;  { Done port in APPORT2 }
  SetLine          : SetLineProc;  { Set line in APPORT2 }
  GetLine          : GetLineProc;  { Get line in APPORT2 }
  SetModem         : SetModemProc;  { Set modem in APPORT2 }
  GetModem         : GetModemProc;  { Get modem in APPORT2 }
  GetChar          : GetCharProc;  { Get character in APPORT2 }
  PeekChar         : PeekCharProc;  { Peek character in APPORT2 }
  PutChar          : PutCharProc;  { Put character in APPORT2 }
  StartTransmitter : StartTransmitterProc;  { Start transmitter in APPORT2 }
  CharReady        : CharReadyFunc;  { Character ready in APPORT2 }
  TransReady       : TransReadyFunc;  { Trans ready in APPORT2 }
  SendBreak        : SendBreakProc;  { Send break in APPORT2 }
  ActivatePort     : ActivatePortProc;  { Activate port in APPORT2 }
  DeactivatePort   : ActivatePortProc;  { Deactivate port in APPORT2 }
  SavePort         : SavePortProc;  { Save port in APPORT2 }
  RestorePort      : SavePortProc;  { Restore port in APPORT2 }
  GotError         : GotErrorProc;  { Got error in APPORT2 }

  {!!.11 new}
  {Procedure pointers needed by alternate device layers}
  UpdateLineStatus  : UpdateLineStatusFunc;  { Update line status in APPORT2 }
  UpdateModemStatus : UpdateModemStatusFunc;  { Update modem status in APPORT2 }
  {$IFDEF UseHWFlow}
  HWFlowSet         : FlowSetProc;  { Hw flow set in APPORT2 }
  HWFlowGet         : FlowGetFunc;  { Hw flow get in APPORT2 }
  {$ENDIF}
  {$IFDEF UseSWFlow}
  SWFlowSet         : FlowSetProc;  { Sw flow set in APPORT2 }
  SWFlowGet         : FlowGetFunc;  { Sw flow get in APPORT2 }
  SWFlowCtl         : FlowCtlProc;  { Sw flow ctl in APPORT2 }
  {$ENDIF}
  BufferStatus      : BufferStatusProc;  { Buffer status in APPORT2 }
  BufferFlush       : BufferFlushProc;  { Buffer flush in APPORT2 }

  {$ENDIF}
  SetUart          : SetUartProc;  { Set uart in APPORT2 }

  {Special procedure pointer for handling required ANSI responses}     {!!.02}
  AnsiOutput       : PutCharProc;                                      {!!.02}

  PortExitSave : Pointer;  { Pointer to port exit save storage }
  I : Integer;  { I in APPORT2 }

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

{ Check IsPS2 for the caller and update Model. }
function IsPS2 : Boolean;
  {-Returns True if the current machine is a PS/2}
type
  OS = record
    O : Word;  { +0x00 O in OS }
    S : Word;  { S in OS }
  end;
  MachineID = record
    Length   : Word;  { +0x00 Length in MachineID }
    Model    : Byte;  { Model in MachineID }
    SubModel : Byte;  { Sub model in MachineID }
  end;
var
  ID : ^MachineID;  { Pointer to ID storage }
  Regs : Registers;  { Regs for IsPS2 }
  Model : ^Byte; {absolute $FFFF:$E;}                                  {!!.10}
  {$IFDEF DPMI}
  DRegs : DPMIRegisters;  { D regs for IsPS2 }
  IDSel : Word;  { ID sel for IsPS2 }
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

{ Leave the caller state unchanged in this empty hook. }
procedure eGotError(P : PortRecPtr; var StatusCode : Word);
  {-Error stub}
begin
end;

{ Update AsyncStatus during eInitPort. }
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

{ Update AsyncStatus during eInitPortKeep. }
procedure eInitPortKeep(var P : PortRecPtr; ComName : ComNameType;
                        InSize, OutSize : Word);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

{ Update AsyncStatus during eDonePort. }
procedure eDonePort(var P : PortRecPtr);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;


{ Update AsyncStatus during eSetLine. }
procedure eSetLine(P : PortRecPtr; Baud : LongInt; Parity : ParityType;
                  DataBits : DataBitType; StopBits : StopBitType);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

{ Update AsyncStatus during eGetLine. }
procedure eGetLine(P : PortRecPtr; var Baud : LongInt;
                  var Parity : ParityType;
                  var DataBits : DataBitType;
                  var StopBits : StopBitType;
                  FromHardware : Boolean);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

{ Update AsyncStatus during eSetModem. }
procedure eSetModem(P : PortRecPtr; SetDTR, SetRTS : Boolean);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

{ Update AsyncStatus during eGetModem. }
procedure eGetModem(P : PortRecPtr; var DTR, RTS : Boolean);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

{ Update AsyncStatus during eGetChar. }
procedure eGetChar(P : PortRecPtr; var C : Char);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

{ Update AsyncStatus during ePeekChar. }
procedure ePeekChar(P : PortRecPtr; var C : Char; PeekAhead : Word);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

{ Update AsyncStatus during ePutChar. }
procedure ePutChar(P : PortRecPtr; C : Char);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

{ Update AsyncStatus during eStartTransmitter. }
procedure eStartTransmitter(P : PortRecPtr);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

{ Update AsyncStatus during eCharReady. }
function eCharReady(P : PortRecPtr) : Boolean;
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
  eCharReady := False;
end;

{ Update AsyncStatus during eTransReady. }
function eTransReady(P : PortRecPtr) : Boolean;
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
  eTransReady := False;
end;

{ Update AsyncStatus during eSendBreak. }
procedure eSendBreak(P : PortRecPtr);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

{ Update AsyncStatus during eActivatePort. }
procedure eActivatePort(P : PortRecPtr; Restore : Boolean);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

{ Update AsyncStatus during eDeactivatePort. }
procedure eDeactivatePort(P : PortRecPtr; Restore : Boolean);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

{ Update AsyncStatus during eSavePort. }
procedure eSavePort(P : PortRecPtr; var PSR);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

{ Update AsyncStatus during eRestorePort. }
procedure eRestorePort(P : PortRecPtr; var PSR);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

{!!.11 new}
{ Update AsyncStatus during eUpdateLineStatus. }
function eUpdateLineStatus(P : PortRecPtr) : Byte;
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
  eUpdateLineStatus := 0;
end;

{!!.11 new}
{ Update AsyncStatus during eUpdateModemStatus. }
function eUpdateModemStatus(P : PortRecPtr) : Byte;
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
  eUpdateModemStatus := 0;
end;

{!!.11 new}
{$IFDEF UseHWFlow}
{ Update AsyncStatus during eHWFlowSet. }
procedure eHWFlowSet(P : PortRecPtr; Enable : Boolean;
                     BufferFull, BufferResume : Word;
                     Options : Word);
begin
  AsyncStatus := ecNoDevice;
end;

{!!.11 new}
{ Return fsOff. }
function eHWFlowGet(P : PortRecPtr) : FlowState;
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
  eHWFlowGet := fsOff;
end;
{$ENDIF}

{!!.11 new}
{$IFDEF UseSWFlow}
{ Update AsyncStatus during eSWFlowSet. }
procedure eSWFlowSet(P : PortRecPtr; Enable : Boolean;
                     BufferFull, BufferResume : Word;
                     Options : Word);
begin
  AsyncStatus := ecNoDevice;
end;

{!!.11 new}
{ Return fsOff. }
function eSWFlowGet(P : PortRecPtr) : FlowState;
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
  eSWFlowGet := fsOff;
end;

{!!.11 new}
{ Update AsyncStatus during eSWFlowCtl. }
procedure eSWFlowCtl(P : PortRecPtr; OnChar, OffChar : Char;
                     Resume : Boolean);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;
{$ENDIF}

{!!.11 new}
{ Update AsyncStatus during eBufferStatus. }
procedure eBufferStatus(P : PortRecPtr;
                        var InFree, OutFree, InUsed, OutUsed : Word);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

{!!.11 new}
{ Update AsyncStatus during eBufferFlush. }
procedure eBufferFlush(P : PortRecPtr; FlushIn, FlushOut: Boolean);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

{ Update AsyncStatus during eSetUart. }
procedure eSetUart(ComName : ComNameType; NewBase : Word;
                   NewIrq, NewVector : Byte);
  {-Error stub}
begin
  AsyncStatus := ecNoDevice;
end;

{ Update InitPort and InitPortKeep during ActivateErrorStubs. }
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

{ Evaluate NoAbortProc for APPORT2. }
function NoAbortProc : Boolean;
  {-Empty abort function}
begin
  NoAbortProc := False;
end;

{ Update ExitProc during PortExitProc. }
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
