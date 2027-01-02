; Star Wars: Wild Space — Inno Setup 6 Installer Script (Per-user, no UAC required)
; .github/workflows/release.yml builds the game and compiles this. By hand: ISCC.exe tools\installer\wild_space_setup.iss

#define MyAppName "Star Wars: Wild Space"
#define MyVersionNumber "0.7.5"
#define MyAppVersion MyVersionNumber + "-alpha"
#define MyAppPublisher "Wild Space Studio"
#define MyAppURL "https://github.com/KollTom/star-wars-wild-space"
#define MyAppExeName "StarWarsWildSpace.exe"

[Setup]
AppId={{8F5E3B9A-6B2C-4E1A-9D4F-061A57415253}}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppVerName={#MyAppName} {#MyAppVersion}
AppPublisher={#MyAppPublisher}
AppPublisherURL={#MyAppURL}
AppSupportURL={#MyAppURL}/issues
AppUpdatesURL={#MyAppURL}/releases
DefaultDirName={autopf}\Star Wars Wild Space
DefaultGroupName=Star Wars Wild Space
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
OutputDir=..\..\build\release
OutputBaseFilename=Star-Wars-Wild-Space-v{#MyVersionNumber}-Setup
Compression=lzma2/fast
SolidCompression=no
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
WizardStyle=modern
SetupIconFile=..\..\assets\icon\wild_space.ico
UninstallDisplayIcon={app}\{#MyAppExeName}
VersionInfoVersion={#MyVersionNumber}.0
VersionInfoProductName={#MyAppName}
VersionInfoDescription={#MyAppName} Windows Setup Installer

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "..\..\build\windows\{#MyAppExeName}"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\..\build\windows\StarWarsWildSpace.pck"; DestDir: "{app}"; Flags: ignoreversion
Source: "README.txt"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
; No colon in these names, Windows cannot have it in a file name
Name: "{group}\Star Wars Wild Space"; Filename: "{app}\{#MyAppExeName}"
Name: "{group}\Read Me"; Filename: "{app}\README.txt"
Name: "{group}\{cm:UninstallProgram,Star Wars Wild Space}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\Star Wars Wild Space"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,{#StringChange(MyAppName, '&', '&&')}}"; Flags: nowait postinstall skipifsilent
