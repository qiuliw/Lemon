[Setup]
AppId={{APP_ID}}
AppVersion={{APP_BUILD_NAME}}
AppName={{DISPLAY_NAME}}
AppPublisher={{PUBLISHER_NAME}}
AppPublisherURL={{PUBLISHER_URL}}
AppSupportURL={{PUBLISHER_URL}}
AppUpdatesURL={{PUBLISHER_URL}}
DefaultDirName={{INSTALL_DIR_NAME}}
DefaultGroupName={{DISPLAY_NAME}}
DisableProgramGroupPage=yes
OutputDir=.
OutputBaseFilename={{OUTPUT_BASE_FILENAME}}
Compression=lzma2
SolidCompression=yes
SetupIconFile={{SETUP_ICON_FILE}}
WizardStyle=modern
PrivilegesRequired={{PRIVILEGES_REQUIRED}}
ArchitecturesAllowed={{ARCH}}
ArchitecturesInstallIn64BitMode={{ARCH}}
MinVersion=10.0
UninstallDisplayIcon={app}\{{EXECUTABLE_NAME}}
RestartApplications=no

[Languages]
{% for locale in LOCALES %}
{% if locale.lang == 'en' %}Name: "english"; MessagesFile: "compiler:Default.isl"{% endif %}
{% if locale.lang == 'hy' %}Name: "armenian"; MessagesFile: "compiler:Languages\\Armenian.isl"{% endif %}
{% if locale.lang == 'bg' %}Name: "bulgarian"; MessagesFile: "compiler:Languages\\Bulgarian.isl"{% endif %}
{% if locale.lang == 'ca' %}Name: "catalan"; MessagesFile: "compiler:Languages\\Catalan.isl"{% endif %}
{% if locale.lang == 'zh' %}
Name: "chineseSimplified"; MessagesFile: {% if locale.file %}{{ locale.file }}{% else %}"compiler:Languages\\ChineseSimplified.isl"{% endif %}
{% endif %}
{% if locale.lang == 'co' %}Name: "corsican"; MessagesFile: "compiler:Languages\\Corsican.isl"{% endif %}
{% if locale.lang == 'cs' %}Name: "czech"; MessagesFile: "compiler:Languages\\Czech.isl"{% endif %}
{% if locale.lang == 'da' %}Name: "danish"; MessagesFile: "compiler:Languages\\Danish.isl"{% endif %}
{% if locale.lang == 'nl' %}Name: "dutch"; MessagesFile: "compiler:Languages\\Dutch.isl"{% endif %}
{% if locale.lang == 'fi' %}Name: "finnish"; MessagesFile: "compiler:Languages\\Finnish.isl"{% endif %}
{% if locale.lang == 'fr' %}Name: "french"; MessagesFile: "compiler:Languages\\French.isl"{% endif %}
{% if locale.lang == 'de' %}Name: "german"; MessagesFile: "compiler:Languages\\German.isl"{% endif %}
{% if locale.lang == 'he' %}Name: "hebrew"; MessagesFile: "compiler:Languages\\Hebrew.isl"{% endif %}
{% if locale.lang == 'is' %}Name: "icelandic"; MessagesFile: "compiler:Languages\\Icelandic.isl"{% endif %}
{% if locale.lang == 'it' %}Name: "italian"; MessagesFile: "compiler:Languages\\Italian.isl"{% endif %}
{% if locale.lang == 'ja' %}Name: "japanese"; MessagesFile: "compiler:Languages\\Japanese.isl"{% endif %}
{% if locale.lang == 'no' %}Name: "norwegian"; MessagesFile: "compiler:Languages\\Norwegian.isl"{% endif %}
{% if locale.lang == 'pl' %}Name: "polish"; MessagesFile: "compiler:Languages\\Polish.isl"{% endif %}
{% if locale.lang == 'pt' %}Name: "portuguese"; MessagesFile: "compiler:Languages\\Portuguese.isl"{% endif %}
{% if locale.lang == 'ru' %}Name: "russian"; MessagesFile: "compiler:Languages\\Russian.isl"{% endif %}
{% if locale.lang == 'sk' %}Name: "slovak"; MessagesFile: "compiler:Languages\\Slovak.isl"{% endif %}
{% if locale.lang == 'sl' %}Name: "slovenian"; MessagesFile: "compiler:Languages\\Slovenian.isl"{% endif %}
{% if locale.lang == 'es' %}Name: "spanish"; MessagesFile: "compiler:Languages\\Spanish.isl"{% endif %}
{% if locale.lang == 'tr' %}Name: "turkish"; MessagesFile: "compiler:Languages\\Turkish.isl"{% endif %}
{% if locale.lang == 'uk' %}Name: "ukrainian"; MessagesFile: "compiler:Languages\\Ukrainian.isl"{% endif %}
{% endfor %}

[CustomMessages]
chineseSimplified.MiliFilesBusy=无法关闭正在使用的米粒程序或虚拟网卡服务。请从托盘退出米粒，允许停止服务后重试。若仍失败，请重启 Windows。
english.MiliFilesBusy=Could not close Mili or stop its virtual network adapter service. Exit Mili from the tray, allow the service to stop, and try again. Restart Windows if the files remain in use.
chineseSimplified.MiliHelperStartFailed=米粒已更新，请在应用内重新启用虚拟网卡。
english.MiliHelperStartFailed=Mili was updated. Re-enable the virtual network adapter in the app.

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: {% if CREATE_DESKTOP_ICON != true %}unchecked{% else %}checkedonce{% endif %}
[Files]
Source: "{{SOURCE_DIR}}\\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
; NOTE: Don't use "Flags: ignoreversion" on any shared system files

[Icons]
Name: "{autoprograms}\\{{DISPLAY_NAME}}"; Filename: "{app}\\{{EXECUTABLE_NAME}}"
Name: "{autodesktop}\\{{DISPLAY_NAME}}"; Filename: "{app}\\{{EXECUTABLE_NAME}}"; Tasks: desktopicon
[Run]
Filename: "{app}\\{{EXECUTABLE_NAME}}"; Description: "{cm:LaunchProgram,{{DISPLAY_NAME}}}"; Flags: {% if PRIVILEGES_REQUIRED == 'admin' %}runascurrentuser{% endif %} nowait postinstall skipifsilent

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
    Started := ExecAndLogOutput(FileName, Args, '', SW_HIDE, ewWaitUntilTerminated, Result, nil);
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
    Args := Args + '$sc = Join-Path ([Environment]::SystemDirectory) ''sc.exe''; ' +
      '$service = Get-Service -Name ' + MiliService + '; ' +
      '$restart = $service.Status -eq ''Running''; ' +
      'if ($service.Status -ne ''Stopped'') { ' +
      'if ($service.Status -ne ''StopPending'') { & $sc stop ' + MiliService +
      '; if ($LASTEXITCODE -eq 5) { exit 5 } }; ' +
      '$service.WaitForStatus(''Stopped'', [TimeSpan]::FromSeconds(12)) }; ';
  Args := Args + 'Get-Process -Name Mili,MiliCore,FlClashCore,MiliHelperService,MiliHelperService.1 ' +
    '-ErrorAction SilentlyContinue | Where-Object { $_.Path -and ' +
    '[IO.Path]::GetDirectoryName($_.Path) -eq $dir } | ForEach-Object { ' +
    'if (!$_.HasExited) { Stop-Process -InputObject $_ -Force; ' +
    'if (!$_.WaitForExit(7000)) { throw ''Mili process did not exit'' } } }; ';
  if OwnHelper and Uninstalling then
    Args := Args + '& $sc delete ' + MiliService + '; exit $LASTEXITCODE; ';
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
