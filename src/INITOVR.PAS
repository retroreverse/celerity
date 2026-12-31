{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit InitOvr;
{Overlay manager start-up: must be first in the program's uses clause
 (as in Forum/TCS: "uses Initovr, Crt, Dos, Printer, Overlay, ...").
 Variable names are placeholders.}

interface

uses Overlay;

var
  OvrFlag1     : boolean;  { Ovr flag1 flag }
  OvrFlag2     : boolean;  { Ovr flag2 flag }
  OvrStartSize : LongInt;  { Ovr start size in INITOVR }
  OvrFinalSize : LongInt;  { Ovr final size in INITOVR }
  OvrReserved  : Word;  { Ovr reserved in INITOVR }

implementation

begin
    OvrFlag1 := false;
    OvrFlag2 := false;
    OvrInit('CELERITY.OVR');
    OvrStartSize := OvrGetBuf;
    If OvrResult <> ovrOk then
    begin
        Case OvrResult of
            ovrError    : Writeln('Program has no overlays.');
            ovrNotFound : Writeln('Overlay file not found.');
        end;
        Halt(1);
    end;
    If MemAvail > 56000 then
       OvrSetBuf(OvrGetBuf + (MemAvail - 50000));
    OvrFinalSize := OvrGetBuf;
end.
