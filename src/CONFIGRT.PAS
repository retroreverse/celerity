{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit CONFIGRT;

interface

uses Records, VARS;

procedure LoadSetup;

implementation

procedure LoadSetup;
var F : file of SetupType;
begin
    Assign(F,'setup.dat');
    Rewrite(F);
    Write(F,Setup);
    Close(F);
end;

begin
end.
