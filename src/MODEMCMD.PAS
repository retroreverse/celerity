{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit MODEMCMD;
{Modem commands use the Celerity setup record and the TCS sendmodemstr donor.}

interface

uses Crt, Vars, MODEM, GENSUBS;

type anystr = string[128];
     lstr = string[80];

procedure sendmodemstr (ss:anystr; endifcarrier:boolean);
procedure setoffhook(B : Boolean);
procedure hangupmodem;
procedure setupmodem;
procedure dialnumber(num : lstr);

implementation

{ Send modemstr using sendchar. }
procedure sendmodemstr (ss:anystr; endifcarrier:boolean);
var cnt,ptr:integer;  { Count and pointer for sendmodemstr }
    k:char;
    Response : string[200];  { Response for sendmodemstr }
begin
  if Setup.UseCom=0 then Exit;
  ptr:=0;
  for ptr:=1 to Length(ss) do begin
    k:=ss[ptr];
    case k of
      '|':sendchar (^M);
      '~':delay (500);
      '^':begin
            ptr:=ptr+1;
            if ptr>length(ss)
              then k:='^'
              else k:=upcase(ss[ptr]);
            if k in ['A'..'Z']
              then sendchar (chr(ord(k)-64))
              else sendchar (k)
          end;
      else sendchar (k)
    end;
    Delay(20);
  end;
  Response:='';
  cnt:=0;
  repeat
    while NumChars>0 do Response:=Response+UpCase(GetChar);
    Inc(cnt);
    Delay(1);
  until (Pos('OK',Response)>0) or (cnt>2000);
end;

{ Set offhook using sendmodemstr. }
procedure setoffhook(B : Boolean);
begin
  if Setup.UseCom=0 then Exit;
  if B then sendmodemstr('ATH0|',True)
  else sendmodemstr('ATH1|',True);
  Delay(500);
end;

{ Update tries during hangupmodem. }
procedure hangupmodem;
var tries:integer;
begin
  for tries:=0 to 255 do Write(Output,#0:0);
  tries:=0;
  while Carrier and (tries<5) do begin
    Hangup;
    tries:=tries+1
  end;
  SetBaud(BaudRate(Setup.LockedDTERate));
end;

{ Set upmodem using SetBaud. }
procedure setupmodem;
var ss : lstr;
    k : Char;
    ptr : Word;  { Index into ss }
    found : Boolean;  { Indicates a matching entry }
begin
  if Carrier then Exit;
  SetBaud(BaudRate(Setup.LockedDTERate));
  ss:=Setup.ModemSetupStr;
  if ss[Length(ss)]='|' then ss:=Copy(ss,1,Length(ss)-1);
  while Length(ss)>27 do begin
    found:=False;
    ptr:=28;
    while (ptr>12) and not found do begin
      if ss[ptr] in ['#'..'&','*'..'+','\','^','|'] then begin
        found:=True;
        sendmodemstr(Copy(ss,1,ptr-1)+'|',True);
        ss:='AT'+Copy(ss,ptr,Length(ss)-ptr+1);
      end;
      Dec(ptr);
    end;
  end;
  sendmodemstr(ss+'|',True);
  if Setup.NumRings>0 then sendmodemstr('ATS0='+strint(Setup.NumRings)+'|',True)
  else sendmodemstr('ATS0=0|',True);
  Delay(500);
  while NumChars>0 do k:=GetChar;
end;

{ Call setoffhook and sendmodemstr from dialnumber. }
procedure dialnumber(num : lstr);
begin
  setoffhook(True);
  sendmodemstr(Setup.ModemDialPrefix+num+Setup.ModemDialSuffix,True)
end;

begin
end.
