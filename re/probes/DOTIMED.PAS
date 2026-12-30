{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
{ Probe for Celerity WAITCALL.DoTimedEvent (overlay 5, 21FFh..2305h).
  The routine is nested in WaitForACall in the original; it touches no
  parent variable, so the parent here is a stand-in.  The real globals
  (Usr, Setup) are replaced by same-shaped stand-ins, and the far-called
  SUBS1 / MODEMCMD routines by DTSTUB.PAS.
  scripts/verify_timed_event.py compiles this and checks it against
  CELERITY.OVR, masking operands that depend on where the stand-ins land. }
program DoTimed;

uses Crt, DTSTUB;

type
  SetupType = record
    Pad: array[0..9] of Byte;
    Node_Dir: String[127];
    Pad2: array[0..9] of Byte;
    EventBatch: String[8];
  end;

var
  Usr: Text;
  Setup: SetupType;

procedure WaitForACall;

  procedure DoTimedEvent;
  var
    tf: Text;
  begin
    ClrScr;
    Writeln(Usr, 'Executing timed event: ', Setup.EventBatch);
    Writeln(Usr);
    Assign(tf, Setup.Node_Dir + 'Door.bat');
    Rewrite(tf);
    Writeln(tf, Setup.EventBatch);
    Writeln(tf, 'cd ' + Copy(Setup.Node_Dir, 1, Length(Setup.Node_Dir) - 1));
    Writeln(tf, 'main.bat');
    TextClose(tf);
    SetOffHook(False);
    Halt(3);
  end;

begin
  DoTimedEvent;
end;

begin
  WaitForACall;
end.
