{ File removal after operator confirmation. }
var
  FullPath: String[80];  { Directory and file name }
  Reserved: array[1..1298] of Byte;  { Reserved storage }
begin
  FullPath := MakePath(Entry.Path, Entry.FileName);
  Write(Txt($6D8));
  if not GetYN(True) then Exit;
  WriteSystemLog(15, 11, FullPath);
  DeleteFileRec(Number);
  if Entry.SentBy <> CurrentUser.Handle then begin
    Write(Txt($6DA));
    if GetYN(True) then begin
      NotifyUser(#9 + Entry.FileName, Entry.SentBy);
      if not Entry.NewFile then begin
        NotifyUser(#2 + strlong(Entry.FileSize), Entry.SentBy);
        NotifyUser(#4 + StrInt(Entry.PtsGiven), Entry.SentBy)
      end
    end;
    Write(Txt($6DC));
    if not GetYN(True) then Exit;
    killfile(FullPath)
  end else begin
    killfile(FullPath);
    if Entry.SentBy <> CurrentUser.Handle then Exit;
    DeductUpload(CurrentUser, Entry);
    WriteURec
  end
end;
