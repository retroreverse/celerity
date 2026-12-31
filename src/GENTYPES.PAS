{ Shared BBS types and record layouts. }
{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit GENTYPES;

interface

const
  InitialLineCount: Word = 1;       { DS:169E }
  PageOffset: Integer = -1;         { DS:16A0 }
  PageSlack: Integer = -1;          { DS:16A2 }
  YieldInterval: Byte = 10;         { DS:16A4 }
  YieldPad: Byte = 0;
  ExpiryYear: Byte = 8;             { DS:16A6 }
  ExpiryDay: Byte = 31;             { DS:16A7 }
  ExpiryMonth: Byte = 5;            { DS:16A8 }

implementation

begin
end.
