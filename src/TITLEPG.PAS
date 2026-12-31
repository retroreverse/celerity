{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit TITLEPG;
{The local title page follows Forum TITLEPG's CRT layout interface.}

interface

uses Crt, WinTTT5, FastTTT5, Records, Vars, GENSUBS;

const
{$I TITLESC.INC}

var
  TitleMode : Byte;  { Title mode in TITLEPG }

procedure TitlePage(Mode : Byte);

implementation

{ Update TitleMode and Foreground during TitlePage. }
procedure TitlePage(Mode : Byte);
var
  X, Y, J, Cnt : Integer;  { X, y, j and count for TitlePage }
  Foreground, Background : Byte;  { Foreground and background for TitlePage }

  { Unpack screen. }
  procedure UnpackScreen(var Source, Dest; Count : Word); assembler;
  asm
    push ds
    {The original assembler emitted word displacements for nested parameters.}
    db $C5,$B6,$0E,$00  {LDS SI,Source}
    db $C4,$BE,$0A,$00  {LES DI,Dest}
    db $8B,$8E,$08,$00  {MOV CX,Count}
    db $8B,$D7          {MOV DX,DI}
    db $33,$C0          {XOR AX,AX}
    cld
  @next:
    lodsb
    cmp al,27
    jne @fg
    xor ah,$80
    jmp @advance
  @fg:
    cmp al,16
    jae @control
    and ah,$70
    db $0A,$E0          {OR AH,AL}
    jmp @advance
  @control:
    cmp al,24
    je @newline
    jae @space
    sub al,16
    db 2,192          {ADD AL,AL}
    db 2,192          {ADD AL,AL}
    db 2,192          {ADD AL,AL}
    db 2,192          {ADD AL,AL}
    and ah,$8F
    db $0A,$E0          {OR AH,AL}
    jmp @advance
  @newline:
    add dx,160
    db $8B,$FA          {MOV DI,DX}
    jmp @advance
  @space:
    cmp al,25
    jne @repeat
    lodsb
    push cx
    db $32,$ED          {XOR CH,CH}
    db $8A,$C8          {MOV CL,AL}
    mov al,32
    jmp @fill
    nop
  @repeat:
    cmp al,26
    jne @put
    lodsb
    dec cx
    push cx
    db $32,$ED          {XOR CH,CH}
    db $8A,$C8          {MOV CL,AL}
    lodsb
  @fill:
    jcxz @restore
  @fillword:
    stosw
    loop @fillword
  @restore:
    pop cx
    dec cx
  @put:
    stosw
  @advance:
    jcxz @done
    loop @next
  @done:
    pop ds
  end;

begin
  TitleMode:=Mode;
  case Mode of
    0: ClrScr;
    1: UnpackScreen(TitleScreen1,ScreenAddr,SizeOf(TitleScreen1));
    2: UnpackScreen(TitleScreen2,ScreenAddr,SizeOf(TitleScreen2));
    3: UnpackScreen(TitleScreen3,ScreenAddr,SizeOf(TitleScreen3));
    4: begin
      UnpackScreen(TitleScreen4,ScreenAddr,SizeOf(TitleScreen4));
      TextColor(White);
      TextBackground(Blue);
      WinTTT5.GotoXY(29+(24-Length(CurrentUser.Handle)) shr 1,5);
      Write(Usr,CurrentUser.Handle)
    end;
    5: begin
      TextColor(White);
      TextBackground(Blue);
      WinTTT5.GotoXY(32,9);
      for Cnt:=1 to 5 do WinTTT5.GotoXY(32,11);
      for Cnt:=1 to 5 do WinTTT5.GotoXY(48,13);
      Write(Usr,TimeLeft,' ');
      WinTTT5.GotoXY(48,15);
      Write(Usr,CurrentUser.udpoints,' ');
      WinTTT5.GotoXY(48,17);
      Write(Usr,CurrentUser.Level,' ');
      WinTTT5.GotoXY(48,19);
      Write(Usr,CurrentUser.Udlevel,' ');
    end;
  end;
  if Mode>0 then begin
    Foreground:=Setup.SysopToolColor and $F;
    Background:=(Setup.SysopToolColor shr 4) and 7;
    FastTTT5.Attrib(1,1,80,TitleHeight,Foreground,Background);
  end;
end;

begin
  TitleMode:=0;
end.
