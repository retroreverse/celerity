{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit MAILRET;
{Mail index routines based on TCS MAILRET and Celerity's MsgIndexRec.}

interface

uses Records, Vars, GENSUBS;

type mailname = string[30];

function getnummail (un:mailname):word;
procedure delmail (un:mailname);

implementation

{ Retrieve nummail using mail.idx. }
function getnummail (un:mailname):word;
var cnt, total:word;  { Count and total for getnummail }
    mfile:file of MsgIndexRec;  { File opened using Setup.Mail_Dir }
    m:MsgIndexRec;  { Data written to mfile }
    e:word;  { Result of ResetFile }
begin
  getnummail:=0;
  total:=0;
  Assign(mfile,Setup.Mail_Dir+'mail.idx');
  e:=ResetFile(File(mfile),SizeOf(m),2);
  if e=2 then begin
    Close(mfile);
    Exit;
    Rewrite(mfile);
    FillChar(m,SizeOf(m),0);
    Write(mfile,m)
  end else if e<>0 then begin
    Close(mfile);
    Exit
  end;
  if FileSize(mfile)>2000 then begin
    Close(mfile);
    getnummail:=9999;
    Exit
  end;
  for cnt:=1 to FileSize(mfile) do begin
    Read(mfile,m);
    if (upstring(m.LeftTo)=upstring(un)) and not m.Deleted and (m.TimesRead=0) then
      Inc(total)
  end;
  Close(mfile);
  getnummail:=total
end;

{ Remove the selected mail entry. }
procedure delmail (un:mailname);
var c:word;  { Record position for mfile }
    mfile:file of MsgIndexRec;  { File opened using Setup.Mail_Dir }
    m:MsgIndexRec;  { Data read from mfile }
begin
  Assign(mfile,Setup.Mail_Dir+'mail.idx');
  Reset(mfile);
  if IOResult<>0 then begin
    Rewrite(mfile);
    Close(mfile);
    Exit
  end;
  for c:=0 to FileSize(mfile)-1 do begin
    Seek(mfile,c);
    Read(mfile,m);
    if (upstring(m.LeftTo)=upstring(un)) and not m.Deleted then begin
      m.Deleted:=True;
      Seek(mfile,c);
      Write(mfile,m)
    end
  end;
  Close(mfile)
end;

begin
end.
