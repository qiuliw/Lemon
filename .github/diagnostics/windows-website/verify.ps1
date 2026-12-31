$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class MiliTestWindow {
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hwnd);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr hwnd, IntPtr after, int x, int y, int width, int height, uint flags);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hwnd, out Bounds rect);
    [StructLayout(LayoutKind.Sequential)]
    public struct Bounds { public int Left, Top, Right, Bottom; }
}
'@
[MiliTestWindow]::SetProcessDPIAware() | Out-Null
$env:FLCLASH_ACCEPT_DISCLAIMER = '1'
$website = 'https://www.wafvpn.com'
$root = Join-Path $env:RUNNER_TEMP 'mili-x64-2620'
$bundle = Join-Path $root 'installed'
$evidence = Join-Path (Get-Location) 'evidence'
New-Item -ItemType Directory -Path $root,$evidence -Force | Out-Null
$os = Get-CimInstance Win32_OperatingSystem
$architecture = [Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString()
$result = [ordered]@{ version = '2.6.20'; environment = $os.Caption; os_build = $os.BuildNumber; runner_arch = $architecture }
if ($architecture -ne 'X64') { throw 'Expected Windows x64' }
if ($env:MILI_EXPECT_WIN11 -eq '1' -and ($os.Caption -notmatch 'Windows 11' -or $os.ProductType -ne 1 -or [int]$os.BuildNumber -lt 22000)) {
    throw 'Expected a Windows 11 desktop guest'
}
$update = Invoke-RestMethod "$website/api/v1/check-update?platform=windows&arch=x64&version=0.0.0" -TimeoutSec 15
if ($update.latest_version -ne '2.6.20') { throw 'Website Windows release is different from 2.6.20' }
if ($update.download_url -ne "$website/client-downloads/c18dd0cd-f608-46ce-adda-ca1add388d60/mili-2.6.20-windows-x64.exe") { throw 'Website asset changed' }
$installer = Join-Path $root 'mili-2.6.20-windows-x64.exe'
Invoke-WebRequest -UseBasicParsing $update.download_url -OutFile $installer -TimeoutSec 105
$hash = (Get-FileHash -LiteralPath $installer -Algorithm SHA256).Hash.ToLowerInvariant()
if ($hash -ne '3d5a5d8d3018f8903cc0c60af015205f3906f4f233c9079939a7975b5a579334') { throw 'Website installer checksum changed' }
$result['installer_sha256'] = $hash
$setupArgs = @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART',"/DIR=`"$bundle`"","/LOG=`"$root\setup.log`"")
$setup = Start-Process $installer -ArgumentList $setupArgs -PassThru
if (-not $setup.WaitForExit(90000) -or $setup.ExitCode -ne 0) { throw 'Installation did not complete successfully' }
$exe = Join-Path $bundle 'Mili.exe'
$info = (Get-Item $exe).VersionInfo
$result['installed_product_version'] = $info.ProductVersion
$stream = [IO.File]::OpenRead($exe)
$pe = [IO.BinaryReader]::new($stream)
try {
    $stream.Position = 60
    $stream.Position = $pe.ReadInt32() + 4
    if ($pe.ReadUInt16() -ne 0x8664) { throw 'The installed Mili executable is not AMD64' }
} finally { $pe.Dispose() }
Write-Host "Installed $($info.ProductVersion) AMD64 on $($result.environment)"
foreach ($route in @('/api/v1/guest/bootstrap','/config.json','/api/v1/guest/comm/config','/api/v1/guest/plan/fetch')) {
    try {
        $http = Invoke-WebRequest -UseBasicParsing "$website$route" -UserAgent 'Lemon/2.6.20' -TimeoutSec 9
        Write-Host "$route status $($http.StatusCode), $($http.RawContentLength) bytes"
    } catch { Write-Host "$route unavailable ($($_.Exception.GetType().Name))" }
}
if ([string]::IsNullOrEmpty($env:MILI_QA_ACCOUNT)) { throw 'Missing disposable account secret' }
$account = $env:MILI_QA_ACCOUNT | ConvertFrom-Json
$script:bearer = ''
$directory = Join-Path (Join-Path $env:APPDATA $info.CompanyName) $info.ProductName
New-Item -ItemType Directory -Path $directory -Force | Out-Null
$prefs = Join-Path $directory 'shared_preferences.json'

function Write-TestPreferences([string]$Token) {
    $config = @{
        patchClashConfig = @{ tun = @{ enable = $false } }
        appSetting = @{ locale = 'zh_CN'; disclaimerAccepted = $true; autoLaunch = $false; autoRun = $false; autoCheckUpdate = $false }
        networkProps = @{ systemProxy = $false; autoSetSystemDns = $false }
    } | ConvertTo-Json -Depth 6 -Compress
    $values = @{ 'flutter.config' = $config }
    if ($Token) { $values['flutter.xboard_token'] = $Token }
    [IO.File]::WriteAllText($prefs, ($values | ConvertTo-Json -Compress))
}

function Save-Window($App, [string]$Name) {
    $App.Refresh()
    if ($App.HasExited -or $App.MainWindowHandle -eq 0) { return }
    try {
        $screen = [Windows.Forms.Screen]::PrimaryScreen.WorkingArea
        [MiliTestWindow]::SetWindowPos($App.MainWindowHandle, [IntPtr](-1), $screen.Left + 8, $screen.Top + 8, [Math]::Min(1020, $screen.Width - 16), [Math]::Min(730, $screen.Height - 16), 64) | Out-Null
        [MiliTestWindow]::SetForegroundWindow($App.MainWindowHandle) | Out-Null
        Start-Sleep -Milliseconds 750
        $rect = New-Object 'MiliTestWindow+Bounds'
        if (-not [MiliTestWindow]::GetWindowRect($App.MainWindowHandle, [ref]$rect)) { return }
        $width = [Math]::Min($rect.Right - $rect.Left, $screen.Width)
        $height = [Math]::Min($rect.Bottom - $rect.Top, $screen.Height)
        if ($width -le 0 -or $height -le 0) { return }
        $image = [Drawing.Bitmap]::new($width, $height)
        $graphics = [Drawing.Graphics]::FromImage($image)
        try {
            $graphics.CopyFromScreen([Math]::Max(0, $rect.Left), [Math]::Max(0, $rect.Top), 0, 0, [Drawing.Size]::new($width, $height))
            $image.Save((Join-Path $evidence "$Name.png"), [Drawing.Imaging.ImageFormat]::Png)
        } finally { $graphics.Dispose(); $image.Dispose() }
    } catch { Write-Host "Window capture unavailable: $($_.Exception.GetType().Name)" }
}

function Probe-Launch([string]$Case, [bool]$Authenticated) {
    $stdout = Join-Path $root "$Case.stdout.log"
    $stderr = Join-Path $root "$Case.stderr.log"
    $app = Start-Process $exe -WorkingDirectory $bundle -PassThru -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    $window = $false
    $ready = $false
    $coreSeen = $false
    $initializationError = $false
    $sample = ''
    try {
        $until = [DateTime]::UtcNow.AddSeconds(68)
        do {
            $app.Refresh()
            if ($app.HasExited) { break }
            $window = $app.MainWindowHandle -ne 0
            $sample = Get-Content -Raw -Encoding UTF8 -Path $stdout -ErrorAction SilentlyContinue
            if (-not $coreSeen) {
                $coreSeen = @(Get-CimInstance Win32_Process -Filter "Name='FlClashCore.exe'" | Where-Object {
                    $_.ExecutablePath -like "$bundle*" -or $_.ExecutablePath -like "*MiliHelperService*"
                }).Count -gt 0
            }
            $initializationError = $sample -match '\[Initialization\].*初始化失败'
            if ($Authenticated) {
                $ready = ($sample -match '快速认证成功') -and ($sample -match '订阅配置导入成功')
            } else {
                $ready = $sample -match '\[Startup\] Login page rendered'
            }
            if ($window -and $ready -and $coreSeen) { break }
            if ($window -and $initializationError) { break }
            Start-Sleep -Milliseconds 950
        } while ([DateTime]::UtcNow -lt $until)
        Save-Window $app $Case
    } finally {
        if (-not $app.HasExited) { $app.Kill(); $app.WaitForExit(5000) | Out-Null }
        Get-CimInstance Win32_Process -Filter "Name='FlClashCore.exe'" | Where-Object {
            $_.ExecutablePath -like "$bundle*"
        } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
        $lines = @(Get-Content -Encoding UTF8 -Path $stdout,$stderr -ErrorAction SilentlyContinue)
        $safe = foreach ($line in $lines) {
            if ($line -notmatch '\[Startup\]|\[Initialization\]|XBoardSdkProvider|域名竞速|域名状态|TimeoutException|HandshakeException|SocketException|快速认证|订阅配置导入|证书|IPC|Concord') { continue }
            $line = $line.Replace($account.email, '[test email]').Replace($account.password, '[test password]')
            if ($script:bearer) { $line = $line.Replace($script:bearer, '[authorization]').Replace($script:bearer.Substring(7), '[authorization]') }
            $line = $line -replace '(?i)(/s/|token=)[^\s?&#"'']+', '$1[hidden]'
            $line = $line -replace '(?i)Bearer\s+[^\s,"'']+', 'Bearer [hidden]'
            $line
        }
        $safe | Set-Content -Path (Join-Path $evidence "$Case.log") -Encoding UTF8
        $safe | Select-Object -Last 38 | Write-Host
        $result[$Case] = @{ window = $window; concord_core = $coreSeen; initialized_to_target = $ready; initialization_error = $initializationError }
    }
    Write-Host "$Case window=$window core=$coreSeen ready=$ready initialization_error=$initializationError"
    return ($window -and $ready -and $coreSeen)
}
try {
    Write-TestPreferences ''
    $loginOk = Probe-Launch '01-clean-login' $false
    $reply = Invoke-RestMethod -Method Post -Uri "$website/api/v1/passport/auth/login" -UserAgent 'Lemon/2.6.20' -ContentType 'application/json' -TimeoutSec 20 -Body ($account | ConvertTo-Json -Compress)
    $script:bearer = [string]$reply.data.auth_data
    if ($script:bearer -notmatch '^Bearer .+') { throw 'Production test account returned no login token' }
    Write-Host "::add-mask::$script:bearer"
    Write-TestPreferences $script:bearer
    $homeOk = Probe-Launch '02-authenticated-home' $true
    if (-not ($loginOk -and $homeOk)) { throw 'Windows startup did not reach both expected screens' }
} finally {
    $result | ConvertTo-Json -Depth 6 | Set-Content -Encoding UTF8 (Join-Path $evidence 'result.json')
    Remove-Item -LiteralPath $prefs -Force -ErrorAction SilentlyContinue
}
