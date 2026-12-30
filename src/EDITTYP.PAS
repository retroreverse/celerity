{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit EditTyp;
{Internal Celerity message buffer, inherited from TCS GENTYPES.}

interface

const
  MaxMessageSize = 100;

type
  LongString = String[80];
  EditorPath = String[79];
  MStr = String[30];
  LStr = LongString;
     MessageBuffer = packed record
       text:array [1..maxmessagesize] of lstr;
       leftto:mstr;
       title:lstr;
       anon:boolean;
       numlines:integer
     end;

implementation

end.
