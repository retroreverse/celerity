{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit DIRLIST;
{Directory listing, with defaultdrive from Forum FILEXFER.}

interface

uses Dos;

function defaultdrive:byte;
procedure directory;
procedure displayfile(var ffinfo:searchrec);

implementation

uses LANGTEXT, GENSUBS, MAINCORE, VARS, CALLOG, SUBS1;

{ Compute r.al+1 for the caller. }
function defaultdrive:byte;
  var r:registers;  { R for defaultdrive }
  begin
    r.ah:=25;
    intr ($21,r);
    defaultdrive:=r.al+1
  end;

{ Display file and update Attributes. }
procedure displayfile(var ffinfo: searchrec);
var
  Attributes: Byte;  { Attributes for displayfile }
begin
  Attributes := ffinfo.Attr;
  if Attributes and VolumeID = VolumeID then Exit;
  Write(Txt2(4100, ffinfo.Name, strlong(ffinfo.Size)));
  if Attributes and ReadOnly <> 0 then Write(Txt($1005));
  if Attributes and Hidden <> 0 then Write(Txt($1006));
  if Attributes and SysFile <> 0 then Write(Txt($1007));
  if Attributes and VolumeID <> 0 then Write(Txt($1008));
  if Attributes and $10 <> 0 then Write(Txt($1009));
  if Attributes and Archive <> 0 then Write(Txt($100A));
  if Attributes and $80 <> 0 then Write(Txt($100B));
  Write(Txt(4109));
end;

{ Update Pattern during directory. }
procedure directory;
var
  DriveLabel: String[19];  { Drive label for directory }
  Entry: SearchRec;  { Working SearchRec record }
  Pattern: String[128];  { Pattern for directory }
  Drive: Word;  { Drive for directory }
  Count: Integer;  { Count for directory }
begin
  Pattern := ActiveArea.XmodemDir;
  if Pattern[Length(Pattern)] <> '\' then Pattern := Pattern + '\';
  Pattern := Pattern + '*.*';
  writestr(Txt1(3980, Pattern) + '*');
  if LastInput <> '' then Pattern := LastInput;
  WriteSystemLog(16, 10, Pattern);
  FindFirst(Chr(DefaultDrive + $40) + ':\*.*', VolumeID, Entry);
  if DosError <> 0 then
    Write(Txt(3982))
  else
    Write(Txt1(3984, Entry.Name));
  FindFirst(Pattern, $17, Entry);
  if DosError <> 0 then
    Write(Txt(1736))
  else begin
    Count := 0;
    while DosError = 0 do begin
      Count := Count + 1;
      if not UserBreak then displayfile(Entry);
      FindNext(Entry);
    end;
    Write(Txt1(3986, StrInt(Count)));
  end;
  Write(Txt1(3988, drivespace(Pattern)));
end;

begin
end.
