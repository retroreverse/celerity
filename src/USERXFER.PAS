{ Per-user transfer statistics. }
{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit USERXFER;

interface

uses Records;

procedure EditReserved1(var User: UserRec);
procedure EditXferStats(var User: UserRec);
procedure EditRatios(var User: UserRec);
procedure EditExemptions(var User: UserRec);
procedure ShowLevels(var User: UserRec);
procedure ViewInfoscripts(var User: UserRec);
procedure EditReserved2(var User: UserRec);
procedure EditUserFlags(var Flags: LongInt);
procedure EditSysopFlags(var Flags: LongInt);
procedure ShowUserItem(User: UserRec; Item: Byte);
procedure ShowUserScreen(User: UserRec);
procedure DoUserCommand(var User: UserRec; Choice: Char);
procedure EditUserItem(var User: UserRec; Item: Byte);
procedure TransferUser;
function UserEditor(var User: UserRec): Char;
procedure SelectUser(var Number: Integer);
procedure ShowFoundUser(User: UserRec);
procedure UserLookup(var User: UserRec; Mode: Byte);
procedure RemoveUser;

implementation

uses Vars, Gensubs, LangText, MainCore, NewUser, Subs1, UserRet, CalLog;

{ Leave the caller state unchanged in this empty hook. }
procedure EditReserved1(var User: UserRec);
begin
end;

{ Edit transfer stats and update Finished. }
procedure EditXferStats(var User: UserRec);
var
  Finished: Boolean;  { Finished flag for EditXferStats }
  Choice: Char;  { Selected option }

  { Show transfer stat. }
  procedure ShowTransferStat(User: UserRec; Item: Byte);
  var
    Key: Char;  { Key for ShowTransferStat }
  begin
    if (Item>0) and (Item<15) then Key:=Chr(Item+64) else Key:=' ';
    if Item<=12 then case Item of
      1: Write(Txt2(4605,Key,strlong(User.Uploads_All)));
      2: Write(Txt2(4607,Key,strlong(User.Uploads_All-User.Uploads_Month)));
      3: Write(Txt2(4609,Key,strlong(User.UpBytes_All)));
      4: Write(Txt2(4611,Key,strlong(User.UpBytes_All-User.UpBytes_Month)));
      5: Write(Txt2(4613,Key,StrInt(User.Dnloads_All)));
      6: Write(Txt2(4615,Key,StrInt(User.Dnloads_All-User.Dnloads_Month)));
      7: Write(Txt2(4617,Key,strlong(User.DnBytes_All)));
      8: Write(Txt2(4619,Key,strlong(User.DnBytes_All-User.DnBytes_Month)));
      9: Write(Txt2(4621,Key,StrInt(User.LastCps)));
      10: Write(Txt2(4623,Key,strlong(User.UDPoints)));
      11: Write(Txt2(4625,Key,strlong(User.SpareLongs[16])));
      12: Write(Txt2(4627,Key,strlong(User.SpareLongs[17])));
    end
  end;

  { Show transfer stats and update Item. }
  procedure ShowTransferStats(User: UserRec);
  var
    Item: Byte;
  begin
    Write(Txt2(4600,CurrentUser.RealName,CurrentUser.Handle));
    for Item:=1 to 12 do ShowTransferStat(User,Item)
  end;

  { Edit transfer stat and update User.Uploads_All. }
  procedure EditTransferStat(var User: UserRec; Item: Byte);
  begin
    InputLimit:=12;
    case Item of
      1: begin
        writestr(Txt(4606)+'*');
        if Length(LastInput)<>0 then User.Uploads_All:=valu(LastInput)
      end;
      2: begin
        writestr(Txt(4608)+'*');
        if Length(LastInput)<>0 then User.Uploads_Month:=User.Uploads_All-valu(LastInput)
      end;
      3: begin
        writestr(Txt(4610)+'*');
        if Length(LastInput)<>0 then User.UpBytes_All:=longvalu(LastInput)
      end;
      4: begin
        writestr(Txt(4612)+'*');
        if Length(LastInput)<>0 then User.UpBytes_Month:=User.UpBytes_All-longvalu(LastInput)
      end;
      5: begin
        writestr(Txt(4614)+'*');
        if Length(LastInput)<>0 then User.Dnloads_All:=valu(LastInput)
      end;
      6: begin
        writestr(Txt(4616)+'*');
        if Length(LastInput)<>0 then User.Dnloads_Month:=User.Dnloads_All-valu(LastInput)
      end;
      7: begin
        writestr(Txt(4618)+'*');
        if Length(LastInput)<>0 then User.DnBytes_All:=longvalu(LastInput)
      end;
      8: begin
        writestr(Txt(4620)+'*');
        if Length(LastInput)<>0 then User.DnBytes_Month:=User.DnBytes_All-longvalu(LastInput)
      end;
      9: begin
        writestr(Txt(4622)+'*');
        if Length(LastInput)<>0 then User.LastCps:=valu(LastInput)
      end;
      10: begin
        writestr(Txt(4624)+'*');
        if Length(LastInput)<>0 then User.UDPoints:=longvalu(LastInput)
      end;
      11: begin
        writestr(Txt(4626)+'*');
        if Length(LastInput)<>0 then User.SpareLongs[16]:=longvalu(LastInput)
      end;
      12: begin
        writestr(Txt(4628)+'*');
        if Length(LastInput)<>0 then User.SpareLongs[17]:=longvalu(LastInput)
      end;
    end
  end;

begin
  ShowTransferStats(User);
  Finished:=False;
  repeat
    writestr(Txt(4602)+'@');
    Choice:=UpCase(LastInput[1]);
    case Choice of
      'A'..'L': EditTransferStat(User,Ord(Choice)-64);
      'Q','S': Finished:=True;
      'R': ShowTransferStats(User)
    end;
    ShowTransferStat(User,Ord(Choice)-64)
  until hungupon or Finished
end;

{ Edit ratios and update User.UserUDR. }
procedure EditRatios(var User: UserRec);
begin
  Write(Txt2(4630,CurrentUser.RealName,CurrentUser.Handle));
  writestr(Txt2(4632,StrInt(Setup.UDRatio),StrInt(User.UserUDR))+'*');
  if Length(LastInput)<>0 then User.UserUDR:=valu(LastInput);
  writestr(Txt2(4634,StrInt(Setup.XferPcr),StrInt(User.UserPCR))+'*');
  if Length(LastInput)<>0 then User.UserPCR:=valu(LastInput);
  writestr(Txt2(4636,StrInt(Setup.GenRatio),StrInt(User.UserGenR))+'*');
  if Length(LastInput)<>0 then User.UserGenR:=valu(LastInput);
  writestr(Txt1(4638,strword(User.KPerDay))+'*');
  if Length(LastInput)<>0 then User.KPerDay:=longvalu(LastInput);
  writestr(Txt1(4640,StrInt(User.TimePerDay))+'*');
  if Length(LastInput)<>0 then User.TimePerDay:=valu(LastInput);
  writestr(Txt1(4642,StrInt(User.RemainingTimeCredit))+'*');
  if Length(LastInput)<>0 then User.RemainingTimeCredit:=valu(LastInput)
end;

{ Edit exemptions and update Item. }
procedure EditExemptions(var User: UserRec);
var
  Item: Byte;

  { Show exemption. }
  procedure ShowExemption(Item: Byte);
  begin
    case Item of
      1: if User.Exempt[1] then Write(Txt(4471))
         else Write(Txt(4472));
      2: if User.Exempt[2] then Write(Txt(4473))
         else Write(Txt(4474));
      3: if User.Exempt[3] then Write(Txt(4475))
         else Write(Txt(4476));
      4: if User.Exempt[4] then Write(Txt(4477))
         else Write(Txt(4478));
      5: if User.Exempt[5] then Write(Txt(4479))
         else Write(Txt(4480));
    end
  end;

begin
  repeat
    Write(Txt(4470));
    for Item:=1 to 5 do ShowExemption(Item);
    writestr(Txt(4481)+'@');
    if (valu(LastInput)>0) and (valu(LastInput)<6) then
      User.Exempt[valu(LastInput)]:=not User.Exempt[valu(LastInput)]
  until (UpCase(LastInput[1])='Q') or (UpCase(LastInput[1])='S') or hungupon
end;

{ Show levels and update User.Level. }
procedure ShowLevels(var User: UserRec);
begin
  writestr(Txt2(4487,User.Handle,StrInt(User.Level))+'*');
  if (Length(LastInput)<>0) and (valu(LastInput)<101) then
    User.Level:=valu(LastInput);
  writestr(Txt2(4488,User.Handle,StrInt(User.UDLevel))+'*');
  if (Length(LastInput)<>0) and (valu(LastInput)<101) then
    User.UDLevel:=valu(LastInput)
end;

{ View infoscripts and update Form. }
procedure ViewInfoscripts(var User: UserRec);
var
  Unused: Byte;
  Form: Byte;  { Index into InfoName }
begin
  repeat
    Write(Txt(4503));
    for Form:=1 to 5 do
      if (Length(Setup.InfoName[Form])<>0) and
        exist(Setup.Display_Dir+'Info'+StrInt(Form)+'.INF') then
        if InfAnswered(Form,User.Handle) then
          Write(Txt2(4497,StrInt(Form),Setup.InfoName[Form]))
        else
          Write(Txt2(4498,StrInt(Form),Setup.InfoName[Form]));
    writestr(Txt(4499)+'*');
    if (valu(LastInput)>0) and (valu(LastInput)<6) and
      (User.InfoForms[valu(LastInput)]<>0) then begin
      ViewInfAnswers(valu(LastInput),User.Handle);
      Write(Txt(4501))
    end
  until hungupon or (valu(LastInput)=0) or (UpCase(LastInput[1])='Q')
end;

{ Leave the caller state unchanged in this empty hook. }
procedure EditReserved2(var User: UserRec);
begin
end;

{ Edit user flags and update Mask. }
procedure EditUserFlags(var Flags: LongInt);
var
  Mask: LongInt;  { Mask from setbitl }
  Unused, Item: Byte;  { Reserved storage }

  { Show flag. }
  procedure ShowFlag(Bit: LongInt);
  begin
    case Bit of
      1: if bitset(Mask,Bit) then
        Write(Txt1(2271,Setup.Ext204.AccessFlagNames[1]))
      else Write(Txt1(2272,Setup.Ext204.AccessFlagNames[1]));
      2: if bitset(Mask,Bit) then
        Write(Txt1(2273,Setup.Ext204.AccessFlagNames[2]))
      else Write(Txt1(2274,Setup.Ext204.AccessFlagNames[2]));
      3: if bitset(Mask,Bit) then
        Write(Txt1(2275,Setup.Ext204.AccessFlagNames[3]))
      else Write(Txt1(2276,Setup.Ext204.AccessFlagNames[3]));
      4: if bitset(Mask,Bit) then
        Write(Txt1(2277,Setup.Ext204.AccessFlagNames[4]))
      else Write(Txt1(2278,Setup.Ext204.AccessFlagNames[4]));
      5: if bitset(Mask,Bit) then
        Write(Txt1(2279,Setup.Ext204.AccessFlagNames[5]))
      else Write(Txt1(2280,Setup.Ext204.AccessFlagNames[5]));
      6: if bitset(Mask,Bit) then
        Write(Txt1(2281,Setup.Ext204.AccessFlagNames[6]))
      else Write(Txt1(2282,Setup.Ext204.AccessFlagNames[6]));
      7: if bitset(Mask,Bit) then
        Write(Txt1(2283,Setup.Ext204.AccessFlagNames[7]))
      else Write(Txt1(2284,Setup.Ext204.AccessFlagNames[7]));
      8: if bitset(Mask,Bit) then
        Write(Txt1(2285,Setup.Ext204.AccessFlagNames[8]))
      else Write(Txt1(2286,Setup.Ext204.AccessFlagNames[8]));
      9: if bitset(Mask,Bit) then
        Write(Txt1(2287,Setup.Ext204.AccessFlagNames[9]))
      else Write(Txt1(2288,Setup.Ext204.AccessFlagNames[9]));
      10: if bitset(Mask,Bit) then
        Write(Txt1(2289,Setup.Ext204.AccessFlagNames[10]))
      else Write(Txt1(2290,Setup.Ext204.AccessFlagNames[10]));
      11: if bitset(Mask,Bit) then
        Write(Txt1(2291,Setup.Ext204.AccessFlagNames[11]))
      else Write(Txt1(2292,Setup.Ext204.AccessFlagNames[11]));
      12: if bitset(Mask,Bit) then
        Write(Txt1(2293,Setup.Ext204.AccessFlagNames[12]))
      else Write(Txt1(2294,Setup.Ext204.AccessFlagNames[12]));
      13: if bitset(Mask,Bit) then
        Write(Txt1(2295,Setup.Ext204.AccessFlagNames[13]))
      else Write(Txt1(2296,Setup.Ext204.AccessFlagNames[13]));
      14: if bitset(Mask,Bit) then
        Write(Txt1(2297,Setup.Ext204.AccessFlagNames[14]))
      else Write(Txt1(2298,Setup.Ext204.AccessFlagNames[14]));
      15: if bitset(Mask,Bit) then
        Write(Txt1(2299,Setup.Ext204.AccessFlagNames[15]))
      else Write(Txt1(2300,Setup.Ext204.AccessFlagNames[15]));
      16: if bitset(Mask,Bit) then
        Write(Txt1(2301,Setup.Ext204.AccessFlagNames[16]))
      else Write(Txt1(2302,Setup.Ext204.AccessFlagNames[16]));
      17: if bitset(Mask,Bit) then
        Write(Txt1(2303,Setup.Ext204.AccessFlagNames[17]))
      else Write(Txt1(2304,Setup.Ext204.AccessFlagNames[17]));
      18: if bitset(Mask,Bit) then
        Write(Txt1(2305,Setup.Ext204.AccessFlagNames[18]))
      else Write(Txt1(2306,Setup.Ext204.AccessFlagNames[18]));
      19: if bitset(Mask,Bit) then
        Write(Txt1(2307,Setup.Ext204.AccessFlagNames[19]))
      else Write(Txt1(2308,Setup.Ext204.AccessFlagNames[19]));
      20: if bitset(Mask,Bit) then
        Write(Txt1(2309,Setup.Ext204.AccessFlagNames[20]))
      else Write(Txt1(2310,Setup.Ext204.AccessFlagNames[20]));
      21: if bitset(Mask,Bit) then
        Write(Txt1(2311,Setup.Ext204.AccessFlagNames[21]))
      else Write(Txt1(2312,Setup.Ext204.AccessFlagNames[21]));
      22: if bitset(Mask,Bit) then
        Write(Txt1(2313,Setup.Ext204.AccessFlagNames[22]))
      else Write(Txt1(2314,Setup.Ext204.AccessFlagNames[22]));
      23: if bitset(Mask,Bit) then
        Write(Txt1(2315,Setup.Ext204.AccessFlagNames[23]))
      else Write(Txt1(2316,Setup.Ext204.AccessFlagNames[23]));
      24: if bitset(Mask,Bit) then
        Write(Txt1(2317,Setup.Ext204.AccessFlagNames[24]))
      else Write(Txt1(2318,Setup.Ext204.AccessFlagNames[24]));
      25: if bitset(Mask,Bit) then
        Write(Txt1(2319,Setup.Ext204.AccessFlagNames[25]))
      else Write(Txt1(2320,Setup.Ext204.AccessFlagNames[25]));
      26: if bitset(Mask,Bit) then
        Write(Txt1(2321,Setup.Ext204.AccessFlagNames[26]))
      else Write(Txt1(2322,Setup.Ext204.AccessFlagNames[26]));
      27: if bitset(Mask,Bit) then
        Write(Txt1(2323,Setup.Ext204.AccessFlagNames[27]))
      else Write(Txt1(2324,Setup.Ext204.AccessFlagNames[27]));
      28: if bitset(Mask,Bit) then
        Write(Txt1(2325,Setup.Ext204.AccessFlagNames[28]))
      else Write(Txt1(2326,Setup.Ext204.AccessFlagNames[28]));
      29: if bitset(Mask,Bit) then
        Write(Txt1(2327,Setup.Ext204.AccessFlagNames[29]))
      else Write(Txt1(2328,Setup.Ext204.AccessFlagNames[29]));
      30: if bitset(Mask,Bit) then
        Write(Txt1(2329,Setup.Ext204.AccessFlagNames[30]))
      else Write(Txt1(2330,Setup.Ext204.AccessFlagNames[30]));
      31: if bitset(Mask,Bit) then
        Write(Txt1(2331,Setup.Ext204.AccessFlagNames[31]))
      else Write(Txt1(2332,Setup.Ext204.AccessFlagNames[31]));
    end
  end;

  { Show flags. }
  procedure ShowFlags;
  var
    Bit: Byte;
  begin
    Write(Txt(2270));
    for Bit:=1 to 30 do ShowFlag(Bit)
  end;

begin
  Mask:=Flags;
  ShowFlags;
  repeat
    writestr(Txt(2335)+'*');
    if LastInput[1]='?' then ShowFlags;
    Item:=valu(LastInput);
    if (Item<32) and (Item>-1) then begin
      Mask:=setbitl(Mask,Item,not bitset(Mask,Item));
      ShowFlag(Item)
    end
  until (Item=0) or (UpCase(LastInput[1])='Q') or (UpCase(LastInput[1])='S') or hungupon;
  Flags:=Mask
end;

{ Edit sysop flags and update Mask. }
procedure EditSysopFlags(var Flags: LongInt);
var
  Mask: LongInt;  { Mask for EditSysopFlags }
  Unused, Item: Byte;  { Reserved storage }

  { Show flag. }
  procedure ShowFlag(Bit: LongInt);
  begin
    case Bit of
      1: if flagset(Bit,Mask) then
        Write(Txt1(2201,'1'))
      else Write(Txt1(2202,'1'));
      2: if flagset(Bit,Mask) then
        Write(Txt1(2203,'2'))
      else Write(Txt1(2204,'2'));
      3: if flagset(Bit,Mask) then
        Write(Txt1(2205,'3'))
      else Write(Txt1(2206,'3'));
      4: if flagset(Bit,Mask) then
        Write(Txt1(2207,'4'))
      else Write(Txt1(2208,'4'));
      5: if flagset(Bit,Mask) then
        Write(Txt1(2209,'5'))
      else Write(Txt1(2210,'5'));
      6: if flagset(Bit,Mask) then
        Write(Txt1(2211,'6'))
      else Write(Txt1(2212,'6'));
      7: if flagset(Bit,Mask) then
        Write(Txt1(2213,'7'))
      else Write(Txt1(2214,'7'));
      8: if flagset(Bit,Mask) then
        Write(Txt1(2215,'8'))
      else Write(Txt1(2216,'8'));
      9: if flagset(Bit,Mask) then
        Write(Txt1(2217,'9'))
      else Write(Txt1(2218,'9'));
      10: if flagset(Bit,Mask) then
        Write(Txt1(2219,'10'))
      else Write(Txt1(2220,'10'));
      11: if flagset(Bit,Mask) then
        Write(Txt1(2221,'11'))
      else Write(Txt1(2222,'11'));
      12: if flagset(Bit,Mask) then
        Write(Txt1(2223,'12'))
      else Write(Txt1(2224,'12'));
      13: if flagset(Bit,Mask) then
        Write(Txt1(2225,'13'))
      else Write(Txt1(2226,'13'));
      14: if flagset(Bit,Mask) then
        Write(Txt1(2227,'14'))
      else Write(Txt1(2228,'14'));
      15: if flagset(Bit,Mask) then
        Write(Txt1(2229,'15'))
      else Write(Txt1(2230,'15'));
      16: if flagset(Bit,Mask) then
        Write(Txt1(2231,'16'))
      else Write(Txt1(2232,'16'));
      17: if flagset(Bit,Mask) then
        Write(Txt1(2233,'17'))
      else Write(Txt1(2234,'17'));
      18: if flagset(Bit,Mask) then
        Write(Txt1(2235,'18'))
      else Write(Txt1(2236,'18'));
      19: if flagset(Bit,Mask) then
        Write(Txt1(2237,'19'))
      else Write(Txt1(2238,'19'));
      20: if flagset(Bit,Mask) then
        Write(Txt1(2239,'20'))
      else Write(Txt1(2240,'20'));
      21: if flagset(Bit,Mask) then
        Write(Txt1(2241,'21'))
      else Write(Txt1(2242,'21'));
      22: if flagset(Bit,Mask) then
        Write(Txt1(2243,'22'))
      else Write(Txt1(2244,'22'));
      23: if flagset(Bit,Mask) then
        Write(Txt1(2245,'23'))
      else Write(Txt1(2246,'23'));
      24: if flagset(Bit,Mask) then
        Write(Txt1(2247,'24'))
      else Write(Txt1(2248,'24'));
      25: if flagset(Bit,Mask) then
        Write(Txt1(2249,'25'))
      else Write(Txt1(2250,'25'));
      26: if flagset(Bit,Mask) then
        Write(Txt1(2251,'26'))
      else Write(Txt1(2252,'26'));
      27: if flagset(Bit,Mask) then
        Write(Txt1(2253,'27'))
      else Write(Txt1(2254,'27'));
      28: if flagset(Bit,Mask) then
        Write(Txt1(2255,'28'))
      else Write(Txt1(2256,'28'));
      29: if flagset(Bit,Mask) then
        Write(Txt1(2257,'29'))
      else Write(Txt1(2258,'29'));
      30: if flagset(Bit,Mask) then
        Write(Txt1(2259,'30'))
      else Write(Txt1(2260,'30'));
      31: if flagset(Bit,Mask) then
        Write(Txt1(2261,'31'))
      else Write(Txt1(2262,'31'));
    end
  end;

  { Show flags. }
  procedure ShowFlags;
  var
    Bit: Byte;
  begin
    Write(Txt(2200));
    for Bit:=1 to 30 do ShowFlag(Bit)
  end;

begin
  Mask:=Flags;
  ShowFlags;
  repeat
    writestr(Txt(2265)+'*');
    if LastInput[1]='?' then ShowFlags;
    Item:=valu(LastInput);
    if (Item<32) and (Item>-1) then begin
      setflag(Item,not flagset(Item,Mask),Mask);
      ShowFlag(Item)
    end
  until (Item=0) or (UpCase(LastInput[1])='Q') or (UpCase(LastInput[1])='S') or hungupon;
  Flags:=Mask
end;

{ Show user item. }
procedure ShowUserItem(User: UserRec; Item: Byte);
var Key: Char;  { Key for ShowUserItem }
begin
  if (Item>0) and (Item<13) then Key:=Chr(Item+64) else Key:=' ';
  if Item<=12 then case Item of
    0: begin
      Write(Txt2(4400,Key,strlong(User.UserID)));
      Write(Txt2(4402,Key,datestr(User.LastOn)));
      Write(Txt1(4411,'1'));
      Write(Txt1(4412,'2'));
      Write(Txt1(4413,'3'));
      Write(Txt1(4414,'4'));
      Write(Txt1(4415,'5'));
      Write(Txt1(4416,'6'));
      Write(Txt1(4417,'7'));
      Write(Txt1(4418,'8'));
      Write(Txt1(4419,'9'));
      Write(Txt1(4407,'V'));
      Write(Txt1(4410,'R'));
      Write(Txt1(4409,'S'));
      Write(Txt1(4408,'Q'))
    end;
    1: Write(Txt2(4420,Key,User.Handle));
    2: Write(Txt2(4422,Key,User.RealName));
    3: Write(Txt2(4424,Key,User.InternetName));
    4: Write(Txt2(4426,Key,User.PhoneNum));
    5: Write(Txt2(4428,Key,User.DataPhone));
    6: Write(Txt2(4430,Key,User.FaxPhone));
    7: Write(Txt2(4432,Key,User.Password));
    8: Write(Txt2(4434,Key,datestr(User.Expiration)));
    9: Write(Txt2(4436,Key,User.Note));
    10: Write(Txt2(4438,Key,User.PrivNote));
    11: Write(Txt2(4440,Key,User.Address[1]));
    12: Write(Txt2(4442,Key,User.Address[2]));
  end
end;

{ Show user screen and update Item. }
procedure ShowUserScreen(User: UserRec);
var
  Item: Byte;
begin
  Write(Txt2(4404,CurrentUser.RealName,CurrentUser.Handle));
  for Item:=1 to 12 do ShowUserItem(User,Item);
  ShowUserItem(User,0)
end;

{ Handle DoUserCommand using Choice and EditReserved1. }
procedure DoUserCommand(var User: UserRec; Choice: Char);
begin
  case Choice of
    '1': EditReserved1(User);
    '2': EditUserFlags(User.AccessFlags);
    '3': EditSysopFlags(User.SysopFlags);
    '4': EditXferStats(User);
    '5': EditExemptions(User);
    '6': EditRatios(User);
    '7': ShowLevels(User);
    '8': ViewInfoscripts(User);
    '9': EditReserved2(User)
  end
end;

{ Edit user item and update User.Handle. }
procedure EditUserItem(var User: UserRec; Item: Byte);
begin
  case Item of
    1: begin
      InputLimit:=30;
      writestr(Txt(4446)+'*');
      if Length(LastInput)<>0 then User.Handle:=LastInput
    end;
    2: begin
      InputLimit:=30;
      writestr(Txt(4448)+'*');
      if Length(LastInput)<>0 then User.RealName:=LastInput
      else begin
        Write(Txt(4468));
        if GetYN(False) then User.RealName:=''
      end
    end;
    3: begin
      InputLimit:=30;
      writestr(Txt(4450)+'*');
      if Length(LastInput)<>0 then User.InternetName:=LastInput
      else begin
        Write(Txt(4468));
        if GetYN(False) then User.InternetName:=''
      end
    end;
    4: begin
      InputLimit:=12;
      writestr(Txt(4452)+'*');
      if Length(LastInput)<>0 then User.PhoneNum:=LastInput
      else begin
        Write(Txt(4468));
        if GetYN(False) then User.PhoneNum:=''
      end
    end;
    5: begin
      InputLimit:=12;
      writestr(Txt(4454)+'*');
      if Length(LastInput)<>0 then User.DataPhone:=LastInput
      else begin
        Write(Txt(4468));
        if GetYN(False) then User.DataPhone:=''
      end
    end;
    6: begin
      InputLimit:=12;
      writestr(Txt(4456)+'*');
      if Length(LastInput)<>0 then User.FaxPhone:=LastInput
      else begin
        Write(Txt(4468));
        if GetYN(False) then User.FaxPhone:=''
      end
    end;
    7: begin
      InputLimit:=15;
      writestr(Txt(4457)+'*');
      if Length(LastInput)<>0 then User.Password:=LastInput
    end;
    8: begin
      InputLimit:=8;
      writestr(Txt(4458)+'*');
      if (Length(LastInput)<>0) and validtime(LastInput) then
        User.Expiration:=dateval(LastInput)+timeval('12:00 AM')
      else begin
        Write(Txt(4468));
        if GetYN(False) then
          User.Expiration:=dateval('12/31/99')+timeval('12:00 AM')
      end
    end;
    9: begin
      InputLimit:=30;
      writestr(Txt(4460)+'*');
      if Length(LastInput)<>0 then User.Note:=LastInput
      else begin
        Write(Txt(4468));
        if GetYN(False) then User.Note:=''
      end
    end;
    10: begin
      InputLimit:=60;
      writestr(Txt(4462)+'*');
      if Length(LastInput)<>0 then User.PrivNote:=LastInput
      else begin
        Write(Txt(4468));
        if GetYN(False) then User.PrivNote:=''
      end
    end;
    11: begin
      InputLimit:=30;
      writestr(Txt(4464)+'*');
      if Length(LastInput)<>0 then User.Address[1]:=LastInput
      else begin
        Write(Txt(4468));
        if GetYN(False) then User.Address[1]:=''
      end
    end;
    12: begin
      InputLimit:=30;
      writestr(Txt(4466)+'*');
      if Length(LastInput)<>0 then User.Address[2]:=LastInput
      else begin
        Write(Txt(4468));
        if GetYN(False) then User.Address[2]:=''
      end
    end;
  end
end;

{ Return Choice after calling ShowUserScreen. }
function UserEditor(var User: UserRec): Char;
var
  Finished: Boolean;  { Finished flag for UserEditor }
  Choice: Char;  { Selected option }
  Draft: UserRec;  { Working UserRec record }
begin
  Draft:=User;
  ShowUserScreen(Draft);
  Finished:=False;
  repeat
    writestr(Txt(4406)+'@');
    Choice:=UpCase(LastInput[1]);
    case Choice of
      'A'..'L': EditUserItem(Draft,Ord(Choice)-64);
      '1'..'8': begin
        DoUserCommand(Draft,Choice);
        ShowUserScreen(Draft)
      end;
      'S': begin
        Finished:=True;
        User:=Draft
      end;
      'Q': begin
        Write(Txt(4444));
        if GetYN(False) then Finished:=True
      end;
      'R': ShowUserScreen(Draft);
      'V': begin
        QuickValidate(Draft);
        ShowUserScreen(Draft)
      end;
      '+','-': begin
        Finished:=True;
        User:=Draft
      end
    end;
    ShowUserItem(Draft,Ord(Choice)-64)
  until hungupon or Finished;
  UserEditor:=Choice
end;

{ Show found user and update Form. }
procedure ShowFoundUser(User: UserRec);
var
  Form: Integer;  { Index into InfoForms }
  Available: array[1..5] of Char;  { Available table for ShowFoundUser }
  Digit: String[1];  { Digit from StrInt }
begin
  for Form:=1 to 5 do
    if User.InfoForms[Form]>-1 then begin
      Digit:=StrInt(Form);
      Available[Form]:=Digit[1]
    end else Available[Form]:=' ';
  Write(Txt10(4486,User.Handle,User.RealName,StrInt(User.Level),
    StrInt(User.UDLevel),strlong(User.UDPoints),Available[1],
    Available[2],Available[3],Available[4],Available[5]))
end;

{ Update Finished and Choice during UserLookup. }
procedure UserLookup(var User: UserRec; Mode: Byte);
var
  Choice: Char;  { Selected option }
  Finished: Boolean;  { Finished flag for UserLookup }
begin
  Finished:=False;
  repeat
    ShowFoundUser(User);
    writestr(Txt(4489)+'@');
    Choice:=UpCase(LastInput[1]);
    case Choice of
      '1'..'5': writeprompt;
      'L': ShowLevels(User);
      'E': Choice:=UserEditor(User);
      'Q': Finished:=True
    end
  until Finished or hungupon
end;

{ Select user and update Finished. }
procedure SelectUser(var Number: Integer);
var
  Choice: Char;  { Choice from UserEditor }
  Finished: Boolean;  { Finished flag for SelectUser }
  Draft: UserRec;  { Data written to UFile }
  Error: Integer;  { Error from ResetFile }
begin
  Finished:=False;
  Number:=UNum;
  Draft:=CurrentUser;
  Choice:='.';
  repeat
    repeat
      close(UFile);
      Error:=ResetFile(File(UFile),SizeOf(UserRec),2)
    until Error=0;
    Seek(UFile,Number);
    Write(UFile,Draft);
    if Choice='+' then Inc(Number);
    if Choice='-' then Dec(Number);
    if Number>NumUsers then Number:=1;
    if Number<1 then Number:=NumUsers;
    Seek(UFile,Number);
    Read(UFile,Draft);
    close(UFile);
    repeat
      Choice:=UserEditor(Draft);
      if (Choice='Q') or (Choice='S') then Finished:=True
    until (UpCase(Choice) in ['+','-','Q']) or hungupon
  until Finished or hungupon;
  UNum:=LookupUser(SysopLoginName);
  ReadURec
end;

{ Update Search and Number during TransferUser. }
procedure TransferUser;
var
  Number, Minutes, LevelIndex: Integer;  { Number, minutes and level index for TransferUser }
  Draft: UserRec;  { Data read from UFile }
  Found: Boolean;  { Indicates a matching entry }
  Search: String;  { Search from UpString }

  { Restore level and update CurrentUser.Level. }
  procedure RestoreLevel;
  begin
    if TempSysop then begin
      Write(Txt(3410));
      CurrentUser.Level:=RegularLevel;
      CurrentUser.UDLevel:=RegularXferLevel;
      TempSysop:=False
    end else begin
      RegularLevel:=CurrentUser.Level;
      RegularXferLevel:=CurrentUser.UDLevel;
      CurrentUser.Level:=100;
      CurrentUser.UDLevel:=100;
      TempSysop:=True
    end
  end;

begin
  if TempSysop then RestoreLevel;
  writestr(Txt(4494)+'*');
  if Length(LastInput)=0 then Exit;
  Search:=UpString(LastInput);
  Reset(UFile);
  Number:=0;
  Found:=False;
  while (Number<FileSize(UFile)) and not Found do begin
    Inc(Number);
    Read(UFile,Draft);
    if Pos(Search,UpString(Draft.Handle))>0 then begin
      Write('Edit #',Number-1,' ',Draft.Handle,'?  ');
      if GetYN(Search=UpString(Draft.Handle)) then Found:=True
    end
  end;
  close(UFile);
  if not Found then WriteLn('Not found.')
  else begin
    WriteSystemLog(1,4,Draft.Handle);
    UpdateUserStats(False);
    Minutes:=0;
    if datepart(Draft.LastOn)<>datepart(now) then begin
      LevelIndex:=CurrentUser.Level div 10;
      if LevelIndex<1 then LevelIndex:=1;
      if LevelIndex>10 then LevelIndex:=10;
      Minutes:=Setup.UserTime[LevelIndex]
    end;
    if Draft.RemainingTimeCredit<10 then begin
      writestr(Txt1(4496,StrInt(Draft.RemainingTimeCredit))+'*');
      Minutes:=valu(LastInput)
    end;
    UNum:=Number-1;
    ReadURec;
    if Minutes<>0 then begin
      settimeleft(Minutes);
      WriteURec
    end
  end
end;

{ Remove user and update Search. }
procedure RemoveUser;
var
  Number, Unused1, Unused2: Integer;  { Number, unused1 and unused2 for RemoveUser }
  Draft: UserRec;  { Data read from UFile }
  Found: Boolean;  { Indicates a matching entry }
  Search: String;  { Search from UpString }
begin
  writestr(Txt(4469)+'*');
  if Length(LastInput)=0 then Exit;
  Search:=UpString(LastInput);
  Reset(UFile);
  Number:=0;
  Found:=False;
  while (Number<FileSize(UFile)) and not Found do begin
    Inc(Number);
    Read(UFile,Draft);
    if Pos(Search,UpString(Draft.Handle))>0 then begin
      Write(Txt1(4467,Draft.Handle));
      if GetYN(Search=UpString(Draft.Handle)) then Found:=True
    end
  end;
  if not Found then begin
    close(UFile);
    Write(Txt(4465))
  end else begin
    WriteSystemLog(18,9,Draft.Handle);
    Seek(UFile,Number-1);
    FillChar(Draft,SizeOf(Draft),0);
    Write(UFile,Draft);
    close(UFile)
  end
end;

begin
end.
