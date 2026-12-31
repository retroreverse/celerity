{$A-,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
{$S-,R-,V-,I-,B-,F+}

{$IFNDEF Ver40}
  {$R-,O-,A-}
{$ENDIF}

{*********************************************************}
{*                     DPMI.PAS 1.00                     *}
{*        Copyright (c) TurboPower Software 1992.        *}
{*                 All rights reserved.                  *}
{*********************************************************}

unit Dpmi;       {primitive routines for DPMI management}

interface

{-The following consts are used throughout Object Professional.  Your code
  is free to reference them, but they must *not* be changed.}
const
  DpmiInUse : Boolean = False;        {True if running in protected mode}
  ColorSele : Word = $B800;           {selector/segment for color video}
  MonoSele  : Word = $B000;           {selector/segment for mono video}
  BiosDataSele : Word = $0040;        {selector/segment for bios data area}
  BiosSele : Word = $F000;            {selector/segment for bios memory}


{$IFDEF Dpmi}
type
  {.Z+}
  DoubleWord = record
                 LoWord  : Word;  { +0x00 Lo word in DoubleWord }
                 HiWord  : Word;  { Hi word in DoubleWord }
               end;

  DPMIRegisters =
    record
      DI : LongInt;  { +0x00 Di in DPMI }
      SI : LongInt;  { Si in DPMI }
      BP : LongInt;  { Bp in DPMI }
      Reserved : LongInt;  { Reserved space in DPMI }
      BX : LongInt;  { Bx in DPMI }
      DX : LongInt;  { Dx in DPMI }
      CX : LongInt;  { Cx in DPMI }
      AX : LongInt;  { Ax in DPMI }
      Flags : Word;  { Flags in DPMI }
      ES : Word;  { Es in DPMI }
      DS : Word;  { Ds in DPMI }
      FS : Word;  { Fs in DPMI }
      GS : Word;  { Gs in DPMI }
      IP : Word;  { Ip in DPMI }
      CS : Word;  { Cs in DPMI }
      SP : Word;  { Sp in DPMI }
      SS : Word;  { Ss in DPMI }
    end;

  MemInfoRec =
    record
      LargestFreeBlock   : LongInt;  { +0x00 Largest free block in DPMI }
      MaxUnlockedPages   : LongInt;  { Maximum unlocked pages in DPMI }
      MaxLockedPages     : LongInt;  { Maximum locked pages in DPMI }
      LinearAddrPages    : LongInt;  { Linear address pages in DPMI }
      TotalUnlockedPages : LongInt;  { Total unlocked pages in DPMI }
      TotalFreePages     : LongInt;  { Total free pages in DPMI }
      TotalPhysicalPages : LongInt;  { Total physical pages in DPMI }
      FreeLinearPages    : LongInt;  { Free linear pages in DPMI }
      PageSize           : LongInt;  { Page size in DPMI }
      Reserved           : Array[1..12] of Byte;  { Reserved space in DPMI }
    end;

  DPMIInfoRec =
    record {Information returned by GetDPMIInfo routine}
      MinorVersion     : Byte;  { +0x00 Minor version in DPMI }
      MajorVersion     : Byte;  { Major version in DPMI }
      Flags            : Word;  { Flags in DPMI }
      SlavePICInt      : Byte;  { Slave pic int in DPMI }
      MasterPICInt     : Byte;  { Master pic int in DPMI }
      Processor        : Byte;  { Processor in DPMI }
    end;

type
  DescriptorTableEntry =
    record
      LimitL : Word;  { +0x00 Limit l in DPMI }
      BaseL  : Word;  { Base l in DPMI }
      Words : Array[0..1] of Word;  { Words entries in DPMI }
    end;
  {.Z-}

function Linear(P : Pointer) : LongInt;
  {-Converts a pointer to a linear address to allow differences in addresses
    to be calculated. The pointer must be in the range $0:$0 to $FFFF:$000F.}

function UnLinear(L : LongInt) : Pointer;
  {-Converts a linear address to a pointer to allow selector base addresses to
    be converted to pointers. The longInt must be in the range $0 to $000FFFFF.}

function ValidPointer(P : Pointer) : Boolean; {!!.12 new}
  {-verify a pmode pointer is valid, by verifying the access rights and limit
    on the selector and verifying the selector is write-able.  This only checks
    the specific pointer address; if you will be accessing a range from the
    pointer you should validate the maximum possible offset for the pointer
    as well.}

function AllocLDTDescriptors(NumOfDesc : Word; var BaseSelector : Word) : Word;
  {-Allocates one or more descriptors in the task's Local Descriptor Table
    (LDT). The descriptor is not initialized; this must be done with calls to
    SetSegmentBaseAddr and SetSegmentLimit. The allocated descriptor will be
    set to "data" with a priviledge level equal to the application's code
    segment priviledge level. If requesting more than one descriptor, the
    BaseSelector will be set to the first of a contiguous array of
    descriptors. The Selector values for subsequent descriptors in the array
    must be calculated by adding the value returned by GetSelectorIncrement.}

function GetSelectorIncrement : Word;
  {-gets the selector increment value}

function SetSegmentBaseAddr(Selector : Word; BaseAddress : LongInt) : Word;
  {-Sets the base (starting) address for Selector}

function SetSegmentLimit(Selector : Word; Limit : LongInt) : Word;
  {-Sets the limit (length) for Selector}

function GetSegmentBaseAddr(Selector : Word; var BaseAddress: LongInt) : Word;
  {-Gets the base (starting) address for Selector}

function GetSegmentLimit(Selector : Word; var Limit : LongInt) : Word;
  {-Gets the limit (length) for Selector}

function FreeLDTDescriptor(Selector : Word) : Word;
  {-Deallocates Selector}

function GetSelectorForRealMem(RealPtr : Pointer; Limit : LongInt; var Selector : Word) : Word;
  {-Allocates Selector of Size bytes in Real memory, starting at RealPtr}

function GetDescriptor(Selector : Word;
                       var Descriptor : DescriptorTableEntry) : Word;
  {-Gets the Descriptor Table information on Selector, returns 0 if successful}

function CallFarRealModeProc(StackWords : Word; StackData : Pointer;
                             var Regs : DPMIRegisters) : Word;
  {-Simulates a FAR CALL to a real mode procedure.}

function SimulateRealModeInt(IntNo : Byte;
                             var Regs : DPMIRegisters) : Word;
  {-Simulates an interrupt in real mode. Control is transferred to the
    address specified by the real mode interrupt vector.}

procedure GetRealModeIntVector(IntNo : Byte; var Vector : Pointer);
  {-Returns the contents of the current virtual machine's real mode interrupt
    vector number for IntNo. Note, the returned address is a real mode
    segment:offset.}

procedure SetRealModeIntVector(IntNo : Byte; Vector : Pointer);
  {-Set the current virtual machine's real mode interrupt vector for
    vector IntNo. Vector must be a real mode segment:offset.}

function AllocRealModeCallbackAddr(CallbackProc : Pointer;
                                   var Regs : DPMIRegisters;
                                   var Callback : Pointer) : Word;
  {-Allocates a unique real mode segment:offset that will transfer control
    from real mode to a protected mode procedure.}

function FreeRealModeCallbackAddr(Callback : Pointer) : Word;
  {-Frees a real mode callback previously allocated with
    AllocateRealModeCallbackAddr.}

procedure GetProtectedModeInt(IntNo : Byte; var Handler : Pointer);
  {-Returns the address of the current protected mode interrupt handler for
    IntNo.}

function SetProtectedModeInt(IntNo : Byte; Handler : Pointer) : Word;
  {-Sets the address of the protected mode handler for IntNo.}

procedure GetDPMIMemInfo(var MemInfo : MemInfoRec);
  {-Returns information about the amount of available physical memory, linear
    address space, and disk space for page swapping. See the MemInfoRec
    declared above for information on the returned values. Only the first
    field of the MemInfoRec is guantanteed to be valid. All invalid fields
    will be set to -1.}

{$ENDIF}

implementation

{$IFDEF Dpmi}
type
  OS =
    record
      O, S : Word;  { +0x00 O and s in DPMI }
    end;

var
  DpmiPrimExitPtr : Pointer;  { Pointer to dpmi prim exit pointer storage }

  { Evaluate Linear for DPMI. }
  function Linear(P : Pointer) : LongInt;
    {-Converts a pointer to a linear address to allow differences in addresses
      to be calculated. The pointer must be in the range $0:$0 to $FFFF:$000F.}
  begin
    with OS(P) do
      Linear := (LongInt(S) shl 4)+LongInt(O);
  end;

  { Evaluate UnLinear for DPMI. }
  function UnLinear(L : LongInt) : Pointer;
    {-Converts a linear address to a pointer allow selector base addresses to
      be converted to pointers. The longInt must be in the range $0 to $000FFFFF.}
  begin
    UnLinear := Ptr(Word(L shr 4), Word(L and $000F));  {!!.21}
  end;

  { Implement ValidPointer in assembly using ax, dx and al. }
  function ValidPointer(P : Pointer) : Boolean; Assembler;  {!!.12 new}
    {-verify a pmode pointer is valid}
  asm
    push   dx               {preserve dx}
    push   bx               {preserve bx}
    xor    ax,ax            {assume failure}
    mov    dx,[bp+8]        {get selector portion of pointer}
    lar    bx,dx            {get Access Rights byte}
    jnz    @@Out            {bad selector, get out}
    lsl    bx,dx            {get Selector Limit}
    jnz    @@Out            {bad selector, get out}
    cmp    bx,[bp+6]        {compare selector limit to offset of pointer}
    jb     @@Out            {limit is less, get out}
    verw   dx               {is selector writable?}
    jnz    @@Out            {nope, get out}
    mov    al,1             {return True}
@@Out:
    pop    bx               {restore bx}
    pop    dx               {restore dx}
  end;

  { Call far real mode proc via interrupt 31h. }
  function CallFarRealModeProc(StackWords : Word; StackData : Pointer;
                               var Regs : DPMIRegisters) : Word; Assembler;
  asm
    push    ds
    mov     cx,StackWords
    jcxz    @@NoParams
    lds     si,StackData
    mov     ax,cx
    dec     ax
    shl     ax,1
    add     si,ax
    std
  @@ParamLoop:
    lodsw
    push    ax
    loop    @@ParamLoop
  @@NoParams:
    cld
    xor     bx,bx
    mov     cx,StackWords
    les     di,Regs
    mov     ax,0301h
    int     31h
    jc      @@ExitPoint
    xor     ax,ax
  @@ExitPoint:
    mov     bx,StackWords
    shl     bx,1
    add     sp,bx
    pop     ds
  end;

  { Invoke interrupt 31h. }
  function SimulateRealModeInt(IntNo : Byte;
                               var Regs : DPMIRegisters) : Word; Assembler;
  asm
    xor     bx,bx
    mov     bl,IntNo
    xor     cx,cx       {StackWords = 0}
    les     di,Regs
    mov     ax,0300h
    int     31h
    jc      @@ExitPoint
    xor     ax,ax
  @@ExitPoint:
  end;

  { Retrieve real mode int vector via interrupt 31h. }
  procedure GetRealModeIntVector(IntNo : Byte; var Vector : Pointer); Assembler;
  asm
    mov     ax,0200h
    mov     bl,IntNo
    int     31h
    les     di,Vector
    mov     word ptr es:[di],dx
    mov     word ptr es:[di+2],cx
  end;

  { Set real mode int vector via interrupt $31. }
  procedure SetRealModeIntVector(IntNo : Byte; Vector : Pointer); assembler;
  asm
    mov     ax,$0201
    mov     bl,IntNo
    mov     dx,word ptr Vector
    mov     cx,word ptr Vector+2
    int     $31
  end;

  { Retrieve cpu flags. }
  function GetCPUFlags : Byte; Assembler;
  asm
    lahf
    mov     al,ah
  end;

  {Doesn't work under Windows 3.1. Don't use in Windows!}
  { Invoke interrupt 31h. }
  function AllocDosMem(SizeInParas : Word;
                       var RealModeSeg : Word;
                       var ProtModeSel : Word) : Word; Assembler;
  asm
    mov     bx,SizeInParas
    mov     ax,0100h
    int     31h
    jc      @@ExitPoint
    les     di,RealModeSeg
    mov     es:[di],ax
    les     di,ProtModeSel
    mov     es:[di],dx
    xor     ax,ax
  @@ExitPoint:
  end;

  {Doesn't work under Windows 3.1. Don't use in Windows!}
  { Free DOS mem via interrupt 31h. }
  function FreeDosMem(ProtModeSel : Word) : Word; Assembler;
  asm
    mov     ax,0101h
    mov     dx,ProtModeSel
    int     31h
    jc      @@ExitPoint
    xor     ax,ax
  @@ExitPoint:
  end;

  { Invoke interrupt 31h. }
  function AllocLDTDescriptors(NumOfDesc : Word; var BaseSelector : Word) : Word; Assembler;
  asm
    mov     cx,NumOfDesc
    xor     ax,ax
    int     31h
    jc      @@ExitPoint
    les     di,BaseSelector
    mov     es:[di],ax
    xor     ax,ax
  @@ExitPoint:
  end;

  { Set segment base address via interrupt 31h. }
  function SetSegmentBaseAddr(Selector : Word; BaseAddress : LongInt) : Word; Assembler;
  asm
    mov     bx,Selector
    mov     dx,word ptr BaseAddress
    mov     cx,word ptr BaseAddress+2
    mov     ax,0007h
    int     31h
    jc      @@ExitPoint
    xor     ax,ax
  @@ExitPoint:
  end;

  { Read the segment access rights. }
  function GetSegmentAccessRights(Selector : Word; var Rights : Word) : Word;
  var
    Status : Word;  { Status from GetDescriptor }
    Descriptor : DescriptorTableEntry;  { Descriptor for GetSegmentAccessRights }
  begin
    Status := GetDescriptor(Selector, Descriptor);
    if Status = 0 then
      with Descriptor do
        Rights := (Words[0] shr 8) or ((Words[1] and $00F0) shl 8);
    GetSegmentAccessRights := Status;
  end;

  { Set rights prim via interrupt 31h. }
  function SetRightsPrim(Selector : Word; Rights : Word) : Word; Assembler;
    {-Primitive rights change}
  asm
    mov     bx,Selector
    mov     cx,Rights
    mov     ax,0009h
    int     31h
    jc      @@ExitPoint
    xor     ax,ax
  @@ExitPoint:
  end;

  { Set segment access rights and update Status. }
  function SetSegmentAccessRights(Selector : Word;
                                  ReadWrite : WordBool; Code : WordBool) : Word;
  var
    Rights : Word;  { Rights for SetSegmentAccessRights }
    Status : Word;  { Status from GetSegmentAccessRights }
  begin
    Status := GetSegmentAccessRights(Selector, Rights);
    if Status <> 0 then begin
      SetSegmentAccessRights := Status;
      Exit;
    end;

    {Modify the Rights mask according to parameters}
    if Code then begin
      ReadWrite := True; {For code, means segment can be read as well as executed}
      Rights := Rights and not $0004; {Code is always expand-up}
      Rights := Rights or $0008;      {Set Code bit}
    end else
      Rights := Rights and not $0008; {Clear Code bit}
    if ReadWrite then
      Rights := Rights or $0002       {Set ReadWrite bit}
    else
      Rights := Rights and not $0002; {Clear ReadWrite bit}

    {Change the rights}
    SetSegmentAccessRights := SetRightsPrim(Selector, Rights);
  end;

  { Return the upper bound of the segment. }
  function GetSegmentLimit(Selector : Word; var Limit : LongInt) : Word;
  var
    Status : Word;  { Status from GetDescriptor }
    Descriptor : DescriptorTableEntry;  { Descriptor for GetSegmentLimit }
  begin
    Status := GetDescriptor(Selector, Descriptor);
    if Status = 0 then
      with Descriptor do begin
        Limit := LongInt(LimitL) or (LongInt(Words[1] and $0F) shl 16);
        {Account for granularity}
        if Words[1] and $80 <> 0 then
          Limit := Limit*4096;
      end;
    GetSegmentLimit := Status;
  end;

  { Retrieve segment base address via interrupt 31h. }
  function GetSegmentBaseAddr(Selector : Word; var BaseAddress : LongInt) : Word; Assembler;
  asm
    mov     bx,Selector
    mov     ax,0006h
    int     31h
    jc      @@ExitPoint
    xor     ax,ax
    les     di,BaseAddress
    mov     es:[di],dx
    mov     es:[di+2],cx
  @@ExitPoint:
  end;

  { Set limit prim via interrupt 31h. }
  function SetLimitPrim(Selector : Word; Limit : LongInt) : Word; Assembler;
    {-Primitive limit change}
  asm
    mov     bx,Selector
    mov     dx,word ptr Limit
    mov     cx,word ptr Limit+2
    mov     ax,0008h
    int     31h
    jc      @@ExitPoint
    xor     ax,ax
  @@ExitPoint:
  end;

  { Set segment limit and update Status. }
  function SetSegmentLimit(Selector : Word; Limit : LongInt) : Word;
  var
    Rights : Word;  { Rights for SetSegmentLimit }
    Status : Word;  { Status from GetSegmentAccessRights }
  begin
    {Handle limit granularity}
    Status := GetSegmentAccessRights(Selector, Rights);
    if Status <> 0 then begin
      SetSegmentLimit := Status;
      Exit;
    end;
    if Limit > $FFFFF then begin
      {Segment larger than 1MB}
      if Limit and $FFF <> $FFF then begin
        {Not page aligned}
        SetSegmentLimit := $8021;
        Exit;
      end;
      Rights := Rights or $8000;       {Page-granular}
    end else
      Rights := Rights and not $8000;  {Byte-granular}

    {Assure no overflow when granularity changed}
    Status := SetLimitPrim(Selector, 0);
    if Status = 0 then
      Status := SetRightsPrim(Selector, Rights);
    if Status = 0 then
      SetSegmentLimit := SetLimitPrim(Selector, Limit);
    SetSegmentLimit := Status;
  end;

  { Free ldt descriptor via interrupt 31h. }
  function FreeLDTDescriptor(Selector : Word) : Word; Assembler;
  asm
    mov     bx,Selector
    mov     ax,0001h
    int     31h
    jc      @@ExitPoint
    xor     ax,ax
  @@ExitPoint:
  end;

  { Retrieve selector increment via interrupt 31h. }
  function GetSelectorIncrement : Word; Assembler;
  asm
    mov     ax,0003h
    int     31h
  end;

  { Return ErrorCode after calling FreeSele. }
  function GetSelectorForRealMem(RealPtr : Pointer; Limit : LongInt; var Selector : Word) : Word;

    { Free sele using FreeLDTDescriptor. }
    procedure FreeSele;
    begin
      FreeLDTDescriptor(Selector);
    end;

  var
    ErrorCode : Word;  { Error code for FreeSele }

  begin
    ErrorCode := AllocLDTDescriptors(1, Selector);
    if ErrorCode = 0 then begin
      ErrorCode := SetSegmentBaseAddr(Selector, Linear(RealPtr));
      if ErrorCode = 0 then begin
        ErrorCode := SetSegmentLimit(Selector, Limit);
        if ErrorCode <> 0 then
          FreeSele;
      end
      else
        FreeSele;
    end;
    GetSelectorForRealMem := ErrorCode;
  end;

  { Invoke interrupt 31h. }
  function AllocRealModeCallbackAddr(CallbackProc : Pointer;
                                     var Regs : DPMIRegisters;
                                     var Callback : Pointer) : Word; Assembler;
  asm
    push    ds
    lds     si,CallbackProc
    les     di,Regs
    mov     ax,0303h
    int     31h
    jnc     @@Exitpoint
    xor     cx,cx
    xor     dx,dx
    jmp     @@ExitPoint2
  @@ExitPoint:
    xor     ax,ax
  @@ExitPoint2:
    les     di,Callback
    mov     word ptr es:[di],dx
    mov     word ptr es:[di+2],cx
    pop     ds
  end;

  { Free real mode callback address via interrupt 31h. }
  function FreeRealModeCallbackAddr(Callback : Pointer) : Word; Assembler;
  asm
    mov     cx,word ptr Callback+2
    mov     dx,word ptr Callback
    mov     ax,0304h
    int     31h
    jc      @@ExitPoint
    xor     ax,ax
  @@ExitPoint:
  end;

  { Retrieve protected mode int via interrupt 31h. }
  procedure GetProtectedModeInt(IntNo : Byte; var Handler : Pointer); Assembler;
  asm
    mov     ax,0204h
    mov     bl,IntNo
    int     31h
    les     di,Handler
    mov     word ptr es:[di],dx
    mov     word ptr es:[di+2],cx
  end;

  { Set protected mode int via interrupt 31h. }
  function SetProtectedModeInt(IntNo : Byte; Handler : Pointer) : Word; Assembler;
  asm
    mov     bl,IntNo
    mov     dx,word ptr Handler
    mov     cx,word ptr Handler+2
    mov     ax,0205h
    int     31h
    jc      @@ExitPoint
    xor     ax,ax
  @@ExitPoint:
  end;

  { Retrieve exception handler via interrupt 31h. }
  function GetExceptionHandler(ExceptionNum : Byte;
                               var Handler : Pointer) : Word; Assembler;
  asm
    mov     bl,ExceptionNum
    mov     ax,0202h
    int     31h
    jc      @@ExitPoint
    xor     ax,ax
    les     di,Handler
    mov     word ptr es:[di],dx
    mov     word ptr es:[di+2],cx
  @@ExitPoint:
  end;

  { Set exception handler via interrupt 31h. }
  function SetExceptionHandler(ExceptionNum : Byte;
                               Handler : Pointer) : Word; Assembler;
  asm
    mov     bl,ExceptionNum
    mov     ax,0203h
    mov     dx,word ptr Handler
    mov     cx,word ptr Handler+2
    int     31h
    jc      @@ExitPoint
    xor     ax,ax
  @@ExitPoint:
  end;


  { Retrieve dpmi mem info via interrupt 31h. }
  procedure GetDPMIMemInfo(var MemInfo : MemInfoRec); Assembler;
  const
    SizeOfMemInfoRec = SizeOf(MemInfoRec);
  asm
    les     di,MemInfo
    mov     si,di
    mov     cx,SizeOfMemInfoRec
    mov     al,0FFh
    cld
    rep     stosb          {set record to -1 in case DPMI doesn't}
    mov     di,si
    mov     ax,0500h       {get free memory info}
    int     31h            {this function doesn't fail}
    mov     ax,0604h       {get page size}
    int     31h
    jc      @@ExitPoint    {not supported by 16-bit hosts}
    lea     di,MemInfoRec(es:[si]).PageSize
    cld
    mov     ax,cx
    stosw
    mov     ax,bx
    stosw
  @@ExitPoint:
  end;

  { Retrieve dpmi info via interrupt 31h. }
  procedure GetDPMIInfo(var DPMIInfo : DPMIInfoRec); Assembler;
  asm
    mov     ax,0400h
    int     31h            {this function doesn't fail}
    les     di,DPMIInfo
    cld
    stosw                  {store minor and major version numbers}
    mov     ax,bx
    stosw                  {store Flags}
    mov     ax,dx
    stosw                  {store PIC base interrupt numbers}
    mov     al,cl
    stosb                  {store processor type}
  end;

  { Retrieve page size via interrupt 31h. }
  function GetPageSize(var PageSize : LongInt) : Word; Assembler;
  asm
    mov     ax,0604h
    int     31h
    jc      @@ExitPoint
    les     di,PageSize
    mov     es:[di],cx
    mov     es:[di+2],bx
    xor     ax,ax
  @@ExitPoint:
  end;

  { Retrieve descriptor via interrupt 31h. }
  function GetDescriptor(Selector : Word;
                         var Descriptor : DescriptorTableEntry) : Word; Assembler;
  asm
    mov     ax,000Bh
    mov     bx,Selector
    les     di,Descriptor
    int     31h
    jc      @@ExitPoint
    xor     ax,ax
  @@ExitPoint:
  end;

  { Update ExitProc during DpmiPrimExitProc. }
  procedure DpmiPrimExitProc;
    {-Our exit handler for this unit}
  begin
    ExitProc := DpmiPrimExitPtr;

    {free our BiosSele selector}
    FreeLDTDescriptor(BiosSele);
  end;

var
  W : Word;

begin
  ColorSele    := SegB800;
  MonoSele     := SegB000;
  BiosDataSele := Seg0040;
  DpmiInUse    := True;

  {since the RTL doesn't provide an important predefined selector, we get one}
  W := GetSelectorForRealMem(Ptr($F000, 0), $FFFF, BiosSele);
  if W <> 0 then
    {failed; generate Runtime Error 203 (out of heap)}
    RunError(203)
  else begin
    {and set up an exit handler to release it}
    DpmiPrimExitPtr := ExitProc;
    ExitProc := @DpmiPrimExitProc;
  end;
{$ENDIF}
end.

