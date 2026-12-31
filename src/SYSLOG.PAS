{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit SYSLOG;
{System-log descriptions for the Menu and Subcommand values in Records.LogRec.}

interface

function LogText(Menu, Subcommand: Integer): String;

implementation

uses GENSUBS;

{ Return Description. }
function LogText(Menu, Subcommand: Integer): String;
var Description: String;  { Description for LogText }
begin
  Description:='No Entry: '+StrInt(Menu)+':'+StrInt(Subcommand);
  case Menu of
    0: case Subcommand of
      0: Description:='Incoming call at % bps';
      1: Description:='User: % Logged on';
      2: Description:='Invalid password: %';
      3: Description:='Caller Disconnected';
      4: Description:='System error: %';
      5: Description:='Attempted to extract invalid file %';
      6: Description:='User % in login shell';
      7: Description:='Calling from: %';
      8: Description:='Celerity corrupted.  HALT.';
      9: Description:='BETA Test Time left: %';
      10: Description:='Security violation extraction: %';
      11: Description:='%';
      12: Description:='Caller ID: %';
    end;
    1: case Subcommand of
      1: Description:='Password changed';
      2: Description:='Tried to chat';
      3: Description:='Requested chat: %';
      4: Description:='** TRANSFERED TO USER % **';
      5: Description:='Wrong password transfering to %';
      6: Description:='Changed handle to %';
      9: Description:='Chatted with sysop';
    end;
    2: case Subcommand of
      2: Description:='Deleted the error log';
      3: Description:='Edited user %';
      4: Description:='Changed the system time/date';
      5: Description:='Created a new guided tour';
      6: Description:='Viewed the system log';
      7: Description:='Deleted the System Log';
      8: Description:='Created user %';
    end;
    3: case Subcommand of
      5: Description:='Configured Global Newscan';
      6: Description:='Configured file listings';
      7: Description:='Changed Colors';
      8: Description:='Configured newscans';
      9: Description:='Changed terminal emulation';
      10: Description:='Entered Gfile Xfer Section';
    end;
    4: case Subcommand of
      1: Description:='Created news %';
      2: Description:='Listed bulletins in %';
      3: Description:='Deleted News/Bulletin %';
      4: Description:='Read news/Bulletin %';
    end;
    5: case Subcommand of
      1: Description:='Posted message % ';
    end;
    6: case Subcommand of
      1: Description:='Added Oneliner %';
      2: Description:='Deleted Oneliner %';
      3: Description:='Listed Oneliners';
      4: Description:='Purged Onliners';
      5: Description:='Wrote graffiti %';
    end;
    7: case Subcommand of
      1: Description:='Added BBS %';
      2: Description:='Added VMB %';
      3: Description:='Added NUA %';
      4: Description:='Listed BBS''';
      5: Description:='Listed VMB''s';
      6: Description:='Listed NUA''s';
      7: Description:='Deleted entry %';
    end;
    8: case Subcommand of
      1: Description:='Entered chat with %';
      2: Description:='Exited chat';
    end;
    9: case Subcommand of
      1: Description:='Opened door %';
      2: Description:='Changed door %';
      3: Description:='Deleted door %';
      4: Description:='Created door %';
    end;
    10: case Subcommand of
      1: Description:='Voted on ballot %';
      2: Description:='Edited ballot %';
      3: Description:='Deleted ballot %';
      4: Description:='Created ballot %';
      5: Description:='Added option to %';
    end;
    11: case Subcommand of
      1: Description:='Listed Art files';
      2: Description:='Deleted art: %';
      3: Description:='Uploaded art: %';
    end;
    12: case Subcommand of
      1: Description:='Read email from %';
      2: Description:='Sent email to %';
      3: Description:='Replied to mail from %';
      4: Description:='Forwarded email to %';
      5: Description:='Bulk mail to user #%';
      6: Description:='Sent feedback to %';
      7: Description:='U/L file mail: %';
      8: Description:='D/L file mail: %';
      9: Description:='Packed mail file: %';
    end;
    13: case Subcommand of
      1: Description:='Requested shell help';
      2: Description:='Shelled to system 1';
      3: Description:='Shelled to system 2';
      4: Description:='Shelled to system 3';
      5: Description:='Applied from the Shell';
      6: Description:='Checked % from the shell';
      7: Description:='Shell feedback from %';
      8: Description:='Shell chat request';
      9: Description:='Shell Hangup';
      10: Description:='Shell CAE';
    end;
    15: case Subcommand of
      1: Description:='Downloaded %';
      2: Description:='Uploaded %';
      3: Description:='Entered sysop options for %';
      4: Description:='Download Efficiency: %';
      5: Description:='Batch Downloaded %';
      6: Description:='Xfer Aborted: %';
      7: Description:='Xfer Aborted just before EOF: %';
      8: Description:='Master list for Conference %';
      9: Description:='Extracted a file from: %';
      11: Description:='Deleted own upload of %';
      12: Description:='Changed description of %';
      13: Description:='Edited file details for %';
      14: Description:='DSZ String %';
      15: Description:='Carrier Lost During Upload';
      16: Description:='Uploaded files %';
      17: Description:='Free file %';
    end;
    16: case Subcommand of
      1: Description:='Searched for unvalidated files';
      2: Description:='Killed area';
      3: Description:='Modified area attributes for %';
      4: Description:='Modified file attributes for %';
      5: Description:='Moved file %';
      6: Description:='Sorted area';
      7: Description:='Deleted file %';
      8: Description:='Added resident file %';
      9: Description:='Re-ordered areas';
      10: Description:='Disk directory %';
      11: Description:='Batch moved file %';
      12: Description:='Created new area: %';
      13: Description:='Set upload directory to %';
      14: Description:='Attempted Security Breach.  File: %';
      15: Description:='Downloaded offline file: %';
      16: Description:='Bad offline download: %';
    end;
    17: case Subcommand of
      1: Description:='Edited message base %';
      2: Description:='Set base name to %';
      3: Description:='Set base Qwkname to %';
      4: Description:='Set base path to %';
      5: Description:='Set base Qwk# to %';
      6: Description:='Changed base network parameters';
      7: Description:='Changed base options';
      8: Description:='Created a new message base';
      9: Description:='Edited conference item %';
      10: Description:='Set item name to %';
      11: Description:='Set item code to %';
      12: Description:='Set item read access to %';
      13: Description:='Set item write access to %';
      14: Description:='Set item admin access to %';
      15: Description:='Set item pwd to %';
      16: Description:='Set item menu to %';
      17: Description:='Set item type to %';
      18: Description:='Set item data to %';
      19: Description:='Created conference item';
      20: Description:='Selected conference item %';
      21: Description:='Newscanned msg base %';
      22: Description:='Newscanned xfer area %';
      23: Description:='Newscanned subconf %';
      24: Description:='Sorted conference items in %';
      25: Description:='Exported message %';
      26: Description:='Listed message titles on %';
      27: Description:='Exported message %';
      28: Description:='Deleted message %';
      29: Description:='Configured Global Quickscan';
      30: Description:='Searched msgbase %';
      31: Description:='Edited message %';
    end;
    18: case Subcommand of
      1: Description:='Set wanted flag to %';
      6: Description:='Changed user''s name to %';
      7: Description:='File transfer points: %';
      8: Description:='Changed user''s password';
      9: Description:='Deleted user';
      10: Description:='Granted sysop status: %';
      11: Description:='Denied sysop status: %';
      12: Description:='Time left for today: %';
      13: Description:='Viewed user''s status';
      14: Description:='File transfer level: %';
      15: Description:='Set user''s access level: %';
      16: Description:='Changed phone number: %';
      17: Description:='Part-sysop security violation';
    end;
    19: case Subcommand of
      1: Description:='Created QWK Offline packet';
      2: Description:='Uploaded REP Offline packet';
      3: Description:='Posted via QWK: %';
    end;
    20: case Subcommand of
      1: Description:='Entered Multinode Chat';
      2: Description:='Exited Multinode Chat';
      3: Description:='Paged node #%';
    end;
    21: case Subcommand of
      1: Description:='-1 User % Auto-deleted';
      2: Description:='Sys2 refer user % Auto-deleted';
      3: Description:='Sys3 refer user % Auto-deleted';
      4: Description:='Special Circumstance deletion %';
      5: Description:='Failed NUV user deleted %';
      6: Description:='New User % Applied';
      7: Description:='Failed Low Lockout Pass: %';
      8: Description:='New user denied: board full.';
      9: Description:='Failed NUP: %';
      10: Description:='User aborted application';
      11: Description:='New User Application';
      12: Description:='New User Handle: %';
    end;
    22: case Subcommand of
      1: Description:='Voted yes on %';
      2: Description:='Voted no on %';
      3: Description:='NUV: Auto-Validated %';
      4: Description:='NUV: Auto-Deleted %';
      5: Description:='Removed % from voting';
      6: Description:='Vetoed vote on %';
      7: Description:='Abstained on %';
      8: Description:='Used qval template on %';
      9: Description:='NO QVAL TEMPLATE FOR: New User Voting';
    end;
    23: case Subcommand of
      0: Description:='ULP: Good Upload: %';
      1: Description:='ULP: Upload Altered: %';
      2: Description:='ULP: New Description: %';
      3..5: Description:='ULP: <reserved> %';
      6: Description:='ULP: Validity failed, % deleted.';
      7: Description:='ULP: Validity failed, % waiting.';
      8: Description:='UPL: Virus found, % deleted.';
      9: Description:='UPL: Virus found, % waiting.';
      10: Description:='UPL: Virus found in %, removed.';
    end;
    24: case Subcommand of
      0: Description:='Upload Validity failed, % deleted.';
      1: Description:='Upload found virus, % deleted.';
      2: Description:='ULP: New Description: %';
      3..5: Description:='ULP: <reserved> %';
      6: Description:='ULP: Validity failed, % deleted.';
      7: Description:='ULP: Validity failed, % waiting.';
      8: Description:='UPL: Virus found, % deleted.';
      9: Description:='UPL: Virus found, % waiting.';
      10: Description:='UPL: Virus found in %, removed.';
    end;
  end;
  LogText:=Description
end;

begin
end.
