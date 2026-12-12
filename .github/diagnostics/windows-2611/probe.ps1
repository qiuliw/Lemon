$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Windows.Forms, System.Drawing
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class ProbeInput {
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr window);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern void mouse_event(uint flags, uint x, uint y, uint data, UIntPtr extra);
}
'@

$root = Join-Path $env:RUNNER_TEMP 'mili-2611-probe'
$evidence = (Resolve-Path evidence).Path
$accountPath = Join-Path $root 'account.json'
$account = Get-Content -Raw $accountPath | ConvertFrom-Json
$archive = Join-Path $root 'production.zip'
$bundle = Join-Path $root 'production'
$serviceName = 'FlClashHelperService'
$serviceCreated = $false
$app = $null
$manualCore = $null
$eventSources = @()
foreach ($eventType in @('Start', 'Stop')) {
    $source = "mili-core-$eventType"
    try {
        Register-CimIndicationEvent -Query "SELECT * FROM Win32_Process${eventType}Trace WHERE ProcessName='FlClashCore.exe' OR ProcessName='sc.exe'" -SourceIdentifier $source | Out-Null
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
    return $Value.Replace($account.email, '[test account]').Replace($account.password, '[test password]')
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
    @(Get-CimInstance Win32_Process -Filter "Name='FlClashCore.exe'" | Where-Object {
        $_.ExecutablePath -eq (Join-Path $bundle 'FlClashCore.exe')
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
    return Start-Process (Join-Path $bundle 'FlClashCore.exe') -ArgumentList @("$Port") -WorkingDirectory $bundle -PassThru `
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
        $cores = Core-Processes
        if ($cores.Count -gt 0) {
            if (-not $reportedCore) {
                Write-Evidence "$Scenario bundled core started: pid=$($cores[0].ProcessId), parent=$($cores[0].ParentProcessId)"
                $reportedCore = $true
            }
            $appConnections = @(Get-NetTCPConnection -OwningProcess $app.Id -State Established -ErrorAction SilentlyContinue |
                Where-Object LocalAddress -eq '127.0.0.1')
            foreach ($core in $cores) {
                foreach ($socket in (Get-NetTCPConnection -OwningProcess $core.ProcessId -State Established -ErrorAction SilentlyContinue |
                    Where-Object RemoteAddress -eq '127.0.0.1')) {
                    if ($appConnections | Where-Object { $_.LocalPort -eq $socket.RemotePort -and $_.RemotePort -eq $socket.LocalPort }) {
                        Write-Evidence "$Scenario TCP callback established: core pid $($core.ProcessId) port $($socket.LocalPort) -> app pid $($app.Id) port $($socket.RemotePort)"
                        return
                    }
                }
            }
        }
        Start-Sleep -Seconds 1
    } while ([DateTime]::UtcNow -lt $deadline)
    Report-ProcessTrace
    $listeners = @(Get-NetTCPConnection -OwningProcess $app.Id -State Listen -ErrorAction SilentlyContinue |
        Where-Object LocalAddress -eq '127.0.0.1')
    Write-Evidence ("App-owned TCP listeners: " + (($listeners | Select-Object -ExpandProperty LocalPort) -join ','))
    foreach ($core in @(Get-CimInstance Win32_Process -Filter "Name='FlClashCore.exe'")) {
        Write-Evidence ("Core observed under any path: pid={0} parent={1} path={2}" -f $core.ProcessId,$core.ParentProcessId,$core.ExecutablePath)
    }
    Capture-State "$Scenario-core-stalled"
    throw "$Scenario did not establish core TCP callback (saw core: $reportedCore; saw window: $reportedWindow)"
}

function Start-Mili([string]$Scenario) {
    $exe = Join-Path $bundle 'Flclash.exe'
    $script:app = Start-Process -FilePath $exe -WorkingDirectory $bundle -PassThru `
        -RedirectStandardOutput (Join-Path $root "$Scenario-stdout.log") -RedirectStandardError (Join-Path $root "$Scenario-stderr.log")
    Await-Core $Scenario 35
}

function Stop-Mili {
    if ($null -ne $app) {
        $app.Refresh()
        if (-not $app.HasExited) { Stop-Process -Id $app.Id -ErrorAction SilentlyContinue }
    }
    foreach ($core in (Core-Processes)) { Stop-Process -Id $core.ProcessId -ErrorAction SilentlyContinue }
}

function Scan-Page {
    $agree = Find-Control '^(Agree|I Agree|同意)$'
    if ($agree) {
        Click-Control $agree
        Write-Evidence 'Accepted first-run disclaimer in the test runner'
        Start-Sleep -Milliseconds 700
    }
    $home = Find-Control '(Supported apps|Supported applications|支持的应用|支援的應用|Subscription rules|订阅规则|訂閱規則|Buy subscription|购买订阅|購買訂閱)'
    if ($home) { return 'home' }
    $edits = @(Window-Elements | Where-Object {
        $_.Current.ControlType.ProgrammaticName -eq 'ControlType.Edit' -and -not $_.Current.IsOffscreen
    })
    $login = Find-Control '^(Log in|Login|Sign in|登录|登入|登錄)$' 'Button'
    if ($edits.Count -ge 2 -and $login -and $login.Current.IsEnabled) { return 'login' }
    return 'waiting'
}

function Await-Page([string]$Expected, [int]$Seconds) {
    $deadline = [DateTime]::UtcNow.AddSeconds($Seconds)
    do {
        $app.Refresh()
        if ($app.HasExited) { throw "App exited while waiting for $Expected ($($app.ExitCode))" }
        if ((Scan-Page) -eq $Expected) { return }
        Start-Sleep -Seconds 1
    } while ([DateTime]::UtcNow -lt $deadline)
    Capture-State "stalled-before-$Expected"
    throw "Expected actual Flutter $Expected page but it did not become available"
}

try {
    Invoke-WebRequest -UseBasicParsing $env:MILI_SOURCE_URL -OutFile $archive
    if ((Get-FileHash $archive -Algorithm SHA256).Hash -ne $env:MILI_SOURCE_HASH) { throw 'Official archive checksum mismatch' }
    Expand-Archive $archive $bundle
    $version = (Get-Item (Join-Path $bundle 'Flclash.exe')).VersionInfo.ProductVersion
    if ($version -notmatch '^2\.6\.11(?:\b|\.)') { throw "Unexpected runner version: $version" }
    Write-Evidence "Official archive integrity verified ($env:MILI_ARCH, $version)"

    Probe-PackagedCore
    try {
        Start-Mili 'clean'
    } catch {
        $app.Refresh()
        if ($app.HasExited) { throw }
        $listeners = @(Get-NetTCPConnection -OwningProcess $app.Id -State Listen -ErrorAction SilentlyContinue |
            Where-Object LocalAddress -eq '127.0.0.1')
        if ($listeners.Count -ne 1) { throw }
        Write-Evidence "Starting the unchanged bundled core manually against the stalled app listener $($listeners[0].LocalPort)"
        $manualCore = Start-DirectCore $listeners[0].LocalPort 'manual-callback'
        Await-Core 'manual-callback' 12
    }
    Await-Page 'login' 55
    Capture-State 'clean-login'
    Write-Evidence 'Clean startup reached the interactive login form'

    $ref = "refs/heads/test/windows-2611-account-ready-$env:GITHUB_RUN_ID"
    $deadline = [DateTime]::UtcNow.AddMinutes(4)
    do {
        git ls-remote --exit-code origin $ref 2>$null | Out-Null
        if ($LASTEXITCODE -eq 0) { break }
        Start-Sleep -Seconds 6
    } while ([DateTime]::UtcNow -lt $deadline)
    if ($LASTEXITCODE -ne 0) { throw 'Disposable account was not provisioned before the deadline' }

    $edits = @(Window-Elements | Where-Object {
        $_.Current.ControlType.ProgrammaticName -eq 'ControlType.Edit' -and -not $_.Current.IsOffscreen
    })
    if ($edits.Count -lt 2) { throw 'Could not see both sign-in fields' }
    Click-Control $edits[0]
    [Windows.Forms.SendKeys]::SendWait('^a')
    [Windows.Forms.SendKeys]::SendWait($account.email)
    Click-Control $edits[1]
    [Windows.Forms.SendKeys]::SendWait('^a')
    [Windows.Forms.SendKeys]::SendWait($account.password)
    $login = Find-Control '^(Log in|Login|Sign in|登录|登入|登錄)$' 'Button'
    if (-not $login) { throw 'Sign-in button disappeared before submit' }
    Click-Control $login
    Await-Page 'home' 60
    Capture-State 'authenticated-home'
    Write-Evidence 'Authenticated homepage controls rendered after interactive sign-in'

    Stop-Mili
    Start-Sleep -Seconds 2
    if (Get-Service $serviceName -ErrorAction SilentlyContinue) { throw 'Runner already has a helper service; no existing service was changed' }
    New-Service -Name $serviceName -BinaryPathName ('"{0}"' -f (Join-Path $bundle 'FlClashHelperService.exe')) -StartupType Manual | Out-Null
    $serviceCreated = $true
    Start-Service $serviceName
    Start-Mili 'with-helper'
    Await-Page 'home' 60
    Capture-State 'cached-home-with-helper'
    Write-Evidence 'Authenticated homepage controls rendered with Windows helper installed'
} finally {
    Stop-Mili
    Report-ProcessTrace
    foreach ($source in $eventSources) { Unregister-Event -SourceIdentifier $source -ErrorAction SilentlyContinue }
    if ($serviceCreated) {
        Stop-Service $serviceName -Force -ErrorAction SilentlyContinue
        sc.exe delete $serviceName | Out-Null
    }
    foreach ($log in (Get-ChildItem $root -Filter '*.log')) {
        Redact ([IO.File]::ReadAllText($log.FullName)) | Set-Content -Encoding UTF8 (Join-Path $evidence $log.Name)
        Remove-Item -LiteralPath $log.FullName -Force
    }
    Remove-Item -LiteralPath $accountPath -Force -ErrorAction SilentlyContinue
}
