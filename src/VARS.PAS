{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit VARS;

interface

uses Dos, Records;

type
  QuoteFormat = packed record
    Header, Prefix, Footer: String[80]
  end;

  ScrollKeyRec = packed record
    Prefix: array[1..22] of Byte;
    Command: String[60];
    Key: String[5];
  end;

  ByteBlock = array[1..256] of Byte;
  MessageParameters = array[0..9] of String[80];

  FileNetBatchEntry = packed record
    case Boolean of
      True: (Rec: FileRec; Base: String[80]; Number: Word; Area: Byte);
      False: (Prefix: array[1..39] of Byte;
    Name: String[31];
    Path: String[50];
    Points: Integer;
    Size: LongInt;
    Reserved: array[1..84] of Byte;
    Free: Boolean;
    Tail: array[1..140] of Byte)
  end;
  FileNetBatch = array[0..50] of FileNetBatchEntry;

  MailLinkPtr = ^MailLink;
  MailLink = record
    Position: LongInt;
    Next, Previous: MailLinkPtr
  end;

var
  FirstVariable: Byte;
  ScreenRows: Integer;
  ScrollLine: Integer absolute ScreenRows;
  ScreenColumns: Integer;
  Usr: Text;
  DirectOut: Text;
  DirectIn: Text;
  UNum: Integer;
  KeyBuffer: ByteBlock;
  Params: MessageParameters;
  AccessInputs: array[0..9] of Integer;
  LocalCall: Boolean;
  ChatMode: Boolean;
  SessionEnded: Boolean;
  StatusBaud: LongInt;
  ConnectBaud: LongInt;
  ConnectText: String;
  ConnHST: Boolean;
  ErrorCorrectingConnection: Boolean;
  ConnV32: Boolean;
  ConnV42: Boolean;
  ConnV32bis: Boolean;
  ConnV42bis: Boolean;
  ConnREL: Boolean;
  ConnMNP5: Boolean;
  ConnLAPM: Boolean;
  OnlineName: String[30];
  ArqConnect: Boolean;
  CurrentUser: UserRec;
  StartupUserNumber: Integer;
  CheckSysopPw: Boolean;
  SplitEcho: Boolean absolute CheckSysopPw;
  nochain: Boolean;
  InitSpare4: Boolean absolute nochain;
  UserBreak: Boolean;
  xpressed: Boolean;
  UseSplitChat: Boolean;
  SplitPending: Boolean;
  ChatType3: Boolean;
  UnusedFlagA: Boolean;
  InitSpare5: Boolean;
  UnusedFlagB: Boolean;
  HotkeyFlag: Boolean;
  TimeLock: Boolean;
  SubLock: Boolean;
  TempSysop: Boolean;
  SplitMode: Boolean;
  LocalCommand: Boolean;
  RemoteLineFeeds: Boolean;
  ChatFlag: Boolean;
  LogonReset: Boolean absolute ChatFlag;
  dontstop: Boolean;
  AbortOutput: Boolean;
  LineEditorInput: Boolean;
  PreserveLeadingSpaces: Boolean;
  SysopNext: Boolean;
  InGetStr: Boolean;
  PipeSeen: Boolean;
  BangCodes: Boolean;
  PipePrefix: String[5];
  PipeFlag: Boolean absolute PipePrefix;
  InPipe: Boolean;
  RepeatOn: Boolean;
  InAtCode: Boolean;
  AtCode: String[5];
  RegularLevel: Integer;
  RegularXferLevel: Integer;
  OutputLineCount: Word;
  LastRemoteColor: Word;
  LockedTime: Integer;
  SubLockedTime: Integer;
  IOCode: Integer;
  InputLimit: Integer;
  StartupVideoSegment: Word;
  LastInput: String[80];
  ChainedInput: String[80];
  ChatPartner: String[80];
  NodeChatPrompt: String[80];
  StatusViewPad: Byte;
  StatusView: Byte;
  RestoreMainWindow: Boolean;
  MainLevelActive: Boolean;
  NextMenu: Byte;
  ScanCount: Byte;
  SysopScan: Boolean;
  NodeTimeout: Integer;
  LiteralInput: Boolean;
  IsAuthor: Boolean;
  QwkPending: Boolean;
  LastMinute: Integer;
  PostCallRatio: Word;
  UploadDownloadRatio: Word;
  GeneralRatio: Word;
  DszLogPath: String[80];
  ActivityFlag: Boolean;
  PageCount: Byte absolute ActivityFlag;
  NodeStatus: NodeIDRec;
  SavedNodeActivity: Byte;
  InitSpare1: Boolean;
  ForceHangup: Boolean;
  Online: Boolean;
  ModemInLock: Boolean;
  ModemOutLock: Boolean;
  PreviousLogon: LongInt;
  DateMode: Boolean;
  InitSpare3: Boolean absolute DateMode;
  InitSpare6: Boolean;
  InitSparePad: Byte;
  InitSpare8: Boolean;
  PadWithDots: Boolean;
  SlashSeen: Boolean;
  InitSpare7: Boolean;
  FullScreenReserved: array[1..82] of Byte;
  FullScreen: Boolean;
  InitSpare2: Boolean absolute FullScreen;
  TitleHeightPad: Byte;
  TitleHeightReserved: array[1..79] of Byte;
  TitleHeight: Byte;
  SysopFlagsEnabled: Boolean;
  RegCheckPad1: Byte;
  RegCheckPad2: LongInt;
  RegistrationChecksum: LongInt;
  KeyFailure: Boolean;
  Tampered: Boolean absolute KeyFailure;
  ShowTitlePad: Byte;
  ShowTitle: Boolean;
  StartupFlag: Boolean;
  NewDay: Boolean;
  BiosTicks: ^LongInt;
  AllowedTime: Integer;
  LogonTime: LongInt;
  InstantLogon: Boolean;
  ScreenOut: Boolean;
  LanguagePath: String[80];
  MenuPath: String[80];
  LineNoise: Boolean;
  TerminalEmulation: Byte;
  SessionNaplps: Boolean;
  SessionRIP: Boolean;
  ShowKludges: Boolean;
  LoginStat1: LongInt;
  LoginStat2: LongInt;
  LoginStat3: LongInt;
  LoginStat4: LongInt;
  LoginStat5: Byte;
  DailyDownloadLimit: Word;
  LocalLogin: Boolean;
  IgnoreNotes: Boolean;
  QuietXfer: Boolean;
  SkipNewscan: Boolean;
  ConnectParams: String[30];
  SnoopBuffer: array[1..1024] of Char;
  SnoopedChars: Integer;
  PendingScroll: array[1..1024] of Char;
  PendingScrollChars: Word;
  TrapBuffer: array[1..1024] of Char;
  TrappedChars: Integer;
  PrinterBuffer: array[1..512] of Char;
  PrinterChars: Integer;
  TextTrap: Boolean;
  Snoop: Boolean;
  ScrollCapture: Boolean;
  PrinterEcho: Boolean;
  SysopLoginPad: Word;
  SysopLoginName: String[30];
  RegisteredSysop: String[67];
  RegistrationNumber: String[7];
  ActiveArea: AreaRec;
  AreaTitle: String[80] absolute ActiveArea;
  CurrentFileConference: ConferenceRec;
  FileConfName: String[80] absolute CurrentFileConference;
  CurArea: Integer;
  Ovl16Flag: Boolean;
  BatchFiles: FileNetBatch;
  FileScanSince: LongInt;
  NewScanDate: LongInt absolute FileScanSince;
  DebugText: Boolean;
  DateLicensed: LongInt;
  DateValidTo: LongInt;
  DateExpires: LongInt;
  EvaluationKey: Boolean;
  NoNodes: Boolean absolute EvaluationKey;
  ChatOutputMarker: Word;
  LastMessageID: Integer;
  CurrentConferenceItem: String[30];
  ConfItemLen: Boolean absolute CurrentConferenceItem;
  CurAreaName: MStr;
  CurrentConferenceName: String[13];
  ScrollKeys: array[1..50] of ScrollKeyRec;
  ScrollKeyCount: Byte;
  PersonalOnly: Boolean;
  UploadArea: Integer;
  Stealth: Boolean;
  LastVariable: Byte;
  IncomingHead: MailLinkPtr;
  OutgoingHead: MailLinkPtr;
  IncomingCount: Word;
  OutgoingCount: Word;
  UnreadCount: Word;
  FirstUnread: Word;
  MessageOffset: LongInt;
  MessageSize: LongInt;
  StartupFilesReserved: LongInt;
  StartupFiles: array[1..2] of File;
  UploadData: File absolute StartupFiles;
  FileAreaData: File;
  SystemLogFile: File of LogRec;
  SpecsFile: File of UserSpecsRec;
  Setup: SetupType;
  SetupMasterPw: packed record
    Pad: array[1..$136C] of Byte;
    Value: String[30];
  end absolute Setup;

implementation

end.
