$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class GalleryWindow {
    [StructLayout(LayoutKind.Sequential)]
    public struct Rect { public int Left, Top, Right, Bottom; }
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr window);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr window, out Rect rect);
    [DllImport("dwmapi.dll")] public static extern int DwmGetWindowAttribute(IntPtr window, int attr, out Rect rect, int size);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern void mouse_event(uint flags, uint x, uint y, uint data, UIntPtr extra);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr window, IntPtr insertAfter, int x, int y, int width, int height, uint flags);
}
'@
[GalleryWindow]::SetProcessDPIAware() | Out-Null

$root = Join-Path $env:RUNNER_TEMP 'mili-windows-screens'
$bundle = Join-Path $root 'installed'
$exe = Join-Path $bundle 'Mili.exe'
$info = (Get-Item $exe).VersionInfo
if ($info.ProductVersion -ne '2.6.16+2026121708') { throw 'Unexpected installed product version' }
$configDir = Join-Path (Join-Path $env:APPDATA $info.CompanyName) $info.ProductName
New-Item -ItemType Directory -Path $configDir, 'screenshots' -Force | Out-Null
$prefs = Join-Path $configDir 'shared_preferences.json'
$output = (Resolve-Path 'screenshots').Path
$accountFile = Join-Path $root 'account.json'
$account = Get-Content -Raw -LiteralPath $accountFile | ConvertFrom-Json

function Write-Preferences([string]$Token = '') {
    $config = @{
        patchClashConfig = @{ tun = @{ enable = $false } }
        appSetting = @{ locale = 'zh_CN'; disclaimerAccepted = $true; autoLaunch = $false; autoRun = $false; autoCheckUpdate = $false }
        networkProps = @{ systemProxy = $false; autoSetSystemDns = $false }
        themeProps = @{}
    } | ConvertTo-Json -Depth 5 -Compress
    $values = @{ 'flutter.config' = $config }
    if ($Token) { $values['flutter.xboard_token'] = $Token }
    [IO.File]::WriteAllText($prefs, ($values | ConvertTo-Json -Compress))
}

function Start-Client([string]$Name) {
    $script:log = Join-Path $root "$Name.stdout"
    $script:app = Start-Process $exe -WorkingDirectory $bundle -PassThru -RedirectStandardOutput $script:log -RedirectStandardError (Join-Path $root "$Name.stderr")
    $end = [DateTime]::UtcNow.AddSeconds(45)
    do {
        $script:app.Refresh()
        if ($script:app.HasExited) { throw 'The installed client exited' }
        if ($script:app.MainWindowHandle -ne 0) {
            $screen = [Windows.Forms.Screen]::PrimaryScreen.WorkingArea
            $width = [Math]::Min($screen.Width, 1020)
            $height = [Math]::Min($screen.Height, 728)
            [GalleryWindow]::SetWindowPos($script:app.MainWindowHandle, [IntPtr](-1), $screen.Left, $screen.Top, $width, $height, 64) | Out-Null
            [GalleryWindow]::SetForegroundWindow($script:app.MainWindowHandle) | Out-Null
            return
        }
        Start-Sleep -Milliseconds 500
    } while ([DateTime]::UtcNow -lt $end)
    throw 'The installed client did not display a window'
}

function Stop-Client {
    if ($script:app -and -not $script:app.HasExited) {
        Stop-Process -Id $script:app.Id -Force
        $script:app.WaitForExit(4000) | Out-Null
    }
    Get-Process -Name MiliCore -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq (Join-Path $bundle 'MiliCore.exe') } | Stop-Process -Force
}

function Frame {
    $r = New-Object 'GalleryWindow+Rect'
    if ([GalleryWindow]::DwmGetWindowAttribute($script:app.MainWindowHandle, 9, [ref]$r, 16) -ne 0) {
        [GalleryWindow]::GetWindowRect($script:app.MainWindowHandle, [ref]$r) | Out-Null
    }
    return $r
}

function Capture([string]$Name, [int]$Pause = 1000) {
    $r = Frame
    [GalleryWindow]::SetCursorPos($r.Right - 3, $r.Bottom - 3) | Out-Null
    Start-Sleep -Milliseconds $Pause
    $size = [Drawing.Size]::new($r.Right - $r.Left, $r.Bottom - $r.Top)
    $image = [Drawing.Bitmap]::new($size.Width, $size.Height)
    $graphics = [Drawing.Graphics]::FromImage($image)
    try {
        $graphics.CopyFromScreen($r.Left, $r.Top, 0, 0, $size)
        $image.Save((Join-Path $output "$Name.png"), [Drawing.Imaging.ImageFormat]::Png)
        Write-Host "Captured $Name $($size.Width)x$($size.Height)"
    } finally {
        $graphics.Dispose()
        $image.Dispose()
    }
}

function Click([int]$X, [int]$Y) {
    $r = Frame
    [GalleryWindow]::SetForegroundWindow($script:app.MainWindowHandle) | Out-Null
    [GalleryWindow]::SetCursorPos($r.Left + $X, $r.Top + $Y) | Out-Null
    [GalleryWindow]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero)
    [GalleryWindow]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero)
}

function Wait-LoginToken {
    $end = [DateTime]::UtcNow.AddMinutes(4)
    do {
        try {
            $resp = Invoke-RestMethod -Method Post -Uri 'https://www.wafvpn.com/api/v1/passport/auth/login' -UserAgent 'Lemon/2.6.16' -ContentType 'application/json' -TimeoutSec 10 -Body ($account | ConvertTo-Json -Compress)
            if ($resp.data.auth_data -match '^Bearer ') { return $resp.data.auth_data }
        } catch {}
        Start-Sleep -Seconds 5
    } while ([DateTime]::UtcNow -lt $end)
    throw 'Temporary screenshot account was unavailable'
}

try {
    Write-Preferences
    Start-Client 'login'
    Capture '01-login' 8500
    Click 675 623
    Capture '10-registration' 12000
    Stop-Client

    Write-Preferences
    Start-Client 'reset-password'
    Start-Sleep -Milliseconds 7500
    Click 342 623
    Capture '11-reset-password' 1800
    Stop-Client

    Write-Preferences (Wait-LoginToken)
    Start-Client 'authenticated'
    $end = [DateTime]::UtcNow.AddSeconds(75)
    do {
        $appLog = Get-Content -Raw -Encoding UTF8 -Path $script:log -ErrorAction SilentlyContinue
        if ($appLog -match '快速认证成功' -and $appLog -match '订阅配置导入成功') { break }
        Start-Sleep -Milliseconds 750
    } while ([DateTime]::UtcNow -lt $end)
    if ($appLog -notmatch '订阅配置导入成功') {
        Capture 'startup-diagnostic'
        throw 'The published application did not import its test subscription'
    }
    Capture '02-home' 2500

    Click 272 241
    Capture '03-proxies'
    Click 116 61
    Start-Sleep -Milliseconds 900

    Click 44 146
    Capture '04-plans' 2700
    Click 275 220
    Capture '05-purchase' 4000

    Click 44 210
    Capture '06-support' 2700
    Click 44 274
    Capture '07-invite' 2400

    $r = Frame
    Click 44 ($r.Bottom - $r.Top - 38)
    Capture '08-account-menu'
    [Windows.Forms.SendKeys]::SendWait('{ESC}')
    Click 44 83
    Start-Sleep -Milliseconds 800

    Click 949 475
    Capture '12-supported-apps'
    [Windows.Forms.SendKeys]::SendWait('{ESC}')
    Start-Sleep -Milliseconds 550
    Click 841 409
    Capture '09-subscription-overrides'
} finally {
    Stop-Client
    Remove-Item -LiteralPath $accountFile -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $prefs -Force -ErrorAction SilentlyContinue
}
