{$A+,B-,D-,E-,F+,G+,I-,L-,N-,O+,P-,Q-,R-,S-,T-,V-,X+}
unit ERRTEXT;
{DOS, Pascal and APro error cases recovered from the retail error overlay.}

interface

procedure ErrorMessage(Code : Word);

implementation

{ Write a line for ErrorMessage. }
procedure ErrorMessage(Code : Word);
begin
  case Code of
    2 : WriteLn('File not found');
    3 : WriteLn('Path not found');
    4 : WriteLn('Too many open files');
    5 : WriteLn('File access denied');
    6 : WriteLn('Invalid file handle');
    8 : WriteLn('Insufficient memory');
    15 : WriteLn('Invalid drive');
    18 : WriteLn('No more files');
    100 : WriteLn('Attempt to read beyond end of file');
    101 : WriteLn('Disk is full');
    102 : WriteLn('File not Assign-ed');
    103 : WriteLn('File not open');
    104 : WriteLn('File not open for input');
    105 : WriteLn('File not open for output');
    106 : WriteLn('Invalid format for packed window');
    150 : WriteLn('Disk is write-protected');
    151 : WriteLn('Unknown disk unit');
    152 : WriteLn('Drive is not ready');
    153 : WriteLn('Unknown command');
    154 : WriteLn('Data error');
    155 : WriteLn('Bad request structure length');
    156 : WriteLn('Seek error');
    157 : WriteLn('Unknown media type');
    158 : WriteLn('Disk sector not found');
    159 : WriteLn('Printer is out of paper');
    160 : WriteLn('Device write error');
    161 : WriteLn('Device read error');
    162 : WriteLn('General failure');
    2900 : WriteLn('Can''t open port, no slots available');
    2901 : WriteLn('UART receiver overrun');
    2902 : WriteLn('UART receiver parity error');
    2903 : WriteLn('UART receiver framing error');
    2910 : WriteLn('Int14 transmit failed');
    2911 : WriteLn('Int14 receive failed');
    2920 : WriteLn('Block shorter than requested');
    2921 : WriteLn('No room for new char in buffer');
    2922 : WriteLn('No characters to get');
    2923 : WriteLn('Timed out waiting for something');
    2924 : WriteLn('String shorter than requested');
    2925 : WriteLn('String longer than 255');
    2926 : WriteLn('User aborted during "wait"');
    2930 : WriteLn('No room in table to add new entry');
    2931 : WriteLn('Modem - no command registered');
    2940 : WriteLn('Failed to open or write to the event file');
    2941 : WriteLn('Failed to open or write to the trace file');
    2960 : WriteLn('General Digiboard failure.');
    8900 : WriteLn('Out-of-range port number');
    8901 : WriteLn('General out-of-range error');
    8902 : WriteLn('Port not open');
    8903 : WriteLn('Bad baud rate for this device');
    8904 : WriteLn('General programming error');
    8905 : WriteLn('No device layer installed');
    8906 : WriteLn('Couldn''t find a uart at this address');
    8907 : WriteLn('Bad parity option for this device');
    9921 : WriteLn('No end of list marker found in file list');
    8910 : WriteLn('Operation only allowed on buffered ports');
    8911 : WriteLn('Function not supported by device-layer');
    9900 : WriteLn('Xmodem init failed');
    9901 : WriteLn('Xmodem init was canceled on request');
    9902 : WriteLn('Cancel requested');
    9903 : WriteLn('Duplicate block received');
    9904 : WriteLn('Wrong block number received');
    9905 : WriteLn('Directory not found in protocol transmit');
    9906 : WriteLn('No matching files in protocol transmit');
    9907 : WriteLn('Long packet received during protocol');
    9908 : WriteLn('End of transmitted file');
    9909 : WriteLn('Initial protocol handshake in progress');
    9910 : WriteLn('Incoming file was renamed');
    9911 : WriteLn('Incoming file already exists');
    9912 : WriteLn('Ymodem header has bad file size');
    9913 : WriteLn('Ymodem header has bad date/time');
    9914 : WriteLn('Unexpected char during protocol');
    9915 : WriteLn('Incorrect CRC or checksum received');
    9916 : WriteLn('No search mask specified for transmit');
    9917 : WriteLn('No filename specifed in xmodem download');
    9918 : WriteLn('Ascii receive in progress');
    9919 : WriteLn('Receiver rejected file');
    9920 : WriteLn('Too many errors received during protocol');
    9925 : WriteLn('Zmodem - got CrcE DataSubpacket');
    9926 : WriteLn('Zmodem - got CrcW DataSubpacket');
    9927 : WriteLn('Zmodem - got CrcQ DataSubpacket');
    9928 : WriteLn('Zmodem - got CrcG DataSubpacket');
    9929 : WriteLn('Zmodem - got garbage from remote');
    9930 : WriteLn('Zmodem - skip file');
    9931 : WriteLn('Zmodem - bad file position');
    9932 : WriteLn('Zmodem - specified file doesn''t exist');
    9933 : WriteLn('Zmodem - not allowed to overwrite file');
    9934 : WriteLn('Zmodem - never got proper handshake');
    9935 : WriteLn('Zmodem - no files to receive');
    9936 : WriteLn('ZModem - port buffers too small');
    9937 : WriteLn('Zmodem - got a complete header');
    9938 : WriteLn('Zmodem - (internal) no header yet');
    9940 : WriteLn('Unexpected char in modem result string');
    9941 : WriteLn('Modem response - CONNECT');
    9942 : WriteLn('Modem response - RING');
    9943 : WriteLn('Modem response - NO CARRIER');
    9944 : WriteLn('Modem response - NO DIALTONE');
    9945 : WriteLn('Modem response - BUSY');
    9947 : WriteLn('Modem response - NO ANSWER');
    9948 : WriteLn('Modem response - RINGING');
    9949 : WriteLn('Modem response - VOICE');
    9950 : WriteLn('Modem response - ERROR');
    9960 : WriteLn('Unknown compression method');
    9961 : WriteLn('Cannot extract--file is encrypted');
    9962 : WriteLn('Bad CRC--file is probably corrupted');
    9963 : WriteLn('Unable to create output file');
    9964 : WriteLn('Bad archive file format');
    9965 : WriteLn('Not an LZH file');
    9966 : WriteLn('Not a ZIP file');
    9967 : WriteLn('File mask list is empty');
    9980 : WriteLn('Scroll back buffer > 64k');
  end;
end;

end.
