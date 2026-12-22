$ErrorActionPreference = 'Stop'
$serviceName = 'MiliHelperService'
if (Get-Service $serviceName -ErrorAction SilentlyContinue) { throw 'Requires a disposable runner' }

function Invoke-Installer([string]$Path, [string[]]$ExtraArgs, [string]$Log) {
    $argsList = @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', "/LOG=`"$Log`"") + $ExtraArgs
    $process = Start-Process $Path -ArgumentList $argsList -PassThru
    if (-not $process.WaitForExit(90000)) { $process.Kill(); throw "Installer timed out ($Log)" }
    if ($process.ExitCode -ne 0) {
        Get-Content $Log -Tail 65 -ErrorAction SilentlyContinue | Write-Host
        throw "Installer returned $($process.ExitCode) ($Log)"
    }
}

function Start-MiliWithRuntime([string]$Directory) {
    $process = Start-Process (Join-Path $Directory 'Mili.exe') -WorkingDirectory $Directory -PassThru
    $deadline = [DateTime]::UtcNow.AddSeconds(25)
    do {
        $process.Refresh()
        if ($process.HasExited) { throw 'Mili exited before loading its Visual C++ runtime' }
        if ($process.Modules | Where-Object { $_.FileName -eq (Join-Path $Directory 'vcruntime140.dll') }) {
            return $process
        }
        Start-Sleep -Milliseconds 250
    } while ([DateTime]::UtcNow -lt $deadline)
    $process.Kill()
    throw 'Mili did not load its bundled vcruntime140.dll'
}

$root = Join-Path $env:RUNNER_TEMP 'mili-installer-repair'
$installed = Join-Path $root "Mili's installed copy"
$source = Join-Path $root 'source'
$original = Join-Path $root 'official.exe'
$inno = Join-Path $root 'inno-setup.exe'
$compiler = Join-Path ${env:ProgramFiles(x86)} 'Inno Setup 6'
$artifacts = (New-Item -ItemType Directory -Path artifacts -Force).FullName
$name = $env:MILI_ARTIFACT_NAME
$candidate = Join-Path $artifacts "$name.exe"
New-Item -ItemType Directory -Path $root,$source -Force | Out-Null
Invoke-WebRequest $env:RELEASE_URL -OutFile $original
if ((Get-FileHash $original).Hash -ne $env:RELEASE_SHA256) { throw 'Published installer checksum mismatch' }
Invoke-WebRequest 'https://github.com/jrsoftware/issrc/releases/download/is-6_7_3/innosetup-6.7.3.exe' -OutFile $inno
if ((Get-AuthenticodeSignature $inno).Status -ne 'Valid') { throw 'Invalid Inno Setup signature' }
Invoke-Installer $inno @("/DIR=`"$compiler`"") (Join-Path $root 'inno.log')
Invoke-Installer $original @("/DIR=`"$installed`"") (Join-Path $root 'official.log')
Get-ChildItem -LiteralPath $installed | Where-Object { $_.Name -notmatch '^unins\d+\.' } |
    Copy-Item -Destination $source -Recurse
$packager = 'plugins/flutter_distributor/packages/flutter_app_packager'
dart "--packages=$packager/.dart_tool/package_config.json" windows/packaging/exe/package.dart $env:MILI_SETUP_ARCH $source $artifacts $name
if ($LASTEXITCODE -ne 0) { throw 'Could not compile the repair installer' }

$helper = Join-Path $installed 'MiliHelperService.1.exe'
Copy-Item (Join-Path $installed 'MiliHelperService.exe') $helper
$other = Join-Path $root 'MiliCore.exe'
Copy-Item (Join-Path ([Environment]::SystemDirectory) 'ping.exe') $other
$unrelated = Start-Process $other -ArgumentList @('-t', '127.0.0.1') -WindowStyle Hidden -PassThru
$app = $null
try {
    New-Service -Name $serviceName -BinaryPathName ('"{0}"' -f $helper) -StartupType Automatic | Out-Null
    Start-Service $serviceName
    $app = Start-MiliWithRuntime $installed
    Invoke-Installer $candidate @("/DIR=`"$installed`"") (Join-Path $root 'overlay.log')
    if (-not $app.WaitForExit(2000)) { throw 'Upgrade did not close Mili' }
    (Get-Service $serviceName).WaitForStatus('Running', [TimeSpan]::FromSeconds(15))
    foreach ($file in @('Mili.exe', 'MiliCore.exe', 'MiliHelperService.exe', 'vcruntime140.dll')) {
        if ((Get-FileHash (Join-Path $installed $file)).Hash -ne (Get-FileHash (Join-Path $source $file)).Hash) {
            throw "Installation changed the published payload for $file"
        }
    }
    Write-Host 'Covered the website package while the app runtime and the legacy Helper were in use.'

    $app = Start-MiliWithRuntime $installed
    $uninstaller = @(Get-ChildItem -LiteralPath $installed -Filter 'unins*.exe')
    if ($uninstaller.Count -ne 1) { throw 'Expected one uninstaller after the overlay' }
    Invoke-Installer $uninstaller[0].FullName @() (Join-Path $root 'uninstall.log')
    if (-not $app.WaitForExit(2000) -or (Get-Service $serviceName -ErrorAction SilentlyContinue) -or
        (Test-Path (Join-Path $installed 'vcruntime140.dll')) -or (Test-Path $helper)) {
        throw 'Uninstall left the app, its Helper service or locked files behind'
    }
    if ($unrelated.HasExited) { throw 'Another process was closed outside the installation directory' }
    Write-Host 'Uninstalled with Mili and its Helper running and left the other installation alone.'

    Invoke-Installer $candidate @("/DIR=`"$installed`"") (Join-Path $root 'clean.log')
    $app = Start-MiliWithRuntime $installed
    Write-Host 'The repaired package also installed and started on a clean path.'
} finally {
    if ($app -and -not $app.HasExited) { $app.Kill() }
    if (-not $unrelated.HasExited) { $unrelated.Kill() }
    if (Get-Service $serviceName -ErrorAction SilentlyContinue) {
        Stop-Service $serviceName -ErrorAction SilentlyContinue
        sc.exe delete $serviceName | Out-Null
    }
}
