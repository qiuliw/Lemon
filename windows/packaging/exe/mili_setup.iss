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
const
  SC_MANAGER_CONNECT = 1;
  SERVICE_QUERY_STATUS = 4;
  SERVICE_STOPPED = 1;

type
  TMiliServiceStatus = record
    ServiceType, CurrentState, ControlsAccepted, Win32ExitCode,
    ServiceSpecificExitCode, CheckPoint, WaitHint: Cardinal;
  end;

var
  RestartMiliHelper: Boolean;

function OpenSCManagerW(MachineName, DatabaseName: String; Access: Cardinal): THandle;
  external 'OpenSCManagerW@advapi32.dll stdcall';
function OpenServiceW(Manager: THandle; Name: String; Access: Cardinal): THandle;
  external 'OpenServiceW@advapi32.dll stdcall';
function QueryServiceStatus(Service: THandle; var Status: TMiliServiceStatus): Integer;
  external 'QueryServiceStatus@advapi32.dll stdcall';
function CloseServiceHandle(Service: THandle): Integer;
  external 'CloseServiceHandle@advapi32.dll stdcall';

function MiliHelperState: Cardinal;
var
  Manager, Service: THandle;
  Status: TMiliServiceStatus;
begin
  Result := 0;
  Manager := OpenSCManagerW('', '', SC_MANAGER_CONNECT);
  if Manager = 0 then exit;
  Service := OpenServiceW(Manager, 'MiliHelperService', SERVICE_QUERY_STATUS);
  if Service <> 0 then begin
    if QueryServiceStatus(Service, Status) <> 0 then Result := Status.CurrentState;
    CloseServiceHandle(Service);
  end;
  CloseServiceHandle(Manager);
end;

function RunMiliAdminCommand(FileName, Args: String; var ResultCode: Integer): Boolean;
begin
  if IsAdmin then
    Result := Exec(FileName, Args, '', SW_HIDE, ewWaitUntilTerminated, ResultCode)
  else
    Result := ShellExec('runas', FileName, Args, '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  ServicePath: String;
  ResultCode, Attempt: Integer;
begin
  Result := '';
  if not RegQueryStringValue(HKLM,
    'SYSTEM\CurrentControlSet\Services\MiliHelperService', 'ImagePath', ServicePath) then
    exit;
  if Pos(Lowercase(ExpandConstant('{app}\MiliHelperService.exe')), Lowercase(ServicePath)) = 0 then
    exit;
  if MiliHelperState = SERVICE_STOPPED then exit;
  RunMiliAdminCommand(ExpandConstant('{sys}\sc.exe'), 'stop MiliHelperService', ResultCode);
  Log('Stop previous Mili helper returned ' + IntToStr(ResultCode));
  { The legacy helper exits inside its control handler. Wait for the SCM state. }
  for Attempt := 1 to 50 do begin
    if MiliHelperState = SERVICE_STOPPED then begin
      RestartMiliHelper := True;
      exit;
    end;
    Sleep(100);
  end;
  Result := 'Could not stop the previous Mili helper service (' + IntToStr(ResultCode) + ').';
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  ResultCode: Integer;
begin
  if (CurStep = ssPostInstall) and RestartMiliHelper then begin
    if (not RunMiliAdminCommand(ExpandConstant('{app}\MiliHelperService.exe'), '--install-service', ResultCode))
      or (ResultCode <> 0) then
      SuppressibleMsgBox('Could not restart the Mili helper service (' + IntToStr(ResultCode) + '). Re-enable the virtual network adapter in Mili.',
        mbError, MB_OK, IDOK);
  end;
end;
