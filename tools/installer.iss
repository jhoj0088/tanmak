; 탄막 RPG: 융합 프로토콜 - Windows 설치파일 (Inno Setup 6)
; 사용법:
;   1) godot --headless --path . --export-release "Windows Desktop" <GameDir>\TanmakRPG.exe
;   2) ISCC.exe /DGameDir=<GameDir> /DAppVersion=0.1.0 /O<출력폴더> tools\installer.iss

#ifndef AppVersion
  #define AppVersion "0.1.0"
#endif
#ifndef GameDir
  #define GameDir "..\build\windows"
#endif

[Setup]
AppId={{8C0B7F5E-3D51-4E7A-9A2B-5F1E6C2D7A40}
AppName=탄막 RPG: 융합 프로토콜
AppVersion={#AppVersion}
AppPublisher=SASA Tanmak-RPG Team
AppPublisherURL=https://github.com/woolrabit77/Tanmak-RPG
DefaultDirName={autopf}\TanmakRPG
DefaultGroupName=탄막 RPG
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
OutputBaseFilename=TanmakRPG-Setup-v{#AppVersion}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
UninstallDisplayIcon={app}\TanmakRPG.exe
UninstallDisplayName=탄막 RPG: 융합 프로토콜

[Languages]
Name: "korean"; MessagesFile: "compiler:Languages\Korean.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "{#GameDir}\TanmakRPG.exe"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{group}\탄막 RPG"; Filename: "{app}\TanmakRPG.exe"
Name: "{group}\{cm:UninstallProgram,탄막 RPG}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\탄막 RPG"; Filename: "{app}\TanmakRPG.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\TanmakRPG.exe"; Description: "{cm:LaunchProgram,탄막 RPG}"; Flags: nowait postinstall skipifsilent
