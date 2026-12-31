{ User account editing. }
{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit USEREDIT;

interface

uses Records;

type
  EditCaption = String[80];
  EditName = String[30];
  EditPassword = String[15];


procedure listflags(User: UserRec);
procedure edituser(Index: Integer);
procedure openusfile;
procedure editspecs(var Specs: UserSpecsRec);
function getspecs(var Specs: UserSpecsRec): Integer;
function searchspecs(var Specs: UserSpecsRec; Name: EditName): Integer;
procedure listspecs;
function selectaspec(var Specs: UserSpecsRec): Integer;
function selectspecs(var Specs: UserSpecsRec): Boolean;
procedure deletespecs(Index: Integer);
procedure editoldspecs;
procedure BrowseUsers;
procedure specialediting;
procedure showallsysops;
procedure usereditdummy;

implementation

uses Crt, Vars, GENSUBS, MAINCORE, TERMIO, SUBS1, USERRET, LANGTEXT, NEWUSER, CALLOG, STATMENU;

type
  UserEditSettings = packed record
    Prefix: array[0..423] of Byte;  { +0x00 Prefix entries in UserEditSettings }
    RatioMode: Word;  { +0x1A8 Ratio mode in UserEditSettings }
    BeforeDefaults: array[426..4339] of Byte;  { +0x1AA Before defaults entries in UserEditSettings }
    DefaultNewUserMax: Integer;  { +0x10F4 Default new user maximum in UserEditSettings }
    Reserved: array[4342..4361] of Byte;  { +0x10F6 Reserved space in UserEditSettings }
    ReviewLevel: Integer;  { +0x110A Review level in UserEditSettings }
    BeforeRatios: array[4364..4387] of Byte;  { +0x110C Before ratios entries in UserEditSettings }
    DefaultPCR, PCRExempt, DefaultUDR, UDRExempt, DefaultGenRatio: Integer  { +0x1124 Default pcr, pcr exempt, default udr, udr exempt and default gen ratio in UserEditSettings }
  end;

const
  DefaultSpecs: UserSpecsRec = (
    Name: 'New users';
    MinLevel: 0; MaxLevel: 9;
    MinLastOn: -32767; MaxLastOn: 32767;
    MinPCR: -32767.0; MaxPCR: 32767.0
  );

var
  EditSettings: UserEditSettings absolute Setup;  { Edit settings in USEREDIT }

{ List flags and update SavedUser. }
procedure listflags(User: UserRec);
var
  Flag: Word;
  SavedUser: UserRec;  { Working UserRec record }
begin
  SavedUser := CurrentUser;
  CurrentUser := User;
  for Flag := 1 to 30 do
    if flagset(Flag, User.SysopFlags) then begin
      Write(#18'Sysop: '#19);
      case Flag of
        1: Writeln('Unlimited time');
        2: Writeln('Can transfer users');
        3: Writeln('Extended information');
        4: Writeln('Allow parameter manipulation');
        5: Writeln('View anonymous mail');
        6: Writeln('Sensitive transfer activity');
        7: Writeln('Sysop menu commands');
        8: Writeln('In Feedback Listing');
        9: Writeln('Excluded from caller Log');
        10: Writeln('Art gallery');
        11: Writeln('BBS list');
        12: Writeln('New User Voting');
        13: Writeln('Oneliner section');
        14: Writeln('Sysop menu');
        15: Writeln('User custodian');
        16: Writeln('Door section');
        17: Writeln('Electronic Mail');
        18: Writeln('Voting Section');
        19: Writeln('Download Private Files');
        20: Writeln('System Configuration');
        21: Writeln('Message Sysop');
        22: Writeln('Transfer Sysop');
        23: Writeln('Bulletin section');
        24: Writeln('Can Use DOS Session');
        25: Writeln('Log In Multiple Nodes');
        26: Writeln('Quick Local Login');
        27: Writeln('Download Unvalidated Files');
        28: Writeln('Nonsensitive Sysop Commands');
        29: Writeln('(unused)');
        30: Writeln('(unused)');
      else
        ansigotoxy(1, WhereY)
      end
    end;
  CurrentUser := SavedUser;
  Writeln(#13#13)
end;





{ Edit user and update Command. }
procedure edituser(Index: Integer);
var
  User: UserRec;  { Data read from UFile }
  Reserved: Word;  { Reserved storage }
  Choice: Char;  { Selected option }
  Command: Integer;  { Command from menu }

  { Show account and update CurrentUser. }
  procedure ShowAccount;
  var
    Reserved: Word;  { Reserved storage }
    ReservedByte: Byte;  { Reserved storage }
  begin
    ansicls;
    WriteURec;
    CurrentUser := User;
    CurrentUser.SavedTermEmul := User.SavedTermEmul;
    if exist(Setup.Display_Dir + 'userstat') then ShowStatFile('userstat')
    else begin
      ShowDefaultUserStats;
      ShowTransferStatistics
    end;
    printxy(1, 23, #16);
    ReadURec;
    Write(#16'Show Additional Info  ');
    if GetYN(True) then begin
      with User do
        if issysop(15) then Writeln(#18'User Password '#22':'#19, Password)
        else Writeln(#18'User Password '#22': ['#19'Classified'#22']');
      Writeln;
      listflags(User)
    end;
    WriteSystemLog(18, 13, '')
  end;

  { Retrieve new value. }
  procedure GetNewValue(Caption: EditCaption; var Value: EditCaption);
  begin
    Writeln(#18'Old '#19, Caption, #22': '#19, Value);
    InputLimit := 80;
    writestr(#16'New '#19 + Caption + #16'? *');
    if Length(LastInput) > 0 then Value := LastInput
  end;
  { Retrieve new password and update EditValue. }
  procedure GetNewPassword(Caption: EditName; var Value: EditPassword);
  var
    EditValue: EditName;  { Edit value for GetNewPassword }
  begin
    EditValue := Value;
    GetNewValue(Caption, EditValue);
    Value := EditValue
  end;
  { Retrieve new int and update EditValue. }
  procedure GetNewInt(Caption: EditName; var Value: Integer);
  var
    EditValue: EditName;  { Edit value from StrInt }
  begin
    EditValue := StrInt(Value);
    GetNewValue(Caption, EditValue);
    Value := valu(EditValue)
  end;

  { Edit auto chat and update User.AutoChatCall. }
  procedure EditAutoChat;
  begin
    Write(#18'Set Auto Chat Call?  ');
    User.AutoChatCall := GetYN(User.AutoChatCall);
    WriteSystemLog(18, 1, yesno(User.AutoChatCall))
  end;

  { Delete account and update Form. }
  procedure DeleteAccount;
  var
    Form: Byte;
  begin
    Write(#16'Delete this user?  ');
    if not GetYN(False) then Exit;
    DeleteUser(Index);
    for Form := 1 to 5 do DeleteInfAnswers(Form, User.Handle);
    Reset(UFile);
    Seek(UFile, Index);
    Read(UFile, User);
    close(UFile);
    WriteSystemLog(18, 9, '')
  end;

  { Edit names using GetNewValue. }
  procedure EditNames;
  var
    Name: EditName;  { Name for EditNames }
  begin
    Name := User.Handle;
    GetNewValue('name', Name);
    if not match(Name, User.Handle) and (LookupUser(Name) <> 0) then begin
      writestr(#18'Already exists!  Are you sure '#22'['#20'y'#22'/'#20'n'#22']'#16'? *');
      if not yes then Exit
    end;
    User.Handle := Name;
    Name := User.RealName;
    GetNewValue('RealName', Name);
    if not match(Name, User.RealName) and (LookupUser(Name) <> 0) then begin
      writestr(#18'Already exists!  Are you sure '#22'['#20'y'#22'/'#20'n'#22']'#16'? *');
      if not yes then Exit
    end;
    User.RealName := Name;
    WriteSystemLog(18, 6, Name)
  end;

  { Edit password field using GetNewPassword. }
  procedure EditPasswordField;
  begin
    if not issysop(15) then Exit;
    GetNewPassword('Password', User.Password);
    WriteSystemLog(18, 8, '')
  end;

  { Edit levels using GetNewInt. }
  procedure EditLevels;
  var
    Level: Integer;  { Level for EditLevels }
  begin
    if not issysop(15) then Exit;
    Level := User.Level;
    GetNewInt('Level', Level);
    User.Level := Level;
    Level := User.UdLevel;
    GetNewInt('File Level', Level);
    User.UdLevel := Level;
    WriteSystemLog(18, 15, StrInt(Level))
  end;

  { Edit phones and update Number. }
  procedure EditPhones;
  var
    Number: EditName;  { Number for EditPhones }
  begin
    Number := User.PhoneNum;
    InputLimit := 12;
    repeat
      GetNewValue('Phone Number', Number)
    until validphone(Number) or hungupon;
    User.PhoneNum := Number;
    Number := User.FaxPhone;
    InputLimit := 12;
    GetNewValue('Fax Phone Number', Number);
    User.FaxPhone := Number;
    Number := User.DataPhone;
    InputLimit := 12;
    GetNewValue('Data Phone Number', Number);
    User.DataPhone := Number;
    WriteSystemLog(18, 16, Number)
  end;

  { Edit notes and update User.Note. }
  procedure EditNotes;
  begin
    InputLimit := 30;
    writestr('Public Note [' + User.Note + '] *');
    if Length(LastInput) > 0 then User.Note := LastInput;
    InputLimit := 80;
    writestr('Private Note [' + User.PrivNote + '] *');
    if Length(LastInput) > 0 then User.PrivNote := LastInput
  end;

  { Edit transfer stats and update User.Uploads_All. }
  procedure EditTransferStats;
  begin
    writestr(#18'Number of Uploads    : *');
    if Length(LastInput) > 0 then
      if valu(LastInput) > -1 then User.Uploads_All := valu(LastInput);
    writestr(#18'Number of Downloads  : *');
    if Length(LastInput) > 0 then
      if valu(LastInput) > -1 then User.Dnloads_All := valu(LastInput);
    writestr(#18'Uploaded Kilobytes   : *');
    if Length(LastInput) > 0 then User.UpBytes_All := longvalu(LastInput);
    writestr(#18'Downloaded Kilobytes : *');
    if Length(LastInput) > 0 then User.DnBytes_All := longvalu(LastInput);
    writestr(#16'Number of file points '#22'['#21 + strlong(User.UDPoints) + #22 + ']:');
    if Length(LastInput) <> 0 then User.UDPoints := longvalu(LastInput)
  end;

  { Update UDPoints and UDLevel for edituser. }
  procedure QuickValidate;
  var
    Reserved: Word;  { Reserved storage }
  begin
    Writeln;
    Writeln(#18'Quick-validating user');
    with User do begin
      if UDPoints < 1 then UDPoints := Setup.QvalXP;
      UDLevel := Setup.QvalXfer;
      RemainingTimeCredit := 60;
      Level := Setup.QvalLvl;
      Note := Setup.QvalNote
    end
  end;

  { Edit ratio value. }
  procedure EditRatioValue(var Ratio: Byte);
  begin
    writestr('What is the new value *');
    if (valu(LastInput) > -1) and (valu(LastInput) < 101) then
      Ratio := valu(LastInput)
  end;

  { Edit ratios and update Choice. }
  procedure EditRatios;
  begin
    Writeln('Edit User Ratios');
    Writeln;
    Writeln(#22'['#20'P'#22']'#21'ost/Call Ratio       '#22': '#19, User.UserPCR);
    Writeln(#22'['#20'U'#22']'#21'pload/Download Ratio '#22': '#19, User.UserUDR);
    Writeln(#22'['#20'G'#22']'#21'eneral Ratio         '#22': '#19, User.UserGenR);
    Writeln;
    writestr(#22'['#16'Edit Defaults'#22']'#16'*');
    Choice := UpCase(LastInput[1]);
    case Choice of
      'P': EditRatioValue(User.UserPCR);
      'U': EditRatioValue(User.UserUDR);
      'G': EditRatioValue(User.UserGenR)
    end
  end;

  { Edit sysop flags using ansigotoxy. }
  procedure EditSysopFlags;
  var
    Flag: Byte;  { Flag from valu }
  begin
    Writeln;
    repeat
      Writeln('Sysop Access Flags enabled for user: ');
      for Flag := 1 to 32 do
        if flagset(Flag, User.SysopFlags) then
          case Flag of
            1: Writeln(Flag, ' Unlimited time');
            2: Writeln(Flag, ' Can transfer users');
            3: Writeln(Flag, ' Extended information');
            4: Writeln(Flag, ' Allow parameter manipulation');
            5: Writeln(Flag, ' View anonymous mail');
            6: Writeln(Flag, ' Sensitive transfer activity');
            7: Writeln(Flag, ' ');
            8: Writeln(Flag, ' In Feedback Listing');
            9: Writeln(Flag, ' Excluded from caller Log');
            10: Writeln(Flag, ' Art gallery');
            11: Writeln(Flag, ' BBS list');
            12: Writeln(Flag, ' New User Voting');
            13: Writeln(Flag, ' Oneliner section');
            14: Writeln(Flag, ' Sysop menu');
            15: Writeln(Flag, ' User custodian');
            16: Writeln(Flag, ' Door section');
            17: Writeln(Flag, ' Electronic Mail');
            18: Writeln(Flag, ' Voting Section');
            19: Writeln(Flag, ' Download Private Files');
            20: Writeln(Flag, ' System Configuration');
            21: Writeln(Flag, ' Message Sysop');
            22: Writeln(Flag, ' Transfer Sysop');
            23: Writeln(Flag, ' Bulletin section');
            24: Writeln(Flag, ' Remote DOS Drop');
            25: Writeln(Flag, ' Logon Multiple Nodes');
            26: Writeln(Flag, ' Quick Local Login');
            27: Writeln(Flag, ' Download Unvalidated Files');
            28: Writeln(Flag, ' Non-sensitive Sysop Cmds');
            29: Writeln(Flag, ' (unused)');
            30: Writeln(Flag, ' (unused)');
          else
            ansigotoxy(1, WhereY)
          end;
      Writeln;
      writestr('Flag to toggle:*');
      Flag := valu(LastInput);
      if (Flag < 33) and (Flag > 0) then
        setflag(Flag, not flagset(Flag, User.SysopFlags), User.SysopFlags)
    until hungupon or (Flag = 0)
  end;

  { Edit access flags. }
  procedure EditAccessFlags;
  var
    Flag: Byte;  { Flag from valu }
  begin
    Writeln;
    repeat
      Writeln('Access Flags enabled for user: ');
      for Flag := 1 to 32 do
        if bitset(User.AccessFlags, Flag) then
          Write(padpipe(StrInt(Flag), 4, ' '));
      Writeln;
      writestr('Flag to toggle:*');
      Flag := valu(LastInput);
      if (Flag < 33) and (Flag > 0) then
        User.AccessFlags := setbitl(User.AccessFlags, Flag,
          not bitset(User.AccessFlags, Flag))
    until hungupon or (Flag = 0)
  end;

begin
  WriteURec;
  if NumUsers < Index then begin
    Writeln(#26'Out of range.'#18);
    Exit
  end;
  Reset(UFile);
  Seek(UFile, Index);
  Read(UFile, User);
  close(UFile);
  WriteSystemLog(2, 3, User.Handle);
  ansicls;
  Writeln(#18'Editing User '#22'- '#19 + User.Handle);
  repeat
    Command := menu('User Editor', 5030, 'ABFKLNPRSTUWX+Q');
    ansicls;
    if Command > 99 then begin
      NextMenu := Command;
      Exit
    end else
      case Command of
        1: EditAccessFlags;
        2: EditSysopFlags;
        3: EditPhones;
        4: DeleteAccount;
        5: EditLevels;
        6: EditNames;
        7: EditPasswordField;
        8: EditRatios;
        9: ShowAccount;
        10: begin
          WriteLn('Current time credit: ', User.RemainingTimeCredit);
          writestr('New time credit    :');
          if Length(LastInput) <> 0 then User.RemainingTimeCredit := longvalu(LastInput)
        end;
        11: EditNotes;
        12: EditAutoChat;
        13: EditTransferStats;
        14: QuickValidate
      end
  until hungupon or (Command = 15);
  WriteUFile(User, Index);
  ReadURec;
  if EditSettings.RatioMode <> 1 then begin
    if CurrentUser.UserPCR < 1 then
      Vars.PostCallRatio := valu(StrInt(EditSettings.DefaultPCR))
    else Vars.PostCallRatio := CurrentUser.UserPCR;
    if CurrentUser.UserUDR < 1 then
      UploadDownloadRatio := valu(StrInt(EditSettings.DefaultUDR))
    else UploadDownloadRatio := CurrentUser.UserUDR;
    if CurrentUser.UserGenR < 1 then
      GeneralRatio := valu(StrInt(EditSettings.DefaultGenRatio))
    else GeneralRatio := CurrentUser.UserGenR
  end
end;

{ Open usfile and update DefaultSpecs.MaxLevel. }
procedure openusfile;
begin
  Assign(SpecsFile, Setup.Data_Dir + 'userspec');
  Reset(SpecsFile);
  if IOResult <> 0 then begin
    Rewrite(SpecsFile);
    if EditSettings.DefaultNewUserMax <> 0 then
      DefaultSpecs.MaxLevel := EditSettings.DefaultNewUserMax;
    Write(SpecsFile, DefaultSpecs)
  end
end;

{ Edit specs and update Specs.Name. }
procedure editspecs(var Specs: UserSpecsRec);
  { Edit limit and update DisplayValue. }
  procedure EditLimit(Caption: String; var Value: Integer; Lower: Boolean);
  var
    DisplayValue: String[15];  { Display value from StrInt }
  begin
    InputLimit := 6;
    if Abs(Value) = 32767 then DisplayValue := 'None'
    else DisplayValue := StrInt(Value);
    writestr(#18 + Caption + #22' ['#20 + DisplayValue + #22']:');
    if Length(LastInput) <> 0 then
      if UpCase(LastInput[1]) = 'N' then begin
        if Lower then Value := -32767 else Value := 32767
      end else Value := valu(LastInput)
  end;

  { Edit ratio and update DisplayValue. }
  procedure EditRatio(Caption: String; var Value: Real; Lower: Boolean);
  var
    DisplayValue: String[15];  { Display value from streal }
    Error: Integer;  { Error status }
  begin
    InputLimit := 10;
    if Abs(Value) = 32767.0 then DisplayValue := 'None'
    else DisplayValue := streal(Value);
    writestr(#18 + Caption + #22' ['#20 + DisplayValue + #22']:');
    if Length(LastInput) <> 0 then
      if UpCase(LastInput[1]) = 'N' then begin
        if Lower then Value := -32767.0 else Value := 32767.0
      end else begin
        Val(LastInput, Value, Error);
        if Error <> 0 then Value := 0
      end
  end;

begin
  Writeln(#2#13'Enter Specifications; N for none.'#13);
  InputLimit := 30;
  writestr(#18'Specification set name '#22'['#20 + Specs.Name + #22']:');
  if Length(LastInput) <> 0 then
    if match(LastInput, 'N') then Specs.Name := 'Unnamed'
    else Specs.Name := LastInput;
  EditLimit('Lowest level', Specs.MinLevel, True);
  EditLimit('Highest level', Specs.MaxLevel, True);
  EditLimit('Lowest #days since last call', Specs.MinLastOn, True);
  EditLimit('Highest #days since last call', Specs.MaxLastOn, True);
  EditRatio('Lowest post to call ratio', Specs.MinPCR, True);
  EditRatio('Highest post to call ratio', Specs.MaxPCR, True)
end;

{ Return the result of FileSize. }
function getspecs(var Specs: UserSpecsRec): Integer;
begin
  with Specs do begin
    Name := 'Unnamed';
    MinLevel := -32767;
    MaxLevel := 32767;
    MinLastOn := -32767;
    MaxLastOn := 32767;
    MinPCR := -32767.0;
    MaxPCR := 32767.0
  end;
  editspecs(Specs);
  writestr(#13#16'Save these specs to disk?  ');
  if GetYN(True) then begin
    Reset(SpecsFile);
    Seek(SpecsFile, FileSize(SpecsFile));
    Write(SpecsFile, Specs);
    getspecs := FileSize(SpecsFile);
    close(SpecsFile)
  end else getspecs := -1
end;

{ Search for files matching the supplied specification. }
function searchspecs(var Specs: UserSpecsRec; Name: EditName): Integer;
var
  NumericName, Index: Integer;  { Numeric name and index for searchspecs }
begin
  NumericName := valu(Name);
  Reset(SpecsFile);
  Seek(SpecsFile, 0);
  Index := 1;
  while not Eof(SpecsFile) do begin
    Read(SpecsFile, Specs);
    if match(Specs.Name, Name) or (valu(Name) = Index) then begin
      searchspecs := Index;
      close(SpecsFile);
      Exit
    end;
    Index := Index + 1
  end;
  close(SpecsFile);
  searchspecs := 0;
  writestr(#13'Not found!')
end;

{ List specs using tab. }
procedure listspecs;
var
  Specs: UserSpecsRec;  { Data read from SpecsFile }
  Index: Integer;  { Index for listspecs }

  { Write limit. }
  procedure WriteLimit(Value: Integer);
  begin
    if Abs(Value) = 32767 then Write('   None')
    else Write(Value:7)
  end;

  { Write ratio. }
  procedure WriteRatio(Value: Real);
  begin
    if Abs(Value) = 32767.0 then Write('   None')
    else Write(Value:7:2)
  end;

begin
  Writeln('User Specification Sets');
  Reset(SpecsFile);
  Seek(SpecsFile, 0);
  Index := 0;
  tab('', 35);
  tab('    Level    ', 14);
  tab('  Last Call  ', 14);
  Writeln('  Post/Call Ratio  ');
  while not UserBreak and not Eof(SpecsFile) do begin
    Index := Index + 1;
    Read(SpecsFile, Specs);
    Write(Index:3, '. ');
    tab(Specs.Name, 30);
    WriteLimit(Specs.MinLevel);
    WriteLimit(Specs.MaxLevel);
    WriteLimit(Specs.MinLastOn);
    WriteLimit(Specs.MaxLastOn);
    WriteRatio(Specs.MinPCR);
    WriteRatio(Specs.MaxPCR);
    Writeln
  end;
  close(SpecsFile)
end;

{ Select aspec using openusfile. }
function selectaspec(var Specs: UserSpecsRec): Integer;
var
  Done: Boolean;  { Signals completion of the loop }
  Index: Integer;  { Index from getspecs }
begin
  selectaspec := 0;
  openusfile;
  if FileSize(SpecsFile) = 0 then
    selectaspec := getspecs(Specs)
  else repeat
    if hungupon then Exit;
    Done := False;
    writestr(#13#18'Specification Set Name '#22'['#20'?'#22'/'#21'List '#20' A'#21'dd'#22']'#16':');
    if Length(LastInput) = 0 then Done := True
    else if match(LastInput, 'A') then begin
      Index := getspecs(Specs);
      if Index > 0 then selectaspec := -2
      else selectaspec := -1;
      Done := True
    end else if match(LastInput, '?') then listspecs
    else begin
      Index := searchspecs(Specs, LastInput);
      Done := Index <> 0;
      selectaspec := Index
    end
  until Done;
  close(SpecsFile)
end;

{ Test whether Index = 0. }
function selectspecs(var Specs: UserSpecsRec): Boolean;
var
  Index: Integer;  { Index from selectaspec }
begin
  openusfile;
  Index := selectaspec(Specs);
  selectspecs := Index = 0;
  close(SpecsFile)
end;

{ Delete specs using openusfile. }
procedure deletespecs(Index: Integer);
var
  I: Integer;
  Specs: UserSpecsRec;  { Data read from SpecsFile }
begin
  openusfile;
  for I := Index to FileSize(SpecsFile) - 1 do begin
    Seek(SpecsFile, I);
    Read(SpecsFile, Specs);
    Seek(SpecsFile, I - 1);
    Write(SpecsFile, Specs)
  end;
  Seek(SpecsFile, FileSize(SpecsFile) - 1);
  Truncate(SpecsFile);
  close(SpecsFile)
end;

{ Edit oldspecs using editspecs. }
procedure editoldspecs;
var
  Index: Integer;  { Record position for SpecsFile }
  Specs: UserSpecsRec;  { Data written to SpecsFile }
begin
  repeat
    Index := selectaspec(Specs);
    if Index > 0 then begin
      InputLimit := 1;
      writestr(#13#20'E'#21'dit or '#20'D'#21'elete'#16'? *');
      if Length(LastInput) = 1 then
        case UpCase(LastInput[1]) of
          'E': begin
            editspecs(Specs);
            openusfile;
            Seek(SpecsFile, Index - 1);
            Write(SpecsFile, Specs);
            close(SpecsFile)
          end;
          'D': deletespecs(Index)
        end
    end
  until (Index = 0) or hungupon
end;

{ Update LastInput and Selected during BrowseUsers. }
procedure BrowseUsers;
var
  Selected: Integer;  { Selected from valu }
  Found: Boolean;  { Indicates a matching entry }
  Error, Index, Lines: Integer;  { Error, index and lines for BrowseUsers }
  User: UserRec;  { Data read from UFile }
  Reserved: Byte;  { Reserved storage }

  { List users and update First. }
  procedure ListUsers(Filter: Boolean);
  var
    Row, First, Last: Integer;  { Row, first and last for ListUsers }
    Specs: UserSpecsRec;  { Working UserSpecsRec record }

    { Write user. }
    procedure WriteUser;
    begin
      Write(Row:4, ' ');
      Write(padpipe(User.Handle, 31, ' '));
      Write(padpipe(StrInt(User.Level), 5, ' '));
      Write(padpipe(datestr(User.LastOn), 9, ' '));
      Write(padpipe(StrInt(User.Posts_All), 6, ' '));
      Write(padpipe(StrInt(User.NumCalls), 6, ' '));
      Writeln(PostCallRatio(User):7:2)
    end;

  begin
    Reset(UFile);
    if Filter then begin
      if selectspecs(Specs) then begin
        close(UFile);
        Exit
      end else begin
        First := 1;
        Last := FileSize(UFile)
      end
    end else parserange(FileSize(UFile), First, Last);
    Seek(UFile, First);
    Found := False;
    ansicls;
    Writeln(' #   Name                           Lvl Last on  Posts Calls PCR');
    Lines := 2;
    for Row := First to Last do begin
      Read(UFile, User);
      if Length(User.Handle) <> 0 then
        if not Filter or FitsSpecs(User, Specs) then begin
          WriteUser;
          Found := True
        end;
      if UserBreak then begin
        close(UFile);
        Exit
      end;
      Inc(Lines);
      if CurrentUser.DisplayLen - 2 <= Lines then begin
        writeprompt;
        Lines := 1
      end
    end;
    close(UFile);
    if not Found then
      if Filter then Writeln(#2'No users match specifications!')
      else Writeln(#2'No users found in that range!')
  end;

  { Update Row and Choice for BrowseUsers. }
  procedure ReviewNewUsers;
  var
    Row: Integer;  { Record position for UFile }
    Candidate: UserRec;  { Data read from UFile }
    Choice: Char;  { Selected option }
  begin
    for Row := 1 to NumUsers do begin
      Reset(UFile);
      Seek(UFile, Row);
      Read(UFile, Candidate);
      close(UFile);
      if (Length(Candidate.Handle) > 0) and (Candidate.Level < 2) then begin
        writestr('Found: ' + Candidate.Handle + '.  Edit  [Y/N/Q]:');
        Choice := UpCase(LastInput[1]);
        case Choice of
          'N': Writeln('Pfft!');
          'Q': Exit;
          'Y': edituser(Row)
        else
          edituser(Row)
        end
      end
    end
  end;

begin
  repeat
    writestr(#13#16'User to Edit '#22'['#20'?'#22'/'#20'??'#22'/'#20'N'#22']'#16':');
    LastInput := UpString(LastInput);
    if (Length(LastInput) = 0) or (LastInput = 'Q') then Exit;
    if UpString(LastInput) = 'N' then ReviewNewUsers;
    Selected := 0;
    if LastInput[1] = '?' then ListUsers(LastInput = '??')
    else begin
      if valu(LastInput) > 0 then
        Selected := valu(LastInput)
      else begin
        repeat
          close(UFile);
          Error := ResetFile(File(UFile), SizeOf(UserRec), 2)
        until (Error = 0) or hungupon;
        Index := 0;
        while (Selected = 0) and (Index < FileSize(UFile) - 1) do begin
          Inc(Index);
          Seek(UFile, Index);
          Read(UFile, User);
          if LastInput = UpString(User.Handle) then Selected := Index
          else if Pos(LastInput, UpString(User.Handle)) > 0 then begin
            Write(#18'User found: ', User.Handle, '  Edit?  ');
            if GetYN(False) then Selected := Index
          end
        end;
        close(UFile)
      end;
      if Selected = 0 then writestr('User not found!')
      else edituser(Selected)
    end
  until hungupon
end;

{ Update ConfirmEach and Form during specialediting. }
procedure specialediting;
var
  Specs: UserSpecsRec;  { Working UserSpecsRec record }
  ConfirmEach: Boolean;  { Confirm each from GetYN }
  User: UserRec;  { Data read from UFile }
  Index, Form: Integer;  { Index and form for specialediting }
  Done: Boolean;  { Signals completion of the loop }
begin
  if selectspecs(Specs) then Exit;
  Write('Confirm each deletion individually?  ');
  ConfirmEach := GetYN(False);
  if not ConfirmEach then begin
    Write(#13#18'Are you SURE you want to mass delete without confirmation?  ');
    if not GetYN(True) then Exit
  end;
  for Index := 1 to NumUsers do begin
    Reset(UFile);
    Seek(UFile, Index);
    Read(UFile, User);
    close(UFile);
    if (Length(User.Handle) > 0) and FitsSpecs(User, Specs) then
      if ConfirmEach then begin
        Done := False;
        repeat
          writestr('Delete ' + User.Handle + ' Last called ' +
            datestr(User.LastOn) + ' (Y/N/X/E):');
          if Length(LastInput) > 0 then
            case UpCase(LastInput[1]) of
              'Y': begin
                Done := True;
                Writeln('Deleting ' + User.Handle + '...');
                for Form := 1 to 5 do DeleteInfAnswers(Form, User.Handle);
                DeleteUser(Index)
              end;
              'N': Done := True;
              'X': Exit;
              'E': begin
                edituser(Index);
                Writeln;
                Writeln
              end
            end
        until Done or hungupon
      end else begin
        Writeln('Deleting ' + User.Handle + '...');
        if UserBreak then begin
          writestr('Aborted!!');
          Exit
        end;
        DeleteUser(Index);
        for Form := 1 to 5 do DeleteInfAnswers(Form, User.Handle)
      end
  end
end;

{ Show allsysops using ReviewUser. }
procedure showallsysops;
var
  I: Integer;
  User: UserRec;  { Data read from UFile }

  { Write output for showallsysops. }
  procedure ReviewUser;
  begin
    Write(Txt2(2806, User.Handle, StrInt(User.Level)));
    Write(Txt(2808));
    if GetYN(False) then listflags(User);
    Write(Txt(2809));
    if GetYN(False) then edituser(I)
  end;

begin
  Reset(UFile);
  for I := 1 to NumUsers - 1 do begin
    Seek(UFile, I);
    Read(UFile, User);
    if (User.Level >= EditSettings.ReviewLevel) or (User.SysopFlags > 0) then begin
      close(UFile);
      ReviewUser;
      Reset(UFile)
    end
  end;
  close(UFile)
end;

{ Provide a placeholder entry point for USEREDIT. }
procedure usereditdummy;
var
  Reserved: Word;  { Reserved storage }
begin
  Reserved := 0
end;

begin
end.
