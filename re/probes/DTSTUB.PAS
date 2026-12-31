{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
{ Stand-ins for the out-of-unit far calls made by WAITCALL.DoTimedEvent:
  SUBS1.ovl70_fn_0530 (close a text file) and MODEMCMD.SetOffHook. }
unit DTSTUB;

interface

procedure TextClose(var F: Text);
procedure SetOffHook(B: Boolean);

implementation

{ Leave the caller state unchanged in this empty hook. }
procedure TextClose(var F: Text);
begin
end;

{ Leave the caller state unchanged in this empty hook. }
procedure SetOffHook(B: Boolean);
begin
end;

end.
