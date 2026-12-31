{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit TOP10;
{Developed from Forum TOP10.PAS's top poster list. Celerity stores separate
 categories of ten entries using its documented TopTenRec.}

interface

uses Records, Vars, SUBS1, TITLEPG, GENSUBS, LANGTEXT;

type
  TopTenList = array[1..11] of TopTenRec;

procedure ReadTopTen(Category: Byte; var Entries: TopTenList);
procedure SaveTopTen(Category: Byte; Entries: TopTenList);
procedure ClearTopTen(Category: Byte);
procedure UpdateTopTen(Category: Byte);
procedure ShowTopTen(Category: Byte);

implementation

{ Read top ten using topten.dat. }
procedure ReadTopTen(Category: Byte; var Entries: TopTenList);
var
  F: File of TopTenRec;  { File opened using Setup.Data_Dir }
  C1, Position: Byte;  { C1 and position for ReadTopTen }
begin
  Assign(F,Setup.Data_Dir+'topten.dat');
  Reset(F);
  C1:=0;
  for Position:=(Category-1)*10+1 to Category*10 do begin
    Inc(C1);
    Seek(F,Position-1);
    Read(F,Entries[C1])
  end;
  close(F)
end;

{ Save top ten using topten.dat. }
procedure SaveTopTen(Category: Byte; Entries: TopTenList);
var
  F: File of TopTenRec;  { File opened using Setup.Data_Dir }
  C1, Position: Byte;  { C1 and position for SaveTopTen }
begin
  Assign(F,Setup.Data_Dir+'topten.dat');
  Reset(F);
  C1:=0;
  for Position:=(Category-1)*10+1 to Category*10 do begin
    Inc(C1);
    Seek(F,Position-1);
    Entries[C1].Code:=Category;
    Write(F,Entries[C1])
  end;
  close(F)
end;

{ Clear top ten and update Name. }
procedure ClearTopTen(Category: Byte);
var
  C1: Byte;  { Index into Entries }
  Entries: TopTenList;  { Entries for ClearTopTen }
begin
  for C1:=1 to 11 do with Entries[C1] do begin
    Name:='Nobody';
    KUp:=0;
    KDn:=0;
    NumUp:=0;
    NumDn:=0;
    Posts:=0;
    Code:=Code
  end;
  SaveTopTen(Category,Entries)
end;

{ Update top ten and update L_Pos. }
procedure UpdateTopTen(Category: Byte);
var
  L_Pos, C1: Byte;  { L position and c1 for UpdateTopTen }
  Entries: TopTenList;  { Entries for UpdateTopTen }
begin
  ReadTopTen(Category,Entries);
  L_Pos:=255;
  for C1:=1 to 10 do
    if Entries[C1].Name=CurrentUser.Handle then begin
      for L_Pos:=C1 to 10 do Entries[L_Pos]:=Entries[L_Pos+1];
      Entries[10].Name:='Nobody';
      Entries[10].KUp:=0;
      Entries[10].KDn:=0;
      Entries[10].NumUp:=0;
      Entries[10].NumDn:=0;
      Entries[10].Posts:=0;
      Entries[10].Code:=Category
    end;
  if L_Pos<>255 then SaveTopTen(Category,Entries);

  if CurrentUser.Level>=Setup.TopTenExempt then Exit;
  L_Pos:=0;
  C1:=0;
  repeat
    Inc(C1);
    case Category of
      1: if CurrentUser.Posts_all>Entries[C1].Posts then L_Pos:=C1;
      2: if CurrentUser.Posts_all-CurrentUser.Posts_Month>Entries[C1].Posts then L_Pos:=C1;
      3: if Entries[C1].KUp<CurrentUser.UpBytes_All then L_Pos:=C1;
      4: if CurrentUser.UpBytes_All-CurrentUser.UpBytes_Month>Entries[C1].KUp then L_Pos:=C1;
      5: if Entries[C1].KDn<CurrentUser.DnBytes_All then L_Pos:=C1;
      6: if CurrentUser.DnBytes_All-CurrentUser.DnBytes_Month>Entries[C1].KDn then L_Pos:=C1
    end
  until (C1=10) or (L_Pos>0);

  if L_Pos=0 then Exit;
  for C1:=10 downto L_Pos do Entries[C1+1]:=Entries[C1];
  with Entries[L_Pos] do begin
    Name:=CurrentUser.Handle;
    if Code=4 then KUp:=CurrentUser.UpBytes_All-CurrentUser.UpBytes_Month
    else KUp:=CurrentUser.UpBytes_All;
    if Code=6 then KDn:=CurrentUser.DnBytes_All-CurrentUser.DnBytes_Month
    else KDn:=CurrentUser.DnBytes_All;
    if Code=4 then NumUp:=CurrentUser.Uploads_All-CurrentUser.Uploads_Month
    else NumUp:=CurrentUser.Uploads_All;
    if Code=6 then NumDn:=CurrentUser.Dnloads_all-CurrentUser.Dnloads_Month
    else NumDn:=CurrentUser.Dnloads_all;
    if Code=2 then Posts:=CurrentUser.Posts_all-CurrentUser.Posts_Month
    else Posts:=CurrentUser.Posts_all
  end;
  Entries[L_Pos].Code:=Category;
  SaveTopTen(Category,Entries)
end;

{ Show top ten using ReadTopTen. }
procedure ShowTopTen(Category: Byte);
var
  Entries: TopTenList;  { Entries for ShowTopTen }
  C1: Byte;  { Index into Entries }
begin
  if not Setup.UseTopTen then Exit;
  if CurrentUser.SkipTopTen and Setup.UserTopTenDisable then Exit;
  ReadTopTen(Category,Entries);
  case Category of
    1: Write(Txt(3800));
    2: Write(Txt(3802));
    3: Write(Txt(3804));
    4: Write(Txt(3806));
    5: Write(Txt(3808));
    6: Write(Txt(3810))
  end;
  for C1:=1 to 5 do with Entries[C1] do
    case Code of
      1: Write(Txt5(3812,StrInt(C1),Name,StrInt(Posts),'',''));
      2: Write(Txt5(3814,StrInt(C1),Name,StrInt(Posts),'',''));
      3: Write(Txt5(3816,StrInt(C1),Name,StrInt(NumUp),strlong(KUp),strlong(KUp div 1024)));
      4: Write(Txt5(3818,StrInt(C1),Name,StrInt(NumUp),strlong(KUp),strlong(KUp div 1024)));
      5: Write(Txt5(3820,StrInt(C1),Name,StrInt(NumDn),strlong(KDn),strlong(KDn div 1024)));
      6: Write(Txt5(3822,StrInt(C1),Name,StrInt(NumDn),strlong(KDn),strlong(KDn div 1024)))
    end;
  Write(Txt(3824))
end;

begin
end.
