; Installateur Windows de Print Humanum (Inno Setup 6)
#define AppName "Print Humanum"
#define AppVersion "1.0.0"
#define Src "..\build\windows\x64\runner\Release"

[Setup]
AppId={{6B1D9C2E-4F7A-4E31-9A5B-3C7D2E8F1A40}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher=HUMANUM CONSEILS & FORMATION
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
OutputDir=..\dist
OutputBaseFilename=Print Humanum Setup
SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\print_humanum.exe
Compression=lzma2
SolidCompression=yes
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequiredOverridesAllowed=dialog
WizardStyle=modern

[Languages]
Name: "fr"; MessagesFile: "compiler:Languages\French.isl"

[Tasks]
Name: "desktopicon"; Description: "Créer un raccourci sur le Bureau"; GroupDescription: "Raccourcis :"

[Files]
Source: "{#Src}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\print_humanum.exe"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\print_humanum.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\print_humanum.exe"; Description: "Lancer {#AppName}"; Flags: nowait postinstall skipifsilent
