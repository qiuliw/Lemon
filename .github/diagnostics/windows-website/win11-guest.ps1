$ErrorActionPreference = 'Stop'
Set-Location C:\OEM
$env:RUNNER_TEMP = 'C:\OEM\temp'
$env:MILI_EXPECT_WIN11 = '1'
New-Item -ItemType Directory -Force -Path $env:RUNNER_TEMP,'evidence' | Out-Null
$env:MILI_QA_ACCOUNT = [IO.File]::ReadAllText('C:\OEM\account.json')
$account = $env:MILI_QA_ACCOUNT | ConvertFrom-Json
$key = (Get-Content -Raw -Path 'C:\OEM\result-key').Trim()
$exitCode = 1
try {
    $all = & ".\verify.ps1" 6>&1 2>&1 | ForEach-Object { "$_" }
    $exitCode = 0
} catch {
    $all += "Test status: $($_.Exception.GetType().Name). $($_.Exception.Message)"
}
finally {
    $all | Where-Object { $_ -notmatch '::add-mask::' } | ForEach-Object {
        $_.Replace($account.email, '[test email]').Replace($account.password, '[test password]')
    } | Set-Content -Encoding UTF8 'evidence\guest.log'
    [IO.File]::WriteAllText('C:\OEM\evidence\exit.txt', [string]$exitCode)
    Compress-Archive -Path 'C:\OEM\evidence\*' -DestinationPath 'C:\OEM\result.zip' -Force
    $uri = 'http://172.27.41.1:9902/report'
    for ($i = 0; $i -lt 12; $i++) {
        try {
            Invoke-WebRequest -UseBasicParsing -Uri $uri -Method Put -InFile 'C:\OEM\result.zip' -Headers @{ Authorization = "Bearer $key" } -TimeoutSec 12 | Out-Null
            break
        } catch { Start-Sleep -Seconds 3 }
    }
    Remove-Item -LiteralPath 'C:\OEM\account.json' -Force -ErrorAction SilentlyContinue
}
