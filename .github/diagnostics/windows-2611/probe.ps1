$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Windows.Forms, System.Drawing
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class ProbeInput {
    [DllImport("user32.dll")] static extern void keybd_event(byte key, byte scan, uint flags, UIntPtr extra);
    public static void StartProxyShortcut() {
        keybd_event(0x11, 0, 0, UIntPtr.Zero);
        keybd_event(0x12, 0, 0, UIntPtr.Zero);
        keybd_event(0x77, 0, 0, UIntPtr.Zero);
        keybd_event(0x77, 0, 2, UIntPtr.Zero);
        keybd_event(0x12, 0, 2, UIntPtr.Zero);
        keybd_event(0x11, 0, 2, UIntPtr.Zero);
    }
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr window);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr window, IntPtr insertAfter, int x, int y, int width, int height, uint flags);
    [DllImport("user32.dll")] public static extern void mouse_event(uint flags, uint x, uint y, uint data, UIntPtr extra);
}
'@

$root = Join-Path $env:RUNNER_TEMP 'mili-2611-probe'
$evidence = (Resolve-Path evidence).Path
$accountPath = Join-Path $root 'account.json'
$account = Get-Content -Raw $accountPath | ConvertFrom-Json
$archive = Join-Path $root 'production.zip'
$bundle = if ($env:MILI_BUNDLE) { (Resolve-Path $env:MILI_BUNDLE).Path } else { Join-Path $root 'production' }
$serviceName = 'MiliHelperService'
$serviceCreated = $false
$app = $null
$manualCore = $null
$eventSources = @()
foreach ($eventType in @('Start', 'Stop')) {
    $source = "mili-core-$eventType"
    try {
        Register-CimIndicationEvent -Query "SELECT * FROM Win32_Process${eventType}Trace WHERE ProcessName='MiliCore.exe' OR ProcessName='sc.exe'" -SourceIdentifier $source | Out-Null
        $eventSources += $source
    } catch {
        Write-Host "Process event monitor unavailable for $eventType"
    }
}

function Write-Evidence([string]$Message) {
    $line = '{0:o} {1}' -f [DateTime]::UtcNow, $Message
    Write-Host $line
    Add-Content -LiteralPath (Join-Path $evidence 'timeline.txt') -Value $line
}

function Redact([string]$Value) {
    $safe = $Value.Replace($account.email, '[test account]').Replace($account.password, '[test password]')
    if ($script:authToken) { $safe = $safe.Replace($script:authToken, '[test authorization]') }
    $safe = [regex]::Replace($safe, '(?i)(https?://[^/\s]+/s/)[A-Za-z0-9_-]+', '$1[redacted]')
    return [regex]::Replace($safe, '(?i)(token=)[^&\s"\)]+', '$1[redacted]')
}

function Read-SharedText([string]$Path) {
    $stream = [IO.File]::Open($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
    $reader = New-Object IO.StreamReader($stream, [Text.Encoding]::UTF8)
    try { $reader.ReadToEnd() } finally { $reader.Dispose() }
}

function Window-Elements {
    $app.Refresh()
    if ($app.HasExited -or $app.MainWindowHandle -eq 0) { return }
    $window = [Windows.Automation.AutomationElement]::FromHandle($app.MainWindowHandle)
    if ($null -eq $window) { return }
    foreach ($element in $window.FindAll([Windows.Automation.TreeScope]::Descendants, [Windows.Automation.Condition]::TrueCondition)) {
        $element
    }
}

function Find-Control([string]$Pattern, [string]$Type = '') {
    foreach ($element in (Window-Elements)) {
        try {
            if ($element.Current.Name -match $Pattern -and -not $element.Current.IsOffscreen -and
                ($Type -eq '' -or $element.Current.ControlType.ProgrammaticName -eq "ControlType.$Type")) {
                return $element
            }
        } catch [Windows.Automation.ElementNotAvailableException] {}
    }
}

function Click-Control($Element) {
    $r = $Element.Current.BoundingRectangle
    if ($r.IsEmpty -or $r.Width -le 0 -or $r.Height -le 0) { throw 'UI control has no visible bounds' }
    [ProbeInput]::SetForegroundWindow($app.MainWindowHandle) | Out-Null
    [ProbeInput]::SetCursorPos([int]($r.X + $r.Width / 2), [int]($r.Y + $r.Height / 2)) | Out-Null
    [ProbeInput]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero)
    [ProbeInput]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero)
}

function Capture-State([string]$Name) {
    try {
        $lines = foreach ($element in (Window-Elements)) {
            try {
                if (-not $element.Current.IsOffscreen) {
                    $rect = $element.Current.BoundingRectangle
                    '{0} enabled={1} at={2},{3},{4},{5} {6}' -f $element.Current.ControlType.ProgrammaticName,
                        $element.Current.IsEnabled, $rect.X, $rect.Y, $rect.Width, $rect.Height, (Redact $element.Current.Name)
                }
            } catch [Windows.Automation.ElementNotAvailableException] {}
        }
        $lines | Set-Content -Encoding UTF8 (Join-Path $evidence "$Name-uia.txt")
        $screen = [Windows.Forms.SystemInformation]::VirtualScreen
        $image = New-Object Drawing.Bitmap($screen.Width, $screen.Height)
        $graphics = [Drawing.Graphics]::FromImage($image)
        try {
            $graphics.CopyFromScreen($screen.X, $screen.Y, 0, 0, $screen.Size)
            $image.Save((Join-Path $evidence "$Name.png"), [Drawing.Imaging.ImageFormat]::Png)
        } finally {
            $graphics.Dispose()
            $image.Dispose()
        }
    } catch {
        Write-Evidence "Screenshot or UI tree unavailable ($($_.Exception.GetType().Name))"
    }
}

function Core-Processes {
    @(Get-Process -Name MiliCore -ErrorAction SilentlyContinue | Where-Object {
        $_.Path -eq (Join-Path $bundle 'MiliCore.exe')
    })
}

function Report-ProcessTrace {
    foreach ($source in $eventSources) {
        foreach ($record in @(Get-Event -SourceIdentifier $source -ErrorAction SilentlyContinue)) {
            $event = $record.SourceEventArgs.NewEvent
            Write-Evidence ("process event {0}: name={1} pid={2} parent={3} exit={4}" -f $source, $event.ProcessName, $event.ProcessID, $event.ParentProcessID, $event.ExitStatus)
            Remove-Event -EventIdentifier $record.EventIdentifier
        }
    }
}

function Start-DirectCore([int]$Port, [string]$Tag) {
    return Start-Process (Join-Path $bundle 'MiliCore.exe') -ArgumentList @("$Port") -WorkingDirectory $bundle -PassThru `
        -RedirectStandardOutput (Join-Path $root "$Tag-core-stdout.log") -RedirectStandardError (Join-Path $root "$Tag-core-stderr.log")
}

function Probe-PackagedCore {
    $listener = New-Object Net.Sockets.TcpListener ([Net.IPAddress]::Loopback), 0
    $listener.Start()
    $port = $listener.LocalEndpoint.Port
    $proc = $null
    $peer = $null
    try {
        $accept = $listener.AcceptTcpClientAsync()
        $proc = Start-DirectCore $port 'standalone'
        if (-not $accept.Wait(8000)) {
            $proc.Refresh()
            $exit = if ($proc.HasExited) { $proc.ExitCode } else { 'still running' }
            Write-Evidence "Stand-alone core never called back: port=$port, exit=$exit"
            return
        }
        $peer = $accept.Result
        $peer.ReceiveTimeout = 5000
        $stream = $peer.GetStream()
        $rpc = [Text.Encoding]::UTF8.GetBytes(('{"id":"ci-probe","method":"getIsInit","data":null}' + [char]10))
        $stream.Write($rpc,0,$rpc.Length)
        $reader = New-Object IO.StreamReader($stream)
        $result = $reader.ReadLine() | ConvertFrom-Json
        if ($result.id -ne 'ci-probe' -or $result.method -ne 'getIsInit') {
            throw 'Core connected but did not answer the known RPC'
        }
        Write-Evidence "Stand-alone packaged core accepted and answered getIsInit over TCP (port=$port)"
    } catch {
        Write-Evidence ('Stand-alone core test error: ' + $_.Exception.Message)
    } finally {
        if ($peer) { $peer.Dispose() }
        $listener.Stop()
        if ($proc -and -not $proc.HasExited) { Stop-Process -Id $proc.Id -ErrorAction SilentlyContinue }
        Report-ProcessTrace
    }
}

function Tcp-Lines {
    foreach ($line in (& "$env:SystemRoot/System32/netstat.exe" -ano -p TCP)) {
        if ($line -match '^\s*TCP\s+(127\.0\.0\.1:\d+)\s+(\S+)\s+(\S+)\s+(\d+)\s*$') {
            [pscustomobject]@{ Local=$Matches[1]; Remote=$Matches[2]; State=$Matches[3]; Owner=[int]$Matches[4] }
        }
    }
}

function Await-Core([string]$Scenario, [int]$Seconds = 55) {
    $baseline = (Get-Service $serviceName -ErrorAction SilentlyContinue)
    $state = if ($baseline) { $baseline.Status } else { 'missing' }
    Write-Evidence "$Scenario helper service state: $state"
    $deadline = [DateTime]::UtcNow.AddSeconds($Seconds)
    $reportedCore = $false
    $reportedWindow = $false
    do {
        $app.Refresh()
        if ($app.HasExited) { throw "$Scenario app exited ($($app.ExitCode))" }
        if ($app.MainWindowHandle -ne 0 -and -not $reportedWindow) {
            Write-Evidence "$Scenario native window appeared (app pid $($app.Id))"
            $reportedWindow = $true
        }
        $cores = @(Core-Processes)
        if ($cores.Count -gt 0) {
            if (-not $reportedCore) {
                Write-Evidence "$Scenario bundled core started: pid=$($cores[0].Id)"
                $reportedCore = $true
            }
            $network = @(Tcp-Lines)
            $appConnections = @($network | Where-Object { $_.Owner -eq $app.Id -and $_.State -eq 'ESTABLISHED' })
            foreach ($core in $cores) {
                foreach ($socket in ($network | Where-Object { $_.Owner -eq $core.Id -and $_.State -eq 'ESTABLISHED' })) {
                    if ($appConnections | Where-Object { $_.Local -eq $socket.Remote -and $_.Remote -eq $socket.Local }) {
                        Write-Evidence "$Scenario TCP callback established: core pid $($core.Id) $($socket.Local) -> app pid $($app.Id) $($socket.Remote)"
                        return
                    }
                }
            }
        }
        Start-Sleep -Seconds 1
    } while ([DateTime]::UtcNow -lt $deadline)
    Report-ProcessTrace
    $listeners = @(Tcp-Lines | Where-Object { $_.Owner -eq $app.Id -and $_.State -eq 'LISTENING' })
    Write-Evidence ("App-owned TCP listeners: " + (($listeners | Select-Object -ExpandProperty Local) -join ','))
    foreach ($core in @(Get-CimInstance Win32_Process -Filter "Name='MiliCore.exe'")) {
        Write-Evidence ("Core observed under any path: pid={0} parent={1} path={2}" -f $core.ProcessId,$core.ParentProcessId,$core.ExecutablePath)
    }
    Capture-State "$Scenario-core-stalled"
    throw "$Scenario did not establish core TCP callback (saw core: $reportedCore; saw window: $reportedWindow)"
}

function Start-Mili([string]$Scenario) {
    $exe = Join-Path $bundle 'Mili.exe'
    $script:app = Start-Process -FilePath $exe -WorkingDirectory $bundle -PassThru `
        -RedirectStandardOutput (Join-Path $root "$Scenario-stdout.log") -RedirectStandardError (Join-Path $root "$Scenario-stderr.log")
    Await-Core $Scenario 35
}

function Stop-RunnerProcess([Diagnostics.Process]$Process) {
    if ($null -eq $Process) { return }
    try {
        $Process.Refresh()
        if (-not $Process.HasExited) {
            $Process.Kill()
            $Process.WaitForExit(5000) | Out-Null
        }
    } catch {
        Write-Evidence "Runner cleanup for process $($Process.Id): $($_.Exception.GetType().Name)"
    }
}

function Stop-Mili {
    Stop-RunnerProcess $app
    foreach ($core in (Core-Processes)) { Stop-RunnerProcess $core }
}

function Await-Account {
    [Net.WebRequest]::DefaultWebProxy = $null
    $deadline = [DateTime]::UtcNow.AddMinutes(15)
    do {
        try {
            $script:loginResponse = Invoke-RestMethod -Method Post -Uri 'https://www.wafvpn.com/api/v1/passport/auth/login' `
                -UserAgent 'Lemon/2.6.16' -ContentType 'application/json' -TimeoutSec 12 `
                -Body ($account | ConvertTo-Json -Compress)
            if ($script:loginResponse.data.auth_data) { return }
        } catch {}
        Start-Sleep -Seconds 6
    } while ([DateTime]::UtcNow -lt $deadline)
    throw 'Disposable account was not provisioned before the deadline'
}

function Prepare-Profile([string]$Token) {
    $info = (Get-Item (Join-Path $bundle 'Mili.exe')).VersionInfo
    $folder = Join-Path (Join-Path $env:APPDATA $info.CompanyName) $info.ProductName
    New-Item -Path $folder -ItemType Directory -Force | Out-Null
    $script:prefsPath = Join-Path $folder 'shared_preferences.json'
    $config = @{
        patchClashConfig = @{ 'mixed-port' = 7890; tun = @{ enable = $false } }
        appSetting = @{ disclaimerAccepted = $true; autoLaunch = $false; autoRun = $false }
        networkProps = @{ systemProxy = $true; autoSetSystemDns = $false }
        hotKeyActions = @(@{ action = 'start'; key = 0x00070041; modifiers = @('control','alt') })
        themeProps = @{}
    }
    $prefs = @{
        'flutter.config' = ($config | ConvertTo-Json -Compress -Depth 5)
    }
    if ($Token) { $prefs['flutter.xboard_token'] = $Token }
    [IO.File]::WriteAllText($script:prefsPath, ($prefs | ConvertTo-Json -Compress))
}

function Prepare-AuthenticatedProfile {
    Await-Account
    $script:authToken = $script:loginResponse.data.auth_data
    if (-not $script:authToken -or $script:authToken -notmatch '^Bearer ') { throw 'Production login did not return a bearer token' }
    $sub = Invoke-RestMethod -Uri 'https://www.wafvpn.com/api/v1/user/getSubscribe' -UserAgent 'Lemon/2.6.1' `
        -Headers @{ Authorization = $script:authToken }
    if (-not $sub.data.plan_id) { throw 'The test user did not receive its shared subscription' }
    Prepare-Profile $script:authToken
    Write-Evidence 'Authenticated to the production panel and prepared a Windows profile with an existing valid shared subscription'
}

function Await-LoginPage {
    $deadline = [DateTime]::UtcNow.AddSeconds(60)
    $logPath = Join-Path $root 'first-launch-stdout.log'
    do {
        $app.Refresh()
        if ($app.HasExited) { throw 'The installed app exited before rendering the login page' }
        try {
            if ($app.MainWindowHandle -ne 0 -and (Read-SharedText $logPath).Contains('[Startup] Login page rendered')) {
                Capture-State 'first-launch-login'
                Write-Evidence 'The installed app rendered its first login screen'
                return
            }
        } catch [IO.IOException] {}
        Start-Sleep -Seconds 1
    } while ([DateTime]::UtcNow -lt $deadline)
    Capture-State 'first-launch-stalled'
    throw 'The installed app did not render the first login screen'
}

function Assert-NodeTraffic([string]$Scenario) {
    $target = '127.0.0.1:7890'
    [ProbeInput]::SetForegroundWindow($app.MainWindowHandle) | Out-Null
    [ProbeInput]::StartProxyShortcut()
    $deadline = [DateTime]::UtcNow.AddSeconds(14)
    do {
        $settings = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings'
        if ($settings.ProxyEnable -eq 1 -and $settings.ProxyServer -eq $target) { break }
        Start-Sleep -Milliseconds 500
    } while ([DateTime]::UtcNow -lt $deadline)
    if ($settings.ProxyEnable -ne 1 -or $settings.ProxyServer -ne $target) {
        throw "$Scenario did not put the original Windows system proxy on $target"
    }
    $listenPorts = @(Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue |
        Where-Object { $_.OwningProcess -in @(Core-Processes).Id } |
        Select-Object -ExpandProperty LocalPort -Unique)
    if ($listenPorts -notcontains 7890) { throw "$Scenario Mili core does not own the expected listener" }
    Write-Evidence "$Scenario Windows system proxy and Mili core agree on $target"

    $url = 'https://www.cloudflare.com/cdn-cgi/trace'
    $direct = & curl.exe -fsS --noproxy '*' --max-time 15 --retry 2 $url
    if ($LASTEXITCODE -ne 0) { throw 'Could not measure the runner egress' }
    $directIp = ($direct | Where-Object { $_ -match '^ip=' } | Select-Object -First 1)
    if (-not $directIp) { throw 'The egress endpoint did not return a runner IP' }
    for ($attempt = 1; $attempt -le 6; $attempt++) {
        $proxied = & curl.exe -fs --proxy "http://$($settings.ProxyServer)" --max-time 12 $url 2>$null
        $proxyIp = ($proxied | Where-Object { $_ -match '^ip=' } | Select-Object -First 1)
        if ($proxyIp -and $proxyIp -ne $directIp) {
            Write-Evidence "$Scenario HTTPS through the installed app reached Cloudflare with a distinct node egress"
            return
        }
        Start-Sleep -Seconds 3
    }
    throw 'The installed app did not carry HTTPS over a production node'
}

function Await-AuthenticatedHome([string]$Scenario) {
    $deadline = [DateTime]::UtcNow.AddSeconds(45)
    $logPath = Join-Path $root "$Scenario-stdout.log"
    $windowRaised = $false
    do {
        $app.Refresh()
        if ($app.HasExited) { throw "$Scenario app exited while waiting for the homepage" }
        if ($app.MainWindowHandle -ne 0 -and -not $windowRaised) {
            [ProbeInput]::SetWindowPos($app.MainWindowHandle, [IntPtr](-1), 20, 30, 825, 700, 64) | Out-Null
            [ProbeInput]::SetForegroundWindow($app.MainWindowHandle) | Out-Null
            $windowRaised = $true
        }
        $connections = & netstat.exe -ano -p TCP | Where-Object { $_ -match ('\s' + $app.Id + '$') }
        Add-Content -Encoding UTF8 (Join-Path $evidence 'app-connections.txt') $connections
        $log = ''
        try {
            $log = Read-SharedText $logPath
        } catch [IO.IOException] {}
        if ($log -match '快速认证成功' -and $log -match '订阅配置导入成功') {
            Start-Sleep -Seconds 2
            Capture-State "$Scenario-authenticated-home"
            Write-Evidence "$Scenario authenticated homepage was mounted and evaluated subscription status"
            return
        }
        Start-Sleep -Seconds 1
    } while ([DateTime]::UtcNow -lt $deadline)
    Capture-State "$Scenario-home-stalled"
    throw "$Scenario authenticated homepage was not reached"
}

try {
    if (-not $env:MILI_BUNDLE) {
        Invoke-WebRequest -UseBasicParsing $env:MILI_SOURCE_URL -OutFile $archive
        if ((Get-FileHash $archive -Algorithm SHA256).Hash -ne $env:MILI_SOURCE_HASH) { throw 'Official archive checksum mismatch' }
        Expand-Archive $archive $bundle
    }
    $version = (Get-Item (Join-Path $bundle 'Mili.exe')).VersionInfo.ProductVersion
    $expected = if ($env:MILI_EXPECTED_VERSION) { $env:MILI_EXPECTED_VERSION } else { '2.6.11' }
    if ($version.Split('+')[0] -ne $expected) { throw "Unexpected runner version: $version" }
    $source = if ($env:MILI_BUNDLE) { 'Installed setup package' } else { 'Checksum-verified official archive' }
    Write-Evidence "$source ($env:MILI_ARCH, $version)"

    $legacyHelper = New-Object Net.Sockets.TcpListener ([Net.IPAddress]::Loopback), 47890
    $legacyHelper.Start()
    $legacyFolder = Join-Path $env:APPDATA 'com.follow/米粒AI加速器'
    New-Item -ItemType Directory $legacyFolder -Force | Out-Null
    $legacyFile = Join-Path $legacyFolder 'shared_preferences.json'
    [IO.File]::WriteAllText($legacyFile, '{"coexistence_probe":"keep"}')

    Probe-PackagedCore
    Prepare-Profile
    Start-Mili 'first-launch'
    Await-LoginPage
    Stop-Mili
    Start-Sleep -Seconds 2
    Prepare-AuthenticatedProfile
    Start-Mili 'clean'
    Await-AuthenticatedHome 'clean'
    Assert-NodeTraffic 'clean'

    Stop-Mili
    Start-Sleep -Seconds 2
    $existing = Get-CimInstance Win32_Service -Filter "Name='$serviceName'"
    $helperPath = Join-Path $bundle 'MiliHelperService.exe'
    if ($existing) {
        if ($existing.PathName.Trim('"') -ne $helperPath) {
            throw 'Existing helper belongs to another install'
        }
    } else {
        New-Service -Name $serviceName -BinaryPathName ('"{0}"' -f $helperPath) -StartupType Manual | Out-Null
    }
    $serviceCreated = $true
    if ((Get-Service $serviceName).Status -ne 'Running') { Start-Service $serviceName }
    Start-Mili 'with-helper'
    Await-AuthenticatedHome 'with-helper'
    Assert-NodeTraffic 'with-helper'
} finally {
    Stop-Mili
    if ($legacyHelper) { $legacyHelper.Stop() }
    if ($legacyFile -and [IO.File]::ReadAllText($legacyFile) -ne '{"coexistence_probe":"keep"}') {
        throw 'The old shared profile was modified'
    }
    Report-ProcessTrace
    foreach ($source in $eventSources) { Unregister-Event -SourceIdentifier $source -ErrorAction SilentlyContinue }
    if ($serviceCreated) {
        Stop-Service $serviceName -Force -ErrorAction SilentlyContinue
        sc.exe delete $serviceName | Out-Null
    }
    foreach ($log in (Get-ChildItem $root -Filter '*.log')) {
        try {
            Redact (Read-SharedText $log.FullName) | Set-Content -Encoding UTF8 (Join-Path $evidence $log.Name)
        } catch [IO.IOException] {
            Write-Evidence "Runner could not read $($log.Name) during cleanup"
        }
        Remove-Item -LiteralPath $log.FullName -Force -ErrorAction SilentlyContinue
    }
    Remove-Item -LiteralPath $accountPath -Force -ErrorAction SilentlyContinue
    if ($script:prefsPath) { Remove-Item -LiteralPath $script:prefsPath -Force -ErrorAction SilentlyContinue }
}
