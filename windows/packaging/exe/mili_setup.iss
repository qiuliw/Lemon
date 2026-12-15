[Setup]
AppId={{A641D6DD-72EB-4944-A061-F227C232570E}
AppName=米粒AI加速器
AppVersion={#AppVersion}
AppPublisher=江苏爱蒂米
AppPublisherURL=https://www.wafvpn.com/
AppUpdatesURL=https://www.wafvpn.com/
DefaultDirName={localappdata}\Programs\Mili
DefaultGroupName=米粒AI加速器
DisableProgramGroupPage=yes
UsePreviousTasks=no
ArchitecturesAllowed={#SetupArch}
ArchitecturesInstallIn64BitMode={#SetupArch}
PrivilegesRequired=lowest
MinVersion=10.0
SetupIconFile=..\..\runner\resources\app_icon.ico
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
UninstallDisplayIcon={app}\Mili.exe

[Languages]
Name: "chinese"; MessagesFile: "ChineseSimplified.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"

[Files]
Source: "{#AppSource}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\米粒AI加速器"; Filename: "{app}\Mili.exe"
Name: "{autodesktop}\米粒AI加速器"; Filename: "{app}\Mili.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\Mili.exe"; Description: "{cm:LaunchProgram,米粒AI加速器}"; Flags: nowait postinstall skipifsilent
