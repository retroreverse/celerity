{ Runtime configuration loading. }
{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit CONFIGRT;

interface

uses Records, VARS;

procedure LoadSetup;

implementation

{ Load setup using setup.dat. }
procedure LoadSetup;
var F : file of SetupType;  { File of SetupType records }
begin
    Assign(F,'setup.dat');
    Rewrite(F);
    Write(F,Setup);
    Close(F);
end;

begin
end.
