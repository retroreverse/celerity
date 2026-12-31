{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
{$S-,R-,V-,I-,B-,F+,O-,A-}
{$I APDEFINE.INC}

{*********************************************************}
{*                    APPORT.PAS 1.12                    *}
{*     Copyright (c) TurboPower Software 1991.           *}
{* Portions copyright (c) Information Technology 1989,   *}
{*    and used under license to TurboPower Software      *}
{*                 All rights reserved.                  *}
{*********************************************************}

unit ApPort;
  {-Defines an abstract port data block and some common procedures}

interface

uses
  Dpmi,
  {$IFDEF UseOPro}
  OpRoot,
  {$ENDIF}
  {$IFDEF UseTPro}
  TpMemChk,
  {$ENDIF}
  ApMisc,
  Dos;

type
  {Port characteristic constants}
  {$IFNDEF LargeComNameSet}
  ComNameType = (Com1, Com2, Com3, Com4, Com5, Com6, Com7, Com8);
  {$ELSE}
  ComNameType = (Com1,  Com2,  Com3,  Com4,  Com5,  Com6,  Com7,  Com8,
                 Com9,  Com10, Com11, Com12, Com13, Com14, Com15, Com16,
                 Com17, Com18, Com19, Com20, Com21, Com22, Com23, Com24,
                 Com25, Com26, Com27, Com28, Com29, Com30, Com31, Com32,
                 Com33, Com34, Com35, Com36);
  {$ENDIF}

  ParityType = (NoParity, OddParity, EvenParity, MarkParity, SpaceParity);
  DataBitType = 5..8;
  StopBitType = 1..2;
  BPtr = ^Byte;
  CharArray = array[0..MaxInt] of Char;

  {Port record pointer type}
  PortRecPtr = ^PortRec;

  {For saving the state of a ComPort}
  PortSaveRec = record
    PicMask : Byte;  { +0x00 Pic mask in PortSaveRec }
    IER     : Byte;  { Ier in PortSaveRec }
    MCR     : Byte;  { Mcr in PortSaveRec }
    LCR     : Byte;  { Lcr in PortSaveRec }
    BRLR    : Byte;  { Brlr in PortSaveRec }
    BRHR    : Byte;  { Brhr in PortSaveRec }
    FIFO    : Byte;  { Fifo in PortSaveRec }
    Trigger : Byte;  { Trigger in PortSaveRec }
    Vector  : Pointer;  { Vector in PortSaveRec }
  end;

  {For PS/2 detection}
  PS2Mode = (PS2On, PS2Off, PS2Auto, PS2Ignore);

  {!!.11 moved from OOCOM/APCOM}
  {Possible flow states}
  FlowState = (fsOff, fsClear, fsTransWait, fsRecWait, fsAllWait);

  {Procedure types for "core" procedures}
  InitPortProc = procedure(var P : PortRecPtr; ComName : ComNameType;
                           Baud : LongInt; Parity : ParityType;
                           DataBits : DataBitType; StopBit : StopBitType;
                           InSize, OutSize : Word;
                           Options : Word);
  InitPortKeepProc = procedure(var P : PortRecPtr; ComName : ComNameType;
                               InSize, OutSize : Word);
  DonePortProc = procedure(var P : PortRecPtr);
  SetUartProc = procedure(ComName : ComNameType; NewBase : Word;
                          NewIrq, NewVector : Byte);
  SetLineProc = procedure(P : PortRecPtr; Baud : LongInt; Parity : ParityType;
                          DataBits : DataBitType; StopBits : StopBitType);
  GetLineProc = procedure(P : PortRecPtr; var Baud : LongInt; var
                          Parity : ParityType; var DataBits : DataBitType; var
                          StopBits : StopBitType;
                          FromHardware : Boolean);
  SetModemProc = procedure(P : PortRecPtr; SetDTR, SetRTS : Boolean);
  GetModemProc = procedure(P : PortRecPtr; var DTR, RTS : Boolean);
  GetCharProc = procedure(P : PortRecPtr; var C : Char);
  PeekCharProc = procedure(P : PortRecPtr; var C : Char; PeekAhead : Word);
  PutCharProc = procedure(P : PortRecPtr; C : Char);
  StartTransmitterProc = procedure(P : PortRecPtr);
  CharReadyFunc = function(P : PortRecPtr) : Boolean;
  TransReadyFunc = function(P : PortRecPtr) : Boolean;
  SendBreakProc = procedure(P : PortRecPtr);
  ActivatePortProc = procedure(P : PortRecPtr; Restore : Boolean);
  SavePortProc = procedure(P : PortRecPtr; var PSR);
  GotErrorProc = procedure(P : PortRecPtr; var StatusCode : Word);

  {!!.11 new}
  {Core types added for alternate device layers}
  UpdateLineStatusFunc = function(P : PortRecPtr) : Byte;
  UpdateModemStatusFunc = function(P : PortRecPtr) : Byte;
  FlowSetProc = procedure(P : PortRecPtr; Enable : Boolean;
                          BufferFull, BufferResume : Word;
                          Options : Word);
  FlowGetFunc = function(P : PortRecPtr) : FlowState;
  FlowCtlProc = procedure(P : PortRecPtr; OnChar, OffChar : Char;
                          Resume : Boolean);
  BufferStatusProc = procedure(P : PortRecPtr; var InFree, OutFree, InUsed, OutUsed : Word);
  BufferFlushProc = procedure(P : PortRecPtr; FlushIn, FlushOut: Boolean);

  {Procedure type for error handler}
  AsyncErrorProc = procedure(P : Pointer; StatusCode : Word);

  {Procedure type for all user aborts}
  AbortFunc = function : Boolean;

  PortRec = record
    BaseAddr      : Word;             {Base IO addr of UART}
    Flags         : Word;             {Option flags for port options}
    InBuffLen     : Word;             {Length of input buffer}
    InBuffCount   : Word;             {Current # of chars in buffer}
    OutBuffLen    : Word;             {Length of output buffer}
    OutBuffCount  : Word;             {Current # of chars in buffer}
    LostCharCount : Word;             {Number of lost characters}
    SWFFull       : Word;             {Hi-water mark for xoff}
    SWFResume     : Word;             {Lo-water mark for xon}
    HWFFull       : Word;             {Hi-water mark for auto-handshaking off}
    HWFResume     : Word;             {Lo-water mark for auto-handshaking on}
    CurBaud       : LongInt;          {Baud rate}
    InBuff        : BPtr;             {Addr of input buffer}
    InHead        : BPtr;             {Addr of current head}
    InTail        : BPtr;             {Addr of current tail}
    InBuffEnd     : BPtr;             {Addr of end of buffer}
    OutBuff       : BPtr;             {Addr of output buffer}
    OutHead       : BPtr;             {Addr of current head}
    OutTail       : BPtr;             {Addr of current tail}
    OutBuffEnd    : BPtr;             {Addr of end-of-buffer}
    StatBuff      : BPtr;             {Addr of status buffer}
    StatHead      : BPtr;             {Addr of current status head}
    StatTail      : BPtr;             {Addr of current status tail}
    StatBuffEnd   : BPtr;             {Addr of end of status buffer}
    PortName      : ComNameType;      {"Standard" name (COM1,COM2...)}
    Vector        : Byte;             {Vector number of UART interrupt}
    IrqNumber     : Byte;             {IRQ number for this port}
    IntMask       : Byte;             {Current UART interrupt enable}
    CurrentPort   : Byte;             {Current active port number}
    ISREntryPoint : Byte;             {Entry point number into APUART.ASM}
    ModemStatus   : Byte;             {Current modem status}
    ModemControl  : Byte;             {Current modem control value}
    LineStatus    : Byte;             {Current line status}
    LineControl   : Byte;             {Current line control value}
    SWFState      : Byte;             {Sofware flow control options}   {!!.12}
    SWFGotXoff    : Boolean;          {True if Xoff char received}
    SWFSentXoff   : Boolean;          {True if Xoff char sent}
    SWFOnChar     : Char;             {SW flow on character (def = $11, Xon)}
    SWFOffChar    : Char;             {SW flow off character (def = $13, Xoff)}
    BreakReceived : Boolean;          {True in break received}
    TxReady       : Boolean;          {True if transmitter is available}
    TxInts        : Boolean;          {True if using transmit interrupts}
    TxIntsActive  : Boolean;          {True if transmit ints are active}
    Buffered      : Boolean;          {True if using buffer serial I/O}
    UseStatusBuffer : Boolean;        {True if using status buffer}
    OldUart       : Boolean;          {True if UART is 8250 or 8250B}
    CurParity     : ParityType;       {Parity}
    CurDataBits   : DataBitType;      {Data bits}
    CurStopBits   : StopBitType;      {Stop bits}
    SaveChar      : Char;             {Last known char (used internally only)}
    LastXmitError : Byte;             {Reason for last failed xmit}
    HWFTransMask  : Byte;             {Mask to XOR modem status bits to zero}
    HWFTransHonor : Byte;             {Mask of required modem status bits}
    HWFRecMask    : Byte;             {Mask of "on" modem status bits}
    HWFRecHonor   : Byte;             {Mask of modem status bits we care about}
    HWFRemoteOff  : Boolean;          {True if we have turned off the remote}
    ISRActive     : Boolean;          {True if in debugging mode}
    ProtocolActive : Boolean;         {True if this port is doing a protocol}
    FaxActive     : Boolean;          {True if this port is doing a fax}
    DoneProc      : DonePortProc;     {DonePort proc for this port}
    ErrorProc     : AsyncErrorProc;   {Pointer to error procedure}
    ErrorData     : Pointer;          {Pointer passed to error routine}
    UserAbort     : AbortFunc;        {Hook for user (keyboard) abort}
    OrigPortState : PortSaveRec;      {Record for saving init port config}
    NewFunc       : Boolean;          {Use new FOSSIL init functions}
  end;

  {Line options record}
  LineOptionRecord = record
    Parity        : ParityType;  { +0x00 Parity in LineOptionRecord }
    DataBits      : DataBitType;  { Data bits in LineOptionRecord }
    StopBits      : StopBitType;  { Stop bits in LineOptionRecord }
    Options       : Word;  { Options in LineOptionRecord }
    InSize        : Word;  { In size in LineOptionRecord }
    OutSize       : Word;  { Out size in LineOptionRecord }
  end;

  {For sets of delimiter chars}
  CharSet = Set of Char;

const
  {---- Option codes for ports ----}
  ptReturnPartialGets  = $0001;   {True to return partial strings}
  ptReturnDelimiter    = $0002;   {True to return delim char}
  ptExecutePartialPuts = $0004;   {True to send partial blocks}
  ptIgnoreDelimCase    = $0008;   {True to ignore case on DelimSets}
  ptRestoreOnClose     = $0010;   {True to restore UART on close}
  ptDropModemOnClose   = $0020;   {True to drop modem signals on close}
  ptRaiseModemOnOpen   = $0040;   {True to raise modem signals on open}

  {---- Internal option codes for ports ----}
  ptHiIrq              = $1000;   {True if IRQ > 7}

  {---- Default options ----}
  DefPortOptionsSimple = ptReturnPartialGets +
                         ptReturnDelimiter +
                         ptExecutePartialPuts +
                         ptRaiseModemOnOpen +
                         ptRestoreOnClose +
                         ptDropModemOnClose;

  MinInBuff = 10;            {Min allowable input buffer size}
  MinOutBuff = 10;           {Min allowable output buffer size}

  {Constants for supported device types}
  NoDevice = 0;
  UartDevice = 1;
  FossilDevice = 2;                                                    {!!.11}
  Digi14Device = 3;                                                    {!!.11}
  Int14Device = 4;

  {Convenient character constants (and aliases)}
  cNul = #0;
  cSoh = #1;
  cStx = #2;
  cEtx = #3;
  cEot = #4;
  cEnq = #5;
  cAck = #6;
  cBel = #7;
  cBS  = #8;
  cTab = #9;
  cLF  = #10;
  cVT  = #11;
  cFF  = #12;
  cCR  = #13;
  cSO  = #14;
  cSI  = #15;
  cDle = #16;
  cDC1 = #17;       cXon  = #17;
  cDC2 = #18;
  cDC3 = #19;       cXoff = #19;
  cDC4 = #20;
  cNak = #21;
  cSyn = #22;
  cEtb = #23;
  cCan = #24;
  cEM  = #25;
  cSub = #26;
  cEsc = #27;
  cFS  = #28;
  cGS  = #29;
  cRS  = #30;
  cUS  = #31;

  {$IFDEF Tracing}
  TracingOn : Boolean = False;
  MaxTraceCol : Byte = 78;
  {$ENDIF}

  {Maximum number of simultaneous active (open) ports}
  MaxActivePort = 36;                                                  {!!.11}

  {8250 register designations}
  THreg  = 0;                        {Transmit hold}
  RDreg  = 0;                        {Read data}
  BRLreg = 0;                        {Baud rate least sig}
  BRHreg = 1;                        {Baud rate most sig}
  IEreg  = 1;                        {Int enable reg}
  IIDreg = 2;                        {Int ident reg}
  LCreg  = 3;                        {Line control}
  MCreg  = 4;                        {Modem control}
  LSreg  = 5;                        {Line status}
  MSreg  = 6;                        {Modem status}
  Sreg   = 7;                        {Scratch register}

  {Line control bit masks}
  WordLen0Mask     = $01;        {Word length select 0}
  WordLen1Mask     = $02;        {Word length select 1}
  StopBitsMask     = $04;        {Number of stop bits}
  ParityEnableMask = $08;        {Parity enable}
  EvenParityMask   = $10;        {Even parity select}
  StickParityMask  = $20;        {Stick parity select}
  SetBreakMask     = $40;        {Set break}
  DLABMask         = $80;        {Set divisor latch access}

  {Line status bit masks}
  DataReadyMask    = $01;        {Receive char is ready}
  OverrunErrorMask = $02;        {Overrun error received}
  ParityErrorMask  = $04;        {Parity error received}
  FramingErrorMask = $08;        {Framing error received}
  BreakReceivedMask= $10;        {Break received}
  THREMask         = $20;        {Transmitter holding register is empty}
  TEMask           = $40;        {Transmitter is empty}
  FIFOErrorMask    = $80;        {FIFO error received}

  {Modem control bit masks}
  DTRMask          = $01;        {Data terminal ready}
  RTSMask          = $02;        {Request to send}
  Out1Mask         = $04;        {Output bit 1}
  Out2Mask         = $08;        {Output bit 2}
  LoopbackMask     = $10;        {Loopback testing}

  {Modem status bit masks}
  DeltaCTSMask     = $01;        {CTS changed since last read}
  DeltaDSRMask     = $02;        {DSR changed since last read}
  DeltaRIMask      = $04;        {RI changed since last read}
  DeltaDCDMask     = $08;        {DCD changed since last read}
  CTSMask          = $10;        {Clear to send}
  DSRMask          = $20;        {Data set ready}
  RIMask           = $40;        {Ring indicator}
  DCDMask          = $80;        {Data carrier detect}

  {Interrupt enable bit masks}
  ReceiveIntMask   = $01;        {Interrupt on received data}
  TransmitIntMask  = $02;        {Interrupt on THR empty}
  LineIntMask      = $04;        {Interrupt on line status change}
  ModemIntMask     = $08;        {Interrupt on modem status change}

  {!!.11 moved from OOCOM/APCOM}
  {Hardware flow control options}
  hfUseDTR         = $01;   {Use DTR for receive flow control}
  hfUseRTS         = $02;   {Use RTS for receive flow control}
  hfRequireDSR     = $04;   {Require DSR before transmittting}
  hfRequireCTS     = $08;   {Require CTS before transmittting}
  hfDTRActiveLow   = $10;   {Make DTR active low}
  hfRTSActiveLow   = $20;   {Make RTS active low}
  hfDSRActiveLow   = $40;   {Make DSR active low}
  hfCTSActiveLow   = $80;   {Make CTS active low}

  sfReceiveFlow    = $01;   {Use receiver flow control}                {!!.12}
  sfTransmitFlow   = $02;   {User transmitter flow control}            {!!.12}
  DefSWFOpt        = sfReceiveFlow + sfTransmitFlow;                   {!!.12}

var
  ErrorProc : AsyncErrorProc;  { Error proc in APPORT }

Procedure ChangeBaud (P : PortRecPtr; NewBaud : LongInt);
Procedure FlushInBuffer (P : PortRecPtr);
Procedure HWFlowEnable (P : PortRecPtr; BufferFull, BufferResume : Word; Options : Word);
Procedure SetDTR (P : PortRecPtr; State : Boolean);
Procedure SetRTS (P : PortRecPtr; State : Boolean);
Function GetModemStatusPrim (P : PortRecPtr; ClearMask : Byte) : Byte;
Function CheckDCD (P : PortRecPtr) : Boolean;
Procedure ptOptionsOff (P : PortRecPtr; OptionFlags : Word);
procedure NoErrorProc(P : Pointer; StatusCode : Word);

implementation

uses APPORT2, TASKER, APUART, APTIMER;

{ Save the processor flags and disable interrupts. }
Procedure IntOff; Inline ($9C / $FA);      {PUSHF/CLI}
{ Restore the saved processor flags. }
Procedure IntOn; Inline ($9D);             {POPF}

{ Change baud using SetLine. }
Procedure ChangeBaud (P : PortRecPtr; NewBaud : LongInt);
    {-Changes baud rate of P to NewBaud}
  Begin
    With P^ Do
      SetLine (P, NewBaud, CurParity, CurDataBits, CurStopBits);
  End;

{ Discard pending serial input. }
Procedure FlushInBuffer (P : PortRecPtr);
    {-Flush the input buffer}
  Begin
    BufferFlush (P, True, False);
  End;

{ Call HWFlowSet from HWFlowEnable. }
Procedure HWFlowEnable (P : PortRecPtr;
                         BufferFull, BufferResume : Word;
                         Options : Word);
    {-Enable hardware flow control (DTR and/or RTS)}
  Begin
    HWFlowSet (P, True, BufferFull, BufferResume, Options);
  End;

{ Set DTR using SetModem. }
Procedure SetDTR (P : PortRecPtr; State : Boolean);
    {-Raise/lower DTR}
  Begin
    With P^ Do
      SetModem (P, State, ( (ModemControl And RTSMask) = RTSMask) );
  End;

{ Set rts using SetModem. }
Procedure SetRTS (P : PortRecPtr; State : Boolean);
    {-Raise/lower CTS}
  Begin
    With P^ Do
      SetModem (P, ( (ModemControl And DTRMask) = DTRMask), State);
  End;

{ Return ModemStatus after calling IntOff. }
Function GetModemStatusPrim (P : PortRecPtr; ClearMask : Byte) : Byte;
    {-Primitive to return modem status and clear selected bits}
  Begin
    With P^ Do Begin
      {Update ModemStatus field}
      IntOff;
      P^. ModemStatus := UpdateModemStatus (P);
      IntOn;

      GetModemStatusPrim := ModemStatus;

      {Clear specified delta bits}
      IntOff;
      ModemStatus := ModemStatus And ClearMask;
      IntOn;
    End;
  End;

{ Check dcd. }
Function CheckDCD (P : PortRecPtr) : Boolean;
    {-Returns True if DCD is high}

  {$IFDEF OS2}
  Var
    Error               : Byte;  { Error status }
    InLen, OutLen       : LongInt;  { In length and out length for CheckDCD }
  {$ENDIF}

  Begin
    {$IFNDEF OS2}
    CheckDCD := GetModemStatusPrim (P, $FF) And DCDMask = DCDMask;

    {$ENDIF}
  End;

{ Update Flags during ptOptionsOff. }
Procedure ptOptionsOff (P : PortRecPtr; OptionFlags : Word);
    {-Deactivate multiple options}
  Begin
    With P^ Do
      Flags := Flags And Not (OptionFlags And Not BadPortOptions);
  End;

{ Leave the caller state unchanged in this empty hook. }
procedure NoErrorProc(P : Pointer; StatusCode : Word);
  {-Dummy error procedure}
begin
end;

begin
  ErrorProc := NoErrorProc;
end.
