#define MyAppName "PlayHub Manager"
#define MyAppVersion "1.5.0"
#define MyAppExeName "playhub_manager.exe"
[Setup]
AppId={{C5BBD7B9-27EF-4A23-9C76-123456789ABC}}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
DefaultDirName={autopf}\PlayHub Manager
DefaultGroupName=PlayHub Manager
OutputDir=output
OutputBaseFilename=PlayHub Manager - Instinct
ArchitecturesInstallIn64BitMode=x64
PrivilegesRequired=admin
UninstallDisplayIcon={app}\{#MyAppExeName}
[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion
[Icons]
Name: "{autodesktop}\PlayHub Manager"; Filename: "{app}\{#MyAppExeName}"
Name: "{group}\PlayHub Manager"; Filename: "{app}\{#MyAppExeName}"
Name: "{group}\إلغاء تثبيت PlayHub Manager"; Filename: "{uninstallexe}"
[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "تشغيل PlayHub Manager"; Flags: postinstall nowait skipifsilent
