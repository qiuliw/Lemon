$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Windows.Forms, System.Drawing
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class WindowsProxyFixture {
    [StructLayout(LayoutKind.Sequential)]
    struct Option {
        public int Kind;
        public IntPtr Value;
    }
    [StructLayout(LayoutKind.Sequential)]
    struct List {
        public int Size;
        public IntPtr Connection;
        public int Count;
        public int Error;
        public IntPtr Options;
    }
    [DllImport("wininet.dll", CharSet=CharSet.Unicode, SetLastError=true)]
    static extern bool InternetSetOption(IntPtr handle, int option, ref List buffer, int length);
    [DllImport("wininet.dll", SetLastError=true)]
    static extern bool InternetSetOption(IntPtr handle, int option, IntPtr buffer, int length);
    public static void SetManual(string server) {
        int stride = Marshal.SizeOf(typeof(Option));
        var address = Marshal.StringToHGlobalUni(server);
        var options = Marshal.AllocHGlobal(stride * 2);
        try {
            Marshal.StructureToPtr(new Option { Kind = 1, Value = (IntPtr)(server.Length == 0 ? 1 : 3) }, options, false);
            Marshal.StructureToPtr(new Option { Kind = 2, Value = address }, IntPtr.Add(options, stride), false);
            var list = new List { Size = Marshal.SizeOf(typeof(List)), Count = 2, Options = options };
            if (!InternetSetOption(IntPtr.Zero, 75, ref list, list.Size))
                throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error());
            InternetSetOption(IntPtr.Zero, 39, IntPtr.Zero, 0);
            InternetSetOption(IntPtr.Zero, 37, IntPtr.Zero, 0);
        } finally {
            Marshal.FreeHGlobal(options);
            Marshal.FreeHGlobal(address);
        }
    }
}
public static class ProbeInput {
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
                -UserAgent 'Lemon/2.6.15' -ContentType 'application/json' -TimeoutSec 12 `
                -Body ($account | ConvertTo-Json -Compress)
            if ($script:loginResponse.data.auth_data) { return }
        } catch {}
        Start-Sleep -Seconds 6
    } while ([DateTime]::UtcNow -lt $deadline)
    throw 'Disposable account was not provisioned before the deadline'
}

function Prepare-AuthenticatedProfile {
    Await-Account
    $result = $script:loginResponse
    $script:authToken = $result.data.auth_data
    if (-not $script:authToken -or $script:authToken -notmatch '^Bearer ') { throw 'Production login did not return a bearer token' }
    $sub = Invoke-RestMethod -Uri 'https://www.wafvpn.com/api/v1/user/getSubscribe' -UserAgent 'Lemon/2.6.1' `
        -Headers @{ Authorization = $script:authToken }
    if (-not $sub.data.plan_id) { throw 'The test user did not receive its shared subscription' }

    $info = (Get-Item (Join-Path $bundle 'Mili.exe')).VersionInfo
    $folder = Join-Path (Join-Path $env:APPDATA $info.CompanyName) $info.ProductName
    New-Item -Path $folder -ItemType Directory -Force | Out-Null
    $script:prefsPath = Join-Path $folder 'shared_preferences.json'
    $config = @{ patchClashConfig = @{ 'mixed-port' = 7890; tun = @{ enable = $false } }; appSetting = @{ disclaimerAccepted = $true; autoLaunch = $false; autoRun = $true }; networkProps = @{ systemProxy = $true; autoSetSystemDns = $false }; themeProps = @{} }
    $prefs = @{
        'flutter.xboard_token' = $script:authToken
        'flutter.config' = ($config | ConvertTo-Json -Compress -Depth 5)
    }
    [IO.File]::WriteAllText($script:prefsPath, ($prefs | ConvertTo-Json -Compress))
    Write-Evidence 'Authenticated to the production panel and prepared a Windows profile with an existing valid shared subscription'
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

function Read-Egress([string]$Proxy) {
    $options = @('-fs', '--max-time', '10')
    if ($Proxy) { $options += @('--proxy', $Proxy) }
    else { $options += @('--noproxy', '*') }
    $out = & curl.exe @options 'https://www.cloudflare.com/cdn-cgi/trace' 2>$null
    return ($out | Where-Object { $_ -match '^ip=' } | Select-Object -First 1)
}

function Invoke-WindowsProxyScenario([string]$Scenario) {
    Start-Mili $Scenario
    Await-AuthenticatedHome $Scenario
    $cores = @(Core-Processes)
    $ports = @(Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue |
        Where-Object { $_.OwningProcess -in $cores.Id } |
        Select-Object -ExpandProperty LocalPort -Unique)
    $settings = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings'
    Write-Evidence "$Scenario core local listeners: $($ports -join ','); Windows ProxyEnable=$($settings.ProxyEnable); ProxyServer=$($settings.ProxyServer)"
    $node = $false
    for ($i = 0; $i -lt 3; $i++) {
        foreach ($port in $ports) {
            $ip = Read-Egress "http://127.0.0.1:$port"
            if ($ip -and $ip -ne $script:directIp) { $node = $true; break }
        }
        if ($node) { break }
        Start-Sleep -Seconds 2
    }
    Write-Evidence "$Scenario explicit localhost proxy HTTPS via production node: $node"
    if ($settings.ProxyEnable -eq 1 -and $settings.ProxyServer -match '^127\.0\.0\.1:\d+$') {
        $osIp = Read-Egress ("http://" + $settings.ProxyServer)
        $osNode = [bool]($osIp -and $osIp -ne $script:directIp)
        Write-Evidence "$Scenario HTTPS using Windows proxy address via production node: $osNode"
    }
    Stop-Mili
}

try {
    $version = (Get-Item (Join-Path $bundle 'Mili.exe')).VersionInfo.ProductVersion
    if ($version.Split('+')[0] -ne '2.6.15') { throw "Unexpected installer version: $version" }
    Write-Evidence "Checksum-verified production installer ($version)"
    Probe-PackagedCore
    Prepare-AuthenticatedProfile
    $script:directIp = Read-Egress ''
    if (-not $script:directIp) { throw 'Could not establish the direct egress control' }
    $pristinePreferences = [IO.File]::ReadAllText($script:prefsPath)
    [WindowsProxyFixture]::SetManual('')
    Invoke-WindowsProxyScenario 'fresh-profile-no-manual-proxy'

    [IO.File]::WriteAllText($script:prefsPath, $pristinePreferences)
    [WindowsProxyFixture]::SetManual('127.0.0.1:7890')
    Invoke-WindowsProxyScenario 'fresh-profile-existing-manual-proxy'

    [WindowsProxyFixture]::SetManual('')
    Invoke-WindowsProxyScenario 'existing-profile-no-manual-proxy'
    Write-Evidence 'All three Windows system proxy scenarios completed'
} finally {
    Stop-Mili
    [WindowsProxyFixture]::SetManual('')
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
