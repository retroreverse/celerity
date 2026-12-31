{ Screen mode and cursor control. }
{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit CURSOR;

interface

uses Dos;

procedure CursorOff(Mode : char);
procedure CursorOn(Mode : char);
procedure GetScreenMode(var Mode : char);

implementation

{ Hide the cursor. }
procedure CursorOff(Mode : char);
var Regs : Registers;  { Regs for CursorOff }
begin
    FillChar(Regs,SizeOf(Regs),0);
    Regs.AH := 1;
    Regs.CH := $20;
    Regs.CL := $20;
    Intr($10,Regs);
end;

{ Make the cursor visible. }
procedure CursorOn(Mode : char);
var Regs : Registers;  { Regs for CursorOn }
begin
    FillChar(Regs,SizeOf(Regs),0);
    Regs.CH := 6;
    Regs.CL := 7;
    If Mode = 'M' then
    begin
        Regs.CH := Regs.CH + 6;
        Regs.CL := Regs.CL + 6;
    end;
    Regs.AH := 1;
    Intr($10,Regs);
end;

{ Read the active video mode. }
procedure GetScreenMode(var Mode : char);
var Regs : Registers;  { Regs for GetScreenMode }
begin
    FillChar(Regs,SizeOf(Regs),0);
    Regs.AH := $0F;
    Intr($10,Regs);
    If Regs.AL = 7 then
       Mode := 'M'
    else
       Mode := 'C';
end;

end.
