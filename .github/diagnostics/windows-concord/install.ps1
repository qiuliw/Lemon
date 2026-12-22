param([Parameter(Mandatory)][string]$Candidate, [Parameter(Mandatory)][string]$Previous)
$ErrorActionPreference = 'Stop'
$serviceName = 'MiliHelperService'
$root = Join-Path $env:RUNNER_TEMP 'mili-concord-installation'
$clean = Join-Path $root 'clean'
$previousBundle = Join-Path $root 'previous'
$upgrade = Join-Path $root 'upgrade'
$env:FLCLASH_ACCEPT_DISCLAIMER = '1'

function Invoke-TestSetup([string]$Executable, [string]$LogName, [string[]]$ExtraArgs) {
    $log = Join-Path $root "$LogName-setup.log"
    $setupArgs = @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART',"/LOG=`"$log`"") + $ExtraArgs
    $setup = Start-Process $Executable -ArgumentList $setupArgs -PassThru
    if (-not $setup.WaitForExit(90000)) { $setup.Kill(); throw 'Windows setup timed out' }
    if ($setup.ExitCode -ne 0) {
        Get-Content $log -Tail 45 -ErrorAction SilentlyContinue | Write-Host
        throw "Windows setup failed ($($setup.ExitCode))"
    }
}

function Uninstall-TestBundle([string]$Bundle, [string]$Case) {
    $uninstall = @(Get-ChildItem -LiteralPath $Bundle -Filter 'unins*.exe')
    if ($uninstall.Count -ne 1) { throw "Expected one uninstaller ($Case)" }
    Invoke-TestSetup $uninstall[0].FullName $Case @()
}

function Enable-TestHelper([string]$Path) {
    $helperInstall = Start-Process $Path -ArgumentList @('install', '--owner-pid', "$PID") -Wait -PassThru
    if ($helperInstall.ExitCode -ne 0) { throw "Helper install failed ($($helperInstall.ExitCode))" }
    (Get-Service $serviceName).WaitForStatus('Running', [TimeSpan]::FromSeconds(15))
}

function Assert-InstalledLogin([string]$Bundle, [string]$Case) {
    $stdout = Join-Path $root "$Case-startup.log"
    $stderr = Join-Path $root "$Case-startup-errors.log"
    $app = Start-Process (Join-Path $Bundle 'Mili.exe') -WorkingDirectory $Bundle -PassThru `
        -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    try {
        $deadline = [DateTime]::UtcNow.AddSeconds(70)
        $core = $false
        do {
            $app.Refresh()
            if ($app.HasExited) { throw "Mili exited during $Case" }
            if (-not $core) {
                $core = @(Get-CimInstance Win32_Process -Filter "Name='FlClashCore.exe'" | Where-Object {
                    $_.ExecutablePath -eq (Join-Path $Bundle 'FlClashCore.exe') -or
                    $_.ExecutablePath -eq (Join-Path $env:ProgramFiles 'MiliHelperService\FlClashCore.exe')
                }).Count -gt 0
            }
            if ($core -and $app.MainWindowHandle -ne 0 -and
                (Select-String -LiteralPath $stdout -SimpleMatch '[Startup] Login page rendered' -Quiet)) {
                Write-Host "$Case reached login with the installed Concord core."
                return
            }
            Start-Sleep -Milliseconds 500
        } while ([DateTime]::UtcNow -lt $deadline)
        throw "$Case did not reach the login page (Concord seen: $core)"
    } finally {
        if (-not $app.HasExited) { $app.Kill(); $app.WaitForExit(5000) | Out-Null }
    }
}

if (Get-Service $serviceName -ErrorAction SilentlyContinue) { throw 'Requires a disposable Windows runner' }
New-Item -ItemType Directory -Force -Path $root | Out-Null
Invoke-TestSetup $Candidate 'clean' @("/DIR=`"$clean`"")
$ruleName = 'Mili QA block legacy core TCP'
try {
    New-NetFirewallRule -DisplayName $ruleName -Direction Inbound -Action Block -Enabled True -Protocol TCP `
      -Program (Join-Path $clean 'Mili.exe') -LocalAddress 127.0.0.1 -RemoteAddress 127.0.0.1 | Out-Null
    Assert-InstalledLogin $clean 'Clean Windows installation with the former callback blocked'
} finally {
    Remove-NetFirewallRule -DisplayName $ruleName -ErrorAction SilentlyContinue
}
Uninstall-TestBundle $clean 'clean-uninstall'

Invoke-TestSetup $Previous 'previous' @("/DIR=`"$previousBundle`"")
$product = (Get-Item (Join-Path $previousBundle 'Mili.exe')).VersionInfo
$prefsFolder = Join-Path (Join-Path $env:APPDATA $product.CompanyName) $product.ProductName
New-Item -ItemType Directory -Force -Path $prefsFolder | Out-Null
$prefs = Join-Path $prefsFolder 'shared_preferences.json'
$existing = @{'flutter.config'='{"appSetting":{"disclaimerAccepted":true,"autoRun":false},"patchClashConfig":{"mixed-port":17901,"tun":{"enable":false}}}'} | ConvertTo-Json -Compress
[IO.File]::WriteAllText($prefs,$existing)
$oldHelper = Join-Path $previousBundle 'MiliHelperService.exe'
$helper = Join-Path $upgrade 'MiliHelperService.exe'
try {
    sc.exe create $serviceName binPath= $oldHelper start= demand
    if ($LASTEXITCODE -ne 0) { throw 'Failed to seed the previous helper' }
    Start-Service $serviceName
    sc.exe stop $serviceName
    (Get-Service $serviceName).WaitForStatus('Stopped', [TimeSpan]::FromSeconds(15))
    sc.exe delete $serviceName
    if ($LASTEXITCODE -ne 0) { throw 'Failed to remove the legacy helper' }
    Uninstall-TestBundle $previousBundle 'previous-uninstall'
    Invoke-TestSetup $Candidate 'migration' @("/DIR=`"$upgrade`"")
    if ([IO.File]::ReadAllText($prefs) -ne $existing) { throw 'Migration changed the existing preferences' }
    Assert-InstalledLogin $upgrade 'Migration from the previous per-user installer'

    Enable-TestHelper $helper
    Invoke-TestSetup $Candidate 'overlay' @("/DIR=`"$upgrade`"")
    if (Get-Service $serviceName -ErrorAction SilentlyContinue) { throw 'Setup did not unregister the previous Concord Helper' }
    Assert-InstalledLogin $upgrade 'Overlay Windows installation'
    Enable-TestHelper $helper
    $installedCore = Join-Path $env:ProgramFiles 'MiliHelperService\FlClashCore.exe'
    $firewallRules = @(Get-NetFirewallRule -DisplayName $serviceName |
        Where-Object { $_.Enabled -eq 'True' -and $_.Direction -eq 'Inbound' -and $_.Action -eq 'Allow' } |
        Get-NetFirewallApplicationFilter |
        Where-Object { [Environment]::ExpandEnvironmentVariables($_.Program) -eq $installedCore })
    if ($firewallRules.Count -ne 1) { throw 'Expected one Helper firewall rule scoped to the installed Core' }
    Write-Host 'The installed Helper added one inbound firewall rule for its Core.'
    $migrated = (Get-Content -Raw $prefs | ConvertFrom-Json).'flutter.config' | ConvertFrom-Json
    if ($migrated.patchClashConfig.'mixed-port' -ne 17901) { throw 'Upgrade lost the configured proxy port' }
    python (Join-Path $PSScriptRoot 'routes.py') $upgrade $prefs
    if ($LASTEXITCODE -ne 0) { throw 'Concord TUN or shared/dedicated traffic failed' }
    Uninstall-TestBundle $upgrade 'concord-uninstall'
    if ((Get-Service $serviceName -ErrorAction SilentlyContinue) -or (Test-Path $helper) -or -not (Test-Path $prefs)) {
        throw 'Uninstall did not remove the Helper and program files while preserving preferences'
    }
    Write-Host 'The upstream uninstaller removed the Helper and kept the user preferences.'
} finally {
    if ((Get-Service $serviceName -ErrorAction SilentlyContinue) -and (Test-Path $helper)) {
        Start-Process $helper -ArgumentList 'uninstall' -Wait
    }
}
