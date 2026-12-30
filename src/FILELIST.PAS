{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit FILELIST;

interface

type
  SearchText = String[80];
  ConferencePath = String[79];

var
  SearchMatches: Word;

procedure MasterList;
procedure SearchArea(Path, Term: String; Mode: Char);
procedure SearchConference(Path: ConferencePath; Term: String; Mode: Char);
procedure SearchAll(Term: SearchText; Mode: Char; AllConferences: Boolean);
procedure FileSearch;

implementation

uses Dos, Records, Vars, MAINCORE, LANGTEXT, GENSUBS, SUBS1, FILEAREA, MSGBASE, XFERUTIL, ACS, PROTOCOL, ARCLIST,
     CALLOG, StatMenu;


procedure MasterList;
var
  ArchiveName, ListName, DatePart: String[15];
  UnusedDate: array[1..6] of Byte;
  Day, Month, Year, DayOfWeek: Word;
  Sent: Boolean;
  Area: AreaRec;
  Entry: FileRec;
  ListingStarted: Word;
  SpareWords: array[1..2] of Word;
  Listing: Text;
  FileCount: Integer;
  SpareMode: Word;
  Mode: Char;

  procedure WriteDescription(Indent: Word);
  type
    DescriptionHeader = packed record
      Reserved: array[1..4] of Byte;
      Bytes: LongInt;
      Flags: Byte
    end;
  var
    I, J, Unused, Count: Word;
    Buffer: array[1..512] of Char;
    F: File;
    Header: DescriptionHeader;
    Error: Byte;
    Remaining, Requested: LongInt;
  begin
    I:=0;
    Unused:=0;
    if Entry.DescSize>0 then begin
      Assign(F,Area.DataName+'.DES');
      Error:=ResetFile(F,1,2);
      if Error=0 then begin
        if (FileSize(F)<Entry.DescOffset) or (Entry.DescOffset<0) then begin
          Writeln(Listing,'>Invalid Description<');
          close(F);
          Exit
        end;
        Seek(F,Entry.DescOffset);
        BlockRead(F,Header,SizeOf(Header));
        Remaining:=Header.Bytes;
        if (Entry.DescOffset+Remaining>FileSize(F)) or (Remaining<0) then begin
          Writeln(Listing,'>Invalid Description<');
          close(F);
          Exit
        end;
        repeat
          if Remaining>512 then begin
            Requested:=512;
            Remaining:=Remaining-512
          end else begin
            Requested:=Remaining;
            Remaining:=0
          end;
          BlockRead(F,Buffer,Requested,Count);
          for I:=1 to Count do
            if Buffer[I]=#13 then begin
              Writeln(Listing);
              for J:=1 to Indent do Write(Listing,' ')
            end else if Buffer[I]<>#10 then Write(Listing,Buffer[I])
        until Remaining=0
      end else Writeln('File Busy');
      close(F)
    end
  end;

  procedure WriteEntry(Item: FileRec; Number: Integer);
  var
    Dot: Byte;
    Value: String[15];
    Available: Boolean;
    KBytes: LongInt;
    Spare: Word;
    Indent: Word;
  begin
    Write(Listing,Copy(StrInt(Number)+'   ',1,4));
    Dot:=Pos('.',Item.FileName);
    Indent:=4;
    if bitset(CurrentUser.FileList[CurrentUser.CurList],1) then begin
      if Dot>0 then Value:=Copy(Item.FileName,1,Dot-1) else Value:=Item.FileName;
      Write(Listing,Copy(Value+blankline,1,8));
      if not bitset(CurrentUser.FileList[CurrentUser.CurList],2) then Write(Listing,' ')
      else Write(Listing,'.');
      Indent:=Indent+9
    end;
    if bitset(CurrentUser.FileList[CurrentUser.CurList],2) then begin
      if Dot>0 then Write(Listing,UpString(Copy(Item.FileName,Pos('.',Item.FileName)+1,3)))
      else Write(Listing,'   ');
      Write(Listing,' ');
      Indent:=Indent+4
    end;
    if bitset(CurrentUser.FileList[CurrentUser.CurList],3) then begin
      if Item.OfWhat1>99 then Item.OfWhat1:=0;
      if Item.OfWhat2>99 then Item.OfWhat2:=0;
      Value:=StrInt(Item.OfWhat1)+'/'+StrInt(Item.OfWhat2);
      Write(Listing,Copy(Value+blankline,1,8),' ');
      Indent:=Indent+9
    end;
    if bitset(CurrentUser.FileList[CurrentUser.CurList],4) then begin
      Available:=True;
      if not ActiveArea.SlowDrive then
        if exist(MakePath(Item.Path,Item.FileName)) then Available:=True
        else Available:=False;
      if Available then begin
        KBytes:=Item.FileSize div 1024;
        case Length(strlong(KBytes)) of
          0:;
          1: Write(Listing,'   ');
          2: Write(Listing,'  ');
          3: Write(Listing,' ');
          4:
        end;
        Write(Listing,strlong(KBytes),'k')
      end else Write(Listing,'  Off');
      Write(Listing,' ');
      Indent:=Indent+6
    end;
    if bitset(CurrentUser.FileList[CurrentUser.CurList],5) then begin
      if Length(Item.Private)>0 then
        if match(Item.Private,OnlineName) then Value:='Take'
        else Value:='Resv'
      else if Item.NewFile then Value:='New '
      else if (Item.Points=0) or not Setup.UseFPS or Item.FreeFile or ActiveArea.FreeArea then Value:='Free'
      else Value:=Copy(StrInt(Item.Points)+'    ',1,4);
      if not Setup.UseFPS then Value:='Free';
      Write(Listing,Value,' ');
      Indent:=Indent+5
    end;
    if bitset(CurrentUser.FileList[CurrentUser.CurList],6) then begin
      Write(Listing,Copy(datestr(Item.When)+blankline,1,8),' ');
      Indent:=Indent+9
    end;
    if bitset(CurrentUser.FileList[CurrentUser.CurList],7) then begin
      Write(Listing,Copy(Item.SentBy+blankline,1,12),' ');
      Indent:=Indent+13
    end;
    if bitset(CurrentUser.FileList[CurrentUser.CurList],8) then begin
      Write(Listing,Copy(StrInt(Item.Downloaded)+'  ',1,2),' ');
      Indent:=Indent+3
    end;
    if bitset(CurrentUser.FileList[CurrentUser.CurList],9) then WriteDescription(Indent);
    Writeln(Listing);
    if bitset(CurrentUser.FileList[CurrentUser.CurList],0) then Writeln(Listing);
    Inc(FileCount)
  end;

  procedure WriteArea(Item: AreaRec);
  var
    Error: Word;
    F: File;
    Entries: array[1..15] of FileRec;
    Bytes: Word;
    I, BlockNumber, Backspaces, Processed: Integer;
  begin
    Area:=Item;
    Write(Txt1($766,Item.Name));
    Writeln(Listing,'');
    Writeln(Listing,'旼컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴커');
    Writeln(Listing,'� Area : '+Copy(Item.Name+blankline,1,41)+' �');
    Writeln(Listing,'읕컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴컴켸');
    I:=0;
    BlockNumber:=0;
    Processed:=0;
    Assign(F,Item.DataName+'.dir');
    Error:=ResetFile(F,1,2);
    Write(Processed);
    repeat
      BlockRead(F,Entries,SizeOf(Entries),Bytes);
      I:=0;
      if Bytes>0 then repeat
        Entry:=Entries[I+1];
        WriteEntry(Entry,I+1+BlockNumber*15);
        Inc(Processed);
        Inc(I)
      until (I*SizeOf(Entry)>=Bytes) or (I=15) or hungupon or xpressed;
      case Processed of
        0..9: for Backspaces:=1 to 1 do Write(#8);
        10..99: for Backspaces:=1 to 2 do Write(#8);
        100..999: for Backspaces:=1 to 3 do Write(#8);
        1000..9999: for Backspaces:=1 to 4 do Write(#8);
        10000..32767: for Backspaces:=1 to 5 do Write(#8)
      end;
      Write(Processed);
      Inc(BlockNumber)
    until (Bytes=0) or hungupon or xpressed;
    close(F)
  end;

  procedure WriteSection(Path: String);
  var
    I: Integer;
    F: File of AreaRec;
    Item: AreaRec;
    Error: Word;
    Spare: array[1..4172] of Byte;
  begin
    I:=0;
    Assign(F,Path);
    Error:=ResetFile(File(F),SizeOf(Item),2);
    if Error<>0 then begin
      close(F);
      LogError('Error %I reading area in HardCopyFileArea','','');
      Exit
    end;
    while (I<FileSize(F)) and not hungupon and not xpressed do begin
      Inc(I);
      Seek(F,I-1);
      Read(F,Item);
      if check_ACS(CurrentUser,StatusBaud,Setup.BBSNode,TimeLeft,Item.AccessCode) then WriteArea(Item)
    end;
    close(F)
  end;

  procedure WriteConference(Path: String);
  var
    Item: ConferenceRec;
    Count, I, Error, Spare: Integer;
    Interrupted: Boolean;
  begin
    if hungupon then Exit;
    Interrupted:=False;
    Count:=NumConfItems(Path);
    I:=0;
    while I<Count do begin
      if Interrupted and not hungupon then Exit;
      Error:=ReadConfItem(Item,I,Path);
      if (Item.DataType=2) and check_ACS(CurrentUser,StatusBaud,Setup.BBSNode,TimeLeft,Item.ReadAccess) then begin
        Writeln(Listing);
        Writeln(Listing);
        Writeln(Listing,'>>> Files in Conference ',Item.Name);
        Writeln(Listing);
        CurrentAreaPath:=Item.DataFile;
        WriteSection(Item.DataFile)
      end else if (Item.DataType=3) and check_ACS(CurrentUser,StatusBaud,Setup.BBSNode,TimeLeft,Item.ReadAccess) then
        WriteConference(Item.DataFile);
      Inc(I);
      Interrupted:=Interrupted or xpressed
    end
  end;

begin
  if not Setup.AllowMasterFile then Exit;
  FileCount:=0;
  Write(Txt($762));
  writestr(Txt($763)+'*');
  Mode:=UpCase(LastInput[1]);
  if (Length(LastInput)=0) or (Mode='Q') then Exit;
  case Mode of
    'C','M': begin
      Write(Txt($764));
      if not GetYN(True) then Exit
    end
  end;
  GetDate(Year,Month,Day,DayOfWeek);
  ArchiveName:=Copy(Setup.Acronym+'____',1,4);
  DatePart:=StrInt(Month);
  if Length(DatePart)=1 then DatePart:='0'+DatePart;
  ArchiveName:=ArchiveName+DatePart;
  DatePart:=StrInt(Day);
  if Length(DatePart)=1 then DatePart:='0'+DatePart;
  ArchiveName:=ArchiveName+DatePart;
  ListName:=ArchiveName+'.LST';
  ArchiveName:=ArchiveName+'.ZIP';
  if Setup.Temp_Dir[Length(Setup.Temp_Dir)]<>'\' then Setup.Temp_Dir:=Setup.Temp_Dir+'\';
  Assign(Listing,Setup.Temp_Dir+ListName);
  Rewrite(Listing);
  Writeln(Listing);
  case Mode of
    'A': Writeln(Listing,'<<<  '+systemname+' v'+'2.04'+' File Area Listing of ',ActiveArea.Name);
    'F': Writeln(Listing,'<<<  '+systemname+' v'+'2.04'+' File Section Listing of ',FileConfName);
    'C': Writeln(Listing,'<<<  '+systemname+' v'+'2.04'+' Conference File Listing');
    'M': Writeln(Listing,'<<<  '+systemname+' v'+'2.04'+' Master File Listing')
  end;
  Writeln(Listing,'<<<  '+Setup.LongName+' on '+datestr(now));
  Writeln(Listing);
  ListingStarted:=1;
  Write(Txt($762));
  case Mode of
    'A': WriteArea(ActiveArea);
    'F': WriteSection(CurrentFileConference.DataFile);
    'C': WriteConference(Setup.Conf_Dir+CurrentConferenceName);
    'M': if UpString(CurrentConferenceName)='CAE.CNF' then WriteConference(Setup.Conf_Dir+'cae.cnf')
         else begin
           WriteConference(Setup.Conf_Dir+'main.cnf');
           WriteConference(Setup.Conf_Dir+'xfer.cnf');
           WriteConference(Setup.Conf_Dir+'gfile.cnf');
           WriteConference(Setup.Conf_Dir+'private.cnf')
         end
  end;
  Writeln(Listing);
  Writeln(Listing,'>>> '+StrInt(FileCount)+' Files Processed');
  Writeln(Listing,'>>>  '+systemname+' v'+'2.04');
  TextClose(Listing);
  close(Listing);
  setarea(1);
  Write(Txt($768));
  CreateZip(Setup.Temp_Dir+ArchiveName,Setup.Temp_Dir+ListName);
  if not exist(Setup.Temp_Dir+ArchiveName) then begin
    Write(Txt1($76A,ActiveArea.XModemDir+ArchiveName));
    Sent:=DownloadFile('?',Setup.Temp_Dir,ListName)
  end else Sent:=DownloadFile('?',Setup.Temp_Dir,ArchiveName);
  Erase(Listing);
  killfile(Setup.Temp_Dir+ArchiveName);
  WriteSystemLog(15,8,FileConfName)
end;

procedure SearchArea(Path, Term: String; Mode: Char);
var
  AreaIndex: Integer;
  F: File of AreaRec;
  Error: Word;
  Entry: FileRec;
  Index: File;
  Entries: array[1..15] of FileRec;
  Count: Word;
  Stop: Boolean;
  I, Position: Integer;
  Found, Lines: Word;
  EntryMatches: Boolean;
begin
  Stop:=False;
  AreaIndex:=0;
  Assign(F,Path);
  Error:=ResetFile(File(F),SizeOf(ActiveArea),2);
  if Error<>0 then begin
    close(F);
    Exit
  end;
  while (AreaIndex<FileSize(F)) and not Stop and not hungupon and not xpressed do begin
    Lines:=0;
    EntryMatches:=False;
    Found:=0;
    Inc(AreaIndex);
    Seek(F,AreaIndex-1);
    Read(F,ActiveArea);
    if check_ACS(CurrentUser,StatusBaud,Setup.BBSNode,TimeLeft,ActiveArea.AccessCode) then begin
      Write(Txt5($64B,ActiveArea.Name,StrInt(AreaIndex),Term,'',''));
      I:=0;
      Assign(UploadData,ActiveArea.DataName+'.dir');
      Assign(Index,ActiveArea.DataName+'.dir');
      Error:=ResetFile(Index,1,2);
      Position:=0;
      repeat
        FillChar(Entries,SizeOf(Entries),0);
        BlockRead(Index,Entries,SizeOf(Entries),Count);
        I:=0;
        Stop:=False;
        if Count>0 then repeat
          Inc(Position);
          Entry:=Entries[I+1];
          case UpCase(Mode) of
            'I': EntryMatches:=not validfilename(Entry.FileName);
            'D': EntryMatches:=FindInText(ActiveArea.DataName+'.DES',Term,Entry.DescOffset,Entry.DescSize);
            'B': EntryMatches:=FindInText(ActiveArea.DataName+'.DES',Term,Entry.DescOffset,Entry.DescSize)
                   or DosNameMatches(Term,Entry.FileName) or (Pos(Term,UpString(Entry.FileName))>0);
            'F': EntryMatches:=DosNameMatches(Term,Entry.FileName) or (Pos(Term,UpString(Entry.FileName))>0);
            else EntryMatches:=FindInText(ActiveArea.DataName+'.DES',Term,Entry.DescOffset,Entry.DescSize)
                   or DosNameMatches(Term,Entry.FileName) or (Pos(Term,UpString(Entry.FileName))>0)
          end;
          if EntryMatches then begin
            if (Entry.DescLength+Lines>CurrentUser.DisplayLen-4) and (Lines>0) then begin
              DashLine;
              clearbreak;
              LastInput:=' ';
              writestr(Txt($642)+'*');
              case UpCase(LastInput[1]) of
                'Q': xpressed:=True;
                'Y','+': AddToBatch(False)
              end;
              Lines:=0
            end;
            if Lines=0 then ListHeader;
            Lines:=listfile(Position,Entry)+Lines;
            Inc(SearchMatches);
            Inc(Found)
          end;
          Inc(I)
        until (I>=Count div SizeOf(Entry)) or hungupon or NewscanAborted or xpressed
      until (Count=0) or xpressed or NewscanAborted or hungupon;
      close(Index);
      if Lines>0 then begin
        DashLine;
        clearbreak;
        LastInput:=' ';
        assignud;
        writestr(Txt($642)+'*');
        case UpCase(LastInput[1]) of
          'Q': xpressed:=True;
          'Y','+': AddToBatch(False)
        end
      end
    end
  end;
  close(F)
end;

procedure SearchConference(Path: ConferencePath; Term: String; Mode: Char);
var
  OriginalEntry, Entry: ConferenceRec;
  Count, I, Error, SpareWord: Integer;
  Interrupted: Boolean;
  Spare: array[1..830] of Byte;
  SavedEntry: ConferenceRec;
  SpareTail: array[1..6] of Byte;
begin
  Interrupted:=False;
  OriginalEntry:=SavedEntry;
  Count:=NumConfItems(Path);
  I:=0;
  while I<Count do begin
    if Interrupted and not hungupon and not NewscanAborted and not xpressed then Break;
    Error:=ReadConfItem(Entry,I,Path);
    clearbreak;
    UserBreak:=False;
    if (Entry.DataType=2) and check_ACS(CurrentUser,StatusBaud,Setup.BBSNode,TimeLeft,Entry.ReadAccess) then begin
      SavedEntry:=Entry;
      CurrentAreaPath:=SavedEntry.DataFile;
      SearchArea(SavedEntry.DataFile,Term,Mode)
    end else if (Entry.DataType=3) and check_ACS(CurrentUser,StatusBaud,Setup.BBSNode,TimeLeft,Entry.ReadAccess) then begin
      Write(Txt1($643,Entry.Name));
      if GetYN(True) then SearchConference(Entry.DataFile,Term,Mode)
    end;
    Inc(I);
    Interrupted:=Interrupted or xpressed or NewscanAborted
  end;
  SavedEntry:=OriginalEntry
end;

procedure SearchAll(Term: SearchText; Mode: Char; AllConferences: Boolean);
var
  Start: LongInt;
  SavedArea: AreaRec;
  OldArea: Integer;
begin
  Term:=UpString(trim(Term));
  Start:=now;
  SavedArea:=ActiveArea;
  OldArea:=CurArea;
  if not AllConferences then SearchArea(CurrentConfEntry.DataFile,Term,Mode)
  else
    if UpString(CurrentConferenceName)='CAE.CNF' then
      SearchConference(Setup.Conf_Dir+'cae.cnf',Term,Mode)
    else begin
      SearchConference(Setup.Conf_Dir+'xfer.cnf',Term,Mode);
      if not xpressed and not NewscanAborted then
        SearchConference(Setup.Conf_Dir+'main.cnf',Term,Mode);
      if not xpressed and not NewscanAborted then
        SearchConference(Setup.Conf_Dir+'gfile.cnf',Term,Mode);
      if not xpressed and not NewscanAborted then
        SearchConference(Setup.Conf_Dir+'private.cnf',Term,Mode)
    end;
  ActiveArea:=SavedArea;
  CurArea:=OldArea;
  assignud
end;

procedure FileSearch;
var
  Spare: Integer;
  SearchConferences: Boolean;
  UnusedBuffer: array[1..326] of Byte;
  Term: String[128];
  Mode: Char;
  AllConferences: Boolean;
  OldArea: Integer;

  procedure SearchMaster(UpperTerm: String; SearchMode: Char);
  var
    I, Position, Error, Found: Word;
    Entry: FileRec;
    UnusedFlag: Boolean;
    Entries: array[1..15] of FileRec;
    EntryMatches, Spare: Boolean;
    F: File;
    Count, Lines: Word;
    SpareTail: array[1..4] of Byte;
  begin
    UpperTerm:=UpString(UpperTerm);
    Lines:=0;
    Found:=0;
    Assign(UploadData,ActiveArea.dataname+'.dir');
    Assign(F,ActiveArea.dataname+'.dir');
    Error:=ResetFile(F,1,2);
    Position:=0;
    repeat
      FillChar(Entries,SizeOf(Entries),0);
      BlockRead(F,Entries,SizeOf(Entries),Count);
      I:=0;
      UnusedFlag:=False;
      if Count>0 then repeat
        Inc(Position);
        Entry:=Entries[I+1];
        case UpCase(SearchMode) of
          'D': EntryMatches:=FindInText(ActiveArea.dataname+'.DES',UpperTerm,Entry.DescOffset,Entry.DescSize);
          'B': EntryMatches:=FindInText(ActiveArea.dataname+'.DES',UpperTerm,Entry.DescOffset,Entry.DescSize)
                 or DosNameMatches(UpperTerm,Entry.FileName) or (Pos(UpperTerm,UpString(Entry.FileName))>0);
          'F': EntryMatches:=DosNameMatches(UpperTerm,Entry.FileName) or (Pos(UpperTerm,UpString(Entry.FileName))>0);
          'I': EntryMatches:=not validfilename(Entry.FileName);
          else EntryMatches:=FindInText(ActiveArea.dataname+'.DES',UpperTerm,Entry.DescOffset,Entry.DescSize)
                 or DosNameMatches(UpperTerm,Entry.FileName) or (Pos(UpperTerm,UpString(Entry.FileName))>0)
        end;
        if EntryMatches then begin
          if (Entry.DescLength+Lines>CurrentUser.DisplayLen-4) and (Lines>0) then begin
            DashLine;
            clearbreak;
            LastInput:=' ';
            writestr(Txt($642)+'*');
            case UpCase(LastInput[1]) of
              'Q': xpressed:=True;
              'Y','+': AddToBatch(False)
            end;
            Lines:=0
          end;
          if Lines=0 then ListHeader;
          Lines:=listfile(Position,Entry)+Lines;
          Inc(SearchMatches);
          Inc(Found)
        end;
        Inc(I)
      until (I>=Count div SizeOf(Entry)) or hungupon or xpressed
    until (Count=0) or xpressed or hungupon;
    close(F);
    if Lines>0 then begin
      DashLine;
      clearbreak;
      LastInput:=' ';
      writestr(Txt($642)+'*');
      case UpCase(LastInput[1]) of
        'Q': xpressed:=True;
        'Y','+': AddToBatch(False)
      end
    end
  end;

begin
  SearchMatches:=0;
  OldArea:=CurArea;
  Write(Txt($644));
  SearchConferences:=GetYN(True);
  if SearchConferences then begin
    Write(Txt($641));
    AllConferences:=GetYN(True)
  end else AllConferences:=False;
  writestr(Txt($645)+'*');
  Mode:=UpCase(LastInput[1]);
  if Length(LastInput)=0 then Mode:='B';
  if Mode='Q' then Exit;
  writestr(Txt($647)+'*');
  if Length(LastInput)=0 then Exit;
  Term:=LastInput;
  MasterSearchFlag:=False;
  xpressed:=False;
  if not SearchConferences then begin
    Write(Txt1($649,Term));
    SearchMaster(UpString(Term),Mode)
  end else begin
    SearchAll(UpString(Term),Mode,AllConferences);
    Write(Txt($64C));
    setarea(OldArea)
  end
end;

begin
end.
