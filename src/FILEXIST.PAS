{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit FILEXIST;

interface

uses Dos;

function Exist(FN : PathStr) : boolean;

implementation

function Exist(FN : PathStr) : boolean;
var F    : file;
    Attr : word;
begin
    Assign(F,FN);
    GetFAttr(F,Attr);
    Exist := DosError = 0;
end;

begin
end.
