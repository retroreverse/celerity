{ Chat room files and inter-node messages. }
{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit NODECHAT;

interface

type
  TChatLine = String[80];
  TChatMailbox = packed record
    Node: Byte;  { +0x00 Node in TChatMailbox }
    Name: String[30];  { +0x01 Name in TChatMailbox }
    Count: Byte;  { +0x20 Count in TChatMailbox }
    Lines: array[1..10] of TChatLine  { +0x21 Lines entries in TChatMailbox }
  end;

function OpenShared(var F: File; RecSize: Word; Mode: Byte): Byte;
procedure ChatRoom;
procedure WriteTranscript(Line: TChatLine);
procedure ReadChatMail;
procedure SendChatLine(Line: TChatLine; Silent: Boolean);
procedure GroupChat;
procedure MultiChat;

implementation

uses CRT, TASKER, Vars, SUBS1, GENSUBS, MAINCORE, MODEM, CALLOG, TITLEPG, TERMIO, LANGTEXT;

{ Return Error after calling TimeSlice. }
function OpenShared(var F: File; RecSize: Word; Mode: Byte): Byte;
var
  Attempts, SavedMode: Byte;  { Attempts and saved mode for OpenShared }
  Error: Word;  { Error status }
begin
  SavedMode:=FileMode;
  FileMode:=Mode;
  if RecSize=0 then Reset(F,128)
  else Reset(F,RecSize);
  Error:=IOResult;
  Attempts:=0;
  while (Error=5) and (Attempts<5000) do begin
    if RecSize=0 then Reset(F,128)
    else Reset(F,RecSize);
    Error:=IOResult;
    Inc(Attempts);
    TimeSlice;
    Delay(10)
  end;
  FileMode:=SavedMode;
  OpenShared:=Error
end;

{ Update LastActivity and Input during ChatRoom. }
procedure ChatRoom;
type
  RoomRecord = packed record
    Owner: String[30];  { +0x00 Owner in RoomRecord }
    Nodes: array[1..10] of Byte;  { +0x1F Nodes entries in RoomRecord }
    Names: array[1..10] of String[30];  { +0x29 Names entries in RoomRecord }
    PrivateRoom: Boolean  { +0x15F Private room flag in RoomRecord }
  end;
  ChatPane = packed record
    Node, Column, Row: Byte;  { +0x00 Node, column and row in ChatPane }
    Line: TChatLine  { +0x03 Line in ChatPane }
  end;
var
  Panes: array[1..10] of ChatPane;  { Panes table for ChatRoom }
  PaneHeight, Occupied: Byte;  { Pane height and occupied for ChatRoom }
  Room: RoomRecord;  { Room for ChatRoom }
  I: Byte;
  Done: Boolean;  { Signals completion of the loop }
  Ch: Char;  { Result of functionkey }
  Input: TChatLine;  { Input for ChatRoom }
  Key: ChatKey;  { Key for ChatRoom }
  LastActivity: LongInt;  { Last activity for ChatRoom }

{ Read room and update Error. }
procedure ReadRoom;
var
  F: File of RoomRecord;  { File opened using Setup.Multi_Dir }
  Error: Byte;  { Error from OpenShared }
begin
  Assign(F,Setup.Multi_Dir+'Chatroom.'+StrInt(NodeStatus.DirectPipe));
  Error:=OpenShared(File(F),SizeOf(RoomRecord),18);
  if Error=5 then
    repeat
      close(F);
      Error:=OpenShared(File(F),SizeOf(RoomRecord),18)
    until (Error<>5) or hungupon;
  if (Error<>0) and (Error<>5) then close(F)
  else begin
    Read(F,Room);
    close(F)
  end
end;

{ Write room and update Error. }
procedure WriteRoom;
var
  F: File of RoomRecord;  { File opened using Setup.Multi_Dir }
  Error: Byte;  { Error from OpenShared }
begin
  Assign(F,Setup.Multi_Dir+'Chatroom.'+StrInt(NodeStatus.DirectPipe));
  Error:=OpenShared(File(F),SizeOf(RoomRecord),18);
  if (Error<>0) and (Error<>5) then begin
    Rewrite(F);
    Write(F,Room);
    close(F)
  end else begin
    Rewrite(F);
    Write(F,Room);
    close(F)
  end
end;

{ Pack room and update Error. }
procedure PackRoom;
var
  F: File of RoomRecord;  { File opened using Setup.Multi_Dir }
  Error, Slot, NextSlot: Byte;  { Error, slot and next slot for PackRoom }
begin
  ReadRoom;
  Assign(F,Setup.Multi_Dir+'Chatroom.'+StrInt(NodeStatus.DirectPipe));
  Error:=OpenShared(File(F),SizeOf(RoomRecord),18);
  if (Error<>0) and (Error<>5) then begin
    Rewrite(F);
    Write(F,Room);
    close(F)
  end else begin
    for Slot:=1 to 9 do
      if Room.Nodes[Slot]=0 then begin
        for NextSlot:=Slot to 9 do
          with Room do begin
            Nodes[NextSlot]:=Nodes[NextSlot+1];
            Names[NextSlot]:=Names[NextSlot+1]
          end;
        Room.Nodes[10]:=0;
        Room.Names[10]:=''
      end;
    Rewrite(F);
    Write(F,Room);
    close(F)
  end
end;

{ Count participants in the chat room. }
function CountRoom: Byte;
var
  Unused: File;  { Binary file handle for CountRoom }
  Slot, Count: Byte;  { Slot and count for CountRoom }
begin
  PackRoom;
  ReadRoom;
  Count:=1;
  for Slot:=1 to 10 do
    if (Room.Nodes[Slot]<>0) and (Room.Nodes[Slot]<>Setup.BBSNode) then Inc(Count);
  CountRoom:=Count;
  Occupied:=Count
end;

{ Draw panes and update Rows. }
procedure DrawPanes;
var
  Slot, Unused, Rows, Count: Byte;  { Slot, unused, rows and count for DrawPanes }
begin
  ansicls;
  Count:=CountRoom;
  case CurrentUser.DisplayLen of
    0..40: Rows:=24;
    41..45: Rows:=42;
    46..50: Rows:=48;
    51..100: Rows:=CurrentUser.DisplayLen div 2-2
  end;
  PaneHeight:=Rows div Count;
  Rows:=0;
  for Slot:=1 to Count do begin
    ansigotoxy(1,(Slot-1)*PaneHeight+1);
    Write(Txt2(3000,Room.Names[Slot],StrInt(Room.Nodes[Slot])));
    with Panes[Slot] do begin
      ansigotoxy(1,(Slot-1)*PaneHeight+2);
      ansicolor(Slot+1);
      Write(Line);
      Column:=Length(Line)+0;
      Row:=2;
      Node:=Slot
    end
  end
end;

{ Show chat character and update Pane. }
procedure ShowChatChar(NodeID: Byte; Ch: Char);
var
  Slot, CarryLength, Pane, Count, Unused: Byte;  { Slot, carry length, pane, count and unused for ShowChatChar }
  Carry: TChatLine;  { Carry for ShowChatChar }
begin
  Count:=0;
  Pane:=0;
  UserBreak:=False;
  AbortOutput:=True;
  for Slot:=1 to 10 do begin
    if Room.Nodes[Slot]=NodeID then Pane:=Slot;
    if Room.Nodes[Slot]>0 then Inc(Count)
  end;
  if NodeID=0 then
    if Ch='@' then begin
      DrawPanes;
      Exit
    end else Exit;
  ansicolor(Pane+1);
  with Panes[Pane] do begin
    Inc(Column);
    if Column>79 then begin
      Carry:='';
      Slot:=80;
      while (Slot>0) and (Line[Slot]<>' ') and (Ch<>' ') do Dec(Slot);
      if Slot=0 then Carry:=''
      else begin
        Carry:=Copy(Line,Slot+1,Length(Line)-Slot);
        CarryLength:=Length(Carry);
        Line:=Copy(Line,1,Slot);
        if CarryLength>0 then begin
          ansigotoxy(Slot,(Pane-1)*PaneHeight+Row);
          ansiclreol
        end
      end;
      Inc(Row);
      Column:=1;
      if Row>PaneHeight then begin
        for Slot:=2 to PaneHeight do begin
          ansigotoxy(1,(Pane-1)*PaneHeight+Slot);
          ansiclreol
        end;
        ansigotoxy(1,(Pane-1)*PaneHeight+2);
        ansicolor(Pane+1);
        Write(Line);
        Row:=3
      end;
      ansigotoxy(Column,(Pane-1)*PaneHeight+Row);
      ansicolor(Pane+1);
      Write(Carry);
      Line:=Carry;
      Column:=Column+Length(Line)
    end;
    if Ch=#13 then begin
      Inc(Row);
      Column:=1;
      if Row>PaneHeight then begin
        for Slot:=2 to PaneHeight do begin
          ansigotoxy(1,(Pane-1)*PaneHeight+Slot);
          ansiclreol
        end;
        ansigotoxy(1,(Pane-1)*PaneHeight+2);
        ansicolor(Pane+1);
        Write(Line);
        Row:=3
      end;
      Line:=''
    end;
    ansigotoxy(Column,(Pane-1)*PaneHeight+Row);
    case Ch of
      #8,#127,#14: begin
        if Column>0 then Dec(Column);
        if Column>0 then Dec(Column);
        if Length(Line)>0 then Dec(Line[0]);
        Write(#8' '#8)
      end;
      #0..#31,#255: begin
        Line:=Copy(Line,1,Length(Line)-1);
        Dec(Column)
      end;
      #32..#254: begin
        Write(Ch);
        Line:=Line+Ch
      end
    end
  end
end;

{ Send chat chars and update AbortOutput. }
procedure SendChatChars(NodeID: Byte; Value: String);
var
  Slot, I: Integer;  { Slot and i for SendChatChars }
  Unused: File;  { Binary file handle for SendChatChars }
  F: File of Char;  { File opened using Setup.Multi_Dir }
  Sender: Char;  { Data written to F }
  Error: Byte;  { Error from OpenShared }
begin
  AbortOutput:=True;
  ReadRoom;
  for Slot:=1 to 10 do
    with Room do
      if (Nodes[Slot]>0) and (Nodes[Slot]<>Setup.BBSNode) then begin
        Assign(F,Setup.Multi_Dir+'dc'+StrInt(Nodes[Slot])+'.'+StrInt(NodeStatus.DirectPipe));
        Error:=OpenShared(File(F),1,18);
        if Error=5 then
          repeat
            close(F);
            Error:=OpenShared(File(F),1,18)
          until (Error<>5) or hungupon;
        if Error<>0 then Rewrite(F)
        else Seek(F,FileSize(F));
        Sender:=Chr(NodeID+Ord('0'));
        for I:=1 to Length(Value) do begin
          Write(F,Sender);
          Write(F,Value[I])
        end;
        close(F)
      end
end;

{ Update AbortOutput and Error for ChatRoom. }
procedure ReceiveChatChars;
var
  F: File of Char;  { File opened using Setup.Multi_Dir }
  Sender, Key: Char;  { Sender and key for ReceiveChatChars }
  I: Integer;
  Error: Byte;  { Error from OpenShared }
begin
  AbortOutput:=True;
  Assign(F,Setup.Multi_Dir+'dc'+StrInt(Setup.BBSNode)+'.'+StrInt(NodeStatus.DirectPipe));
  Error:=OpenShared(File(F),1,18);
  if Error=5 then
    repeat
      close(F);
      Error:=OpenShared(File(F),1,18)
    until (Error<>5) or hungupon;
  if (Error<>0) and (Error<>5) then close(F)
  else begin
    if FileSize(F)>0 then
      for I:=1 to Integer(FileSize(F) div 2) do begin
        Read(F,Sender);
        Read(F,Key);
        ShowChatChar(valu(Sender),Key)
      end;
    Seek(F,0);
    Truncate(F);
    close(F)
  end
end;

{ Update Line and Command for ChatRoom. }
function ChatCommands: Boolean;
var
  Line: String;  { Line for ChatCommands }
  I: Byte;
  Command: Char;  { Command being processed }
  Unused: Word;
begin
  ChatCommands:=False;
  ShowChatChar(Setup.BBSNode,#13);
  Line:='Chat Commands:   L)ist Online Users    M)essage to Another User   R)edraw '#13;
  for I:=1 to Length(Line) do ShowChatChar(Setup.BBSNode,Line[I]);
  Line:='                 Q)uit (exit chat)     ';
  Line:=Line+' -->';
  for I:=1 to Length(Line) do ShowChatChar(Setup.BBSNode,Line[I]);
  repeat until KeyPressed or (NumChars>0) or hungupon;
  if KeyPressed then Command:=ReadKey
  else if NumChars>0 then Command:=GetChar
  else Exit;
  ShowChatChar(Setup.BBSNode,#13);
  case UpCase(Command) of
    'R': DrawPanes;
    'L': begin
      ansicls;
      ListNodes;
      writeprompt;
      DrawPanes
    end;
    'M': begin
      ansicls;
      NodeMessage(False);
      DrawPanes
    end;
    'Q': ChatCommands:=True
  end
end;

{ Enter room and update Error. }
procedure EnterRoom(RoomID: Byte);
var
  Attempts, Error: Byte;  { Attempts and error for EnterRoom }
  F: File of RoomRecord;  { File opened using Setup.Multi_Dir }

{ Create room and update NodeStatus.DirectPipe. }
function CreateRoom: Boolean;
var Slot: Byte;  { Index into Nodes }
begin
  close(F);
  CreateRoom:=False;
  Write(Txt(3002));
  if not GetYN(False) then Exit
  else begin
    CreateRoom:=True;
    NodeStatus.DirectPipe:=RoomID;
    setnodestatus(14);
    FillChar(Room,SizeOf(Room),0);
    for Slot:=1 to 10 do Room.Nodes[Slot]:=0;
    for Slot:=1 to 10 do Room.Names[Slot]:='';
    Room.Owner:=OnlineName;
    Room.PrivateRoom:=False;
    Room.Nodes[1]:=Setup.BBSNode;
    Room.Names[1]:=OnlineName+'';
    WriteRoom;
    SendChatChars(0,'@')
  end
end;

begin
  Write(Txt1(3006,StrInt(RoomID)));
  Assign(F,Setup.Multi_Dir+'Chatroom.'+StrInt(RoomID));
  Error:=OpenShared(File(F),SizeOf(RoomRecord),18);
  Attempts:=0;
  if Error=5 then
    repeat
      Inc(Attempts);
      close(F);
      Delay(50);
      Error:=OpenShared(File(F),SizeOf(RoomRecord),18)
    until (Error<>5) or hungupon or (Attempts>250);
  if Error=5 then begin
    close(F);
    Write(Txt(3008));
    Exit
  end;
  if (Error<>0) and (Error<>5) then begin
    close(F);
    if not CreateRoom then Exit;
    Exit
  end;
  Read(F,Room);
  Error:=0;
  for Attempts:=1 to 10 do
    if Room.Nodes[Attempts]<>0 then Inc(Error);
  if Error>Setup.Ext204.MaxChatNodes then begin
    Write(Txt1(3010,StrInt(Setup.Ext204.MaxChatNodes)));
    close(F);
    Exit
  end;
  if Room.PrivateRoom and (Room.Owner<>OnlineName) and (Error>0) then begin
    Write(Txt(3012));
    close(F);
    Exit
  end;
  if (Error=0) and not CreateRoom then begin
    close(F);
    Exit
  end;
  Attempts:=1;
  while (Room.Nodes[Attempts]<>0) and (Room.Nodes[Attempts]<>Setup.BBSNode) do Inc(Attempts);
  Room.Nodes[Attempts]:=Setup.BBSNode;
  Room.Names[Attempts]:=OnlineName+'';
  Seek(F,0);
  Write(F,Room);
  close(F);
  NodeStatus.DirectPipe:=RoomID;
  setnodestatus(14);
  SendChatChars(0,'@');
  SendChatChars(Setup.BBSNode,'[Entered Chat]'#13)
end;

{ Update Slot and NodeStatus.DirectPipe for ChatRoom. }
procedure LeaveRoom;
var Slot: Byte;  { Index into Nodes }
begin
  if hungupon then SendChatChars(Setup.BBSNode,'[Lost Carrier]'#13)
  else SendChatChars(Setup.BBSNode,'[Exited Chat]'#13);
  ReadRoom;
  for Slot:=1 to 10 do
    if Room.Nodes[Slot]=Setup.BBSNode then Room.Nodes[Slot]:=0;
  WriteRoom;
  SendChatChars(0,'@');
  NodeStatus.DirectPipe:=0;
  setnodestatus(8)
end;

begin
  Done:=False;
  LastActivity:=now;
  EnterRoom(1);
  if NodeStatus.DirectPipe=0 then Exit;
  for I:=1 to 10 do Panes[I].Line:='';
  DrawPanes;
  Input:='Press [ESC] For Chat Commands'#13;
  for I:=1 to Length(Input) do ShowChatChar(Setup.BBSNode,Input[I]);
  repeat
    repeat
      if not KeyPressed and (NumChars=0) then Delay(50);
      ReceiveChatChars
    until KeyPressed or (NumChars>0) or (LastActivity+60<now) or hungupon;
    LastActivity:=now;
    if KeyPressed or (NumChars>0) then
      with Panes[Setup.BBSNode] do
        if KeyPressed then
          while KeyPressed do begin
            bioschatkey(Key);
            Ch:=Key.Code;
            if Key.Extended then Ch:=functionkey(Word(Key));
            case Ch of
              '|': ;
              #27: Done:=ChatCommands
              else begin
                ShowChatChar(Setup.BBSNode,Ch);
                SendChatChars(Setup.BBSNode,Ch)
              end
            end
          end
        else if NumChars>0 then
          while (NumChars>0) and not hungupon do begin
            Input:='';
            while (NumChars>0) and (Length(Input)<40) do Input:=Input+GetChar;
            for I:=1 to Length(Input) do
              case Input[I] of
                #27: Done:=ChatCommands
                else begin
                  ShowChatChar(Setup.BBSNode,Input[I]);
                  SendChatChars(Setup.BBSNode,Input[I])
                end
              end;
            ReceiveChatChars
          end
  until Done or hungupon;
  ansicls;
  LeaveRoom
end;

{ Write transcript using _chat.nd. }
procedure WriteTranscript(Line: TChatLine);
var Transcript: Text;  { File opened using Setup.Node_Dir }
begin
  Assign(Transcript, Setup.Node_Dir+Copy(Setup.Acronym+'___',1,3)+'_chat.nd'+StrInt(Setup.BBSNode));
  Append(Transcript);
  if IOResult<>0 then Rewrite(Transcript);
  Writeln(Transcript,stripctrl(Line));
  TextClose(Transcript);
  close(Transcript)
end;

{ Read chat mail using Chat.dat. }
procedure ReadChatMail;
var
  Mail: File of TChatMailbox;  { File opened using Setup.Multi_Dir }
  Entry: TChatMailbox;  { Data read from Mail }
  Unused, I: Byte;  { Reserved storage }
begin
  Assign(Mail,Setup.Multi_Dir+'Chat.dat');
  Reset(Mail);
  Seek(Mail,Setup.BBSNode);
  Read(Mail,Entry);
  if Entry.Count>0 then begin
    for I:=1 to Entry.Count do begin
      Writeln(Entry.Lines[I]);
      WriteTranscript(Entry.Lines[I])
    end;
    Entry.Count:=0;
    Seek(Mail,Setup.BBSNode);
    Write(Mail,Entry)
  end;
  close(Mail)
end;

{ Send chat line using Chat.dat. }
procedure SendChatLine(Line: TChatLine; Silent: Boolean);
var
  Mail: File of TChatMailbox;  { File opened using Setup.Multi_Dir }
  Entry: TChatMailbox;  { Data written to Mail }
  Node, I: Byte;  { Node and i for SendChatLine }
begin
  if Length(Line)<1 then Exit;
  if Line[1]=#8 then Exit;
  Assign(Mail,Setup.Multi_Dir+'Chat.dat');
  Reset(Mail);
  if IOResult<>0 then begin
    close(Mail);
    Delay(500);
    Reset(Mail)
  end;
  if IOResult<>0 then begin
    Rewrite(Mail);
    for Node:=0 to 8 do begin
      Entry.Node:=Node;
      Entry.Name:='Nobody';
      Entry.Count:=0;
      for I:=1 to 10 do Entry.Lines[I]:=dotline;
      Seek(Mail,Node);
      Write(Mail,Entry)
    end
  end;
  for Node:=0 to 8 do begin
    Seek(Mail,Node);
    Read(Mail,Entry);
    Entry.Node:=Node;
    Inc(Entry.Count);
    if Entry.Count>10 then Entry.Count:=10
    else begin
      if UpString(Copy(Line,1,2))='/A' then
        Entry.Lines[Entry.Count]:=#20+OnlineName+Copy(Line,3,Length(Line)-2)
      else if UpString(Copy(Line,1,2))='/W' then begin
        if Node<>valu(Line[3]) then
          Entry.Lines[Entry.Count]:=#20'<Whisper>'
        else Entry.Lines[Entry.Count]:=#20+OnlineName+Copy(Line,4,Length(Line)-2)
      end else
        case Setup.BBSNode of
          0,5,8: Entry.Lines[Entry.Count]:=#20+Copy(OnlineName+blankline,1,16)+#22+'>'+#20+Line;
          1: Entry.Lines[Entry.Count]:=#19+Copy(OnlineName+blankline,1,16)+#22+'>'+#19+Line;
          2: Entry.Lines[Entry.Count]:=#16+Copy(OnlineName+blankline,1,16)+#22+'>'+#16+Line;
          3,6: Entry.Lines[Entry.Count]:=#21+Copy(OnlineName+blankline,1,16)+#22+'>'+#21+Line;
          4,7: Entry.Lines[Entry.Count]:=#23+Copy(OnlineName+blankline,1,16)+#22+'>'+#23+Line
        end;
      Seek(Mail,Node);
      if Node<>Setup.BBSNode then Write(Mail,Entry)
    end
  end;
  close(Mail);
  WriteTranscript(Copy(OnlineName,1,16)+'>'+Line)
end;

{ Update PendingCommand and NodeChatPrompt during GroupChat. }
procedure GroupChat;
var
  UnusedFile: File;  { Binary file handle for GroupChat }
  Done: Boolean;  { Signals completion of the loop }
  Unused: array[1..843] of Byte;
  UnusedByte: Byte;  { Reserved storage }
  CommandSent, PendingCommand: Boolean;  { Command sent and pending command flag for GroupChat }

{ Show chat help. }
procedure ShowChatHelp;
begin
  Writeln;
  Writeln(#20'/?   '#21'Help');
  Writeln(#20'/L   '#21'List online users');
  Writeln(#20'/T   '#21'Download Transcript');
  Writeln(#20'/D   '#21'Enter Direct Chat');
  Writeln(#20'/Wn  '#21'Whisper to node n');
  Writeln(#20'/Q   '#21'Quit')
end;

begin
  setnodestatus(8);
  PendingCommand:=False;
  NodeChatPrompt:=OnlineName+'>';
  Done:=False;
  Writeln(#18'Entering multi-node chat.  Enter /? for help.');
  Writeln(#18'Note: You will not get a prompt until you begin typing.'#13);
  SendChatLine('[Entered Chat - '+timestr(now)+' '+
    datestr(now)+']',False);
  WriteSystemLog(20,1,'');
  repeat
    clearbreak;
    AbortOutput:=True;
    repeat
      if NumChars=0 then Delay(1000);
      ReadChatMail
    until KeyPressed or (NumChars>0) or hungupon;
    case Setup.BBSNode of
      0,5,8: Write(#20);
      1: Write(#19);
      2: Write(#16);
      3,6: Write(#21);
      4,7: Write(#23)
    end;
    Write(Copy(CurrentUser.Handle+blankline,1,16)+#22'>');
    case Setup.BBSNode of
      0,5,8: Write(#20);
      1: Write(#19);
      2: Write(#16);
      3,6: Write(#21);
      4,7: Write(#23)
    end;
    InputLimit:=60;
    LineEditorInput:=True;
    getstr(5);
    if LastInput[1]='/' then begin
      case UpCase(LastInput[2]) of
        '?': ShowChatHelp;
        'L': ListNodes;
        'Q': begin
          Done:=True;
          SendChatLine('[Exited Chat - '+timestr(now)+']',False)
        end;
        'A','W': begin
          CommandSent:=True;
          SendChatLine(LastInput,True)
        end;
        'C': SendChatLine('',True)
      end
    end else if Length(LastInput)>0 then begin
      SendChatLine(LastInput,PendingCommand);
      PendingCommand:=False
    end;
    LastInput:=blankline;
    if hungupon then SendChatLine('[Carrier Lost]',False)
  until (Done=True) or hungupon;
  WriteSystemLog(20,2,'');
  setnodestatus(4)
end;

{ Update IgnoreNotes during MultiChat. }
procedure MultiChat;
begin
  if Setup.BBSNode=0 then Exit;
  if Setup.Ext204.MaxChatNodes=0 then Exit;
  IgnoreNotes:=False;
  ListNodes;
  if Setup.Ext204.UseChatRooms then ChatRoom
  else GroupChat
end;

begin
end.
