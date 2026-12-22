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
RestartApplications=no

[Languages]
Name: "chinese"; MessagesFile: "ChineseSimplified.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[CustomMessages]
chinese.MiliFilesBusy=无法关闭正在使用的米粒程序或虚拟网卡服务。请从托盘退出米粒，允许停止服务后重试。若仍失败，请重启 Windows。
english.MiliFilesBusy=Could not close Mili or stop its virtual network adapter service. Exit Mili from the tray, allow the service to stop, and try again. Restart Windows if the files remain in use.
chinese.MiliHelperStartFailed=米粒已更新，请在应用内重新启用虚拟网卡。
english.MiliHelperStartFailed=Mili was updated. Re-enable the virtual network adapter in the app.

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; Flags: unchecked

[Files]
Source: "{#AppSource}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\米粒AI加速器"; Filename: "{app}\Mili.exe"
Name: "{autodesktop}\米粒AI加速器"; Filename: "{app}\Mili.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\Mili.exe"; Description: "{cm:LaunchProgram,米粒AI加速器}"; Flags: nowait postinstall skipifsilent

[UninstallDelete]
Type: files; Name: "{app}\MiliHelperService.1.exe"

[Code]
const
  MiliService = 'MiliHelperService';
  RestoreRunningService = 2;

var
  RestartMiliHelper: Boolean;

function RunMiliCommand(FileName, Args: String; Elevated: Boolean): Integer;
var
  Started: Boolean;
begin
  Result := -1;
  if Elevated and not IsAdmin then
    Started := ShellExec('runas', FileName, Args, '', SW_HIDE, ewWaitUntilTerminated, Result)
  else
    Started := Exec(FileName, Args, '', SW_HIDE, ewWaitUntilTerminated, Result);
  Log(ExtractFileName(FileName) + ' returned ' + IntToStr(Result));
  if not Started then Result := -1;
end;

function ReleaseMiliFiles(Uninstalling: Boolean): Boolean;
var
  AppDir, ImagePath, Args, PowerShell: String;
  OwnHelper: Boolean;
  ExitCode: Integer;
begin
  AppDir := RemoveBackslashUnlessRoot(ExpandConstant('{app}'));
  Result := True;
  if not DirExists(AppDir) then exit;
  OwnHelper := RegQueryStringValue(HKLM,
    'SYSTEM\CurrentControlSet\Services\' + MiliService, 'ImagePath', ImagePath);
  ImagePath := RemoveQuotes(Trim(ImagePath));
  OwnHelper := OwnHelper and ((CompareText(ImagePath, AddBackslash(AppDir) + MiliService + '.exe') = 0)
    or (CompareText(ImagePath, AddBackslash(AppDir) + MiliService + '.1.exe') = 0));
  StringChangeEx(AppDir, '''', '''''', True);
  Args := '-NoProfile -NonInteractive -Command "' +
    '$ErrorActionPreference = ''Stop''; $dir = ''' + AppDir + '''; $restart = $false; ';
  if OwnHelper then
    Args := Args + '$service = Get-Service -Name ' + MiliService + '; ' +
      '$restart = $service.Status -eq ''Running''; ' +
      'if ($service.Status -ne ''Stopped'') { ' +
      'if ($service.Status -ne ''StopPending'') { $service.Stop() }; ' +
      '$service.WaitForStatus(''Stopped'', [TimeSpan]::FromSeconds(12)) }; ';
  Args := Args + 'Get-Process -Name Mili,MiliCore,FlClashCore,MiliHelperService,MiliHelperService.1 ' +
    '-ErrorAction SilentlyContinue | Where-Object { $_.Path -and ' +
    '[IO.Path]::GetDirectoryName($_.Path) -eq $dir } | ForEach-Object { ' +
    'if (!$_.HasExited) { Stop-Process -InputObject $_ -Force; ' +
    'if (!$_.WaitForExit(7000)) { throw ''Mili process did not exit'' } } }; ';
  if OwnHelper and Uninstalling then
    Args := Args + '& (Join-Path ([Environment]::SystemDirectory) ''sc.exe'') delete ' +
      MiliService + '; exit $LASTEXITCODE; ';
  if not Uninstalling then
    Args := Args + 'if ($restart) { exit ' + IntToStr(RestoreRunningService) + ' }; ';
  Args := Args + 'exit 0"';
  PowerShell := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  ExitCode := RunMiliCommand(PowerShell, Args, False);
  if (ExitCode <> 0) and (ExitCode <> RestoreRunningService) and OwnHelper and not IsAdmin then
    ExitCode := RunMiliCommand(PowerShell, Args, True);
  if (ExitCode = RestoreRunningService) and not Uninstalling then RestartMiliHelper := True;
  Result := (ExitCode = 0) or ((ExitCode = RestoreRunningService) and not Uninstalling);
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  Result := '';
  if not ReleaseMiliFiles(False) then Result := CustomMessage('MiliFilesBusy');
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if (CurStep = ssPostInstall) and RestartMiliHelper then
    if RunMiliCommand(ExpandConstant('{sys}\sc.exe'), 'start ' + MiliService, True) <> 0 then
      SuppressibleMsgBox(CustomMessage('MiliHelperStartFailed'), mbError, MB_OK, IDOK);
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if (CurUninstallStep = usUninstall) and not ReleaseMiliFiles(True) then begin
    SuppressibleMsgBox(CustomMessage('MiliFilesBusy'), mbError, MB_OK, IDOK);
    Abort;
  end;
end;
