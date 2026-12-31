{ File existence test. }
{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit FILEXIST;

interface

uses Dos;

function Exist(FN : PathStr) : boolean;

implementation

{ Check whether the named file exists. }
function Exist(FN : PathStr) : boolean;
var F    : file;  { File opened using FN }
    Attr : word;  { Attribute for Exist }
begin
    Assign(F,FN);
    GetFAttr(F,Attr);
    Exist := DosError = 0;
end;

begin
end.
