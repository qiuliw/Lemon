param([Parameter(Mandatory)][string]$Candidate, [Parameter(Mandatory)][string]$Previous)
$ErrorActionPreference = 'Stop'
$serviceName = 'MiliHelperService'
$root = Join-Path $env:RUNNER_TEMP 'mili-concord-installation'
$clean = Join-Path $root 'clean'
$upgrade = Join-Path $root 'upgrade'
$env:FLCLASH_ACCEPT_DISCLAIMER = '1'

function Install-TestBundle([string]$Installer, [string]$Directory, [string]$LogName) {
    $log = Join-Path $root "$LogName-setup.log"
    $setup = Start-Process $Installer -ArgumentList @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART',"/DIR=`"$Directory`"","/LOG=`"$log`"") -PassThru
    if (-not $setup.WaitForExit(90000)) { $setup.Kill(); throw 'Windows setup timed out' }
    if ($setup.ExitCode -ne 0) {
        Get-Content $log -Tail 45 -ErrorAction SilentlyContinue | Write-Host
        throw "Windows setup failed ($($setup.ExitCode))"
    }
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
Install-TestBundle $Candidate $clean 'clean'
$ruleName = 'Mili QA block legacy core TCP'
try {
    New-NetFirewallRule -DisplayName $ruleName -Direction Inbound -Action Block -Enabled True -Protocol TCP `
      -Program (Join-Path $clean 'Mili.exe') -LocalAddress 127.0.0.1 -RemoteAddress 127.0.0.1 | Out-Null
    Assert-InstalledLogin $clean 'Clean Windows installation with the former callback blocked'
} finally {
    Remove-NetFirewallRule -DisplayName $ruleName -ErrorAction SilentlyContinue
}

Install-TestBundle $Previous $upgrade 'previous'
$product = (Get-Item (Join-Path $upgrade 'Mili.exe')).VersionInfo
$prefsFolder = Join-Path (Join-Path $env:APPDATA $product.CompanyName) $product.ProductName
New-Item -ItemType Directory -Force -Path $prefsFolder | Out-Null
$prefs = Join-Path $prefsFolder 'shared_preferences.json'
$existing = @{'flutter.config'='{"appSetting":{"disclaimerAccepted":true,"autoRun":false},"patchClashConfig":{"mixed-port":17901,"tun":{"enable":false}}}'} | ConvertTo-Json -Compress
[IO.File]::WriteAllText($prefs,$existing)
$oldHelper = Join-Path $upgrade 'MiliHelperService.exe'
$oldDigest = (Get-FileHash $oldHelper).Hash
try {
    sc.exe create $serviceName binPath= $oldHelper start= demand
    if ($LASTEXITCODE -ne 0) { throw 'Failed to seed the previous helper' }
    Start-Service $serviceName
    Install-TestBundle $Candidate $upgrade 'overlay'
    if ((Get-FileHash $oldHelper).Hash -eq $oldDigest) { throw 'Upgrade did not replace the legacy helper' }
    if ([IO.File]::ReadAllText($prefs) -ne $existing) { throw 'Setup changed the existing preferences' }
    if ((Get-Service $serviceName).Status -ne 'Running') { throw 'Upgrade did not restart the helper' }
    $installedCore = Join-Path $env:ProgramFiles 'MiliHelperService\FlClashCore.exe'
    $firewallRules = @(Get-NetFirewallRule -DisplayName $serviceName |
        Where-Object { $_.Enabled -eq 'True' -and $_.Direction -eq 'Inbound' -and $_.Action -eq 'Allow' } |
        Get-NetFirewallApplicationFilter |
        Where-Object { [Environment]::ExpandEnvironmentVariables($_.Program) -eq $installedCore })
    if ($firewallRules.Count -ne 1) { throw 'Expected one Helper firewall rule scoped to the installed Core' }
    Write-Host 'The installed Helper added one inbound firewall rule for its Core.'
    Assert-InstalledLogin $upgrade 'Overlay Windows installation'
    $migrated = (Get-Content -Raw $prefs | ConvertFrom-Json).'flutter.config' | ConvertFrom-Json
    if ($migrated.patchClashConfig.'mixed-port' -ne 17901) { throw 'Upgrade lost the configured proxy port' }
    python (Join-Path $PSScriptRoot 'routes.py') $upgrade $prefs
    if ($LASTEXITCODE -ne 0) { throw 'Concord TUN or shared/dedicated traffic failed' }
} finally {
    $helper = Join-Path $upgrade 'MiliHelperService.exe'
    if (Test-Path $helper) {
        Start-Process $helper -ArgumentList 'uninstall' -Wait
    }
}
