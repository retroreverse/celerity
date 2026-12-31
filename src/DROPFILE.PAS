{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit DROPFILE;
{Drop-file writers. The DOORS.PAS units from Vision/2 and Pipeline
 provide the donor layouts for DORINFO1.DEF, DOOR.SYS and CHAIN.TXT.}

interface

procedure MakeDorInfo;
procedure MakeDoorSys;
procedure MakeChainTxt;

implementation

uses Vars, Records, USERRET, SUBS1, GENSUBS;

{ Build dor info using dorinfo1.def. }
procedure MakeDorInfo;
var
  User: UserRec;  { Working UserRec record }
  F: Text;  { File opened using Setup.Node_Dir }
begin
  Assign(F,Setup.Node_Dir+'dorinfo1.def');
  Rewrite(F);
  Writeln(F,Setup.LongName);
  Writeln(F,RegisteredSysop);
  Writeln(F,'');
  if LocalCall then Writeln(F,'LOCAL')
  else Writeln(F,'COM',Setup.UseCom);
  Writeln(F,ConnectBaud,' BAUD,N,8,1');
  Writeln(F,'0');
  Writeln(F,CurrentUser.Handle);
  Writeln(F,' ');
  Writeln(F,' ');
  if TerminalEmulation>3 then Writeln(F,'2')
  else Writeln(F,'0');
  Writeln(F,CurrentUser.Level);
  Writeln(F,TimeLeft);
  Writeln(F,'0');
  TextClose(F);
  close(F)
end;

{ Build door sys using DOOR.SYS. }
procedure MakeDoorSys;
var
  F: Text;  { File opened using Setup.Node_Dir }
begin
  Assign(F,Setup.Node_Dir+'DOOR.SYS');
  Rewrite(F);
  if LocalCall then Writeln(F,'COM0:')
  else Writeln(F,'COM',Setup.UseCom,':');
  Writeln(F,StatusBaud);
  Writeln(F,'8');
  Writeln(F,Setup.BBSNode);
  Writeln(F,ConnectBaud);
  Writeln(F,'Y');
  Writeln(F,'Y');
  Writeln(F,'Y');
  Writeln(F,'Y');
  Writeln(F,CurrentUser.Handle);
  Writeln(F,CurrentUser.Address[2]);
  Writeln(F,CurrentUser.PhoneNum);
  Writeln(F,CurrentUser.PhoneNum);
  Writeln(F,CurrentUser.Password);
  Writeln(F,CurrentUser.Level);
  Writeln(F,CurrentUser.NumCalls);
  Writeln(F,datestr(CurrentUser.LastOn));
  Writeln(F,TimeLeft*60);
  Writeln(F,TimeLeft);
  if TerminalEmulation>3 then Writeln(F,'GR')
  else Writeln(F,'NG');
  Writeln(F,CurrentUser.DisplayLen);
  Writeln(F,'N');
  Writeln(F,'1,2,3,4,5');
  Writeln(F,'1');
  Writeln(F,'12/31/99');
  Writeln(F,UNum);
  Writeln(F,CurrentUser.DefProto);
  Writeln(F,Integer(CurrentUser.Uploads_All));
  Writeln(F,Integer(CurrentUser.Dnloads_all));
  Writeln(F,0);
  Writeln(F,999999);
  Writeln(F,'00/00/00');
  Writeln(F,Setup.Main_Dir);
  Writeln(F,Setup.Main_Dir);
  Writeln(F,RegisteredSysop);
  Writeln(F,CurrentUser.Handle);
  Writeln(F,'01:00');
  if ErrorCorrectingConnection then Writeln(F,'Y')
  else Writeln(F,'N');
  Writeln(F,'N');
  Writeln(F,'Y');
  Writeln(F,CurrentUser.Color[3]);
  Writeln(F,10);
  Writeln(F,datestr(CurrentUser.LastOn));
  Writeln(F,timestr(now));
  Writeln(F,timestr(CurrentUser.LastOn));
  Writeln(F,999);
  Writeln(F,0);
  Writeln(F,CurrentUser.UpBytes_All);
  Writeln(F,CurrentUser.DnBytes_All);
  Writeln(F,CurrentUser.Note);
  Writeln(F,0);
  Writeln(F,CurrentUser.Posts_all);
  Writeln(F,'0');
  TextClose(F);
  close(F)
end;

{ Prepare CHAIN.TXT for the external door. }
procedure MakeChainTxt;
type
  FlagString = String[15];
var
  F: Text;  { File opened using Setup.Node_Dir }
  Reserved: array[1..34] of Byte;  { Reserved storage }

  { Evaluate FlagText using Flag. }
  function FlagText(Flag: Boolean): FlagString;
  begin
    if Flag then FlagText:='1'
    else FlagText:='0'
  end;

begin
  Assign(F,Setup.Node_Dir+'chain.txt');
  Rewrite(F);
  Writeln(F,UNum);
  Writeln(F,OnlineName);
  Writeln(F,CurrentUser.RealName);
  Writeln(F,CurrentUser.InterNetName);
  Writeln(F,CurrentUser.Age);
  if CurrentUser.UserSex then Writeln(F,'F')
  else Writeln(F,'M');
  Writeln(F,'1000');
  Writeln(F,datestr(CurrentUser.LastOn));
  Writeln(F,'80');
  Writeln(F,CurrentUser.DisplayLen);
  Writeln(F,CurrentUser.Level);
  if CurrentUser.Level>=Setup.SysopLevel then begin
    Writeln(F,'1');
    Writeln(F,'1')
  end else begin
    Writeln(F,'0');
    Writeln(F,'0')
  end;
  if TerminalEmulation>3 then Writeln(F,'1')
  else Writeln(F,'0');
  Writeln(F,FlagText(Online));
  Writeln(F,TimeLeft*60);
  Writeln(F,Setup.Door_Dir);
  Writeln(F,Setup.Door_Dir);
  Writeln(F,'DOOR.LOG');
  Writeln(F,ConnectBaud);
  Writeln(F,Setup.UseCom);
  Writeln(F,Setup.LongName);
  Writeln(F,RegisteredSysop);
  Writeln(F,3600);
  Writeln(F,3600);
  Writeln(F,CurrentUser.UpBytes_All);
  Writeln(F,Integer(CurrentUser.Uploads_All));
  Writeln(F,CurrentUser.DnBytes_All);
  Writeln(F,Integer(CurrentUser.Dnloads_all));
  Writeln(F,'8N1');
  TextClose(F);
  close(F)
end;

begin
end.
