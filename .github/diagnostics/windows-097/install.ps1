param([Parameter(Mandatory)][string]$Candidate, [Parameter(Mandatory)][string]$Previous)
$ErrorActionPreference = 'Stop'
$serviceName = 'MiliHelperService'
$probe = Join-Path $PSScriptRoot 'probe.py'
$root = Join-Path $env:RUNNER_TEMP 'mili-097-installation'
$clean = Join-Path $root 'clean'
$upgrade = Join-Path $root 'upgrade'

function Install-TestBundle([string]$Installer, [string]$InstallDir) {
    $log = "$InstallDir-setup.log"
    $setup = Start-Process $Installer -ArgumentList @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART',"/DIR=`"$InstallDir`"","/LOG=`"$log`"") -PassThru
    if (-not $setup.WaitForExit(90000)) { $setup.Kill(); throw 'Windows setup timed out' }
    if ($setup.ExitCode -ne 0) {
        Get-Content $log -Tail 45 -ErrorAction SilentlyContinue | Write-Host
        throw "Windows setup failed ($($setup.ExitCode))"
    }
    foreach ($required in @('Mili.exe','MiliCore.exe','MiliHelperService.exe')) {
        if (-not (Test-Path (Join-Path $InstallDir $required))) { throw "Missing installed file $required" }
    }
}

function Invoke-Probe([string]$Bundle, [string[]]$Options) {
    python $probe $Bundle @Options
    if ($LASTEXITCODE -ne 0) { throw 'Installed Windows smoke test failed' }
}

if (Get-Service $serviceName -ErrorAction SilentlyContinue) { throw 'This test requires a disposable Windows runner' }
New-Item -ItemType Directory -Force -Path $root | Out-Null
Install-TestBundle $Candidate $clean
$ruleName = 'Mili QA block legacy core TCP'
try {
    New-NetFirewallRule -DisplayName $ruleName -Direction Inbound -Action Block -Enabled True -Protocol TCP `
      -Program (Join-Path $clean 'Mili.exe') -LocalAddress 127.0.0.1 -RemoteAddress 127.0.0.1 | Out-Null
    Invoke-Probe $clean @('--window')
} finally {
    Remove-NetFirewallRule -DisplayName $ruleName -ErrorAction SilentlyContinue
}
Write-Host 'Clean Windows installation passed with the former TCP callback blocked.'

Install-TestBundle $Previous $upgrade
$product = (Get-Item (Join-Path $upgrade 'Mili.exe')).VersionInfo
$prefsFolder = Join-Path (Join-Path $env:APPDATA $product.CompanyName) $product.ProductName
New-Item -ItemType Directory -Force -Path $prefsFolder | Out-Null
$prefs = Join-Path $prefsFolder 'shared_preferences.json'
$existing = @{'flutter.config'='{"appSetting":{"disclaimerAccepted":true,"autoRun":false,"silentLaunch":false},"patchClashConfig":{"mixed-port":17901,"tun":{"enable":false}}}'} | ConvertTo-Json -Compress
[IO.File]::WriteAllText($prefs,$existing)
$oldHelper = Join-Path $upgrade 'MiliHelperService.exe'
$oldDigest = (Get-FileHash $oldHelper).Hash
try {
    sc.exe create $serviceName binPath= $oldHelper start= demand
    if ($LASTEXITCODE -ne 0) { throw 'Failed to seed the previous helper' }
    Start-Service $serviceName
    Install-TestBundle $Candidate $upgrade
    if ((Get-FileHash $oldHelper).Hash -eq $oldDigest) { throw 'Upgrade did not replace the legacy helper' }
    if ([IO.File]::ReadAllText($prefs) -ne $existing) { throw 'Upgrade changed the existing preferences' }
    if ((Get-Service $serviceName).Status -ne 'Running') { throw 'Upgrade did not restart the helper service' }
    Invoke-Probe $upgrade @('--window','--login')
    Write-Host 'Windows overlay installation restarted the upgraded helper and preserved preferences.'

    $rules = @(Get-NetFirewallRule -DisplayName 'Mili-Helper-Localhost-TCP')
    if ($rules.Count -ne 1) { throw 'Expected exactly one helper firewall rule' }
    $addresses = Get-NetFirewallAddressFilter -AssociatedNetFirewallRule $rules[0]
    $ports = Get-NetFirewallPortFilter -AssociatedNetFirewallRule $rules[0]
    if ($addresses.LocalAddress -ne '127.0.0.1' -or $addresses.RemoteAddress -ne '127.0.0.1' -or $ports.LocalPort -ne '47891') {
        throw 'Helper firewall rule is broader than its local endpoint'
    }
    Invoke-Probe $upgrade @('--tun')
} finally {
    Stop-Service $serviceName -ErrorAction SilentlyContinue
    sc.exe delete $serviceName | Out-Null
    Remove-NetFirewallRule -DisplayName 'Mili-Helper-Localhost-TCP' -ErrorAction SilentlyContinue
}
