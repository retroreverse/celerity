{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit EPOCHINI;

interface

uses ApMisc;

var
  Ovl17Epoch : Word;
  Ovl17Count : LongInt;
  EpochReserved : Word;

implementation

begin
  Ovl17Count := 0;
  Ovl17Epoch := DMYtoDate(1,1,1970);
end.
