; DAYFLOW Windows installer (built by GitHub Actions with Inno Setup)
#ifndef AppVersion
  #define AppVersion "0.1.0"
#endif
[Setup]
AppId={{6F1C2D6E-8D1A-4C3B-9A55-3B7D2F0E9C41}
AppName=DAYFLOW
AppVersion={#AppVersion}
AppPublisher=DAYFLOW
DefaultDirName={localappdata}\Programs\DAYFLOW
DefaultGroupName=DAYFLOW
PrivilegesRequired=lowest
OutputDir=..
OutputBaseFilename=DAYFLOW-windows-setup
Compression=lzma2
SolidCompression=yes
ArchitecturesInstallIn64BitMode=x64compatible
UninstallDisplayIcon={app}\dayflow.exe

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion

[Icons]
Name: "{group}\DAYFLOW"; Filename: "{app}\dayflow.exe"
Name: "{userdesktop}\DAYFLOW"; Filename: "{app}\dayflow.exe"; Tasks: desktopicon
Name: "{userstartup}\DAYFLOW"; Filename: "{app}\dayflow.exe"; Tasks: startup

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"
Name: "startup"; Description: "Start DAYFLOW when Windows starts"

[Run]
Filename: "{app}\dayflow.exe"; Description: "Open DAYFLOW"; Flags: nowait postinstall skipifsilent
