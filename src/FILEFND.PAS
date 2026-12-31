{ File lookup. }
{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit FILEFND;

interface

uses Dos;

var
  Ovl04Flag  : boolean;  { Ovl04 flag flag }
  Ovl04Char  : char;  { Ovl04 character in FILEFND }
  Ovl04Byte1 : byte;  { Ovl04 byte1 in FILEFND }
  Ovl04Byte2 : byte;  { Ovl04 byte2 in FILEFND }
  Ovl04Byte3 : byte;  { Ovl04 byte3 in FILEFND }
  FileFndReserved : word;  { File fnd reserved in FILEFND }

function FileFound(FN : string) : boolean;

implementation

{ Check for a matching file. }
function FileFound(FN : string) : boolean;
var SR : SearchRec;  { Working SearchRec record }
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
