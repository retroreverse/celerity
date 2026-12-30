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

procedure EditReserved1(var User: UserRec);
begin
end;

procedure EditXferStats(var User: UserRec);
var
  Finished: Boolean;
  Choice: Char;

  procedure ShowTransferStat(User: UserRec; Item: Byte);
  var
    Key: Char;
  begin
    if (Item>0) and (Item<15) then Key:=Chr(Item+64) else Key:=' ';
    if Item<=12 then case Item of
      1: Write(Txt2($11FD,Key,strlong(User.Uploads_All)));
      2: Write(Txt2($11FF,Key,strlong(User.Uploads_All-User.Uploads_Month)));
      3: Write(Txt2($1201,Key,strlong(User.UpBytes_All)));
      4: Write(Txt2($1203,Key,strlong(User.UpBytes_All-User.UpBytes_Month)));
      5: Write(Txt2($1205,Key,StrInt(User.Dnloads_All)));
      6: Write(Txt2($1207,Key,StrInt(User.Dnloads_All-User.Dnloads_Month)));
      7: Write(Txt2($1209,Key,strlong(User.DnBytes_All)));
      8: Write(Txt2($120B,Key,strlong(User.DnBytes_All-User.DnBytes_Month)));
      9: Write(Txt2($120D,Key,StrInt(User.LastCps)));
      10: Write(Txt2($120F,Key,strlong(User.UDPoints)));
      11: Write(Txt2($1211,Key,strlong(User.SpareLongs[16])));
      12: Write(Txt2($1213,Key,strlong(User.SpareLongs[17])));
    end
  end;

  procedure ShowTransferStats(User: UserRec);
  var
    Item: Byte;
  begin
    Write(Txt2($11F8,CurrentUser.RealName,CurrentUser.Handle));
    for Item:=1 to 12 do ShowTransferStat(User,Item)
  end;

  procedure EditTransferStat(var User: UserRec; Item: Byte);
  begin
    InputLimit:=12;
    case Item of
      1: begin
        writestr(Txt($11FE)+'*');
        if Length(LastInput)<>0 then User.Uploads_All:=valu(LastInput)
      end;
      2: begin
        writestr(Txt($1200)+'*');
        if Length(LastInput)<>0 then User.Uploads_Month:=User.Uploads_All-valu(LastInput)
      end;
      3: begin
        writestr(Txt($1202)+'*');
        if Length(LastInput)<>0 then User.UpBytes_All:=longvalu(LastInput)
      end;
      4: begin
        writestr(Txt($1204)+'*');
        if Length(LastInput)<>0 then User.UpBytes_Month:=User.UpBytes_All-longvalu(LastInput)
      end;
      5: begin
        writestr(Txt($1206)+'*');
        if Length(LastInput)<>0 then User.Dnloads_All:=valu(LastInput)
      end;
      6: begin
        writestr(Txt($1208)+'*');
        if Length(LastInput)<>0 then User.Dnloads_Month:=User.Dnloads_All-valu(LastInput)
      end;
      7: begin
        writestr(Txt($120A)+'*');
        if Length(LastInput)<>0 then User.DnBytes_All:=longvalu(LastInput)
      end;
      8: begin
        writestr(Txt($120C)+'*');
        if Length(LastInput)<>0 then User.DnBytes_Month:=User.DnBytes_All-longvalu(LastInput)
      end;
      9: begin
        writestr(Txt($120E)+'*');
        if Length(LastInput)<>0 then User.LastCps:=valu(LastInput)
      end;
      10: begin
        writestr(Txt($1210)+'*');
        if Length(LastInput)<>0 then User.UDPoints:=longvalu(LastInput)
      end;
      11: begin
        writestr(Txt($1212)+'*');
        if Length(LastInput)<>0 then User.SpareLongs[16]:=longvalu(LastInput)
      end;
      12: begin
        writestr(Txt($1214)+'*');
        if Length(LastInput)<>0 then User.SpareLongs[17]:=longvalu(LastInput)
      end;
    end
  end;

begin
  ShowTransferStats(User);
  Finished:=False;
  repeat
    writestr(Txt($11FA)+'@');
    Choice:=UpCase(LastInput[1]);
    case Choice of
      'A'..'L': EditTransferStat(User,Ord(Choice)-64);
      'Q','S': Finished:=True;
      'R': ShowTransferStats(User)
    end;
    ShowTransferStat(User,Ord(Choice)-64)
  until hungupon or Finished
end;

procedure EditRatios(var User: UserRec);
begin
  Write(Txt2($1216,CurrentUser.RealName,CurrentUser.Handle));
  writestr(Txt2($1218,StrInt(Setup.UDRatio),StrInt(User.UserUDR))+'*');
  if Length(LastInput)<>0 then User.UserUDR:=valu(LastInput);
  writestr(Txt2($121A,StrInt(Setup.XferPcr),StrInt(User.UserPCR))+'*');
  if Length(LastInput)<>0 then User.UserPCR:=valu(LastInput);
  writestr(Txt2($121C,StrInt(Setup.GenRatio),StrInt(User.UserGenR))+'*');
  if Length(LastInput)<>0 then User.UserGenR:=valu(LastInput);
  writestr(Txt1($121E,strword(User.KPerDay))+'*');
  if Length(LastInput)<>0 then User.KPerDay:=longvalu(LastInput);
  writestr(Txt1($1220,StrInt(User.TimePerDay))+'*');
  if Length(LastInput)<>0 then User.TimePerDay:=valu(LastInput);
  writestr(Txt1($1222,StrInt(User.RemainingTimeCredit))+'*');
  if Length(LastInput)<>0 then User.RemainingTimeCredit:=valu(LastInput)
end;

procedure EditExemptions(var User: UserRec);
var
  Item: Byte;

  procedure ShowExemption(Item: Byte);
  begin
    case Item of
      1: if User.Exempt[1] then Write(Txt($1177))
         else Write(Txt($1178));
      2: if User.Exempt[2] then Write(Txt($1179))
         else Write(Txt($117A));
      3: if User.Exempt[3] then Write(Txt($117B))
         else Write(Txt($117C));
      4: if User.Exempt[4] then Write(Txt($117D))
         else Write(Txt($117E));
      5: if User.Exempt[5] then Write(Txt($117F))
         else Write(Txt($1180));
    end
  end;

begin
  repeat
    Write(Txt($1176));
    for Item:=1 to 5 do ShowExemption(Item);
    writestr(Txt($1181)+'@');
    if (valu(LastInput)>0) and (valu(LastInput)<6) then
      User.Exempt[valu(LastInput)]:=not User.Exempt[valu(LastInput)]
  until (UpCase(LastInput[1])='Q') or (UpCase(LastInput[1])='S') or hungupon
end;

procedure ShowLevels(var User: UserRec);
begin
  writestr(Txt2($1187,User.Handle,StrInt(User.Level))+'*');
  if (Length(LastInput)<>0) and (valu(LastInput)<101) then
    User.Level:=valu(LastInput);
  writestr(Txt2($1188,User.Handle,StrInt(User.UDLevel))+'*');
  if (Length(LastInput)<>0) and (valu(LastInput)<101) then
    User.UDLevel:=valu(LastInput)
end;

procedure ViewInfoscripts(var User: UserRec);
var
  Unused: Byte;
  Form: Byte;
begin
  repeat
    Write(Txt($1197));
    for Form:=1 to 5 do
      if (Length(Setup.InfoName[Form])<>0) and
        exist(Setup.Display_Dir+'Info'+StrInt(Form)+'.INF') then
        if InfAnswered(Form,User.Handle) then
          Write(Txt2($1191,StrInt(Form),Setup.InfoName[Form]))
        else
          Write(Txt2($1192,StrInt(Form),Setup.InfoName[Form]));
    writestr(Txt($1193)+'*');
    if (valu(LastInput)>0) and (valu(LastInput)<6) and
      (User.InfoForms[valu(LastInput)]<>0) then begin
      ViewInfAnswers(valu(LastInput),User.Handle);
      Write(Txt($1195))
    end
  until hungupon or (valu(LastInput)=0) or (UpCase(LastInput[1])='Q')
end;

procedure EditReserved2(var User: UserRec);
begin
end;

procedure EditUserFlags(var Flags: LongInt);
var
  Mask: LongInt;
  Unused, Item: Byte;

  procedure ShowFlag(Bit: LongInt);
  begin
    case Bit of
      1: if bitset(Mask,Bit) then
        Write(Txt1($8DF,Setup.Ext204.AccessFlagNames[1]))
      else Write(Txt1($8E0,Setup.Ext204.AccessFlagNames[1]));
      2: if bitset(Mask,Bit) then
        Write(Txt1($8E1,Setup.Ext204.AccessFlagNames[2]))
      else Write(Txt1($8E2,Setup.Ext204.AccessFlagNames[2]));
      3: if bitset(Mask,Bit) then
        Write(Txt1($8E3,Setup.Ext204.AccessFlagNames[3]))
      else Write(Txt1($8E4,Setup.Ext204.AccessFlagNames[3]));
      4: if bitset(Mask,Bit) then
        Write(Txt1($8E5,Setup.Ext204.AccessFlagNames[4]))
      else Write(Txt1($8E6,Setup.Ext204.AccessFlagNames[4]));
      5: if bitset(Mask,Bit) then
        Write(Txt1($8E7,Setup.Ext204.AccessFlagNames[5]))
      else Write(Txt1($8E8,Setup.Ext204.AccessFlagNames[5]));
      6: if bitset(Mask,Bit) then
        Write(Txt1($8E9,Setup.Ext204.AccessFlagNames[6]))
      else Write(Txt1($8EA,Setup.Ext204.AccessFlagNames[6]));
      7: if bitset(Mask,Bit) then
        Write(Txt1($8EB,Setup.Ext204.AccessFlagNames[7]))
      else Write(Txt1($8EC,Setup.Ext204.AccessFlagNames[7]));
      8: if bitset(Mask,Bit) then
        Write(Txt1($8ED,Setup.Ext204.AccessFlagNames[8]))
      else Write(Txt1($8EE,Setup.Ext204.AccessFlagNames[8]));
      9: if bitset(Mask,Bit) then
        Write(Txt1($8EF,Setup.Ext204.AccessFlagNames[9]))
      else Write(Txt1($8F0,Setup.Ext204.AccessFlagNames[9]));
      10: if bitset(Mask,Bit) then
        Write(Txt1($8F1,Setup.Ext204.AccessFlagNames[10]))
      else Write(Txt1($8F2,Setup.Ext204.AccessFlagNames[10]));
      11: if bitset(Mask,Bit) then
        Write(Txt1($8F3,Setup.Ext204.AccessFlagNames[11]))
      else Write(Txt1($8F4,Setup.Ext204.AccessFlagNames[11]));
      12: if bitset(Mask,Bit) then
        Write(Txt1($8F5,Setup.Ext204.AccessFlagNames[12]))
      else Write(Txt1($8F6,Setup.Ext204.AccessFlagNames[12]));
      13: if bitset(Mask,Bit) then
        Write(Txt1($8F7,Setup.Ext204.AccessFlagNames[13]))
      else Write(Txt1($8F8,Setup.Ext204.AccessFlagNames[13]));
      14: if bitset(Mask,Bit) then
        Write(Txt1($8F9,Setup.Ext204.AccessFlagNames[14]))
      else Write(Txt1($8FA,Setup.Ext204.AccessFlagNames[14]));
      15: if bitset(Mask,Bit) then
        Write(Txt1($8FB,Setup.Ext204.AccessFlagNames[15]))
      else Write(Txt1($8FC,Setup.Ext204.AccessFlagNames[15]));
      16: if bitset(Mask,Bit) then
        Write(Txt1($8FD,Setup.Ext204.AccessFlagNames[16]))
      else Write(Txt1($8FE,Setup.Ext204.AccessFlagNames[16]));
      17: if bitset(Mask,Bit) then
        Write(Txt1($8FF,Setup.Ext204.AccessFlagNames[17]))
      else Write(Txt1($900,Setup.Ext204.AccessFlagNames[17]));
      18: if bitset(Mask,Bit) then
        Write(Txt1($901,Setup.Ext204.AccessFlagNames[18]))
      else Write(Txt1($902,Setup.Ext204.AccessFlagNames[18]));
      19: if bitset(Mask,Bit) then
        Write(Txt1($903,Setup.Ext204.AccessFlagNames[19]))
      else Write(Txt1($904,Setup.Ext204.AccessFlagNames[19]));
      20: if bitset(Mask,Bit) then
        Write(Txt1($905,Setup.Ext204.AccessFlagNames[20]))
      else Write(Txt1($906,Setup.Ext204.AccessFlagNames[20]));
      21: if bitset(Mask,Bit) then
        Write(Txt1($907,Setup.Ext204.AccessFlagNames[21]))
      else Write(Txt1($908,Setup.Ext204.AccessFlagNames[21]));
      22: if bitset(Mask,Bit) then
        Write(Txt1($909,Setup.Ext204.AccessFlagNames[22]))
      else Write(Txt1($90A,Setup.Ext204.AccessFlagNames[22]));
      23: if bitset(Mask,Bit) then
        Write(Txt1($90B,Setup.Ext204.AccessFlagNames[23]))
      else Write(Txt1($90C,Setup.Ext204.AccessFlagNames[23]));
      24: if bitset(Mask,Bit) then
        Write(Txt1($90D,Setup.Ext204.AccessFlagNames[24]))
      else Write(Txt1($90E,Setup.Ext204.AccessFlagNames[24]));
      25: if bitset(Mask,Bit) then
        Write(Txt1($90F,Setup.Ext204.AccessFlagNames[25]))
      else Write(Txt1($910,Setup.Ext204.AccessFlagNames[25]));
      26: if bitset(Mask,Bit) then
        Write(Txt1($911,Setup.Ext204.AccessFlagNames[26]))
      else Write(Txt1($912,Setup.Ext204.AccessFlagNames[26]));
      27: if bitset(Mask,Bit) then
        Write(Txt1($913,Setup.Ext204.AccessFlagNames[27]))
      else Write(Txt1($914,Setup.Ext204.AccessFlagNames[27]));
      28: if bitset(Mask,Bit) then
        Write(Txt1($915,Setup.Ext204.AccessFlagNames[28]))
      else Write(Txt1($916,Setup.Ext204.AccessFlagNames[28]));
      29: if bitset(Mask,Bit) then
        Write(Txt1($917,Setup.Ext204.AccessFlagNames[29]))
      else Write(Txt1($918,Setup.Ext204.AccessFlagNames[29]));
      30: if bitset(Mask,Bit) then
        Write(Txt1($919,Setup.Ext204.AccessFlagNames[30]))
      else Write(Txt1($91A,Setup.Ext204.AccessFlagNames[30]));
      31: if bitset(Mask,Bit) then
        Write(Txt1($91B,Setup.Ext204.AccessFlagNames[31]))
      else Write(Txt1($91C,Setup.Ext204.AccessFlagNames[31]));
    end
  end;

  procedure ShowFlags;
  var
    Bit: Byte;
  begin
    Write(Txt($8DE));
    for Bit:=1 to 30 do ShowFlag(Bit)
  end;

begin
  Mask:=Flags;
  ShowFlags;
  repeat
    writestr(Txt($91F)+'*');
    if LastInput[1]='?' then ShowFlags;
    Item:=valu(LastInput);
    if (Item<32) and (Item>-1) then begin
      Mask:=setbitl(Mask,Item,not bitset(Mask,Item));
      ShowFlag(Item)
    end
  until (Item=0) or (UpCase(LastInput[1])='Q') or (UpCase(LastInput[1])='S') or hungupon;
  Flags:=Mask
end;

procedure EditSysopFlags(var Flags: LongInt);
var
  Mask: LongInt;
  Unused, Item: Byte;

  procedure ShowFlag(Bit: LongInt);
  begin
    case Bit of
      1: if flagset(Bit,Mask) then
        Write(Txt1($899,'1'))
      else Write(Txt1($89A,'1'));
      2: if flagset(Bit,Mask) then
        Write(Txt1($89B,'2'))
      else Write(Txt1($89C,'2'));
      3: if flagset(Bit,Mask) then
        Write(Txt1($89D,'3'))
      else Write(Txt1($89E,'3'));
      4: if flagset(Bit,Mask) then
        Write(Txt1($89F,'4'))
      else Write(Txt1($8A0,'4'));
      5: if flagset(Bit,Mask) then
        Write(Txt1($8A1,'5'))
      else Write(Txt1($8A2,'5'));
      6: if flagset(Bit,Mask) then
        Write(Txt1($8A3,'6'))
      else Write(Txt1($8A4,'6'));
      7: if flagset(Bit,Mask) then
        Write(Txt1($8A5,'7'))
      else Write(Txt1($8A6,'7'));
      8: if flagset(Bit,Mask) then
        Write(Txt1($8A7,'8'))
      else Write(Txt1($8A8,'8'));
      9: if flagset(Bit,Mask) then
        Write(Txt1($8A9,'9'))
      else Write(Txt1($8AA,'9'));
      10: if flagset(Bit,Mask) then
        Write(Txt1($8AB,'10'))
      else Write(Txt1($8AC,'10'));
      11: if flagset(Bit,Mask) then
        Write(Txt1($8AD,'11'))
      else Write(Txt1($8AE,'11'));
      12: if flagset(Bit,Mask) then
        Write(Txt1($8AF,'12'))
      else Write(Txt1($8B0,'12'));
      13: if flagset(Bit,Mask) then
        Write(Txt1($8B1,'13'))
      else Write(Txt1($8B2,'13'));
      14: if flagset(Bit,Mask) then
        Write(Txt1($8B3,'14'))
      else Write(Txt1($8B4,'14'));
      15: if flagset(Bit,Mask) then
        Write(Txt1($8B5,'15'))
      else Write(Txt1($8B6,'15'));
      16: if flagset(Bit,Mask) then
        Write(Txt1($8B7,'16'))
      else Write(Txt1($8B8,'16'));
      17: if flagset(Bit,Mask) then
        Write(Txt1($8B9,'17'))
      else Write(Txt1($8BA,'17'));
      18: if flagset(Bit,Mask) then
        Write(Txt1($8BB,'18'))
      else Write(Txt1($8BC,'18'));
      19: if flagset(Bit,Mask) then
        Write(Txt1($8BD,'19'))
      else Write(Txt1($8BE,'19'));
      20: if flagset(Bit,Mask) then
        Write(Txt1($8BF,'20'))
      else Write(Txt1($8C0,'20'));
      21: if flagset(Bit,Mask) then
        Write(Txt1($8C1,'21'))
      else Write(Txt1($8C2,'21'));
      22: if flagset(Bit,Mask) then
        Write(Txt1($8C3,'22'))
      else Write(Txt1($8C4,'22'));
      23: if flagset(Bit,Mask) then
        Write(Txt1($8C5,'23'))
      else Write(Txt1($8C6,'23'));
      24: if flagset(Bit,Mask) then
        Write(Txt1($8C7,'24'))
      else Write(Txt1($8C8,'24'));
      25: if flagset(Bit,Mask) then
        Write(Txt1($8C9,'25'))
      else Write(Txt1($8CA,'25'));
      26: if flagset(Bit,Mask) then
        Write(Txt1($8CB,'26'))
      else Write(Txt1($8CC,'26'));
      27: if flagset(Bit,Mask) then
        Write(Txt1($8CD,'27'))
      else Write(Txt1($8CE,'27'));
      28: if flagset(Bit,Mask) then
        Write(Txt1($8CF,'28'))
      else Write(Txt1($8D0,'28'));
      29: if flagset(Bit,Mask) then
        Write(Txt1($8D1,'29'))
      else Write(Txt1($8D2,'29'));
      30: if flagset(Bit,Mask) then
        Write(Txt1($8D3,'30'))
      else Write(Txt1($8D4,'30'));
      31: if flagset(Bit,Mask) then
        Write(Txt1($8D5,'31'))
      else Write(Txt1($8D6,'31'));
    end
  end;

  procedure ShowFlags;
  var
    Bit: Byte;
  begin
    Write(Txt($898));
    for Bit:=1 to 30 do ShowFlag(Bit)
  end;

begin
  Mask:=Flags;
  ShowFlags;
  repeat
    writestr(Txt($8D9)+'*');
    if LastInput[1]='?' then ShowFlags;
    Item:=valu(LastInput);
    if (Item<32) and (Item>-1) then begin
      setflag(Item,not flagset(Item,Mask),Mask);
      ShowFlag(Item)
    end
  until (Item=0) or (UpCase(LastInput[1])='Q') or (UpCase(LastInput[1])='S') or hungupon;
  Flags:=Mask
end;

procedure ShowUserItem(User: UserRec; Item: Byte);
var Key: Char;
begin
  if (Item>0) and (Item<13) then Key:=Chr(Item+64) else Key:=' ';
  if Item<=12 then case Item of
    0: begin
      Write(Txt2($1130,Key,strlong(User.UserID)));
      Write(Txt2($1132,Key,datestr(User.LastOn)));
      Write(Txt1($113B,'1'));
      Write(Txt1($113C,'2'));
      Write(Txt1($113D,'3'));
      Write(Txt1($113E,'4'));
      Write(Txt1($113F,'5'));
      Write(Txt1($1140,'6'));
      Write(Txt1($1141,'7'));
      Write(Txt1($1142,'8'));
      Write(Txt1($1143,'9'));
      Write(Txt1($1137,'V'));
      Write(Txt1($113A,'R'));
      Write(Txt1($1139,'S'));
      Write(Txt1($1138,'Q'))
    end;
    1: Write(Txt2($1144,Key,User.Handle));
    2: Write(Txt2($1146,Key,User.RealName));
    3: Write(Txt2($1148,Key,User.InternetName));
    4: Write(Txt2($114A,Key,User.PhoneNum));
    5: Write(Txt2($114C,Key,User.DataPhone));
    6: Write(Txt2($114E,Key,User.FaxPhone));
    7: Write(Txt2($1150,Key,User.Password));
    8: Write(Txt2($1152,Key,datestr(User.Expiration)));
    9: Write(Txt2($1154,Key,User.Note));
    10: Write(Txt2($1156,Key,User.PrivNote));
    11: Write(Txt2($1158,Key,User.Address[1]));
    12: Write(Txt2($115A,Key,User.Address[2]));
  end
end;

procedure ShowUserScreen(User: UserRec);
var
  Item: Byte;
begin
  Write(Txt2($1134,CurrentUser.RealName,CurrentUser.Handle));
  for Item:=1 to 12 do ShowUserItem(User,Item);
  ShowUserItem(User,0)
end;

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

procedure EditUserItem(var User: UserRec; Item: Byte);
begin
  case Item of
    1: begin
      InputLimit:=30;
      writestr(Txt($115E)+'*');
      if Length(LastInput)<>0 then User.Handle:=LastInput
    end;
    2: begin
      InputLimit:=30;
      writestr(Txt($1160)+'*');
      if Length(LastInput)<>0 then User.RealName:=LastInput
      else begin
        Write(Txt($1174));
        if GetYN(False) then User.RealName:=''
      end
    end;
    3: begin
      InputLimit:=30;
      writestr(Txt($1162)+'*');
      if Length(LastInput)<>0 then User.InternetName:=LastInput
      else begin
        Write(Txt($1174));
        if GetYN(False) then User.InternetName:=''
      end
    end;
    4: begin
      InputLimit:=12;
      writestr(Txt($1164)+'*');
      if Length(LastInput)<>0 then User.PhoneNum:=LastInput
      else begin
        Write(Txt($1174));
        if GetYN(False) then User.PhoneNum:=''
      end
    end;
    5: begin
      InputLimit:=12;
      writestr(Txt($1166)+'*');
      if Length(LastInput)<>0 then User.DataPhone:=LastInput
      else begin
        Write(Txt($1174));
        if GetYN(False) then User.DataPhone:=''
      end
    end;
    6: begin
      InputLimit:=12;
      writestr(Txt($1168)+'*');
      if Length(LastInput)<>0 then User.FaxPhone:=LastInput
      else begin
        Write(Txt($1174));
        if GetYN(False) then User.FaxPhone:=''
      end
    end;
    7: begin
      InputLimit:=15;
      writestr(Txt($1169)+'*');
      if Length(LastInput)<>0 then User.Password:=LastInput
    end;
    8: begin
      InputLimit:=8;
      writestr(Txt($116A)+'*');
      if (Length(LastInput)<>0) and validtime(LastInput) then
        User.Expiration:=dateval(LastInput)+timeval('12:00 AM')
      else begin
        Write(Txt($1174));
        if GetYN(False) then
          User.Expiration:=dateval('12/31/99')+timeval('12:00 AM')
      end
    end;
    9: begin
      InputLimit:=30;
      writestr(Txt($116C)+'*');
      if Length(LastInput)<>0 then User.Note:=LastInput
      else begin
        Write(Txt($1174));
        if GetYN(False) then User.Note:=''
      end
    end;
    10: begin
      InputLimit:=60;
      writestr(Txt($116E)+'*');
      if Length(LastInput)<>0 then User.PrivNote:=LastInput
      else begin
        Write(Txt($1174));
        if GetYN(False) then User.PrivNote:=''
      end
    end;
    11: begin
      InputLimit:=30;
      writestr(Txt($1170)+'*');
      if Length(LastInput)<>0 then User.Address[1]:=LastInput
      else begin
        Write(Txt($1174));
        if GetYN(False) then User.Address[1]:=''
      end
    end;
    12: begin
      InputLimit:=30;
      writestr(Txt($1172)+'*');
      if Length(LastInput)<>0 then User.Address[2]:=LastInput
      else begin
        Write(Txt($1174));
        if GetYN(False) then User.Address[2]:=''
      end
    end;
  end
end;

function UserEditor(var User: UserRec): Char;
var
  Finished: Boolean;
  Choice: Char;
  Draft: UserRec;
begin
  Draft:=User;
  ShowUserScreen(Draft);
  Finished:=False;
  repeat
    writestr(Txt($1136)+'@');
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
        Write(Txt($115C));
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

procedure ShowFoundUser(User: UserRec);
var
  Form: Integer;
  Available: array[1..5] of Char;
  Digit: String[1];
begin
  for Form:=1 to 5 do
    if User.InfoForms[Form]>-1 then begin
      Digit:=StrInt(Form);
      Available[Form]:=Digit[1]
    end else Available[Form]:=' ';
  Write(Txt10($1186,User.Handle,User.RealName,StrInt(User.Level),
    StrInt(User.UDLevel),strlong(User.UDPoints),Available[1],
    Available[2],Available[3],Available[4],Available[5]))
end;

procedure UserLookup(var User: UserRec; Mode: Byte);
var
  Choice: Char;
  Finished: Boolean;
begin
  Finished:=False;
  repeat
    ShowFoundUser(User);
    writestr(Txt($1189)+'@');
    Choice:=UpCase(LastInput[1]);
    case Choice of
      '1'..'5': writeprompt;
      'L': ShowLevels(User);
      'E': Choice:=UserEditor(User);
      'Q': Finished:=True
    end
  until Finished or hungupon
end;

procedure SelectUser(var Number: Integer);
var
  Choice: Char;
  Finished: Boolean;
  Draft: UserRec;
  Error: Integer;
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

procedure TransferUser;
var
  Number, Minutes, LevelIndex: Integer;
  Draft: UserRec;
  Found: Boolean;
  Search: String;

  procedure RestoreLevel;
  begin
    if TempSysop then begin
      Write(Txt($D52));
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
  writestr(Txt($118E)+'*');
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
      writestr(Txt1($1190,StrInt(Draft.RemainingTimeCredit))+'*');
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

procedure RemoveUser;
var
  Number, Unused1, Unused2: Integer;
  Draft: UserRec;
  Found: Boolean;
  Search: String;
begin
  writestr(Txt($1175)+'*');
  if Length(LastInput)=0 then Exit;
  Search:=UpString(LastInput);
  Reset(UFile);
  Number:=0;
  Found:=False;
  while (Number<FileSize(UFile)) and not Found do begin
    Inc(Number);
    Read(UFile,Draft);
    if Pos(Search,UpString(Draft.Handle))>0 then begin
      Write(Txt1($1173,Draft.Handle));
      if GetYN(Search=UpString(Draft.Handle)) then Found:=True
    end
  end;
  if not Found then begin
    close(UFile);
    Write(Txt($1171))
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
