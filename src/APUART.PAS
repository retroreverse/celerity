{$S-,R-,V-,I-,B-,F-,O-,A+,G+}
{TurboPower APUART 1.12, adapted from the Vision-X donor.}

unit ApUart;
  {-Provides buffered, interrupt-driven serial I/O at the UART level}

interface

uses
  Dos,

  ApMisc,
  ApPort, APPORT2;

type
  {Supported uart types}
  UartType = (NoUart, U8250B, U8250A, U16550, U16550A);

const
  IIDreg = ApPort.IIDreg;

  {For displaying uart types}
  UartTypeString : array[UartType] of String[11] =
    ('No UART', '8250B', '8250A/16450', '16550', '16550A');

  {Standard BaseAddr values}
  DefBaseAddr : array[Com1..Com8] of Word = (
    $03F8, $02F8, $03E8, $02E8, $4220, $4228, $5220, $5228);

  {Standard irq numbers}
  DefIrqNumber : array[Com1..Com8] of Byte = (
    4, 3, 4, 3, 3, 3, 3, 3);

  {Standard vectors}
  DefComVector : array[Com1..Com8] of Byte = (
    $0C, $0B, $0C, $0B, $0B, $0B, $0B, $0B);

  {Com3/Com4 specifics for PS2s}
  DefPS2Addr : array[Com3..Com4] of Word = ($3220, $3228);
  DefPS2Irq : array[Com3..Com4] of Byte = (3, 3);
  DefPS2Vector : array[Com3..Com4] of Byte = ($0B, $0B);


const
  {Max number of ISR entry points provided by APUART.ASM}
  MaxApuartPort = 4;

  {ISA settings restored after a negative PS/2 check.}
  DefStdAddr : array[Com3..Com4] of Word = ($03E8, $02E8);
  DefStdIrq : array[Com3..Com4] of Byte = (4, 3);
  DefStdVector : array[Com3..Com4] of Byte = ($0C, $0B);

const
  {Parity masks}
  ParityMask : array[ParityType] of Byte = (
    $00,     {No parity}
    $08,     {Odd parity}
    $18,     {Even parity}
    $28,     {Mark parity}
    $38);    {Space parity}

  {DataBits masks}
  DataBitMask : array[DataBitType] of Byte = (
    $00,     {5 data bits}
    $01,     {6 data bits}
    $02,     {7 data bits}
    $03);    {8 data bits}

  {StopBits masks}
  StopBitMask : array[StopBitType] of Byte = (
    $00,     {1 stop bit}
    $04);    {2 stop bit}

  {Uart testing masks}
  FifoWriteMask : Byte = $01;    {Turns on FIFO register writing}
  FifoOnMask    : Byte = $C1;    {Turns FIFO buffering on (depth 14)}
  FifoOffMask   : Byte = $00;    {Turns FIFO buffering off}

var
  {APro implementation vars, public here for the matcher}
  UartExitSave : Pointer;  { Pointer to uart exit save storage }
  CommIntAddr : array[1..MaxApuartPort] of Pointer;  { Comm int address table }
  ISRInUse : array[1..MaxApuartPort] of Boolean;  { Isr in use table }
  ApUartI : Word;  { Ap uart i in APUART }

{#Z+}
procedure CommInt1;
procedure CommInt2;
procedure CommInt3;
procedure CommInt4;
procedure CommTx(P: PortRecPtr);
procedure SendByte(P: PortRecPtr; C: Char);

procedure UartExitProc;

procedure uInitPort(var P : PortRecPtr; ComName : ComNameType; Baud : LongInt;
                    Parity : ParityType; DataBits : DataBitType;
                    StopBits : StopBitType; InSize, OutSize : Word;
                    Options : Word);
  {-Open a UART port}

procedure uInitPortKeep(var P : PortRecPtr; ComName : ComNameType;
                        InSize, OutSize : Word);
  {-Open a UART port without changing}

procedure uDonePort(var P : PortRecPtr);
  {-Closes UART port P}

procedure uSetUart(ComName : ComNameType; NewBase: Word;
                   NewIrq, NewVector : Byte);
  {-Changes the standard base, irq and vector of the specified UART}

procedure uSetLine(P : PortRecPtr; Baud : LongInt;
                   Parity : ParityType; DataBits : DataBitType;
                   StopBits : StopBitType);
  {-Sets the UART and the port record with the new values}

procedure uGetLine(P : PortRecPtr; var Baud : LongInt;
                   var Parity : ParityType;
                   var DataBits : DataBitType;
                   var StopBits : StopBitType;
                   FromHardware : Boolean);
  {-Gets the line params directly from the UART}

procedure uSetModem(P : PortRecPtr; SetDTR, SetRTS : Boolean);
  {-Sets the port record with the new values}

procedure uGetModem(P : PortRecPtr; var DTR, RTS : Boolean);
  {-Gets the DTR,RTS settings directly from the UART}

procedure uGetChar(P : PortRecPtr; var C : Char);
  {-Returns C (sets error if none available)}

procedure uPeekChar(P : PortRecPtr; var C : Char; PeekAhead : Word);
  {-Looks ahead PeekAhead chars (with 1 being the next character)}

procedure uPutChar(P : PortRecPtr; C : Char);
  {-Adds char to xmit buffer or outputs in directly}

procedure uStartTransmitter(P : PortRecPtr);
  {-Start the transmitter by sending out one character}

function uCharReady(P : PortRecPtr) : Boolean;
  {-Returns True if at least one buffer space is open}

function uTransReady(P : PortRecPtr) : Boolean;
  {-Returns True if at least on space is avaialable in the output buffer}

procedure uSendBreak(P : PortRecPtr);
  {-Sends a serial line break}

procedure uActivatePort(P : PortRecPtr; Restore : Boolean);
  {-Turns on interrupts for this port}

procedure uDeactivatePort(P : PortRecPtr; Restore : Boolean);
  {-Turns off interrupts for this port}

procedure uSavePort(P : PortRecPtr; var PSR);
  {-Saves the state of the UART into PSR}

procedure uRestorePort(P : PortRecPtr; var PSR);
  {-Restores the state of the UART from PSR}

procedure uGotError(P : PortRecPtr; StatusCode : Word);
  {-Called when an error occurs (GotError calls the optional ErrorHandler)}

function uUpdateLineStatus(P : PortRecPtr) : Byte;
  {-Returns line status register value}

function uUpdateModemStatus(P : PortRecPtr) : Byte;
  {-Returns modem status register value}

procedure uHWFlowSet(P : PortRecPtr; Enable : Boolean;
                     BufferFull, BufferResume : Word;
                     Options : Word);
  {-Enables/disables hardware flow control}

function uHWFlowGet(P : PortRecPtr) : FlowState;
  {-Returns hardware flow control state}

procedure uSWFlowSet(P : PortRecPtr; Enable : Boolean;
                     BufferFull, BufferResume : Word;
                     Options : Word);
  {-Enables/disables software flow control}

function uSWFlowGet(P : PortRecPtr) : FlowState;
  {-Returns software flow control state}

procedure uSWFlowCtl(P : PortRecPtr; OnChar, OffChar : Char;
                     Resume : Boolean);
  {-Sets software flow control characters and/or resumes transmits}

procedure uBufferStatus(P : PortRecPtr;
                        var InFree, OutFree, InUsed, OutUsed : Word);
  {-Returns various buffer values}

procedure uBufferFlush(P : PortRecPtr; FlushIn, FlushOut: Boolean);
  {-Flushes input/output buffers}

{#Z-}

procedure ActivateApUart;
  {-Registers this unit as the active "device layer"}

{UART specific procedures (all use BaseAddr as main arg)}
function UartTest1(BaseAddr : Word) : Boolean;
  {-Passive read of IIDreg (bits 5,4,3 will never be set)}

function UartTest2(BaseAddr : Word) : Boolean;
  {-Can IE register be set to zero?}


function ClassifyUart(BaseAddr : Word; CheckUart : Boolean) : UartType;
  {-Returns the UartType for the uart at BaseAddr}

procedure SetFifoBuffering(BaseAddr : Word; Enable : Boolean; Level : Byte);
  {-Turns fifo buffering on/off for uart at BaseAddr}

function FifoStatus(BaseAddr : Word) : Boolean;
  {-Returns True if FIFO buffering is on for uart at BaseAddr}

procedure SavePortState(BaseAddr : Word; var PSR : PortSaveRec);
  {-Save the state of the the uart at BaseAddr}

procedure RestorePortState(BaseAddr : Word; PSR : PortSaveRec);
  {-Restore the communications chips to their previous state}





  {======================================================================}

implementation

const
  {8259 OCW1 addresses}
  {UART ports use the base record, excluding the FOSSIL-only trailing flag.}
  UartRecordSize = SizeOf(PortRec) - SizeOf(Boolean);
  Master8259 = $21;
  Slave8259  = $A1;

type
  UartErrorProc = procedure(P: Pointer; var StatusCode: Word);

  {For buffer address calculations}
  OS = record
      Ofs,  { Ofs in OS }
      Seg : Word;  { Seg in OS }
    end;


        const TooManyUARTConfigsSpecified = 1; 

{!!!!!!!!!!!! Note !!!!!!!!!!!!!!!!!}
{If you get an "Error 4: Duplicate Identifier" above then
 you have more than one UART configuration specified in
 APDEFINE.INC. Go back to  APDEFINE.INC and choose one
 and only one UART configuration.}

        {$L APUART1.OBJ} 

procedure CommInt1; external;
procedure CommInt2; external;
procedure CommInt3; external;
procedure CommInt4; external;
procedure CommTx(P : PortRecPtr); external;
procedure SendByte(P : PortRecPtr; C : Char); external;

{The donor object supplies these near aliases at the same entries as the
 exported address symbols used for byte matching.}
procedure NearCommTx(P: PortRecPtr); external;
procedure NearSendByte(P: PortRecPtr; C: Char); external;

{ Save the processor flags and disable interrupts. }
procedure IntOff; inline($9C/$FA);      {PUSHF/CLI}
{ Restore the saved processor flags. }
procedure IntOn; inline($9D);           {POPF}

{ Update AsyncStatus and OutBuff during uInitPortKeep. }
procedure uInitPortKeep(var P : PortRecPtr; ComName : ComNameType;
                        InSize, OutSize : Word);
  {-APro uInitPortKeep}
  {-UART open port procedure (doesn't change line settings or DTR/RTS)}
var
  Found1 : Boolean;  { Found1 flag for uInitPortKeep }
  Found2 : Boolean;  { Found2 flag for uInitPortKeep }
  I : Byte;
  J : Byte;
  DTR, RTS : Boolean;  { DTR and rts flag for uInitPortKeep }
label
  ErrorExit;
begin
  AsyncStatus := ecOk;
  P := nil;

  {Validate the buffer sizes}
  if not CheckRange(InSize, MinInBuff, 65521) or
     not CheckRange(OutSize, MinOutBuff, 65521) then begin
    AsyncStatus := ecOutOfRange;
    Exit;
  end;

  {Allocate Port record}

  if not GetMemCheck(P, UartRecordSize) then begin
    AsyncStatus := ecOutOfMemory;
    Exit;
  end;

  with P^ do begin
    {Allocate I/O buffers}
    OutBuff := nil;

    if not GetMemCheck(InBuff, InSize) or
       not GetMemCheck(OutBuff, OutSize) then begin
      AsyncStatus := ecOutOfMemory;
      goto ErrorExit;
    end;


    if ComName > Com8 then begin
      AsyncStatus := ecOutOfRange;
      goto ErrorExit;
    end;

    if (ComName = Com3) or (ComName = Com4) then
      if (PS2DetectMode = PS2On) or ((PS2DetectMode = PS2Auto) and IsPS2) then begin
        DefBaseAddr[ComName] := DefPS2Addr[ComName];
        DefIrqNumber[ComName] := DefPS2Irq[ComName];
        DefComVector[ComName] := DefPS2Vector[ComName];
      end else if (PS2DetectMode = PS2Off) or ((PS2DetectMode = PS2Auto) and not IsPS2) then begin
        DefBaseAddr[ComName] := DefStdAddr[ComName];
        DefIrqNumber[ComName] := DefStdIrq[ComName];
        DefComVector[ComName] := DefStdVector[ComName];
      end;

    {Setup UART hardware addressing}
    BaseAddr := DefBaseAddr[ComName];
    Vector   := DefComVector[ComName];
    PortName := ComName;

    {Make sure there is a UART at this address}
    if not UartTest1(BaseAddr) or not UartTest2(BaseAddr) then begin
      AsyncStatus := ecNotaUart;
      goto ErrorExit;
    end;

    {Save original state of UART}
    SavePortState(BaseAddr, OrigPortState);

    {Check for an available port slot}
    Found1 := False;
    I := 1;
    while not Found1 and (I <= MaxActivePort) do
      if ActiveComPort[I] = nil then begin
        {Found open ComPort slot, now look for open ISR entry point}
        Found2 := False;
        J := 1;
        while not Found2 and (J <= MaxApuartPort) do
          if not ISRInUse[J] then begin
            {Found open ISR entry point}
            Found2 := True;
            ISRInUse[J] := True;
            ISREntryPoint := J;
          end else
            Inc(J);
        if not Found2 then begin
          AsyncStatus := ecNoMorePorts;
          goto ErrorExit;
        end;
        {SetIntVec(DefComVector[ComName], CommIntAddr[J]);}
        CurrentPort := I;
        ActiveComPort[I] := P;
        Found1 := True;
      end else
        Inc(I);

    {Can't open port if no slots available}
    if not Found1 then begin
      AsyncStatus := ecNoMorePorts;
      goto ErrorExit;
    end;

    {Set initial software flow control conditions}
    SWFState := 0;
    SWFGotXoff := False;
    SWFSentXoff := False;
    SWFOnChar := DefaultXonChar;
    SWFOffChar := DefaultXoffChar;

    {Set initial hardware flow control conditions}
    HWFRecHonor := 0;
    HWFTransHonor := 0;
    HWFRemoteOff := False;
    LastXmitError := 0;

    {Buffer initialization}
    Buffered := True;
    InBuffLen := InSize;
    OutBuffLen := OutSize;
    InBuffCount := 0;
    InHead := InBuff;
    InTail := InBuff;
    InBuffEnd := InBuff;
    Inc(OS(InBuffEnd).Ofs, InBuffLen);
    OutBuffCount := 0;
    OutHead := OutBuff;
    OutTail := OutBuff;
    OutBuffEnd := OutBuff;
    Inc(OS(OutBuffEnd).Ofs, OutBuffLen);

    {Always init status buffer off}
    UseStatusBuffer := False;
    StatBuff := nil;
    StatHead := nil;
    StatTail := nil;

    {Misc other inits}
    Flags := DefPortOptions;
    BreakReceived := False;
    TxReady := True;
    TxInts := True;
    TxIntsActive := False;
    LostCharCount := 0;
    DoneProc := uDonePort;
    @ErrorProc := @eGotError;
    ErrorData := nil;
    UserAbort := NoAbortProc;
    ProtocolActive := False;
    FaxActive := False;
    ISRActive := False;

    {Set flag for old UARTs}
    if ClassifyUart(BaseAddr, False) = U8250B then
      OldUart := True
    else
      OldUart := False;

    {Init current line vars to original line values}
    uGetLine(P, CurBaud, CurParity, CurDataBits, CurStopBits, True);
    LineControl := 0;

    {Init ModemControl to current values}
    uGetModem(P, DTR, RTS);

    {Turn UART interrupts off at the UART and the 8259}
    IrqNumber := DefIrqNumber[PortName];
    uDeactivatePort(P, False);

    {Turn UART interrupts on at the UART and the 8259}
    uActivatePort(P, True);

    {Finished}
    Exit;

ErrorExit:

    FreeMemCheck(InBuff, InSize);
    FreeMemCheck(OutBuff, OutSize);
    FreeMemCheck(P, UartRecordSize);

  end;
end;

{ Update Flags and ModemControl during uInitPort. }
procedure uInitPort(var P : PortRecPtr; ComName : ComNameType;
                    Baud : LongInt;
                    Parity : ParityType; DataBits : DataBitType;
                    StopBits : StopBitType; InSize, OutSize : Word;
                    Options : Word);
  {-APro uInitPort}
  {-UART open port procedure}
var
  B : Boolean;  { Result of FlagIsSet }
begin
  {Allocate record and buffers; init fields}
  uInitPortKeep(P, ComName, InSize, OutSize);
  if AsyncStatus <> ecOk then
    Exit;

  {Set the line parameters}
  with P^ do begin
    uSetLine(P, Baud, Parity, DataBits, StopBits);
    if AsyncStatus <> ecOk then begin
      {Port open failed, undo results of InitPortKeep}
      {SetIntVec(DefComVector[ComName], OrigPortState.Vector);}
      uDeactivatePort(P, True);
      ActiveComPort[CurrentPort] := nil;
      ISRInUse[ISREntryPoint] := False;

      FreeMemCheck(P, UartRecordSize);
      FreeMemCheck(InBuff, InSize);
      FreeMemCheck(OutBuff, OutSize);

      Exit;
    end;

    {Save the desired options}
    B := FlagIsSet(Flags, ptHiIrq);
    if B then
      Flags := Options or ptHiIrq
    else
      Flags := Options;

    {Set modem control state}
    B := FlagIsSet(Flags, ptRaiseModemOnOpen);
    if B then
      ModemControl := ModemControl or (DTRMask or RTSMask);
  end;

  {Set the modem parameters (no errors possible)}
  uSetModem(P, B, B);
end;

{ Update AsyncStatus and ModemControl during uDonePort. }
procedure uDonePort(var P : PortRecPtr);
  {-APro uDonePort}
  {-Closes a communications port}
var
  B : Byte;
  I : Word;
begin
  AsyncStatus := ecOk;

  {Exit immediately if port already closed}
  if P = nil then
    Exit;

  I := P^.CurrentPort;

  with P^ do begin
    {Turn off this interrupt at the 8259}
    uDeactivatePort(P, False);

    if FlagIsSet(Flags, ptRestoreOnClose) then
      {Restore the original UART configuration}
      RestorePortState(BaseAddr, OrigPortState)
    else begin
      {Restore the old vector}
      SetIntVec(Vector, OrigPortState.Vector);

      {Drop Out2 only}
      ModemControl := ModemControl and not Out2Mask;
      Port[BaseAddr+MCreg] := ModemControl;
    end;

    {Test for DropModemOnClose no matter what RestoreOnClose says}
    if FlagIsSet(Flags, ptDropModemOnClose) then
      {Drop everything}
      Port[BaseAddr+MCreg] := 0;

    {Clear UART status and stray ints}
    inline($EB/$00);
    B := Port[BaseAddr+LSreg];            {Clear the line status reg}
    inline($EB/$00);
    B := Port[BaseAddr+MSreg];            {Clear the modem status}
    inline($EB/$00);
    B := Port[BaseAddr];                  {Clear stray chars}
    inline($EB/$00);
    B := Port[BaseAddr+IIDreg];           {Clear stray ints}

    {Free I/O buffers}

    FreeMemCheck(InBuff, InBuffLen);
    FreeMemCheck(OutBuff, OutBuffLen);
    if UseStatusBuffer then
      FreeMemCheck(StatBuff, InBuffLen);

    {Show ISR entry point as now available}
    ISRInUse[ISREntryPoint] := False;
  end;

  {Release heap space}

  FreeMemCheck(P, UartRecordSize);

  P := Nil;

  {!!.12 moved down}
  {Show port slot as now available}
  ActiveComPort[I] := Nil;
end;

{ Update AsyncStatus and PS2DetectMode during uSetUart. }
procedure uSetUart(ComName : ComNameType; NewBase : Word;
                   NewIrq, NewVector : Byte);
  {-APro uSetUart}
  {-Changes the standard base, irq and vector of (unopened) ComName}
begin
  AsyncStatus := ecOk;
  if ComName > Com8 then begin
    AsyncStatus := ecOutOfRange;
    Exit;
  end;
  if NewBase <> 0 then DefBaseAddr[ComName] := NewBase;
  if NewIrq <> 0 then begin
    DefIrqNumber[ComName] := NewIrq;
    if NewVector = 0 then
      if NewIrq < 8 then DefComVector[ComName] := NewIrq + 8
      else DefComVector[ComName] := NewIrq + $68;
  end;
  if NewVector <> 0 then begin
    DefComVector[ComName] := NewVector;
    if NewIrq = 0 then
      if NewVector <= 15 then DefIrqNumber[ComName] := NewVector - 8
      else DefIrqNumber[ComName] := NewVector - $68;
  end;
  if (ComName = Com3) or (ComName = Com4) then PS2DetectMode := PS2Ignore;
end;

{ Update AsyncStatus and Divisor during uSetLine. }
procedure uSetLine(P : PortRecPtr; Baud : LongInt;
                   Parity : ParityType;
                   DataBits : DataBitType;
                   StopBits : StopBitType);
  {-APro uSetLine}
  {-sets the UART and the port record with the new values}
var
  Divisor : Word;  { Divisor for uSetLine }
  B : Byte;
begin
  AsyncStatus := ecOk;

  with P^ do begin
    {Do baud rate}
    if Baud <> 0 then begin
      {Calculate the divisor}
      if (Baud < 110) or (Baud > 115200) then begin
        uGotError(P, epNonFatal+ecInvalidBaudRate);
        Exit;
      end;
      Divisor := Word(115200 div Baud);

      {Set baud}
      IntOff;                               {No ints while changing line}
      Port[BaseAddr+LCreg] := DLABMask;     {Enable baud rate setting}
      inline($EB/$00);
      Port[BaseAddr+BRLreg] := Lo(Divisor); {Store Divisor lo byte}
      inline($EB/$00);
      Port[BaseAddr+BRHreg] := Hi(Divisor); {Store Divisor hi byte}
      inline($EB/$00);
      Port[BaseAddr+LCreg] := LineControl;  {Turn off DLAB before IntOn}
      IntOn;
      CurBaud := Baud;
    end;

    {Set the LineReg mask (with parity, databits and stopbits)}
    LineControl := 0;
    LineControl := ParityMask[Parity] or
                   DataBitMask[DataBits] or
                   StopBitMask[StopBits];
    Port[BaseAddr+LCreg] := LineControl;

    {Store line parms in the ComPort record}
    CurParity := Parity;
    CurDataBits := DataBits;
    CurStopBits := StopBits;

    {Clear/save the UART if the baud changed}
    if Baud <> 0 then begin
      LineStatus := Port[BaseAddr+LSreg];     {Clear the line status reg}
      inline($EB/$00);
      ModemStatus := Port[BaseAddr+MSreg];    {Clear the modem status}
      inline($EB/$00);
      B := Port[BaseAddr];                    {Clear stray chars}
      inline($EB/$00);
      B := Port[BaseAddr+IIDreg];             {Clear stray ints}
    end;
  end;
end;

{ Update AsyncStatus and Baud during uGetLine. }
procedure uGetLine(P : PortRecPtr; var Baud : LongInt;
                   var Parity : ParityType;
                   var DataBits : DataBitType;
                   var StopBits : StopBitType;
                   FromHardware : Boolean);
  {-APro uGetLine}
  {-Gets the line params directly from the UART}
const
  MaxIter = 30000;
var
  Divisor : Word;  { Divisor for uGetLine }
  SaveLC : Byte;  { Save lc for uGetLine }
  Bits : Byte;  { Bits for uGetLine }
  LS : Byte;
  Finished : Boolean;  { Finished flag for uGetLine }
  DivL : Word;  { Div l for uGetLine }
  DivH : Word;  { Div h for uGetLine }
  I : Word;
begin
  AsyncStatus := ecOk;

  with P^ do begin
    if not FromHardware then begin
      {Return current field values}
      Baud := CurBaud;
      Parity := CurParity;
      DataBits := CurDataBits;
      StopBits := CurStopBits;
    end else begin
      {Get values from hardware}
      IntOff;

      {Wait until transmitter ready}
      I := 1;
      repeat
        LS := Port[BaseAddr+LSreg];
        Finished := (LS and TEMask) = TEMask;

        {!!.11 Escape required for some TwinCom modems}
        if not Finished then begin
          {Just waste time...}
          I := I+2;
          I := I-1;
          Finished := I > MaxIter;
        end;
      until Finished;

      {Set the divisor latch to get the baud rate divisor}
      SaveLC := Port[BaseAddr+LCreg];
      inline($EB/$00);
      Port[BaseAddr+LCreg] := DLABMask;

      {Get the baud rate divisor bytes}
      DivL := Port[BaseAddr+BRLreg];
      inline($EB/$00);
      DivH := Port[BaseAddr+BRHreg];
      inline($EB/$00);

      {Restore the LC register}
      Port[BaseAddr+LCreg] := SaveLC;
      IntOn;

      {Calculate divisor and baud rate}
      Divisor := DivL + (DivH shl 8);
      if Divisor <> 0 then
        Baud := 115200 div Divisor
      else
        Baud := 115200;

      {Get the word length bits}
      DataBits := (SaveLC and $03) + 5;

      {Get the stop bits}
      if (SaveLC and StopBitsMask) = StopBitsMask then
        StopBits := 2
      else
        StopBits := 1;

      {Get the parity bits}
      Bits := (SaveLC shr 3) and $07;
      case Bits of
        0, 2, 4, 6 : Parity := NoParity;
        1 : Parity := OddParity;
        3 : Parity := EvenParity;
        5 : Parity := MarkParity;
        7 : Parity := SpaceParity;
      end;

      {Stuff the line values in the port record}
      CurBaud := Baud;
      CurParity := Parity;
      CurDataBits := DataBits;
      CurStopBits := StopBits;
    end;
  end;
end;

{ Update AsyncStatus and ModemControl during uSetModem. }
procedure uSetModem(P : PortRecPtr; SetDTR, SetRTS : Boolean);
  {-APro uSetModem}
  {-sets the port record with the new values}
begin
  AsyncStatus := ecOk;

  {Set the modem control behaviour}
  with P^ do begin
    {Set DTR and RTS states}
    ModemControl := Out2Mask;
    if SetDTR then
      ModemControl := ModemControl or DTRMask;
    if SetRTS then
      ModemControl := ModemControl or RTSMask;
    Port[BaseAddr+MCreg] := ModemControl;
  end;
end;

{ Update AsyncStatus and Bits during uGetModem. }
procedure uGetModem(P : PortRecPtr; var DTR, RTS : Boolean);
  {-APro uGetModem}
  {-Gets the DTR,RTS settings directly from the UART}
var
  Bits : Byte;  { Bits for uGetModem }
begin
  AsyncStatus := ecOk;

  {Get the modem control behaviour}
  with P^ do begin
    Bits := Port[BaseAddr+MCreg];

    {Check DTR}
    if (Bits and DTRMask) = DTRMask then
      DTR := True
    else
      DTR := False;

    {Check RTS}
    if (Bits and RTSMask) = RTSMask then
      RTS := True
    else
      RTS := False;

    {Stuff the modem control values in the port record}
    ModemControl := Bits;
    (* !!.04
    if DTR then
      ModemControl := ModemControl or DTRMask;
    if RTS then
      ModemControl := ModemControl or RTSMask;
    *)
  end;
end;

{ Update AsyncStatus and Error during uGetChar. }
procedure uGetChar(P : PortRecPtr; var C : Char);
  {-APro uGetChar}
  {-Returns the next received character}
var
  Error : Byte;  { Error status }
begin
  AsyncStatus := ecOk;
  Error := 0;

  with P^ do begin
    if InBuffCount <= 0 then begin
      {Buffer is empty, return error}
      C := Char($FF);
      uGotError(P, epNonFatal+ecBufferIsEmpty);
      AsyncStatus := ecBufferIsEmpty;

    end else begin
      {Get the next char}
      C := Char(InTail^);
      Inc(OS(InTail).Ofs);
      if InTail = InBuffEnd then
        InTail := InBuff;
      Dec(InBuffCount);

        {No status buffering, just return ambiguous line error}
        Error := LineStatus;

      {Set AsyncStatus according to Error}
      if (Error and OverrunErrorMask) = OverrunErrorMask then
        AsyncStatus := ecOverrunError
      else if (Error and ParityErrorMask) = ParityErrorMask then
        AsyncStatus := ecParityError
      else if (Error and FramingErrorMask) = FramingErrorMask then
        AsyncStatus := ecFramingError
      else
        AsyncStatus := ecOk;

      {Clear the errors from LineStatus}
      if AsyncStatus <> ecOk then
        LineStatus := LineStatus and
                      not (OverrunErrorMask or
                           ParityErrorMask or
                           FramingErrorMask);

      {Check for buffer overflow (if no other errors occur)}
      if AsyncStatus = ecOk then
        if LostCharCount > 0 then begin
          AsyncStatus := ecBufferIsFull;
          LostCharCount := 0;
        end;

      {Report line errors to the error handler}
      if AsyncStatus <> ecOk then
        uGotError(P, epNonFatal + AsyncStatus);

      {Check for hardware flow control}
      if (HWFRecHonor <> 0) and HWFRemoteOff and
         (InBuffCount < HWFResume) then begin
        {Clear bits we are honoring, then set to "on" state}
        (*                                                              !!.10
        ModemControl := ModemControl and not HWFRecHonor;
        ModemControl := ModemControl or HWFRecMask;
        *)
        ModemControl := ModemControl xor HWFRecHonor;
        Port[BaseAddr+MCreg] := ModemControl;
        HWFRemoteOff := False;
      end;

      {Check for software flow control}
      if (SWFState <> 0) and
         SWFSentXoff and
         (InBuffCount < SWFResume) then begin
        {Need to turn remote back on, send Xon}
        SWFSentXoff := False;
        NearSendByte(P, SWFOnChar);
      end;

    end;
  end;
end;

{ Update AsyncStatus and LongOfs during uPeekChar. }
procedure uPeekChar(P : PortRecPtr; var C : Char; PeekAhead : Word);
  {-APro uPeekChar}
  {-Looks ahead PeekAhead chars (with 1 being the next character)}
var
  PeekPtr : BPtr;  { Peek pointer for uPeekChar }
  LongOfs : LongInt;  { Long ofs from OS }
begin
  AsyncStatus := ecOk;

  with P^ do begin
    if InBuffCount < PeekAhead then begin
      {Buffer is empty, return error}
      C := Char($FF);
      uGotError(P, epNonFatal+ecBufferIsEmpty);
      AsyncStatus := ecBufferIsEmpty;
    end else begin
      {Make sure it's within the buffer}
      if PeekAhead > InBuffLen then begin
        uGotError(P, epNonFatal+ecInvalidArgument);
        Exit;
      end else begin
        {Look ahead in the input buffer PeekAhead characters}
        Dec(PeekAhead);
        LongOfs := OS(InTail).Ofs;
        Inc(LongOfs, PeekAhead);

        {Init PeekPtr and adjust offset}
        if (LongOfs < 65521) and (LongOfs < OS(InBuffEnd).Ofs) then begin
          LongOfs := PeekAhead;
          PeekPtr := InTail
        end else begin
          Dec(LongOfs, (InBuffLen+OS(InBuff).Ofs));
          PeekPtr := InBuff;
        end;

        {Calculate offset and peek at the character}
        Inc(OS(PeekPtr).Ofs, LongOfs);
        C := Char(PeekPtr^);
      end;
    end;
  end;
end;

{ Update AsyncStatus and OutHead during uPutChar. }
procedure uPutChar(P : PortRecPtr; C : Char);
  {-APro uPutChar}
  {-Adds char to xmit buffer}
begin
  AsyncStatus := ecOk;
  with P^ do begin
    if TxInts then begin
      {Attempt to stuff char in the output buffer}
      if  OutBuffCount < OutBuffLen then begin
        {It fits, insert the new character}
        IntOff;
        OutHead^ := Byte(C);
        Inc(OutBuffCount);
        Inc(OS(OutHead).Ofs);
        {Check for buffer wrap-around}
        if OutHead = OutBuffEnd then
          OutHead := OutBuff;
        {Start the transmitter if required}
        uStartTransmitter(P);
        IntOn;
      end else begin
        {Transmit buffer overflow}
        uGotError(P, epNonFatal+ecBufferIsFull);
        Exit;
      end;
    end else
      {Output one char if the transmit register is empty}
      if (Port[BaseAddr+LSreg] and THREMask) = THREMask then
        Port[BaseAddr] := Byte(C)
      else begin
        uGotError(P, epNonFatal+ecBufferIsFull);
        Exit;
      end;
  end;

end;

{ Start serial transmission. }
procedure uStartTransmitter(P : PortRecPtr);
  {-APro uStartTransmitter}
begin
  {If the transmitter needs to be started...}
  with P^ do begin
    if TxReady {and (LastXmitError = 0)} then begin

      {Go start the transmitter}
      NearCommTx(P);
    end;
  end;
end;

{ Test whether InBuffCount > 0. }
function uCharReady(P : PortRecPtr) : Boolean;
  {-APro uCharReady}
  {-Returns True if at least one char is in the input buffer}
begin
  with P^ do
    uCharReady := InBuffCount > 0;
end;

{ Test whether the transmitter is ready. }
function uTransReady(P : PortRecPtr) : Boolean;
  {-APro uTransReady}
  {-Returns True if at least one space is avaialable in the output buffer}
begin
  with P^ do
    if TxInts then
      uTransReady := OutBuffLen > OutBuffCount
    else
      uTransReady := (Port[BaseAddr+LSreg] and THREMask) = THREMask;
end;

{ Update AsyncStatus and LCR during uSendBreak. }
procedure uSendBreak(P : PortRecPtr);
  {-APro uSendBreak}
  {-Sends a serial line break}
var
  LCR, LSR : Byte;  { Lcr and lsr for uSendBreak }
begin
  with P^ do begin
    AsyncStatus := ecOk;

    {Get current line control}
    LCR := Port[BaseAddr+LCreg];

    {Wait for THRE (transmit holding register empty)}
    IntOff;
    repeat
      LSR := Port[BaseAddr+LSreg];
    until (LSR and THREMask) = THREMask;

    {Send a null character}
    Port[BaseAddr] := $00;

    {Wait for null to be moved from hold register to shift register}
    repeat
      LSR := Port[BaseAddr+LSreg];
    until (LSR and THREMask) = THREMask;

    {Set break control bit}
    Port[BaseAddr+LCreg] := LCR or SetBreakMask;
    inline($EB/$00);

    {Wait for null to get shifted out}
    repeat
      LSR := Port[BaseAddr+LSreg];
    until (LSR and TEMask) = TEMask;

    {Reset Break bit}
    Port[BaseAddr+LCreg] := LCR;
    IntOn;
  end;
end;

{ Update IntMask and LineStatus during uActivatePort. }
procedure uActivatePort(P : PortRecPtr; Restore : Boolean);
  {-APro uActivatePort}
  {-Turns on interrupts for this port}
var
  Irq : Byte;  { Irq for uActivatePort }
  TempIrq : Byte;  { Temporary irq for uActivatePort }
  IrqMask : Byte;  { Irq mask for uActivatePort }
  PicOcw1 : Word;  { Pic ocw1 for uActivatePort }
  Junk : Word;  { Junk for uActivatePort }
begin
  with P^ do begin
    {Assure no COM interrupts}
    IntOff;

    {Set the UART interrupt mask (all types on except transmit)}
    IntMask := ReceiveIntMask + LineIntMask + ModemIntMask;

    {Turn interrupts on at the UART}
    Port[BaseAddr+IEreg] := $00;            {Avoid triggering UART ints}
    inline($EB/$00);                        {jmp short $+2 ;delay}
    Port[BaseAddr+IEreg] := IntMask;        {Set the interrupt mask}

    {Clear/save the UART}
    LineStatus := Port[BaseAddr+LSreg];     {Clear the line status reg}
    inline($EB/$00);                        {jmp short $+2 ;delay}
    ModemStatus := Port[BaseAddr+MSreg];    {Save the modem status}
    inline($EB/$00);                        {jmp short $+2 ;delay}
    Junk := Port[BaseAddr];                 {Clear stray chars}
    inline($EB/$00);                        {jmp short $+2 ;delay}
    Junk := Port[BaseAddr+IIDreg];          {Clear stray ints}

    {Calculate the IrqMask}
    IrqNumber := DefIrqNumber[PortName];
    case IrqNumber of
      0..7 : {Master 8259}
        begin
          IrqMask := 1 shl IrqNumber;
          PicOcw1 := Master8259;
          Flags := Flags and not ptHiIrq;
        end;

      8..15 : {Slave 8259}
        begin
          IrqMask := 1 shl (IrqNumber - 8);
          PicOcw1 := Slave8259;
          Flags := Flags or ptHiIrq;
        end;
    end;

    {Optionally (re)set this port's vector}
    if Restore then
      SetIntVec(Vector, CommIntAddr[ISREntryPoint]);

    {Turn on interrupts for this UART}
    Irq := Port[PicOcw1];                 {Get the current int mask}
    TempIrq := (not IrqMask);             {Clear UART int bit}
    Port[PicOcw1] := (Irq and TempIrq);   {Restores old ints with UART int}

    {Turn on int2 if IrqNumber > 7}
    if IrqNumber > 7 then begin
      TempIrq := Port[Master8259];
      inline($EB/$00);
      Port[Master8259] := TempIrq and $FB;
    end;

    {!!.03 moved down}
    {Out2 always required}
    ModemControl := Port[BaseAddr+MCreg];
    ModemControl := ModemControl or Out2Mask;
    Port[BaseAddr+MCreg] := ModemControl;

    {Reset the transmit completion chain}
    TxReady := True;
    TxIntsActive := False;

    {Allow interrupts again}
    IntOn;
  end;
end;

{ Update ModemControl and Junk during uDeactivatePort. }
procedure uDeactivatePort(P : PortRecPtr; Restore : Boolean);
  {-APro uDeactivatePort}
  {-Turns off interrupts for this port}
var
  IrqMask : Byte;  { Irq mask for uDeactivatePort }
  Irq : Byte;  { Irq for uDeactivatePort }
  PicOcw1 : Word;  { Pic ocw1 for uDeactivatePort }
  Junk : Byte;  { Junk for uDeactivatePort }
begin
  with P^ do begin
    {Assure no COM interrupts}
    IntOff;

    {Drop Out2}
    ModemControl := ModemControl and not Out2Mask;
    Port[BaseAddr+MCreg] := ModemControl;
    inline($EB/$00);

    {Clear interrupt enable register}
    Port[BaseAddr+IEreg] := 0;
    inline($EB/$00);

    {Clear any pending conditions}
    Junk := Port[BaseAddr+LSreg];           {Clear the line status reg}
    inline($EB/$00);                        {jmp short $+2 ;delay}
    Junk := Port[BaseAddr+MSreg];           {Clear the modem status}
    inline($EB/$00);                        {jmp short $+2 ;delay}
    Junk := Port[BaseAddr];                 {Clear stray chars}
    inline($EB/$00);                        {jmp short $+2 ;delay}
    Junk := Port[BaseAddr+IIDreg];          {Clear stray ints}

    {Get the 8259 address and mask}
    case IrqNumber of
      0..7 : {Master 8259}
        begin
          IrqMask := 1 shl IrqNumber;
          PicOcw1 := Master8259;
        end;

      8..15 : {Slave 8259}
        begin
          IrqMask := 1 shl (IrqNumber - 8);
          PicOcw1 := Slave8259;
        end;
    end;

    {Force interrupts off at the UART}
    Irq := Port[PicOcw1];
    inline($EB/$00);
    Port[PicOcw1] := (Irq or IrqMask);

    {Optionally restore vector}
    if Restore then
      SetIntVec(Vector, OrigPortState.Vector);

    {Restore interrupts}
    IntOn;
  end;
end;

{ Save the current serial port state. }
procedure uSavePort(P : PortRecPtr; var PSR);
  {-APro uSavePort}
  {-Saves the state of the UART into PSR}
begin
  SavePortState(P^.BaseAddr, PortSaveRec(PSR));
end;

{ Update LineStatus and ModemStatus during uRestorePort. }
procedure uRestorePort(P : PortRecPtr; var PSR);
  {-APro uRestorePort}
  {-Restores the state of the UART from PSR}
var
  Junk : Byte;  { Junk for uRestorePort }
begin
  with P^ do begin
    RestorePortState(BaseAddr, PortSaveRec(PSR));

    {Update internal variables with current UART state}
    LineStatus := Port[BaseAddr+LSreg];
    inline($EB/$00);
    ModemStatus := Port[BaseAddr+MSreg];

    {Assure all interrupt states are cleared}
    Junk := Port[BaseAddr];
    inline($EB/$00);                        {jmp short $+2 ;delay}
    Junk := Port[BaseAddr+IIDreg];
  end;
end;

{ Update AsyncStatus during uGotError. }
procedure uGotError(P : PortRecPtr; StatusCode : Word);
  {-APro uGotError}
  {-Called when an error occurs (GotError calls the optional ErrorHandler)}
begin
  AsyncStatus := StatusCode;
  with P^ do begin
    if @ErrorProc <> @eGotError then
      UartErrorProc(ErrorProc)(ErrorData, StatusCode);
    if ProtocolActive then
      {Remove error class on protocol errors}
      AsyncStatus := AsyncStatus mod 10000;
  end;
end;

{ Return LineStatus. }
function uUpdateLineStatus(P : PortRecPtr) : Byte;
  {-APro uUpdateLineStatus}
  {-Returns line status register value}
begin
  {Reread line status register to get updated TE bit value}
  with P^ do begin
    LineStatus := Port[BaseAddr+LSreg];
    uUpdateLineStatus := LineStatus;
  end;
end;

{ Refresh the cached modem status. }
function uUpdateModemStatus(P : PortRecPtr) : Byte;
  {-APro uUpdateModemStatus}
  {-Returns modem status register value}
begin
  {Modem status register is always up to date....}
  uUpdateModemStatus := P^.ModemStatus;
end;

{ Update AsyncStatus and HWFTransMask during uHWFlowSet. }
procedure uHWFlowSet(P : PortRecPtr; Enable : Boolean;
                     BufferFull, BufferResume : Word;
                     Options : Word);
  {-APro uHWFlowSet}
  {-Enables/disables hardware flow control}
begin
  AsyncStatus := ecOk;

  with P^ do begin
    if Enable then begin
      {Turning flow control on....}
      if Options = 0 then begin
        uGotError(P, epNonFatal+ecInvalidArgument);
        Exit;
      end;

      {Make sure BufferFull, BufferResume values are within buffer size}
      If ((Options and (hfUseDTR or hfUseRTS)) <> 0) and
         (not CheckRange(BufferFull, MinInBuff, InBuffLen) or
          not CheckRange(BufferResume, MinInBuff, BufferFull)) then begin
        uGotError(P, epNonFatal+ecOutOfRange);
        Exit;
      end;

      {Make a transmit control mask out of the requested signals. Make}
      {the mask such that when xor'd with the actual modem status bits}
      {the result is zero if the status bit is in the "on" condition  }
      HWFTransMask := 0;
      HWFTransHonor := 0;
      if FlagIsSet(Options, hfRequireDSR) then begin
        HWFTransHonor := DSRMask;
        HWFTransMask := HWFTransMask or DSRMask;
        if FlagIsSet(Options, hfDSRActiveLow) then
          HWFTransMask := HWFTransMask and not DSRMask;
      end;
      if FlagIsSet(Options, hfRequireCTS) then begin
        HWFTransHonor := HWFTransHonor or CTSMask;
        HWFTransMask := HWFTransMask or CTSMask;
        if FlagIsSet(Options, hfCTSActiveLow) then
          HWFTransMask := HWFTransMask and not CTSMask;
      end;

      {Make a modem control "on" mask out of the requested signals}
      HWFRecMask := 0;
      HWFRecHonor := 0;
      if FlagIsSet(Options, hfUseDTR) then begin
        HWFRecHonor := DTRMask;
        HWFRecMask := DTRMask;
        if FlagIsSet(Options, hfDTRActiveLow) then
          HWFRecMask := HWFRecMask and not DTRMask;
      end;
      if FlagIsSet(Options, hfUseRTS) then begin
        HWFRecHonor := HWFRecHonor or RTSMask;
        HWFRecMask := HWFRecMask or RTSMask;
        if FlagIsSet(Options, hfRTSActiveLow) then
          HWFRecMask := HWFRecMask and not RTSMask;
      end;

      {Set the stop/resume limits}
      HWFFull := BufferFull;
      HWFResume := BufferResume;
    end else begin
      {Turning flow control off...}
      HWFRecHonor := 0;
      HWFTransHonor := 0;
    end;
  end;
end;

{ Read the hardware flow control state. }
function uHWFlowGet(P : PortRecPtr) : FlowState;
  {-APro uHWFlowGet}
  {-Returns hardware flow control state}
var
  FS : FlowState;  { Fs for uHWFlowGet }
begin
  with P^ do begin
    if (HWFRecHonor = 0) and (HWFTransHonor = 0) then
      FS := fsOff
    else if HWFRemoteOff and (LastXmitError = 1) then
      FS := fsAllWait
    else if LastXmitError = 1 then
      FS := fsTransWait
    else if HWFRemoteOff then
      FS := fsRecWait
    else
      FS := fsClear;
  end;
  uHWFlowGet := FS;
end;

{ Update AsyncStatus and SWFState during uSWFlowSet. }
procedure uSWFlowSet(P : PortRecPtr; Enable : Boolean;
                     BufferFull, BufferResume : Word;
                     Options : Word);
  {-APro uSWFlowSet}
  {-Enables/disables software flow control}
begin
  AsyncStatus := ecOk;
  with P^ do begin
    if Enable then begin
      if FlagIsSet(Options, sfReceiveFlow) then
        {Make sure BufferFull, BufferResume values are within buffer size}
        if not CheckRange(BufferFull, MinInBuff, InBuffLen) or
           not CheckRange(BufferResume, MinInBuff, BufferFull) then begin
          uGotError(P, epNonFatal+ecOutOfRange);
          Exit;
        end;

      {Turn it on}
      SWFState := Lo(Options);
      SWFFull := BufferFull;
      SWFResume := BufferResume;
      SWFGotXoff := False;
      SWFSentXoff := False;
    end else
      SWFState := 0;
  end;
end;

{ Read the software flow control state. }
function uSWFlowGet(P : PortRecPtr) : FlowState;
  {-APro uSWFlowGet}
  {-Returns software flow control state}
var
  FS : FlowState;  { Fs for uSWFlowGet }
begin
  with P^ do begin
    if (SWFState  = 0) then
      FS := fsOff
    else if SWFSentXoff and SWFGotXoff then
      FS := fsAllWait
    else if SWFSentXoff then
      FS := fsRecWait
    else if SWFGotXoff then
      FS := fsTransWait
    else
      FS := fsClear;
  end;
  uSWFlowGet := FS;
end;

{ Update SWFGotXoff and SWFOnChar during uSWFlowCtl. }
procedure uSWFlowCtl(P : PortRecPtr; OnChar, OffChar : Char;
                     Resume : Boolean);
  {-APro uSWFlowCtl}
  {-Sets software flow control characters and/or resumes transmits}
begin
  with P^ do begin
    {Handle resuming}
    if Resume and SWFGotXoff then begin
      SWFGotXoff := False;
      if OutBuffCount > 0 then
        uStartTransmitter(P);
    end;

    {Handle new on/off chars}
    if (OnChar <> OffChar) then begin
      SWFOnChar := OnChar;
      SWFOffChar := OffChar;
    end;
  end;
end;

{ Update InFree and OutFree during uBufferStatus. }
procedure uBufferStatus(P : PortRecPtr;
                        var InFree, OutFree, InUsed, OutUsed : Word);
  {-APro uBufferStatus}
  {-Returns various buffer values}
begin
  with P^ do begin
    InFree := InBuffLen - InBuffCount;
    OutFree := OutBuffLen - OutBuffCount;
    InUsed :=  InBuffCount;
    OutUsed := OutBuffCount;
  end;
end;

{ Update InTail and InBuffCount during uBufferFlush. }
procedure uBufferFlush(P : PortRecPtr; FlushIn, FlushOut: Boolean);
  {-APro uBufferFlush}
  {-Flushes input/output buffers}
begin
  with P^ do begin
    if FlushIn then begin
      {Flush the input buffer}
      IntOff;
      InTail := InHead;
      InBuffCount := 0;
      IntOn;

      if HWFRemoteOff then begin
        HWFRemoteOff := False;
        {Remote was paused, release our flow control}
        if FlagIsSet(HWFRecHonor, DTRMask) then
          uSetModem(P, FlagIsSet(HWFRecMask, DTRMask),
                       (ModemControl and RTSMask) = RTSMask);
        if FlagIsSet(HWFRecHonor, RTSMask) then
          uSetModem(P, (ModemControl and DTRMask) = DTRMask,
                        FlagIsSet(HWFRecMask, RTSMask));
      end;

      if (SWFState <> 0) and SWFSentXoff then begin
        {Remote was paused, release our flow control}
        SWFSentXoff := False;
        uPutChar(P, SWFOnChar);
      end;
      
    end;

    if FlushOut then begin
      {Flush the output buffer}
      IntOff;
      OutTail := OutHead;
      OutBuffCount := 0;
      IntOn;
    end;
  end;
end;

{ Update CheckIE and CheckIID during UartTest1. }
function UartTest1(BaseAddr : Word) : Boolean;
  {-APro UartTest1}
  {-Passive read of IEreg, IIDreg and MCreg}
const
  BadIEMask  = $F0;     {1111xxxx}
  BadIIDMask = $30;     {xx11xxxx}
  BadMCMask  = $E0;     {111xxxxx}
var
  CheckIE  : Byte;  { Check ie for UartTest1 }
  CheckIID : Byte;  { Check iid for UartTest1 }
  CheckMC  : Byte;  { Check mc for UartTest1 }
begin
  {Get registers and AND with bits that should be zero}
  CheckIE := Port[BaseAddr+IEreg] and BadIEMask;
  inline($EB/$00);
  CheckIID := Port[BaseAddr+IIDreg] and BadIIDMask;
  inline($EB/$00);
  CheckMC := Port[BaseAddr+MCreg] and BadMCMask;

  {If any bits are left on this can't be a UART}
  if (CheckIE = 0) and (CheckIID = 0) and (CheckMC = 0) then
    UartTest1 := True
  else
    UartTest1 := False;
end;

{ Update SaveIEreg during UartTest2. }
function UartTest2(BaseAddr : Word) : Boolean;
  {-APro UartTest2}
  {-Can IE register be set to zero?}
var
  SaveIEreg : Byte;  { Save i ereg for UartTest2 }
begin
  SaveIEreg := Port[BaseAddr+IEreg];
  inline($EB/$00);
  Port[BaseAddr+IEreg] := 0;
  inline($EB/$00);
  if Port[BaseAddr+IEreg] = 0 then
    UartTest2 := True
  else
    UartTest2 := False;
  Port[BaseAddr+IEreg] := SaveIEreg;
end;


{ Update SaveScratch and Test during ClassifyUart. }
function ClassifyUart(BaseAddr : Word; CheckUart : Boolean) : UartType;
  {-APro ClassifyUart}
  {-Returns the UartType for the uart at BaseAddr}
const
  TestMask : Byte = $F0;         {Checks the existance of scratch register}
var
  IID : Byte;  { Iid for ClassifyUart }
  Test : Byte;  { Test for ClassifyUart }
  SaveIID : Byte;  { Save iid for ClassifyUart }
  SaveScratch : Byte;  { Save scratch for ClassifyUart }
begin
  {If requested, check to see if uart exists at BaseAddr}
  if CheckUart then
    if not UartTest1(BaseAddr) or not UartTest2(BaseAddr) then begin
      ClassifyUart := NoUart;
      Exit;
    end;

  {Check for the scratch register}
  SaveScratch := Port[BaseAddr+Sreg];
  inline($EB/$00);
  Port[BaseAddr+Sreg] := TestMask;
  inline($EB/$00);
  Test := Port[BaseAddr+Sreg];

  if Test <> TestMask then begin
    {Scratch register doesn't exist, must be an 8250B}
    ClassifyUart := U8250B;
    Exit;
  end else begin
    Port[BaseAddr+Sreg] := SaveScratch;
    inline($EB/$00);
  end;

  {Try to turn FIFO buffering on}
  SaveIID := Port[BaseAddr+IIDreg];
  Port[BaseAddr+IIDreg] := FifoOnMask;
  inline($EB/$00);

  {Read it back}
  IID := Port[BaseAddr+IIDreg];

  {If FIFO was previously off, turn it back off}
  if (SaveIID and $C0) <> $C0 then begin
    Port[BaseAddr+IIDreg] := FifoWriteMask;
    inline($EB/$00);
    Port[BaseAddr+IIDreg] := FifoOffMask;
  end;

  {Bits 7,6 hold result: 00=pre 16550, 10=16550, 11=16550AN}
  IID := IID shr 6;
  case IID of
    0 : ClassifyUart := U8250A;
    2 : ClassifyUart := U16550;
    3 : ClassifyUart := U16550A;
  end;
end;

{ Set fifo buffering and update LevelMask. }
procedure SetFifoBuffering(BaseAddr : Word; Enable : Boolean; Level : Byte);
  {-APro SetFifoBuffering}
  {-Turns fifo buffering on/off for uart at BaseAddr}
var
  LevelMask : Byte;  { Level mask for SetFifoBuffering }
begin
  (* !!.03
  if ClassifyUart(BaseAddr, False) <> U16550A then
    Exit;
  *)

  if Enable then begin
    {Turning FIFO on, build a mask from the requested level}
    if Level < 4 then
      LevelMask := $01
    else if Level < 8 then
      LevelMask := $41
    else if Level < 14 then
      LevelMask := $81
    else
      LevelMask :=$C1;

    {Write to the FIFO register}
    Port[BaseAddr+IIDreg] := FifoWriteMask;
    inline($EB/$00);
    Port[BaseAddr+IIDreg] := LevelMask;

  end else begin
    {Turning FIFO off, enable writes and write the off mask}
    Port[BaseAddr+IIDreg] := FifoWriteMask;
    inline($EB/$00);
    Port[BaseAddr+IIDreg] := FifoOffMask;
  end;
end;

{ Update SaveIID during FifoStatus. }
function FifoStatus(BaseAddr : Word) : Boolean;
  {-APro FifoStatus}
  {-Returns True if FIFO buffering is on for uart at BaseAddr}
var
  SaveIID : Byte;  { Save iid for FifoStatus }
begin
  SaveIID := Port[BaseAddr+IIDreg];
  if (SaveIID and $C0) = $C0 then
    FifoStatus := True
  else
    FifoStatus := False;
end;

{ Save port state using IntOff. }
procedure SavePortState(BaseAddr : Word; var PSR : PortSaveRec);
  {-APro SavePortState}
  {-Save the state of the the uart at BaseAddr}
var
  I : ComNameType;
begin
  with PSR do begin
    (* !!.03
    {Save the master 8259 interrupt enable mask}
    PicMask := Port[Master8259];
    *)

    {Save IER, MCR and LCR}
    IER := Port[BaseAddr+IEreg];
    inline($EB/$00);
    MCR := Port[BaseAddr+MCreg];
    inline($EB/$00);
    LCR := Port[BaseAddr+LCreg];
    inline($EB/$00);

    IntOff;
    {Enable reading of baud-rate divisors}
    Port[BaseAddr+LCreg] := LCR or $80;
    inline($EB/$00);
    BRLR := Port[BaseAddr+BRLreg];
    inline($EB/$00);
    BRHR := Port[BaseAddr+BRHreg];
    inline($EB/$00);

    {Turn off baud-rate divisor reading}
    Port[BaseAddr+LCreg] := LCR;
    IntOn;                                                      {!!.03 moved}

    {Save FIFO status}
    if ClassifyUart(BaseAddr, False) = U16550A then
      FIFO := Port[BaseAddr+IIDreg];

    {Save the associated vector}
    for I := Com1 to Com8 do
      if DefBaseAddr[I] = BaseAddr then begin
        GetIntVec(DefComVector[I], Vector);
        Exit;
      end;
  end;
end;

{ Restore port state using IntOff. }
procedure RestorePortState(BaseAddr : Word; PSR : PortSaveRec);
  {-APro RestorePortState}
  {-Restore the communications chips to their previous state}
var
  I : ComNameType;
begin
  with PSR do begin
    {Restore IER and MCR}
    Port[BaseAddr+IEreg] := IER;
    inline($EB/$00);
    Port[BaseAddr+MCreg] := MCR;
    inline($EB/$00);

    IntOff;
    {Enable setting of baud rate divisors}
    Port[BaseAddr+LCreg] := LCR or $80;
    inline($EB/$00);

    {Restore baud rate}
    Port[BaseAddr+BRLreg] := BRLR;
    inline($EB/$00);
    Port[BaseAddr+BRHreg] := BRHR;
    inline($EB/$00);

    {Restore LCR}
    Port[BaseAddr+LCreg] := LCR;
    inline($EB/$00);
    IntOn;

    {Restore original FIFO status}
    if ClassifyUart(BaseAddr, False) = U16550A then
      if (FIFO and $C0) <> $C0 then
        {FIFO was originally off, turn it back off}
        SetFifoBuffering(BaseAddr, False, 0)
      else
        {FIFO was originally on, turn in back on}
        SetFifoBuffering(BaseAddr, True, 8);

    {Restore the associated vector}
    for I := Com1 to Com8 do
      if DefBaseAddr[I] = BaseAddr then
        SetIntVec(DefComVector[I], Vector);

    (* !!.03
    {Restore the master 8259 interrupt mask}
    Port[Master8259] := PicMask;
    *)
  end;
end;




{!!.03 new}

{$F+}
{ Update ExitProc during UartExitProc. }
procedure UartExitProc;
  {-APro UartExitProc}
  {-Exit procedure to restore the timer}
begin
  ExitProc := UartExitSave;
  
end;
{$F-}

{ Update InitPort and InitPortKeep during ActivateApUart. }
procedure ActivateApUart;
  {-APro ActivateApUart}
  {-Registers this unit as the active "device layer"}
begin
  
  {Assign uart device-level procedures}
  InitPort := uInitPort;
  InitPortKeep := uInitPortKeep;
  DonePort := uDonePort;
  SetLine := uSetLine;
  GetLine := uGetLine;
  SetModem := uSetModem;
  GetModem := uGetModem;
  GetChar := uGetChar;
  PeekChar := uPeekChar;
  PutChar := uPutChar;
  StartTransmitter := uStartTransmitter;
  CharReady := uCharReady;
  TransReady := uTransReady;
  SendBreak := uSendBreak;
  ActivatePort := uActivatePort;
  DeactivatePort := uDeactivatePort;
  SavePort := uSavePort;
  RestorePort := uRestorePort;
  @GotError := @uGotError;

  {!!.11 new}
  UpdateLineStatus := uUpdateLineStatus;
  UpdateModemStatus := uUpdateModemStatus;
  
  HWFlowSet := uHWFlowSet;
  HWFlowGet := uHWFlowGet;

  SWFlowSet := uSWFlowSet;
  SWFlowGet := uSWFlowGet;
  SWFlowCtl := uSWFlowCtl;
  
  BufferStatus := uBufferStatus;
  BufferFlush := uBufferFlush;

  SetUart := uSetUart;
end;

begin
  ActivateApUart;

  {Setup exit procedure to close open com ports}
  UartExitSave := ExitProc;
  ExitProc := @UartExitProc;

  {Set the ISR addresses}
  CommIntAddr[1] := @CommInt1;
  CommIntAddr[2] := @CommInt2;
  CommIntAddr[3] := @CommInt3;
  CommIntAddr[4] := @CommInt4;

  {Mark all ISR entry points as available}
  for ApUartI := 1 to MaxApuartPort do
    ISRInUse[ApUartI] := False;

  {Set ANSI output hook to use this device layer}
  AnsiOutput := uPutChar;
end.
