{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit FILEFND;

interface

uses Dos;

var
  Ovl04Flag  : boolean;
  Ovl04Char  : char;
  Ovl04Byte1 : byte;
  Ovl04Byte2 : byte;
  Ovl04Byte3 : byte;
  FileFndReserved : word;

function FileFound(FN : string) : boolean;

implementation

function FileFound(FN : string) : boolean;
var SR : SearchRec;
begin
    FindFirst(FN,AnyFile,SR);
    FileFound := DosError = 0;
end;

begin
    Ovl04Char  := 'C';
    Ovl04Byte1 := 1;
    Ovl04Byte2 := 15;
    Ovl04Byte3 := 0;
    Ovl04Flag  := false;
end.
