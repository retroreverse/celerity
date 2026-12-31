{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit ONELINER;
{One-liners and graffiti, using the disk record from Celerity RECORDS.PAS.}

interface

uses Records;

procedure ShowOneLinerAuthor(Entry: OneLinerRec);
procedure ShowOneLiner(Number: Integer; ShowAuthor: Boolean);
procedure AddOneLiner;
procedure DeleteOneLiner;
procedure ListOneLiners;
procedure PurgeOneLiners;
procedure RandomOneLiner;
procedure InitializeOneLiners;
procedure GraffitiWall;

implementation

uses Vars, CALLOG, SUBS1, GENSUBS, MAINCORE, LANGTEXT;

{ Show one liner author using datestr. }
procedure ShowOneLinerAuthor(Entry: OneLinerRec);
begin
  Write(Txt5(3200,Entry.Author,Entry.Origin,
    datestr(Entry.When),timestr(Entry.When),''))
end;

{ Show one liner using Oneliner.dat. }
procedure ShowOneLiner(Number: Integer; ShowAuthor: Boolean);
var
  Entry: OneLinerRec;  { Data read from F }
  F: File of OneLinerRec;  { File opened using Setup.Data_Dir }
  Error, Reserved: Integer;  { Error and reserved for ShowOneLiner }
begin
  Assign(F,Setup.Data_Dir+'Oneliner.dat');
  Reset(F);
  Error:=IOResult;
  if Error<>0 then begin
    close(F);
    Exit
  end;
  if Number<1 then begin
    writestr(Txt(3202)+'*');
    Number:=valu(LastInput);
    if Number<1 then begin
      close(F);
      Exit
    end
  end;
  if Number>FileSize(F) then begin
    Write(Txt(3204));
    close(F);
    Exit
  end;
  Seek(F,Number-1);
  Read(F,Entry);
  close(F);
  if ShowAuthor then ShowOneLinerAuthor(Entry);
  Write(Txt1(3206,Entry.Line));
  if not CurrentUser.UseFloatPrompt then Write(Txt($C88))
end;

{ Access oneliner.dat. }
procedure RandomOneLiner;
var
  Entry: OneLinerRec;  { Working OneLinerRec record }
  F: File of OneLinerRec;  { File opened using Setup.Data_Dir }
  Error, Count: Integer;  { Error and count for RandomOneLiner }
begin
  Randomize;
  if not Setup.UseRumor then Exit;
  Assign(F,Setup.Data_Dir+'oneliner.dat');
  Reset(F);
  Count:=FileSize(F);
  close(F);
  Error:=IOResult;
  if Error<>0 then Exit;
  ShowOneLiner(Random(Count)+1,False)
end;

{ Add one liner using Oneliner.dat. }
procedure AddOneLiner;
var
  Entry: OneLinerRec;  { Data written to F }
  F: File of OneLinerRec;  { File opened using Setup.Data_Dir }
begin
  Write(Txt(3210));
  InputLimit:=78;
  writestr(Txt(3212)+'*');
  if Length(LastInput)<5 then Exit;
  if Pos('|9',LastInput)>0 then begin
    Write(Txt(3216));
    Exit
  end;
  Entry.Line:=LastInput;
  Entry.When:=now;
  Entry.Author:=OnlineName;
  Entry.Origin:=Setup.ShortName;
  Write(Txt1(3218,Entry.Line));
  if not GetYN(True) then Exit;
  WriteSystemLog(6,1,Entry.Line);
  Assign(F,Setup.Data_Dir+'Oneliner.dat');
  Reset(F);
  if IOResult<>0 then Rewrite(F);
  Seek(F,FileSize(F));
  Write(F,Entry);
  close(F)
end;

{ Delete one liner using oneliner.dat. }
procedure DeleteOneLiner;
var
  Entry: OneLinerRec;  { Data read from F }
  F: File of OneLinerRec;  { File opened using Setup.Data_Dir }
  I, Number: Integer;  { I and number for DeleteOneLiner }
begin
  repeat
    writestr(Txt(3220)+'*');
    if LastInput[1]='?' then ListOneLiners
  until (LastInput<>'?') or hungupon;
  Number:=valu(LastInput);
  if (UpCase(LastInput[1])='Q') or (LastInput='') then Exit;
  if Number<1 then Exit;
  Assign(F,Setup.Data_Dir+'oneliner.dat');
  Reset(F);
  if IOResult<>0 then begin
    close(F);
    Exit
  end;
  if Number>FileSize(F) then begin
    Write(Txt(3204));
    close(F);
    Exit
  end;
  Seek(F,Number-1);
  Read(F,Entry);
  if not issysop(13) and (Entry.Author<>OnlineName) then begin
    Write(Txt(3222));
    close(F);
    Exit
  end;
  ShowOneLinerAuthor(Entry);
  Write(Txt1(3224,Entry.Line));
  if GetYN(True) then begin
    WriteSystemLog(6,2,Entry.Line);
    for I:=Number to FileSize(F) do begin
      Seek(F,I);
      Read(F,Entry);
      Seek(F,I-1);
      Write(F,Entry)
    end;
    Seek(F,FileSize(F)-1);
    Truncate(F);
    Write(Txt(3226))
  end;
  close(F)
end;

{ List one liners using oneliner.dat. }
procedure ListOneLiners;
var
  I, Count, First, Last: Integer;  { I, count, first and last for ListOneLiners }
  F: File of OneLinerRec;  { File opened using Setup.Data_Dir }
  ShowAuthor: Boolean;  { Show author flag for ListOneLiners }
begin
  WriteSystemLog(6,3,'');
  Write(Txt(3228));
  Assign(F,Setup.Data_Dir+'oneliner.dat');
  Reset(F);
  if IOResult<>0 then begin
    close(F);
    Exit
  end;
  Count:=FileSize(F);
  close(F);
  parserange(Count,First,Last);
  ShowAuthor:=False;
  if Last=0 then Exit;
  AbortOutput:=False;
  for I:=First to Last do begin
    Write(Txt1(3230,StrInt(I)));
    ShowOneLiner(I,ShowAuthor);
    Write(Txt(3232))
  end;
  Write(Txt(3234))
end;

{ Access oneliner.dat. }
procedure PurgeOneLiners;
var
  I, J: Integer;
  F: File of OneLinerRec;  { File opened using Setup.Data_Dir }
  Entry: OneLinerRec;  { Data read from F }
  BeforeDate: LongInt;  { Before date from GetScanDate }
begin
  WriteSystemLog(6,4,'');
  Write(Txt(3236));
  BeforeDate:=GetScanDate(now-$A00000);
  Write(Txt1(3238,datestr(BeforeDate)));
  if not GetYN(True) then Exit;
  Assign(F,Setup.Data_Dir+'oneliner.dat');
  Reset(F);
  for I:=FileSize(F) downto 0 do begin
    Seek(F,I);
    Read(F,Entry);
    if Entry.When<BeforeDate then begin
      for J:=I+1 to FileSize(F) do begin
        Seek(F,J);
        Read(F,Entry);
        Seek(F,J-1);
        Write(F,Entry)
      end;
      Seek(F,FileSize(F)-1);
      Truncate(F)
    end
  end;
  close(F)
end;

{ Initialize one liners using Oneliner.dat. }
procedure InitializeOneLiners;
var
  F: File of OneLinerRec;  { File opened using Setup.Data_Dir }
  Entry: OneLinerRec;  { Data written to F }
  Error: Integer;  { Error status }
begin
  Assign(F,Setup.Data_Dir+'Oneliner.dat');
  Reset(F);
  Error:=IOResult;
  if Error<>0 then begin
    Rewrite(F);
    Entry.Author:='System';
    Entry.Line:='|1Hit |5[|6R|5] |1to define a one-liner!';
    Entry.When:=now;
    Entry.Origin:=Setup.ShortName;
    Write(F,Entry)
  end;
  close(F)
end;

{ Access Graffiti.dat. }
procedure GraffitiWall;
var
  Entry: OneLinerRec;  { Data written to F }
  F: File of OneLinerRec;  { File opened using Setup.Data_Dir }
  Error, I: Integer;  { Error and i for GraffitiWall }
begin
  Assign(F,Setup.Data_Dir+'Graffiti.dat');
  Reset(F);
  Error:=IOResult;
  if Error=2 then begin
    Rewrite(F);
    Entry.Line:='Wow!  A blank wall to write upon...';
    Entry.When:=now;
    Entry.Author:=Setup.ShortName;
    Entry.Origin:=Setup.ShortName;
    Write(F,Entry);
    Error:=0
  end;
  if Error<>0 then begin
    close(F);
    Exit
  end;
  if Lo(Setup.HeaderFormat)<FileSize(F) then I:=FileSize(F)-(Lo(Setup.HeaderFormat)+1)
  else I:=0;
  repeat
    Seek(F,I);
    Read(F,Entry);
    Write(Txt2(3532,Entry.Author,Entry.Line));
    Inc(I)
  until I=FileSize(F);
  close(F);
  Write(Txt(3533));
  if not GetYN(False) then Exit;
  Write(Txt(3534));
  InputLimit:=Hi(Setup.HeaderFormat);
  writestr(Txt1(3535,StrInt(Hi(Setup.HeaderFormat)))+'*');
  if Length(LastInput)<5 then Exit;
  if Pos('|9',LastInput)>0 then begin
    Write(Txt(3216));
    Exit
  end;
  Entry.Line:=LastInput;
  Entry.When:=now;
  Entry.Author:=OnlineName;
  Entry.Origin:=Setup.ShortName;
  Write(Txt1(3536,Entry.Line));
  if not GetYN(True) then Exit;
  WriteSystemLog(6,5,Entry.Line);
  Assign(F,Setup.Data_Dir+'Graffiti.dat');
  Reset(F);
  if IOResult<>0 then Rewrite(F);
  Seek(F,FileSize(F));
  Write(F,Entry);
  close(F)
end;

begin
end.
