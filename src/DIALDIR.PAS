{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit DIALDIR;

{Dialing directory and outgoing modem calls.}

interface

uses Records, MAINCORE, SUBS1;

type
  DialDirectoryRecord = packed record
    Name: String[24];  { +0x00 Name in DialDirectoryRecord }
    Status: String[60];  { +0x19 Status in DialDirectoryRecord }
    Number: String[20];  { +0x56 Number in DialDirectoryRecord }
    DialType: Byte;  { +0x6B Dial type in DialDirectoryRecord }
    Software: String[8];  { +0x6C Software in DialDirectoryRecord }
    Rating: Word;  { +0x75 Rating in DialDirectoryRecord }
    MaximumSpeed: String[5];  { +0x77 Maximum speed in DialDirectoryRecord }
    Area: Byte;  { +0x7D Area in DialDirectoryRecord }
    MNP, ZYX, PEP, HST, V32, V42, V42bis, V32bis, V32ter, VFC, V34, ISDN: Boolean;  { +0x7E Mnp through isdn flag in DialDirectoryRecord }
    ExtendedModemOptions: array[1..4] of Boolean;  { +0x8A Extended modem options entries in DialDirectoryRecord }
    Reserved: array[1..6] of Byte;  { +0x8E Reserved space in DialDirectoryRecord }
    Speed336, Speed312, Speed288, Speed264, Speed240, Speed216,  { Speed336, speed312, speed288, speed264, speed240 and speed216 in DialDirectoryRecord }
    Speed192, Speed168, Speed144, Speed9600, Speed2400, Speed1200: Boolean;  { Speed192 through speed1200 flag in DialDirectoryRecord }
    AddedBy: String[30];  { +0xA0 Added by in DialDirectoryRecord }
    AddedOn: LongInt  { +0xBF Added on in DialDirectoryRecord }
  end;

procedure ReadDialEntry(var Entry: DialDirectoryRecord; Index: Word; FileName: DisplayPath);
procedure WriteDialEntry(Entry: DialDirectoryRecord; Index: Word; FileName: DisplayPath);
procedure ShowBBSEntry(Entry: DialDirectoryRecord; ShowStatus, ShowDetails: Boolean);
procedure ShowVMBEntry(Entry: DialDirectoryRecord; ShowName: Boolean);
procedure ShowNUAEntry(Entry: DialDirectoryRecord; ShowName: Boolean);
procedure ShowDialEntry(FileName: DisplayPath; Index: Word);
procedure GetModemInfo(var Entry: DialDirectoryRecord);
procedure ListDialDir(FileName: DisplayPath);
procedure AddDialEntry(FileName: DisplayPath);
procedure DeleteDialEntry(FileName: DisplayPath);
procedure InitDialDir(FileName: DisplayPath);

implementation

uses LANGTEXT, TERMIO, VARS, NEWUSER, CALLOG, GENSUBS;

{ Read dial entry. }
procedure ReadDialEntry(var Entry: DialDirectoryRecord; Index: Word; FileName: DisplayPath);
var F: File of DialDirectoryRecord;  { File opened using FileName }
begin
  Assign(F,FileName);
  Reset(F);
  Seek(F,Index);
  Read(F,Entry);
  close(F)
end;

{ Write dial entry. }
procedure WriteDialEntry(Entry: DialDirectoryRecord; Index: Word; FileName: DisplayPath);
var F: File of DialDirectoryRecord;  { File opened using FileName }
    Unused: Word;
begin
  Assign(F,FileName);
  Reset(F);
  if Index=60000 then Seek(F,FileSize(F))
  else Seek(F,Index);
  Write(F,Entry);
  close(F)
end;

{ Show BBS entry and update Protocols. }
procedure ShowBBSEntry(Entry: DialDirectoryRecord; ShowStatus, ShowDetails: Boolean);
var Protocols, Speeds: String;  { Protocols and speeds for ShowBBSEntry }
begin
  Write(Txt5(1425,Entry.Name,Entry.Number,Entry.Software,
                     strword(Entry.Rating),StrInt(Entry.Area)));
  if ShowDetails then begin
    Protocols:='';
    Speeds:='';
    if Entry.MNP then Protocols:=Protocols+'MNP ';
    if Entry.HST then Protocols:=Protocols+'HST ';
    if Entry.ZYX then Protocols:=Protocols+'ZYX ';
    if Entry.PEP then Protocols:=Protocols+'PEP ';
    if Entry.VFC then Protocols:=Protocols+'VFC ';
    if Entry.V34 then Protocols:=Protocols+'V34 ';
    if Entry.V32 then Protocols:=Protocols+'V32 ';
    if Entry.V32bis then Protocols:=Protocols+'V32bis ';
    if Entry.V42 then Protocols:=Protocols+'V42 ';
    if Entry.V42bis then Protocols:=Protocols+'V42bis ';
    if Entry.V32ter then Protocols:=Protocols+'V32ter ';
    if Entry.ISDN then Protocols:=Protocols+'ISDN ';
    if Entry.Speed1200 then Speeds:=Speeds+'1200 ';
    if Entry.Speed2400 then Speeds:=Speeds+'2400 ';
    if Entry.Speed9600 then Speeds:=Speeds+'9600 ';
    if Entry.Speed144 then Speeds:=Speeds+'14.4k ';
    if Entry.Speed168 then Speeds:=Speeds+'16.8k ';
    if Entry.Speed192 then Speeds:=Speeds+'19.2k ';
    if Entry.Speed216 then Speeds:=Speeds+'21.6k ';
    if Entry.Speed240 then Speeds:=Speeds+'24.0k ';
    if Entry.Speed264 then Speeds:=Speeds+'26.4k ';
    if Entry.Speed288 then Speeds:=Speeds+'28.8k ';
    if Entry.Speed312 then Speeds:=Speeds+'31.2k ';
    if Entry.Speed336 then Speeds:=Speeds+'33.6k ';
    Write(Txt2(1374,Protocols,Speeds))
  end;
  if ShowStatus then Write(Txt1(1375,Entry.Status))
end;

{ Show vmb entry. }
procedure ShowVMBEntry(Entry: DialDirectoryRecord; ShowName: Boolean);
begin
  Write(Txt2(1427,Entry.Name,Entry.Number));
  if ShowName then Write(Txt1(1375,Entry.Status))
end;

{ Show nua entry. }
procedure ShowNUAEntry(Entry: DialDirectoryRecord; ShowName: Boolean);
begin
  Write(Txt2(1429,Entry.Name,Entry.Number));
  if ShowName then Write(Txt1(1375,Entry.Status))
end;

{ Show dial entry using ReadDialEntry. }
procedure ShowDialEntry(FileName: DisplayPath; Index: Word);
var Entry: DialDirectoryRecord;  { Entry for ShowDialEntry }
begin
  ReadDialEntry(Entry,Index,FileName);
  case Entry.DialType of
    0: ShowBBSEntry(Entry,True,True);
    1: ShowVMBEntry(Entry,True);
    2: ShowNUAEntry(Entry,True)
  end
end;

{ Retrieve modem info and update Accepted. }
procedure GetModemInfo(var Entry: DialDirectoryRecord);
var Accepted: Boolean;  { Accepted from GetYN }
begin
  Accepted:=False;
  with Entry do begin
    MNP:=False;
    HST:=False;
    PEP:=False;
    ZYX:=False;
    ISDN:=False;
    V32ter:=False;
    V34:=False;
    VFC:=False;
    V32:=False;
    V42:=False;
    V42bis:=False;
    V32bis:=False;
    Speed336:=False;
    Speed312:=False;
    Speed288:=False;
    Speed264:=False;
    Speed240:=False;
    Speed216:=False;
    Speed192:=False;
    Speed168:=False;
    Speed144:=False;
    Speed9600:=False;
    Speed2400:=False;
    Speed1200:=False
  end;
  Write(Txt(1377));
  if not GetYN(True) then begin
    {The original creates a record scope before leaving this branch.}
    with Entry do begin end;
    Exit
  end;
  repeat
    with Entry do begin
    ExtendedModemOptions[1]:=False;
    ExtendedModemOptions[2]:=False;
    ExtendedModemOptions[3]:=False;
    ExtendedModemOptions[4]:=False;
    Speed336:=False;
    Speed312:=False;
    Speed288:=False;
    Speed264:=False;
    Speed240:=False;
    Speed216:=False;
    Speed192:=False;
    Write(Txt(1330));
    ISDN:=GetYN(False);
    if not ISDN then begin
      Write(Txt(1380));
      HST:=GetYN(False);
      if not HST then begin
        Write(Txt(1386));
        PEP:=GetYN(False);
        if not PEP then begin
          Write(Txt(1331));
          ZYX:=GetYN(False)
        end
      end;
      Write(Txt(1333));
      V34:=GetYN(False);
      Write(Txt(1332));
      VFC:=GetYN(False);
      Write(Txt(1343));
      V32ter:=GetYN(False);
      Write(Txt(1384));
      V32bis:=GetYN(False);
      Write(Txt(1381));
      V32:=GetYN(False);
      Write(Txt(1382));
      V42:=GetYN(False);
      if V42 then begin
        Write(Txt(1383));
        V42bis:=GetYN(True)
      end else V42bis:=False;
      if HST or V42 then MNP:=True
      else begin
        Write(Txt(1385));
        MNP:=GetYN(True)
      end
    end else begin
      Write(Txt(1339));
      ExtendedModemOptions[1]:=GetYN(False);
      Write(Txt(1340));
      ExtendedModemOptions[2]:=GetYN(False);
      Write(Txt(1341));
      ExtendedModemOptions[3]:=GetYN(False);
      Write(Txt(1342));
      ExtendedModemOptions[4]:=GetYN(False)
    end;
    if V34 then begin
      Write(Txt(1345));
      Speed336:=GetYN(False)
    end else Speed336:=False;
    if V34 then begin
      Write(Txt(1344));
      Speed312:=GetYN(False)
    end else Speed312:=False;
    if VFC or V34 then begin
      Write(Txt(1338));
      Speed288:=GetYN(False)
    end else Speed288:=False;
    if VFC or V34 then begin
      Write(Txt(1337));
      Speed264:=GetYN(False)
    end else Speed264:=False;
    if VFC or V34 then begin
      Write(Txt(1336));
      Speed240:=GetYN(False)
    end else Speed240:=False;
    if VFC or V34 or V32ter or PEP then begin
      Write(Txt(1335));
      Speed216:=GetYN(False)
    end else Speed216:=False;
    if VFC or V34 or V32ter or PEP or ZYX then begin
      Write(Txt(1334));
      Speed192:=GetYN(False)
    end else Speed192:=False;
    if HST or VFC or V34 or V32ter or PEP or ZYX then begin
      Write(Txt(1388));
      Speed168:=GetYN(False)
    end else Speed168:=False;
    if HST or V32bis or VFC or V34 or V32ter then begin
      Write(Txt(1389));
      Speed144:=GetYN(True)
    end else Speed144:=False;
    if HST or V32bis or V34 or V32ter then begin
      Write(Txt(1390));
      Speed9600:=GetYN(True)
    end else Speed9600:=False;
    Write(Txt(1391));
    Speed2400:=GetYN(True);
    Write(Txt(1392));
    Speed1200:=GetYN(False);
    Write(Txt(1393));
    ShowBBSEntry(Entry,False,True);
    Write(Txt(1394));
    Accepted:=GetYN(True)
    end
  until (Accepted=True) or hungupon
end;

{ Add dial entry and update Entry.DialType. }
procedure AddDialEntry(FileName: DisplayPath);
var Entry: DialDirectoryRecord;  { Entry for AddDialEntry }
begin
  ansicls;
  Write(Txt(1396));
  if Setup.UseNuaVmb then begin
    writestr(Txt(1398)+'*');
    case UpCase(LastInput[1]) of
      'V': Entry.DialType:=1;
      'N': Entry.DialType:=2;
      'Q': Exit
    else
      Entry.DialType:=0
    end
  end else Entry.DialType:=0;
  InputLimit:=24;
  writestr(Txt(1400)+'*');
  Entry.Name:=LastInput;
  if Length(Entry.Name)<2 then Exit;
  case Entry.DialType of
    0: begin
         repeat
           writestr(Txt(1402)+'*');
           if UpCase(LastInput[1])='Q' then Exit
         until validphone(LastInput) or hungupon;
         Entry.Number:=LastInput;
         InputLimit:=8;
         writestr(Txt(1403)+'*');
         Entry.Software:=LastInput;
         writestr(Txt(1404)+'*');
         Entry.Area:=valu(LastInput);
         repeat
           writestr(Txt(1405)+'*');
           Entry.Rating:=valu(LastInput)
         until ((valu(LastInput)>0) and
                 (valu(LastInput)<20000)) or hungupon;
         GetModemInfo(Entry)
       end;
    1: begin
         repeat
           writestr(Txt(1407)+'*');
           if UpCase(LastInput[1])='Q' then Exit
         until hungupon or ((LastInput[4]='-') and
                                (LastInput[8]='-') and (LastInput[13]='x'));
         Entry.Number:=LastInput
       end;
    2: begin
         writestr(Txt(1409)+'*');
         if UpCase(LastInput[1])='Q' then Exit;
         Entry.Number:=LastInput;
         GetModemInfo(Entry)
       end
  end;
  InputLimit:=60;
  writestr(Txt(1411)+'*');
  Entry.Status:=LastInput;
  Entry.AddedBy:=OnlineName;
  Entry.AddedOn:=now;
  case Entry.DialType of
    0: ShowBBSEntry(Entry,True,True);
    1: ShowVMBEntry(Entry,True);
    2: ShowNUAEntry(Entry,True)
  end;
  Write(Txt(1412));
  if not GetYN(True) then Exit;
  WriteDialEntry(Entry,60000,FileName);
  case Entry.DialType of
    0: WriteSystemLog(7,1,Entry.Name);
    1: WriteSystemLog(7,2,Entry.Name);
    2: WriteSystemLog(7,3,Entry.Name)
  end
end;

{ Delete dial entry and update Selected. }
procedure DeleteDialEntry(FileName: DisplayPath);
var Entry: DialDirectoryRecord;  { Data read from F }
    F: File of DialDirectoryRecord;  { File opened using FileName }
    Index, Selected: Integer;  { Index and selected for DeleteDialEntry }
begin
  Assign(F,FileName);
  Reset(F);
  if IOResult<>0 then begin
    close(F);
    Exit
  end;
  repeat
    writestr(Txt1(1357,StrInt(FileSize(F)))+'*');
    if LastInput[1]='?' then ListDialDir(FileName)
  until (LastInput<>'?') or hungupon;
  if (UpCase(LastInput[1])='Q') or (LastInput='') then Exit;
  Selected:=valu(LastInput)-1;
  if Selected<0 then Exit;
  if Selected>FileSize(F) then begin
    Write(Txt(1433));
    close(F);
    Exit
  end;
  Seek(F,Selected);
  Read(F,Entry);
  if (not issysop(11)) and (Entry.AddedBy<>OnlineName) then begin
    Write(Txt(1360));
    close(F);
    Exit
  end;
  case Entry.DialType of
    0: ShowBBSEntry(Entry,True,True);
    1: ShowVMBEntry(Entry,True);
    2: ShowNUAEntry(Entry,True)
  end;
  Write(Txt(1434));
  if GetYN(True) then begin
    WriteSystemLog(7,7,Entry.Name);
    if Selected<FileSize(F)-1 then
      for Index:=Selected to FileSize(F)-1 do begin
        Seek(F,Index+1);
        Read(F,Entry);
        Seek(F,Index);
        Write(F,Entry)
      end;
    Seek(F,FileSize(F)-1);
    Truncate(F)
  end;
  close(F);
  Write(Txt(500))
end;

{ List dial directory and update DialType. }
procedure ListDialDir(FileName: DisplayPath);
var
  Index, Count: Word;  { Index and count for ListDialDir }
  Entry: DialDirectoryRecord;  { Entry for ListDialDir }
  F: File of DialDirectoryRecord;  { File opened using FileName }
  DialType: Byte;  { Dial type for ListDialDir }
  ShowStatus, ShowDetails: Boolean;  { Show status and show details flag for ListDialDir }
  Unused: array[1..7] of Byte;
  Lines: Byte;  { Lines for ListDialDir }
begin
  InitDialDir(FileName);
  if Setup.UseNuaVmb then begin
    writestr(Txt(1414)+'*');
    DialType:=0;
    case UpCase(LastInput[1]) of
      'B': DialType:=0;
      'V': DialType:=1;
      'N': DialType:=2
    end
  end else DialType:=0;
  if DialType=0 then begin
    Write(Txt(1416));
    ShowDetails:=GetYN(False)
  end else ShowDetails:=False;
  Write(Txt(1417));
  ShowStatus:=GetYN(False);
  case DialType of
    0: begin
         Write(Txt(1420));
         WriteSystemLog(7,4,'')
       end;
    1: begin
         Write(Txt(1422));
         WriteSystemLog(7,5,'')
       end;
    2: begin
         Write(Txt(1424));
         WriteSystemLog(7,6,'')
       end
  end;
  Assign(F,FileName);
  Reset(F);
  if IOResult<>0 then begin
    close(F);
    Exit
  end;
  Count:=FileSize(F);
  close(F);
  AbortOutput:=False;
  Lines:=1;
  if ShowStatus then Inc(Lines);
  if ShowDetails then Inc(Lines);
  for Index:=0 to Count-1 do begin
    ReadDialEntry(Entry,Index,FileName);
    if Lines*Index+1 mod (CurrentUser.DisplayLen-1)=0 then writeprompt;
    if Entry.DialType=DialType then begin
      Write(Txt1(1418,StrInt(Index+1)));
      case Entry.DialType of
        0: ShowBBSEntry(Entry,ShowStatus,ShowDetails);
        1: ShowVMBEntry(Entry,ShowStatus);
        2: ShowNUAEntry(Entry,ShowStatus)
      end
    end
  end;
  Write(Txt(1431))
end;

{ Initialize dial directory and update Error. }
procedure InitDialDir(FileName: DisplayPath);
var Entry: DialDirectoryRecord;  { Data written to F }
    F: File of DialDirectoryRecord;  { File opened using FileName }
    Error: Integer;  { Error status }
begin
  Assign(F,FileName);
  Reset(F);
  Error:=IOResult;
  if (Error<>0) or (FileSize(F)=0) then begin
    Entry.Name:='Terrapin Station';
    Entry.Status:='Celerity support BBS';
    Entry.Number:='310-693-9405';
    Entry.DialType:=0;
    Entry.Software:='Celerity';
    Entry.Rating:=120;
    Entry.Area:=1;
    Entry.MaximumSpeed:='3360';
    Entry.MNP:=True;
    Entry.HST:=True;
    Entry.V32:=True;
    Entry.V42:=True;
    Entry.V32bis:=True;
    Entry.V42bis:=True;
    Entry.VFC:=True;
    Entry.V32ter:=True;
    Entry.V34:=True;
    Entry.Speed336:=True;
    Entry.Speed312:=True;
    Entry.Speed288:=True;
    Entry.Speed264:=True;
    Entry.Speed240:=True;
    Entry.Speed216:=True;
    Entry.Speed192:=True;
    Entry.Speed168:=True;
    Entry.Speed144:=True;
    Entry.Speed9600:=True;
    Entry.Speed2400:=True;
    Entry.Speed1200:=False;
    Entry.AddedBy:='Abdul Clamwacker';
    Entry.AddedOn:=now;
    Rewrite(F);
    Write(F,Entry);
    Entry.Name:='Bald Mountain Enterprises';
    Entry.Status:='Canadian Celerity Support';
    Entry.Number:='613-230-1439';
    Entry.Rating:=200;
    Entry.Speed168:=False;
    Entry.Speed192:=True;
    Entry.Speed216:=True;
    Entry.HST:=False;
    Entry.Speed2400:=True;
    Write(F,Entry);
    Entry.Name:='RedBack BBS';
    Entry.Status:='Australian Celerity Support';
    Entry.Number:='+61-3-770-2143';
    Entry.Rating:=200;
    Entry.Speed168:=False;
    Entry.Speed192:=False;
    Entry.Speed216:=False;
    Entry.Speed144:=False;
    Entry.HST:=False;
    Entry.Speed2400:=True;
    Write(F,Entry)
  end;
  close(F)
end;

begin
end.
