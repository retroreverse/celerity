{ Resident BIOS initialization stub. }
{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit BIOSINIT;

interface

uses VARS;

procedure Res07Stub;

implementation

{ Handle Res07Stub for BIOSINIT. }
procedure Res07Stub;
var I : integer;
begin
    I := 0;
end;

begin
    BiosTicks := Ptr(0,$046C);
    ScreenOut := true;
    Stealth := false;
    LineNoise := false;
    ShowKludges := false;
    IgnoreNotes := false;
    DebugText := false;
    ConfItemLen := false;
    PersonalOnly := false;
    UploadArea := 0;
end.
