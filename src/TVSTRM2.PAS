{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit TVSTRM2;

{Uses the stream and collection interfaces from Borland's Objects unit.}

interface

uses Objects, FILEXIST, Vars;

type
  PQVal = ^TQVal;
  TQVal = object(TObject)
    Name : String[30];
    QvalMsgCon : LongInt;
    QvalXferCon : LongInt;
    QvalFlags : LongInt;
    QvalLvl : Integer;
    QvalNote : String[30];
    constructor Load(var S : TStream);
    procedure Store(var S : TStream);
  end;
  PQValCollection = ^TQValCollection;
  TQValCollection = object(TCollection)
  end;
  TQValAction = procedure(var Q : PQVal; Index : Word);

procedure ListQVals(var Action : TQValAction);
function QValAt(Index : Word; var Q : PQVal) : Boolean;
function FindQVal(Name : String; var Q : PQVal) : Boolean;

const
  RQVal : TStreamRec = (
    ObjType: 21001;
    VmtLink: Ofs(TypeOf(TQVal)^);
    Load: @TQVal.Load;
    Store: @TQVal.Store);
  RQValCollection : TStreamRec = (
    ObjType: 21002;
    VmtLink: Ofs(TypeOf(TQValCollection)^);
    Load: @TQValCollection.Load;
    Store: @TQValCollection.Store);

var
  QValRegistered : Boolean;  { Q val registered flag }
  QValCollection : PQValCollection;  { Q val collection in TVSTRM2 }

implementation

constructor TQVal.Load(var S : TStream);
begin
  S.Read(Name, SizeOf(Name));
  S.Read(QvalMsgCon, SizeOf(QvalMsgCon));
  S.Read(QvalXferCon, SizeOf(QvalXferCon));
  S.Read(QvalFlags, SizeOf(QvalFlags));
  S.Read(QvalLvl, SizeOf(QvalLvl));
  S.Read(QvalNote, SizeOf(QvalNote));
end;

{ Write output for TQVal. }
procedure TQVal.Store(var S : TStream);
begin
  S.Write(Name, SizeOf(Name));
  S.Write(QvalMsgCon, SizeOf(QvalMsgCon));
  S.Write(QvalXferCon, SizeOf(QvalXferCon));
  S.Write(QvalFlags, SizeOf(QvalFlags));
  S.Write(QvalLvl, SizeOf(QvalLvl));
  S.Write(QvalNote, SizeOf(QvalNote));
end;

{$F-}
{ Call RegisterType from RegisterQVal. }
procedure RegisterQVal;
begin
  RegisterType(RQVal);
  RegisterType(RQValCollection);
end;

{$F+}

{ List q vals using qval.dat. }
procedure ListQVals(var Action : TQValAction);
var
  S : TBufStream;
  FileName : FNameStr;  { File name for ListQVals }
  I : Word;
  Found : Boolean;  { Indicates a matching entry }
  Q : PQVal;  { Result of PQVal }
begin
  if not QValRegistered then begin
    RegisterQVal;
    QValRegistered := True;
  end;
  FileName := Setup.Data_Dir + 'qval.dat';
  Found := False;
  if Exist(FileName) then begin
    S.Init(FileName, stOpenRead, 512);
    QValCollection := New(PQValCollection, Init(10,10));
    QValCollection := PQValCollection(S.Get);
    S.Done;
    I := 0;
    while I < QValCollection^.Count do begin
      Q := PQVal(QValCollection^.At(I));
      Action(Q, I);
      Inc(I)
    end;
    FreeMem(QValCollection, SizeOf(TQValCollection));
  end;
end;

{ Read the quick validation entry at the selected position. }
function QValAt(Index : Word; var Q : PQVal) : Boolean;
var
  S : TBufStream;
  FileName : FNameStr;  { File name for QValAt }
  Found : Boolean;  { Indicates a matching entry }
begin
  if not QValRegistered then begin
    RegisterQVal;
    QValRegistered := True;
  end;
  Found := False;
  FileName := Setup.Data_Dir + 'qval.dat';
  if Exist(FileName) then begin
    S.Init(FileName, stOpenRead, 512);
    QValCollection := New(PQValCollection, Init(10,10));
    QValCollection := PQValCollection(S.Get);
    S.Done;
    Q := PQVal(QValCollection^.At(Index));
    Found := True;
    FreeMem(QValCollection, SizeOf(TQValCollection));
  end;
  QValAt := Found;
end;

{ Locate a matching quick validation entry. }
function FindQVal(Name : String; var Q : PQVal) : Boolean;
var
  S : TBufStream;
  FileName : FNameStr;  { File name for FindQVal }
  I : Integer;
  Found : Boolean;  { Indicates a matching entry }
  Item : PQVal;  { Item from PQVal }

  {$F-}
  { Convert letters in the supplied string to uppercase. }
  function upstring (s:String):String;
  var cnt:word;
  begin
    for cnt:=1 to length(s) do s[cnt]:=upcase(s[cnt]);
    upstring:=s
  end;
  {$F+}

begin
  if not QValRegistered then begin
    RegisterQVal;
    QValRegistered := True;
  end;
  Found := False;
  FileName := Setup.Data_Dir + 'qval.dat';
  if Exist(FileName) then begin
    S.Init(FileName, stOpenRead, 512);
    QValCollection := New(PQValCollection, Init(10,10));
    QValCollection := PQValCollection(S.Get);
    S.Done;
    I := 0;
    while I < QValCollection^.Count do begin
      Item := PQVal(QValCollection^.At(I));
      if upstring(Item^.Name) = upstring(Name) then begin
        Q := PQVal(QValCollection^.At(I));
        Found := True
      end;
      Inc(I)
    end;
    FreeMem(QValCollection, SizeOf(TQValCollection));
  end;
  FindQVal := Found;
end;

end.
