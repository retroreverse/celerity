{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit TVSTRM1;

{Uses the stream and collection interfaces from Borland's Objects unit.}

interface

uses Objects, FILEXIST, Vars;

type
  PAccess = ^TAccess;
  TAccess = object(TObject)
    Name : String[30];
    MaxLevel : Integer;
    MinLevel : Integer;
    Access24 : Integer;
    Access26 : Integer;
    Access28 : Integer;
    Access2A : Integer;
    Flags : LongInt;
    Access30 : Integer;
    Access32 : Integer;
    constructor Load(var S : TStream);
    procedure Store(var S : TStream);
  end;
  PAccessCollection = ^TAccessCollection;
  TAccessCollection = object(TCollection)
  end;

procedure RegisterAccess;
function FindAccess(Level : Word; var A : PAccess) : Boolean;

const
  RAccess : TStreamRec = (
    ObjType: 10001;
    VmtLink: Ofs(TypeOf(TAccess)^);
    Load: @TAccess.Load;
    Store: @TAccess.Store);
  RAccessCollection : TStreamRec = (
    ObjType: 10002;
    VmtLink: Ofs(TypeOf(TAccessCollection)^);
    Load: @TAccessCollection.Load;
    Store: @TAccessCollection.Store);

var
  AccessRegistered : Boolean;  { Access registered flag }
  AccessCollection : PAccessCollection;  { Access collection in TVSTRM1 }

implementation

constructor TAccess.Load(var S : TStream);
begin
  S.Read(Name, SizeOf(Name));
  S.Read(MaxLevel, SizeOf(MaxLevel));
  S.Read(MinLevel, SizeOf(MinLevel));
  S.Read(Access24, SizeOf(Access24));
  S.Read(Access26, SizeOf(Access26));
  S.Read(Access28, SizeOf(Access28));
  S.Read(Access2A, SizeOf(Access2A));
  S.Read(Flags, SizeOf(Flags));
  S.Read(Access30, SizeOf(Access30));
  S.Read(Access32, SizeOf(Access32));
end;

{ Write output for TAccess. }
procedure TAccess.Store(var S : TStream);
begin
  S.Write(Name, SizeOf(Name));
  S.Write(MaxLevel, SizeOf(MaxLevel));
  S.Write(MinLevel, SizeOf(MinLevel));
  S.Write(Access24, SizeOf(Access24));
  S.Write(Access26, SizeOf(Access26));
  S.Write(Access28, SizeOf(Access28));
  S.Write(Access2A, SizeOf(Access2A));
  S.Write(Flags, SizeOf(Flags));
  S.Write(Access30, SizeOf(Access30));
  S.Write(Access32, SizeOf(Access32));
end;

{ Call RegisterType from RegisterAccess. }
procedure RegisterAccess;
begin
  RegisterType(RAccess);
  RegisterType(RAccessCollection);
end;

{ Look up the requested access entry. }
function FindAccess(Level : Word; var A : PAccess) : Boolean;
var
  S : TBufStream;
  FileName : FNameStr;  { File name for FindAccess }
  I : Word;
  Found : Boolean;  { Indicates a matching entry }
begin
  if not AccessRegistered then begin
    RegisterAccess;
    AccessRegistered := True;
  end;
  FileName := Setup.Data_Dir + 'access.dat';
  Found := False;
  if Exist(FileName) then begin
    S.Init(FileName, stOpenRead, 512);
    AccessCollection := New(PAccessCollection, Init(10,10));
    AccessCollection := PAccessCollection(S.Get);
    S.Done;
    I := 0;
    while (I < AccessCollection^.Count) and not Found do begin
      A := PAccess(AccessCollection^.At(I));
      if (Level >= A^.MinLevel) and (Level <= A^.MaxLevel) then
        Found := True;
      Inc(I)
    end;
    FreeMem(AccessCollection, SizeOf(TAccessCollection));
  end;
  FindAccess := Found;
end;

end.
