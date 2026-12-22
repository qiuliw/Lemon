param([string]$Candidate, [string]$Previous, [string]$Fixture)
$ErrorActionPreference = 'Stop'
$serviceName = 'MiliHelperService'

if ($Fixture) {
    $principal = [Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
    if ($principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw 'The migration test must launch Setup from an unelevated session'
    }
    $sid = $principal.Identity.User.Value
    $profileKey = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList\$sid"
    $env:USERPROFILE = (Get-ItemProperty $profileKey).ProfileImagePath
    $env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'
    $env:LOCALAPPDATA = Join-Path $env:USERPROFILE 'AppData\Local'
    $env:TEMP = Join-Path $env:LOCALAPPDATA 'Temp'
    $env:TMP = $env:TEMP
    New-Item -ItemType Directory -Path $env:APPDATA,$env:LOCALAPPDATA,$env:TEMP -Force | Out-Null
    Write-Host "Unelevated fixture profile $env:USERPROFILE; shell local app data: $([Environment]::GetFolderPath('LocalApplicationData'))"

    $legacy = Join-Path $Fixture "Mili's old install"
    $upgrade = Join-Path $Fixture 'upgraded'
    function Install-Fixture([string]$File, [string]$Bundle, [string]$Name) {
        $log = Join-Path $Fixture "$Name.log"
        $setup = Start-Process (Join-Path $Fixture $File) -ArgumentList @(
            '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', "/DIR=`"$Bundle`"", "/LOG=`"$log`""
        ) -PassThru
        if (-not $setup.WaitForExit(90000)) { throw "$Name installation timed out" }
        if ($setup.ExitCode -ne 0) { throw "$Name installation returned $($setup.ExitCode) ($log)" }
    }

    Install-Fixture 'previous.exe' $legacy 'previous'
    $appPath = Join-Path $legacy 'Mili.exe'
    $product = (Get-Item $appPath).VersionInfo
    $prefs = Join-Path (Join-Path $env:APPDATA $product.CompanyName) $product.ProductName
    New-Item -ItemType Directory -Path $prefs -Force | Out-Null
    $marker = Join-Path $prefs 'mili-migration-test'
    [IO.File]::WriteAllText($marker, 'keep')
    Copy-Item (Join-Path $legacy 'MiliHelperService.exe') (Join-Path $legacy 'MiliHelperService.1.exe')
    $old = Start-Process $appPath -PassThru
    New-Item -ItemType File (Join-Path $Fixture 'old-ready') | Out-Null
    $deadline = [DateTime]::UtcNow.AddSeconds(40)
    while (-not (Test-Path (Join-Path $Fixture 'helper-ready'))) {
        if ([DateTime]::UtcNow -gt $deadline) { throw 'Legacy Helper was not started' }
        Start-Sleep -Milliseconds 250
    }
    Install-Fixture 'candidate.exe' $upgrade 'migration'
    if (-not $old.WaitForExit(3000) -or (Test-Path $appPath) -or
        -not (Test-Path (Join-Path $upgrade 'Mili.exe')) -or [IO.File]::ReadAllText($marker) -ne 'keep') {
        throw 'Setup did not remove the running per-user build and preserve preferences'
    }
    exit 0
}

if (Get-Service $serviceName -ErrorAction SilentlyContinue) { throw 'Requires a disposable runner' }
$Fixture = (New-Item -ItemType Directory -Path "$env:PUBLIC\mili-migration-$env:GITHUB_RUN_ID-$env:GITHUB_RUN_ATTEMPT").FullName
Copy-Item $Candidate (Join-Path $Fixture 'candidate.exe')
Copy-Item $Previous (Join-Path $Fixture 'previous.exe')
Copy-Item $PSCommandPath (Join-Path $Fixture 'migration.ps1')
$account = 'mili-upgrade-ci'
$password = ConvertTo-SecureString ("Aa1!" + [Guid]::NewGuid().ToString('N')) -AsPlainText -Force
$user = New-LocalUser $account -Password $password -AccountNeverExpires
Add-LocalGroupMember -SID 'S-1-5-32-544' -Member $user
$null = & icacls.exe $Fixture /grant "*$($user.SID.Value):(OI)(CI)M"
if ($LASTEXITCODE -ne 0) { throw 'Could not grant the test user access to the fixture' }
$credential = [pscredential]::new(".\$account", $password)
try {
    $test = Start-Process (Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe') `
        -Credential $credential -LoadUserProfile -WorkingDirectory $Fixture `
        -ArgumentList @('-NoProfile', '-NonInteractive', '-File', (Join-Path $Fixture 'migration.ps1'), '-Fixture', $Fixture) `
        -RedirectStandardOutput (Join-Path $Fixture 'stdout.log') -RedirectStandardError (Join-Path $Fixture 'stderr.log') -PassThru
    $deadline = [DateTime]::UtcNow.AddSeconds(70)
    while (-not (Test-Path (Join-Path $Fixture 'old-ready'))) {
        if ($test.HasExited -or [DateTime]::UtcNow -gt $deadline) { throw 'The old installer did not start' }
        Start-Sleep -Milliseconds 250
    }
    $legacyHelper = Join-Path $Fixture "Mili's old install\MiliHelperService.1.exe"
    New-Service -Name $serviceName -BinaryPathName ('"{0}"' -f $legacyHelper) -StartupType Automatic | Out-Null
    Start-Service $serviceName
    New-Item -ItemType File (Join-Path $Fixture 'helper-ready') | Out-Null
    if (-not $test.WaitForExit(100000) -or $test.ExitCode -ne 0) { throw 'Automatic per-user migration failed' }
    if (Get-Service $serviceName -ErrorAction SilentlyContinue) { throw 'The old Helper service is still registered' }
    Write-Host 'The installer removed the running legacy client and Helper and preserved user preferences.'
} finally {
    Get-ChildItem -LiteralPath $Fixture -Filter '*.log' | ForEach-Object { Get-Content $_.FullName -Tail 28 }
    if (Get-Service $serviceName -ErrorAction SilentlyContinue) {
        sc.exe stop $serviceName
        sc.exe delete $serviceName
    }
    $uninstall = Get-ChildItem -Path (Join-Path $Fixture 'upgraded') -Filter 'unins*.exe' -ErrorAction SilentlyContinue
    if ($uninstall) {
        Start-Process $uninstall.FullName -ArgumentList '/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART' -Wait
    }
    Remove-LocalUser $user
}
