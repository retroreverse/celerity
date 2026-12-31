{ Overlay zero flag storage. }
{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit FLAGINIT;

interface

var
  Ovl00Flag1 : boolean;  { Ovl00 flag1 flag }
  Ovl00Flag2 : boolean;  { Ovl00 flag2 flag }
  FlagReserved : array[1..60] of byte;  { Flag reserved table }

implementation

begin
  Ovl00Flag1 := true;
  Ovl00Flag2 := false;
end.
