{ Master file list generation. }
{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit FILELIST;

interface

type
  SearchText = String[80];
  ConferencePath = String[79];

var
  SearchMatches: Word;  { Search matches in FILELIST }

procedure MasterList;
procedure SearchArea(Path, Term: String; Mode: Char);
procedure SearchConference(Path: ConferencePath; Term: String; Mode: Char);
procedure SearchAll(Term: SearchText; Mode: Char; AllConferences: Boolean);
procedure FileSearch;

implementation

uses Dos, Records, Vars, MAINCORE, LANGTEXT, GENSUBS, SUBS1, FILEAREA, MSGBASE, XFERUTIL, ACS, PROTOCOL, ARCLIST,
     CALLOG, StatMenu;


{ Access CAE.CNF and cae.cnf. }
procedure MasterList;
var
  ArchiveName, ListName, DatePart: String[15];  { Archive name, list name and date part for MasterList }
  UnusedDate: array[1..6] of Byte;  { Reserved storage }
  Day, Month, Year, DayOfWeek: Word;  { Day, month, year and day of week for MasterList }
  Sent: Boolean;  { Sent from DownloadFile }
  Area: AreaRec;  { Working AreaRec record }
  Entry: FileRec;  { Working FileRec record }
  ListingStarted: Word;  { Listing started for MasterList }
  SpareWords: array[1..2] of Word;  { Spare words table for MasterList }
  Listing: Text;  { File opened using Setup.Temp_Dir }
  FileCount: Integer;  { File count for MasterList }
  SpareMode: Word;  { Spare mode for MasterList }
  Mode: Char;  { Mode for MasterList }

  { Write description and update Error. }
  procedure WriteDescription(Indent: Word);
  type
    DescriptionHeader = packed record
      Reserved: array[1..4] of Byte;  { +0x00 Reserved space in DescriptionHeader }
      Bytes: LongInt;  { +0x04 Bytes in DescriptionHeader }
      Flags: Byte  { +0x08 Flags in DescriptionHeader }
    end;
  var
    I, J, Unused, Count: Word;  { I, j, unused and count for WriteDescription }
    Buffer: array[1..512] of Char;  { Data read from F }
    F: File;  { File opened using Area.DataName }
    Header: DescriptionHeader;  { Data read from F }
    Error: Byte;  { Error from ResetFile }
    Remaining, Requested: LongInt;  { Remaining and requested for WriteDescription }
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

  { Write entry. }
  procedure WriteEntry(Item: FileRec; Number: Integer);
  var
    Dot: Byte;  { Dot for WriteEntry }
    Value: String[15];  { Data written to Listing }
    Available: Boolean;  { Available flag for WriteEntry }
    KBytes: LongInt;  { K bytes for WriteEntry }
    Spare: Word;  { Spare for WriteEntry }
    Indent: Word;  { Indent for WriteEntry }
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

  { Write area using BlockRead. }
  procedure WriteArea(Item: AreaRec);
  var
    Error: Word;  { Error from ResetFile }
    F: File;  { File opened using Item.DataName }
    Entries: array[1..15] of FileRec;  { Data read from F }
    Bytes: Word;  { Bytes for WriteArea }
    I, BlockNumber, Backspaces, Processed: Integer;  { I, block number, backspaces and processed for WriteArea }
  begin
    Area:=Item;
    Write(Txt1(1894,Item.Name));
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

  { Write section and update Error. }
  procedure WriteSection(Path: String);
  var
    I: Integer;
    F: File of AreaRec;  { File opened using Path }
    Item: AreaRec;  { Data read from F }
    Error: Word;  { Error from ResetFile }
    Spare: array[1..4172] of Byte;  { Spare table for WriteSection }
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

  { Write conference and update Interrupted. }
  procedure WriteConference(Path: String);
  var
    Item: ConferenceRec;  { Working ConferenceRec record }
    Count, I, Error, Spare: Integer;  { Count, i, error and spare for WriteConference }
    Interrupted: Boolean;  { Interrupted flag for WriteConference }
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
  Write(Txt(1890));
  writestr(Txt(1891)+'*');
  Mode:=UpCase(LastInput[1]);
  if (Length(LastInput)=0) or (Mode='Q') then Exit;
  case Mode of
    'C','M': begin
      Write(Txt(1892));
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
  Write(Txt(1890));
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
  Write(Txt(1896));
  CreateZip(Setup.Temp_Dir+ArchiveName,Setup.Temp_Dir+ListName);
  if not exist(Setup.Temp_Dir+ArchiveName) then begin
    Write(Txt1(1898,ActiveArea.XModemDir+ArchiveName));
    Sent:=DownloadFile('?',Setup.Temp_Dir,ListName)
  end else Sent:=DownloadFile('?',Setup.Temp_Dir,ArchiveName);
  Erase(Listing);
  killfile(Setup.Temp_Dir+ArchiveName);
  WriteSystemLog(15,8,FileConfName)
end;

{ Search area and update Stop. }
procedure SearchArea(Path, Term: String; Mode: Char);
var
  AreaIndex: Integer;  { Record position for F }
  F: File of AreaRec;  { File opened using Path }
  Error: Word;  { Error from ResetFile }
  Entry: FileRec;  { Working FileRec record }
  Index: File;  { File opened using ActiveArea.DataName }
  Entries: array[1..15] of FileRec;  { Data read from Index }
  Count: Word;  { Count for SearchArea }
  Stop: Boolean;  { Stop flag for SearchArea }
  I, Position: Integer;  { I and position for SearchArea }
  Found, Lines: Word;  { Found and lines for SearchArea }
  EntryMatches: Boolean;  { Entry matches from FindInText }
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
      Write(Txt5(1611,ActiveArea.Name,StrInt(AreaIndex),Term,'',''));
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
              writestr(Txt(1602)+'*');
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
        writestr(Txt(1602)+'*');
        case UpCase(LastInput[1]) of
          'Q': xpressed:=True;
          'Y','+': AddToBatch(False)
        end
      end
    end
  end;
  close(F)
end;

{ Search conference and update Interrupted. }
procedure SearchConference(Path: ConferencePath; Term: String; Mode: Char);
var
  OriginalEntry, Entry: ConferenceRec;  { Working ConferenceRec record }
  Count, I, Error, SpareWord: Integer;  { Count, i, error and spare word for SearchConference }
  Interrupted: Boolean;  { Interrupted flag for SearchConference }
  Spare: array[1..830] of Byte;  { Spare table for SearchConference }
  SavedEntry: ConferenceRec;  { Working ConferenceRec record }
  SpareTail: array[1..6] of Byte;  { Spare tail table for SearchConference }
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
      Write(Txt1(1603,Entry.Name));
      if GetYN(True) then SearchConference(Entry.DataFile,Term,Mode)
    end;
    Inc(I);
    Interrupted:=Interrupted or xpressed or NewscanAborted
  end;
  SavedEntry:=OriginalEntry
end;

{ Search all and update Term. }
procedure SearchAll(Term: SearchText; Mode: Char; AllConferences: Boolean);
var
  Start: LongInt;  { Start for SearchAll }
  SavedArea: AreaRec;  { Working AreaRec record }
  OldArea: Integer;  { Old area for SearchAll }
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

{ Update SearchMatches and OldArea during FileSearch. }
procedure FileSearch;
var
  Spare: Integer;  { Spare for FileSearch }
  SearchConferences: Boolean;  { Search conferences from GetYN }
  UnusedBuffer: array[1..326] of Byte;  { Reserved storage }
  Term: String[128];  { Term for FileSearch }
  Mode: Char;  { Mode for FileSearch }
  AllConferences: Boolean;  { All conferences from GetYN }
  OldArea: Integer;  { Old area for FileSearch }

  { Search master and update UpperTerm. }
  procedure SearchMaster(UpperTerm: String; SearchMode: Char);
  var
    I, Position, Error, Found: Word;  { I, position, error and found for SearchMaster }
    Entry: FileRec;  { Working FileRec record }
    UnusedFlag: Boolean;  { Reserved storage }
    Entries: array[1..15] of FileRec;  { Data read from F }
    EntryMatches, Spare: Boolean;  { Entry matches and spare flag for SearchMaster }
    F: File;  { File opened using ActiveArea.dataname }
    Count, Lines: Word;  { Count and lines for SearchMaster }
    SpareTail: array[1..4] of Byte;  { Spare tail table for SearchMaster }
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
            writestr(Txt(1602)+'*');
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
      writestr(Txt(1602)+'*');
      case UpCase(LastInput[1]) of
        'Q': xpressed:=True;
        'Y','+': AddToBatch(False)
      end
    end
  end;

begin
  SearchMatches:=0;
  OldArea:=CurArea;
  Write(Txt(1604));
  SearchConferences:=GetYN(True);
  if SearchConferences then begin
    Write(Txt(1601));
    AllConferences:=GetYN(True)
  end else AllConferences:=False;
  writestr(Txt(1605)+'*');
  Mode:=UpCase(LastInput[1]);
  if Length(LastInput)=0 then Mode:='B';
  if Mode='Q' then Exit;
  writestr(Txt(1607)+'*');
  if Length(LastInput)=0 then Exit;
  Term:=LastInput;
  MasterSearchFlag:=False;
  xpressed:=False;
  if not SearchConferences then begin
    Write(Txt1(1609,Term));
    SearchMaster(UpString(Term),Mode)
  end else begin
    SearchAll(UpString(Term),Mode,AllConferences);
    Write(Txt(1612));
    setarea(OldArea)
  end
end;

begin
end.
