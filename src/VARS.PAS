{ Shared session variables and file handles. }
{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit VARS;

interface

uses Dos, Records;

type
  QuoteFormat = packed record
    Header, Prefix, Footer: String[80]  { +0x00 Header, prefix and footer in QuoteFormat }
  end;

  ScrollKeyRec = packed record
    Prefix: array[1..22] of Byte;  { +0x00 Prefix entries in ScrollKeyRec }
    Command: String[60];  { +0x16 Command being processed }
    Key: String[5];  { +0x53 Key in ScrollKeyRec }
  end;

  ByteBlock = array[1..256] of Byte;
  MessageParameters = array[0..9] of String[80];

  FileNetBatchEntry = packed record
    case Boolean of
      True: (Rec: FileRec; Base: String[80]; Number: Word; Area: Byte);
      False: (Prefix: array[1..39] of Byte;
    Name: String[31];  { Name in FileNetBatchEntry }
    Path: String[50];  { Path in FileNetBatchEntry }
    Points: Integer;  { Points in FileNetBatchEntry }
    Size: LongInt;  { Size in FileNetBatchEntry }
    Reserved: array[1..84] of Byte;  { Reserved space in FileNetBatchEntry }
    Free: Boolean;  { Free flag in FileNetBatchEntry }
    Tail: array[1..140] of Byte)  { Tail entries in FileNetBatchEntry }
  end;
  FileNetBatch = array[0..50] of FileNetBatchEntry;

  MailLinkPtr = ^MailLink;
  MailLink = record
    Position: LongInt;  { +0x00 Position in MailLink }
    Next, Previous: MailLinkPtr  { Next and previous in MailLink }
  end;

var
  FirstVariable: Byte;  { First variable in VARS }
  ScreenRows: Integer;  { Height of the terminal in rows }
  ScrollLine: Integer absolute ScreenRows;  { Scroll line in VARS }
  ScreenColumns: Integer;  { Width of the terminal in columns }
  Usr: Text;  { Text stream }
  DirectOut: Text;  { Text stream }
  DirectIn: Text;  { Text stream }
  UNum: Integer;  { U number in VARS }
  KeyBuffer: ByteBlock;  { Pending keyboard input }
  Params: MessageParameters;  { Params in VARS }
  AccessInputs: array[0..9] of Integer;  { Access inputs table }
  LocalCall: Boolean;  { Local call flag }
  ChatMode: Boolean;  { Chat mode flag }
  SessionEnded: Boolean;  { Session ended flag }
  StatusBaud: LongInt;  { Status baud in VARS }
  ConnectBaud: LongInt;  { Speed reported on connection }
  ConnectText: String;  { Modem connection response }
  ConnHST: Boolean;  { Conn hst flag }
  ErrorCorrectingConnection: Boolean;  { Error correcting connection flag }
  ConnV32: Boolean;  { Conn v32 flag }
  ConnV42: Boolean;  { Conn v42 flag }
  ConnV32bis: Boolean;  { Conn v32bis flag }
  ConnV42bis: Boolean;  { Conn v42bis flag }
  ConnREL: Boolean;  { Conn rel flag }
  ConnMNP5: Boolean;  { Conn mnp5 flag }
  ConnLAPM: Boolean;  { Conn lapm flag }
  OnlineName: String[30];  { Name displayed while the caller is online }
  ArqConnect: Boolean;  { Arq connect flag }
  CurrentUser: UserRec;  { Account for the active session }
  StartupUserNumber: Integer;  { Startup user number in VARS }
  CheckSysopPw: Boolean;  { Check sysop pw flag }
  SplitEcho: Boolean absolute CheckSysopPw;  { Split echo in VARS }
  nochain: Boolean;  { Nochain flag }
  InitSpare4: Boolean absolute nochain;  { Init spare4 in VARS }
  UserBreak: Boolean;  { User break flag }
  xpressed: Boolean;  { Xpressed flag }
  UseSplitChat: Boolean;  { Use split chat flag }
  SplitPending: Boolean;  { Split pending flag }
  ChatType3: Boolean;  { Chat type3 flag }
  UnusedFlagA: Boolean;  { Reserved storage }
  InitSpare5: Boolean;  { Init spare5 flag }
  UnusedFlagB: Boolean;  { Reserved storage }
  HotkeyFlag: Boolean;  { Hotkey flag flag }
  TimeLock: Boolean;  { Time lock flag }
  SubLock: Boolean;  { Sub lock flag }
  TempSysop: Boolean;  { Temporary sysop flag }
  SplitMode: Boolean;  { Split mode flag }
  LocalCommand: Boolean;  { Local command flag }
  RemoteLineFeeds: Boolean;  { Remote line feeds flag }
  ChatFlag: Boolean;  { Chat flag flag }
  LogonReset: Boolean absolute ChatFlag;  { Logon reset in VARS }
  dontstop: Boolean;  { Dontstop flag }
  AbortOutput: Boolean;  { Abort output flag }
  LineEditorInput: Boolean;  { Line editor input flag }
  PreserveLeadingSpaces: Boolean;  { Preserve leading spaces flag }
  SysopNext: Boolean;  { Sysop next flag }
  InGetStr: Boolean;  { In get string flag }
  PipeSeen: Boolean;  { Pipe seen flag }
  BangCodes: Boolean;  { Bang codes flag }
  PipePrefix: String[5];  { Pipe prefix in VARS }
  PipeFlag: Boolean absolute PipePrefix;  { Pipe flag in VARS }
  InPipe: Boolean;  { In pipe flag }
  RepeatOn: Boolean;  { Repeat on flag }
  InAtCode: Boolean;  { In at code flag }
  AtCode: String[5];  { At code in VARS }
  RegularLevel: Integer;  { Default access level }
  RegularXferLevel: Integer;  { Default file transfer access level }
  OutputLineCount: Word;  { Lines sent to the display }
  LastRemoteColor: Word;  { Last color sent to the remote terminal }
  LockedTime: Integer;  { Locked time in VARS }
  SubLockedTime: Integer;  { Sub locked time in VARS }
  IOCode: Integer;  { Status of the last I/O operation }
  InputLimit: Integer;  { Maximum input length }
  StartupVideoSegment: Word;  { Startup video segment in VARS }
  LastInput: String[80];  { Previous caller input }
  ChainedInput: String[80];  { Chained input in VARS }
  ChatPartner: String[80];  { Other participant in the chat session }
  NodeChatPrompt: String[80];  { Prompt used during node chat }
  StatusViewPad: Byte;  { Status view pad in VARS }
  StatusView: Byte;  { Status view in VARS }
  RestoreMainWindow: Boolean;  { Restore main window flag }
  MainLevelActive: Boolean;  { Main level active flag }
  NextMenu: Byte;  { Menu to enter on the next dispatch }
  ScanCount: Byte;  { Scan count in VARS }
  SysopScan: Boolean;  { Sysop scan flag }
  NodeTimeout: Integer;  { Node timeout in VARS }
  LiteralInput: Boolean;  { Literal input flag }
  IsAuthor: Boolean;  { Is author flag }
  QwkPending: Boolean;  { QWK pending flag }
  LastMinute: Integer;  { Last minute in VARS }
  PostCallRatio: Word;  { Posts relative to calls }
  UploadDownloadRatio: Word;  { Uploads relative to downloads }
  GeneralRatio: Word;  { General ratio in VARS }
  DszLogPath: String[80];  { Location of the external transfer log }
  ActivityFlag: Boolean;  { Activity flag flag }
  PageCount: Byte absolute ActivityFlag;  { Page count in VARS }
  NodeStatus: NodeIDRec;  { Working NodeIDRec record }
  SavedNodeActivity: Byte;  { Saved node activity in VARS }
  InitSpare1: Boolean;  { Init spare1 flag }
  ForceHangup: Boolean;  { Force hangup flag }
  Online: Boolean;  { Online flag }
  ModemInLock: Boolean;  { Modem in lock flag }
  ModemOutLock: Boolean;  { Modem out lock flag }
  PreviousLogon: LongInt;  { Timestamp of the preceding login }
  DateMode: Boolean;  { Date mode flag }
  InitSpare3: Boolean absolute DateMode;  { Init spare3 in VARS }
  InitSpare6: Boolean;  { Init spare6 flag }
  InitSparePad: Byte;  { Init spare pad in VARS }
  InitSpare8: Boolean;  { Init spare8 flag }
  PadWithDots: Boolean;  { Reserved storage }
  SlashSeen: Boolean;  { Slash seen flag }
  InitSpare7: Boolean;  { Init spare7 flag }
  FullScreenReserved: array[1..82] of Byte;  { Full screen reserved table }
  FullScreen: Boolean;  { Full screen flag }
  InitSpare2: Boolean absolute FullScreen;  { Init spare2 in VARS }
  TitleHeightPad: Byte;  { Title height pad in VARS }
  TitleHeightReserved: array[1..79] of Byte;  { Title height reserved table }
  TitleHeight: Byte;  { Title height in VARS }
  SysopFlagsEnabled: Boolean;  { Sysop flags enabled flag }
  RegCheckPad1: Byte;  { Reg check pad1 in VARS }
  RegCheckPad2: LongInt;  { Reg check pad2 in VARS }
  RegistrationChecksum: LongInt;  { Registration checksum in VARS }
  KeyFailure: Boolean;  { Key failure flag }
  Tampered: Boolean absolute KeyFailure;  { Tampered in VARS }
  ShowTitlePad: Byte;  { Show title pad in VARS }
  ShowTitle: Boolean;  { Show title flag }
  StartupFlag: Boolean;  { Startup flag flag }
  NewDay: Boolean;  { New day flag }
  BiosTicks: ^LongInt;  { Pointer to BIOS ticks storage }
  AllowedTime: Integer;  { Allowed time in VARS }
  LogonTime: LongInt;  { Logon time in VARS }
  InstantLogon: Boolean;  { Instant logon flag }
  ScreenOut: Boolean;  { Screen out flag }
  LanguagePath: String[80];  { Language path in VARS }
  MenuPath: String[80];  { Menu path in VARS }
  LineNoise: Boolean;  { Line noise flag }
  TerminalEmulation: Byte;  { Terminal emulation in VARS }
  SessionNaplps: Boolean;  { Session naplps flag }
  SessionRIP: Boolean;  { Session rip flag }
  ShowKludges: Boolean;  { Show kludges flag }
  LoginStat1: LongInt;  { Login stat1 in VARS }
  LoginStat2: LongInt;  { Login stat2 in VARS }
  LoginStat3: LongInt;  { Login stat3 in VARS }
  LoginStat4: LongInt;  { Login stat4 in VARS }
  LoginStat5: Byte;  { Login stat5 in VARS }
  DailyDownloadLimit: Word;  { Daily download limit in VARS }
  LocalLogin: Boolean;  { Local login flag }
  IgnoreNotes: Boolean;  { Ignore notes flag }
  QuietXfer: Boolean;  { Quiet transfer flag }
  SkipNewscan: Boolean;  { Skip newscan flag }
  ConnectParams: String[30];  { Connect params in VARS }
  SnoopBuffer: array[1..1024] of Char;  { Snoop buffer table }
  SnoopedChars: Integer;  { Snooped chars in VARS }
  PendingScroll: array[1..1024] of Char;  { Pending scroll table }
  PendingScrollChars: Word;  { Pending scroll chars in VARS }
  TrapBuffer: array[1..1024] of Char;  { Trap buffer table }
  TrappedChars: Integer;  { Trapped chars in VARS }
  PrinterBuffer: array[1..512] of Char;  { Printer buffer table }
  PrinterChars: Integer;  { Printer chars in VARS }
  TextTrap: Boolean;  { Text trap flag }
  Snoop: Boolean;  { Snoop flag }
  ScrollCapture: Boolean;  { Scroll capture flag }
  PrinterEcho: Boolean;  { Printer echo flag }
  SysopLoginPad: Word;  { Sysop login pad in VARS }
  SysopLoginName: String[30];  { Sysop login name in VARS }
  RegisteredSysop: String[67];  { Registered sysop in VARS }
  RegistrationNumber: String[7];  { Registration number in VARS }
  ActiveArea: AreaRec;  { Working AreaRec record }
  AreaTitle: String[80] absolute ActiveArea;  { Area title in VARS }
  CurrentFileConference: ConferenceRec;  { Working ConferenceRec record }
  FileConfName: String[80] absolute CurrentFileConference;  { File conference name in VARS }
  CurArea: Integer;  { Current area in VARS }
  Ovl16Flag: Boolean;  { Ovl16 flag flag }
  BatchFiles: FileNetBatch;  { Batch files in VARS }
  FileScanSince: LongInt;  { File scan since in VARS }
  NewScanDate: LongInt absolute FileScanSince;  { New scan date in VARS }
  DebugText: Boolean;  { Debug text flag }
  DateLicensed: LongInt;  { Date licensed in VARS }
  DateValidTo: LongInt;  { Date valid to in VARS }
  DateExpires: LongInt;  { Date expires in VARS }
  EvaluationKey: Boolean;  { Evaluation key flag }
  NoNodes: Boolean absolute EvaluationKey;  { No nodes in VARS }
  ChatOutputMarker: Word;  { Chat output marker in VARS }
  LastMessageID: Integer;  { Last message ID in VARS }
  CurrentConferenceItem: String[30];  { Current conference item in VARS }
  ConfItemLen: Boolean absolute CurrentConferenceItem;  { Conference item length in VARS }
  CurAreaName: MStr;  { Current area name in VARS }
  CurrentConferenceName: String[13];  { Current conference name in VARS }
  ScrollKeys: array[1..50] of ScrollKeyRec;  { Working array[1..50] of ScrollKeyRec record }
  ScrollKeyCount: Byte;  { Scroll key count in VARS }
  PersonalOnly: Boolean;  { Personal only flag }
  UploadArea: Integer;  { Upload area in VARS }
  Stealth: Boolean;  { Stealth flag }
  LastVariable: Byte;  { Last variable in VARS }
  IncomingHead: MailLinkPtr;  { Incoming head in VARS }
  OutgoingHead: MailLinkPtr;  { Outgoing head in VARS }
  IncomingCount: Word;  { Incoming count in VARS }
  OutgoingCount: Word;  { Outgoing count in VARS }
  UnreadCount: Word;  { Unread count in VARS }
  FirstUnread: Word;  { First unread in VARS }
  MessageOffset: LongInt;  { Message offset in VARS }
  MessageSize: LongInt;  { Message size in VARS }
  StartupFilesReserved: LongInt;  { Startup files reserved in VARS }
  StartupFiles: array[1..2] of File;  { Startup files table }
  UploadData: File absolute StartupFiles;  { Upload data in VARS }
  FileAreaData: File;  { Binary file handle }
  SystemLogFile: File of LogRec;  { File of LogRec records }
  SpecsFile: File of UserSpecsRec;  { File of UserSpecsRec records }
  Setup: SetupType;  { Setup in VARS }
  SetupMasterPw: packed record
    Pad: array[1..4972] of Byte;  { +0x00 Reserved space in VARS }
    Value: String[30];  { +0x136C Value in VARS }
  end absolute Setup;

implementation

end.
