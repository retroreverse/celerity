{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit FLAGINIT;

interface

var
  Ovl00Flag1 : boolean;
  Ovl00Flag2 : boolean;
  FlagReserved : array[1..60] of byte;

implementation

begin
  Ovl00Flag1 := true;
  Ovl00Flag2 := false;
end.
