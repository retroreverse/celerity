{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit ARCLIST;
{DOS wildcard matching, archive listing and archive utility wrappers.}

interface

uses GENSUBS;

type
  ArchiveName = String[80];
  DosName = String[15];

function DosNameMatches(Left, Right: DosName): Boolean;
procedure ListArc(FileName: ArchiveName);
procedure ListPak(FileName: ArchiveName);
procedure ListLha(FileName: ArchiveName);
procedure ListArj(FileName: ArchiveName);
procedure ListZoo(FileName: ArchiveName);
procedure ListDdd(FileName: ArchiveName);
procedure ListTd0(FileName: ArchiveName);
procedure ListZip(FileName: ArchiveName);
procedure ListArchive(FileName: ArchiveName);
procedure ExtractZip(Mask, FileName, Destination: UpStr);
procedure ExtractArj(Mask, FileName, Destination: UpStr);
procedure ExtractArc(Mask, FileName, Destination: UpStr);
procedure ExtractPak(Mask, FileName, Destination: UpStr);
procedure ExtractLha(Mask, FileName, Destination: UpStr);
procedure ExtractZoo(Mask, FileName, Destination: UpStr);
procedure ExtractArchive(Mask, FileName, Destination: UpStr);
procedure CreateZip(FileName, FileMask: UpStr);
procedure SplitArchivePath(Path: ArchiveName; var Directory: ArchiveName; var FileName: DosName);
function DownloadBaudAllowed: Boolean;

implementation

uses Dos, Vars, SUBS1, MAINCORE, LANGTEXT, WinTTT5;

{ Return CompareExpanded after calling ExpandName. }
function DosNameMatches(Left, Right: DosName): Boolean;
var
  ExpandedLeft, ExpandedRight: DosName;  { Expanded left and expanded right for DosNameMatches }

  { Expand name and update Position. }
  procedure ExpandName(Source: DosName; var Expanded: DosName);
  var Position: Integer;  { Position for ExpandName }

    { Update Expanded for ExpandName. }
    procedure Pad(Ch: Char; Limit: Integer);
    begin
      while Length(Expanded)<Limit do Expanded:=Expanded+Ch
    end;

    { Read part and update Position. }
    procedure ReadPart(Limit: Integer);
    var Ch: Char;
    begin
      while True do begin
        if Length(Source)<Position then Ch:='.'
        else Ch:=Source[Position];
        Position:=Position+1;
        case Ch of
          '.': begin Pad(' ',Limit); Exit end;
          '*': Pad('?',Limit)
          else if Length(Expanded)<Limit then Expanded:=Expanded+Ch
        end
      end
    end;

  begin
    Position:=1;
    Expanded:='';
    ReadPart(8);
    ReadPart(11)
  end;

  { Evaluate CompareExpanded using ExpandedLeft and ExpandedRight. }
  function CompareExpanded: Boolean;
  var I: Integer;
  begin
    CompareExpanded:=False;
    for I:=1 to 11 do
      if (ExpandedLeft[I]<>'?') and (ExpandedRight[I]<>'?') and
        (UpCase(ExpandedLeft[I])<>UpCase(ExpandedRight[I])) then Exit;
    CompareExpanded:=True
  end;

begin
  ExpandName(Left,ExpandedLeft);
  ExpandName(Right,ExpandedRight);
  DosNameMatches:=CompareExpanded
end;

{ List arc using swapexecute. }
procedure ListArc(FileName: ArchiveName);
var Reserved: String;  { Reserved storage }
begin
  swapexecute(GetEnv('COMSPEC'),'/C '+Setup.Arc_Path+' -v '+FileName+' >'+Setup.Node_Dir+'FILE.LST',0);
  printfile(Setup.Node_Dir+'FILE.LST')
end;

{ List pak using swapexecute. }
procedure ListPak(FileName: ArchiveName);
begin
  swapexecute(GetEnv('COMSPEC'),'/C '+Setup.Pak_Path+' v '+FileName+' >'+Setup.Node_Dir+'FILE.LST',0);
  printfile(Setup.Node_Dir+'FILE.LST')
end;

{ List lha using swapexecute. }
procedure ListLha(FileName: ArchiveName);
begin
  swapexecute(GetEnv('COMSPEC'),'/C '+Setup.Lha_Path+' l '+FileName+' >'+Setup.Node_Dir+'FILE.LST',0);
  printfile(Setup.Node_Dir+'FILE.LST')
end;

{ List arj using swapexecute. }
procedure ListArj(FileName: ArchiveName);
begin
  swapexecute(GetEnv('COMSPEC'),'/C '+Setup.Arj_Path+' l '+FileName+' >'+Setup.Node_Dir+'FILE.LST',0);
  printfile(Setup.Node_Dir+'FILE.LST')
end;

{ List zoo using swapexecute. }
procedure ListZoo(FileName: ArchiveName);
begin
  swapexecute(GetEnv('COMSPEC'),'/C '+Setup.Zoo_Path+' l '+FileName+' >'+Setup.Node_Dir+'FILE.LST',0);
  printfile(Setup.Node_Dir+'FILE.LST')
end;

{ List ddd. }
procedure ListDdd(FileName: ArchiveName);
begin
  Write(Txt(3782))
end;

{ List td0. }
procedure ListTd0(FileName: ArchiveName);
begin
  Write(Txt(3784))
end;

{ List zip using swapexecute. }
procedure ListZip(FileName: ArchiveName);
begin
  swapexecute(GetEnv('COMSPEC'),'/C '+Setup.PKUnzip_Path+' -v '+FileName+' >'+Setup.Node_Dir+'FILE.LST',0);
  printfile(Setup.Node_Dir+'FILE.LST')
end;

{ List archive and update Position. }
procedure ListArchive(FileName: ArchiveName);
var
  Position: Byte;  { Position for ListArchive }
  Extension: String[3];  { Extension from UpString }
begin
  killfile(Setup.Node_Dir+'FILE.LST');
  Position:=Pos('.',FileName);
  Extension:=UpString(Copy(FileName,Position+1,3));
  if Extension='ZIP' then ListZip(FileName)
  else if Extension='LZH' then ListLha(FileName)
  else if Extension='LHA' then ListLha(FileName)
  else if Extension='ARJ' then ListArj(FileName)
  else if Extension='DDD' then ListDdd(FileName)
  else if Extension='TD0' then ListTd0(FileName)
  else if Extension='ARC' then ListArc(FileName)
  else if Extension='PAK' then ListPak(FileName)
  else if Extension='ZOO' then ListZoo(FileName)
  else if Extension='DOC' then printfile(FileName)
  else if Extension='TXT' then printfile(FileName)
end;

{ Extract zip and update Error. }
procedure ExtractZip(Mask, FileName, Destination: UpStr);
var Error: Integer;  { Error status }
begin
  SaveScreen(1);
  swapexecute(Setup.PKUnzip_Path,' -o '+FileName+' '+Mask+' '+Destination,0);
  Error:=DosError;
  RestoreScreen(1);
  DisposeScreen(1)
end;

{ Extract arj using SaveScreen. }
procedure ExtractArj(Mask, FileName, Destination: UpStr);
begin
  SaveScreen(1);
  swapexecute(Setup.Arj_Path,' e -y '+FileName+' '+Destination+' '+Mask,0);
  RestoreScreen(1);
  DisposeScreen(1)
end;

{ Extract arc using SaveScreen. }
procedure ExtractArc(Mask, FileName, Destination: UpStr);
var Reserved: array[1..84] of Byte;  { Reserved storage }
begin
  SaveScreen(1);
  swapexecute(Setup.Unarc_Path,' '+FileName+' '+Mask+' '+Destination,0);
  RestoreScreen(1);
  DisposeScreen(1)
end;

{ Extract pak using SaveScreen. }
procedure ExtractPak(Mask, FileName, Destination: UpStr);
var Reserved: array[1..2] of Byte;  { Reserved storage }
begin
  SaveScreen(1);
  swapexecute(Setup.Pak_Path,' e '+FileName+' '+Mask,0);
  RestoreScreen(1);
  DisposeScreen(1)
end;

{ Extract lha using SaveScreen. }
procedure ExtractLha(Mask, FileName, Destination: UpStr);
var Reserved: array[1..2] of Byte;  { Reserved storage }
begin
  SaveScreen(1);
  swapexecute(Setup.Lha_Path,' e '+FileName+' '+Destination+' '+Mask+' -m',0);
  RestoreScreen(1);
  DisposeScreen(1)
end;

{ Extract zoo. }
procedure ExtractZoo(Mask, FileName, Destination: UpStr);
var Reserved: array[1..2] of Byte;  { Reserved storage }
begin
  Write(Txt(3786))
end;

{ Extract archive and update Position. }
procedure ExtractArchive(Mask, FileName, Destination: UpStr);
var
  Extension: DosName;  { File name suffix }
  Position: Integer;  { Position for ExtractArchive }
begin
  Position:=Pos('.',FileName);
  if (Pos('-',FileName)>Position) or (FileName[1]='-') or (FileName[1]='/') then begin
    Write(Txt1(3788,FileName));
    Exit
  end;
  Extension:=Copy(FileName,Position+1,3);
  Extension:=UpString(Extension);
  if Destination[Length(Destination)]<>'\' then Destination:=Destination+'\';
  if Extension='ZIP' then ExtractZip(Mask,FileName,Destination)
  else if Extension='ARC' then ExtractArc(Mask,FileName,Destination)
  else if Extension='PAK' then ExtractPak(Mask,FileName,Destination)
  else if (Extension='LZH') or (Extension='LHA') then ExtractLha(Mask,FileName,Destination)
  else if Extension='ZOO' then ExtractZoo(Mask,FileName,Destination)
  else if Extension='ARJ' then ExtractArj(Mask,FileName,Destination)
end;

{ Create zip using SaveScreen. }
procedure CreateZip(FileName, FileMask: UpStr);
var Reserved: array[1..46] of Byte;  { Reserved storage }
begin
  SaveScreen(1);
  swapexecute(Setup.PKZip_Path,' '+FileName+' '+FileMask+' -ex',0);
  RestoreScreen(1);
  DisposeScreen(1)
end;

{ Update Directory and Position during SplitArchivePath. }
procedure SplitArchivePath(Path: ArchiveName; var Directory: ArchiveName; var FileName: DosName);
var Position: Integer;  { Position for SplitArchivePath }
begin
  Directory:='';
  repeat
    Position:=Pos('\',Path);
    if Position<>0 then begin
      Directory:=Directory+Copy(Path,1,Position);
      Path:=Copy(Path,Position+1,255)
    end
  until Position=0;
  FileName:=Path
end;

{ Return the result of baudinmask. }
function DownloadBaudAllowed: Boolean;
begin
  DownloadBaudAllowed:=baudinmask(StatusBaud,Setup.DownloadRates)
end;

begin
end.
