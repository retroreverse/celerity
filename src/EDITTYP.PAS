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
       text:array [1..maxmessagesize] of lstr;  { +0x00 Text entries in MessageBuffer }
       leftto:mstr;  { Leftto in MessageBuffer }
       title:lstr;  { Title in MessageBuffer }
       anon:boolean;  { Anon flag in MessageBuffer }
       numlines:integer  { Number of lines }
     end;

implementation

end.
