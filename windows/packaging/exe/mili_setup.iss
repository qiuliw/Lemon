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
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; Flags: unchecked

[Files]
Source: "{#AppSource}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\米粒AI加速器"; Filename: "{app}\Mili.exe"
Name: "{autodesktop}\米粒AI加速器"; Filename: "{app}\Mili.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\Mili.exe"; Description: "{cm:LaunchProgram,米粒AI加速器}"; Flags: nowait postinstall skipifsilent

[Code]
var
  RestartMiliHelper: Boolean;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  ServicePath: String;
  ResultCode: Integer;
begin
  Result := '';
  if not RegQueryStringValue(HKLM,
    'SYSTEM\CurrentControlSet\Services\MiliHelperService', 'ImagePath', ServicePath) then
    exit;
  if Pos(Lowercase(ExpandConstant('{app}\MiliHelperService.exe')), Lowercase(ServicePath)) = 0 then
    exit;
  if not Exec(ExpandConstant('{cmd}'),
    '/C sc.exe query MiliHelperService | findstr.exe /R /C:"STATE *: *1 " >nul',
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode) then begin
    Result := 'Could not check the previous Mili helper service.';
    exit;
  end;
  if ResultCode = 0 then
    exit;
  if not ShellExec('runas', ExpandConstant('{sys}\sc.exe'), 'stop MiliHelperService',
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode) then begin
    Result := 'Allow the installer to stop the previous Mili helper service, then retry.';
    exit;
  end;
  if (ResultCode <> 0) and (ResultCode <> 1062) then begin
    Result := 'Could not stop the previous Mili helper service.';
    exit;
  end;
  RestartMiliHelper := True;
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  ResultCode: Integer;
begin
  if (CurStep = ssPostInstall) and RestartMiliHelper then begin
    if (not ShellExec('runas', ExpandConstant('{app}\MiliHelperService.exe'),
      '--install-service', '', SW_HIDE, ewWaitUntilTerminated, ResultCode))
      or (ResultCode <> 0) then
      SuppressibleMsgBox('Could not restart the Mili helper service. Re-enable the virtual network adapter in Mili.',
        mbError, MB_OK, IDOK);
  end;
end;
