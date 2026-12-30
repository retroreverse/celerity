{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit MSGIO;
{Message file I/O based on the TCS GENTYPES message record.}

interface

uses Records, Vars, DROPFILE, PROTOCOL, LINEEDIT, ANSIEDIT, MSGBASE, SUBS1, GENSUBS,
     DIRTTT5, MAINCORE, LANGTEXT, EditTyp;

procedure WriteMessageFile(M: MessageBuffer; FileName: LongString);
function EditMessageFile(PrepareExternal, OfferImport: Boolean;
  Offset, Size: LongInt; Title: EditorPath; Addressee: MStr): String;
function ReadMessageFile(var M: MessageBuffer; FileName: LongString): Boolean;
procedure EditTextFile(FileName: EditorPath);
procedure EditIndexedMessage(var Position: LongInt);

implementation

procedure WriteMessageFile(M: MessageBuffer; FileName: LongString);
var
  F: Text;
  I: Word;
begin
  Assign(F,FileName);
  Rewrite(F);
  for I:=1 to Word(M.NumLines) do Writeln(F,M.Text[I]);
  TextClose(F);
  close(F)
end;

function EditMessageFile(PrepareExternal, OfferImport: Boolean;
  Offset, Size: LongInt; Title: EditorPath; Addressee: MStr): String;
var
  DirectoryResult: Integer;
  M: MessageBuffer;
  Imported: Boolean;
begin
  setnodestatus(19);
  FillChar(M,SizeOf(M),0);
  M.NumLines:=0;
  EditMessageFile:='';
  if exist(Setup.Node_Dir+'msgtmp') then
    killfile(Setup.Node_Dir+'msgtmp');
  if OfferImport then
    if Online then begin
      Write('Upload a text file?  ');
      if GetYN(False) then begin
        Writeln('Begin your upload now...');
        Imported:=UploadFile('?',Setup.Node_Dir,'msgtmp');
        if Imported then EditMessageFile:=Setup.Node_Dir+'msgtmp'
        else EditMessageFile:='';
        Exit
      end
    end else begin
      Write('Import a text file?  ');
      if GetYN(False) then begin
        DTTT.AllowCD:=True;
        LastInput:=Display_Directory(Copy(Setup.Node_Dir,1,3)+'*.*',DirectoryResult);
        Imported:=copyfile(LastInput,Setup.Node_Dir+'msgtmp',True,False);
        if Imported then EditMessageFile:=Setup.Node_Dir+'msgtmp'
        else EditMessageFile:='';
        Exit
      end
    end;
  if not CurrentUser.UseFSE then begin
    if linereedit(M,Offset,Size,Title,Addressee,79) then begin
      WriteMessageFile(M,Setup.Node_Dir+'msgtmp');
      EditMessageFile:=Setup.Node_Dir+'msgtmp'
    end
  end else if exist(Setup.Node_Dir+'toped.exe') and (TerminalEmulation=4) then begin
    if PrepareExternal then ExportText(Offset,Size,Title,Setup.Node_Dir+'msgtmp',False);
    MakeDorInfo;
    swapexecute(Setup.Node_Dir+'toped.exe',StrInt(Setup.BBSNode),0);
    EditMessageFile:=Setup.Node_Dir+'msgtmp'
  end else if ansireedit(M,Offset,Size,Title,Addressee,79) then begin
    WriteMessageFile(M,Setup.Node_Dir+'msgtmp');
    EditMessageFile:=Setup.Node_Dir+'msgtmp'
  end;
  setnodestatus(SavedNodeActivity)
end;

function ReadMessageFile(var M: MessageBuffer; FileName: LongString): Boolean;
var
  F: Text;
  Line: String[128];
  Count: Integer;
begin
  Count:=0;
  ReadMessageFile:=False;
  if exist(FileName) then begin
    Assign(F,FileName);
    Reset(F);
    while not Eof(F) and (Count<MaxMessageSize) do begin
      Readln(F,Line);
      Inc(Count);
      M.Text[Count]:=Line;
      M.NumLines:=Count
    end;
    TextClose(F);
    close(F);
    ReadMessageFile:=True
  end
end;

procedure EditTextFile(FileName: EditorPath);
var
  DirectoryResult: Integer;
  M: MessageBuffer;
  Imported: Boolean;
begin
  FillChar(M,SizeOf(M),0);
  M.NumLines:=0;
  if exist(FileName) then begin
    Write('The file ',FileName,' already exists.  Load into the editor?  ');
    if GetYN(True) then
      if not ReadMessageFile(M,FileName) then M.NumLines:=0
  end else if Online then begin
    Write('Upload a text file?  ');
    if GetYN(False) then begin
      Writeln('Begin your upload now...');
      Imported:=UploadFile('?',FileName,'');
      Exit
    end
  end else begin
    Write('Import a text file?  ');
    if GetYN(False) then begin
      DTTT.AllowCD:=True;
      LastInput:=Display_Directory(Copy(Setup.Node_Dir,1,3)+'*.*',DirectoryResult);
      Imported:=copyfile(LastInput,FileName,True,False);
      Exit
    end
  end;
  if not CurrentUser.UseFSE then begin
    if linereedit(M,0,0,'','',79) then WriteMessageFile(M,FileName)
  end else if ansireedit(M,0,0,'','',79) then WriteMessageFile(M,FileName)
end;

procedure EditIndexedMessage(var Position: LongInt);
var
  Error: Integer;
  Index: MsgIndexRec;
  M: MessageBuffer;
begin
  Error:=ReadIndex(Position,Index,CurrentBase.IndexPath);
  LoadMsg(Index.Offset,Index.Size,CurrentBase.DataPath,M,True);
  if M.NumLines>=98 then Write(Txt(4757))
  else begin
    if not CurrentUser.UseFSE then begin
      if linereedit(M,0,0,'','',79) then WriteMessageFile(M,Setup.Node_Dir+'msgtmp')
      else Exit
    end else begin
      if ansireedit(M,0,0,'','',79) then WriteMessageFile(M,Setup.Node_Dir+'msgtmp')
      else Exit
    end;
    SaveMsg(Index,Position,Setup.Node_Dir+'msgtmp',CurrentBase.DataPath);
    WriteIndex(Position,Index,CurrentBase.IndexPath)
  end
end;

begin
end.
