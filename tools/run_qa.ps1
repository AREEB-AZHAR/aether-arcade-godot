param(
    [string]$GodotPath = "D:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe"
)
$proj = Split-Path -Parent $PSScriptRoot
$outFile = Join-Path $env:TEMP "aether_qa_out.txt"
$errFile = Join-Path $env:TEMP "aether_qa_err.txt"

Write-Host "Running Godot --import check..." -ForegroundColor Cyan
$pImp = Start-Process -FilePath $GodotPath -WorkingDirectory $proj -ArgumentList "--headless","--import","--quit" -NoNewWindow -Wait -PassThru -RedirectStandardOutput $outFile -RedirectStandardError $errFile
if ($pImp.ExitCode -ne 0) {
    Write-Error "Godot import failed (exit $($pImp.ExitCode))"
    Get-Content $errFile -Raw
    exit $pImp.ExitCode
}

Write-Host "Running Permanent Zero-Crash QA Suite (tests/run_qa_suite.gd)..." -ForegroundColor Cyan
$pQa = Start-Process -FilePath $GodotPath -WorkingDirectory $proj -ArgumentList "--headless","--script","res://tests/run_qa_suite.gd","--quit-after","3600" -NoNewWindow -Wait -PassThru -RedirectStandardOutput $outFile -RedirectStandardError $errFile
$qaOut = Get-Content $outFile -Raw -ErrorAction SilentlyContinue
$qaErr = Get-Content $errFile -Raw -ErrorAction SilentlyContinue
Write-Output $qaOut
if ($qaErr) {
    Write-Output "=== QA STDERR ==="
    Write-Output $qaErr
}
Remove-Item -Force -ErrorAction SilentlyContinue $outFile,$errFile
if ($pQa.ExitCode -ne 0 -or ($qaErr -and $qaErr -match "SCRIPT ERROR|Out of bounds|Parse Error")) {
    Write-Error "QA Suite FAILED!"
    exit 1
}
Write-Host "QA Suite PASSED with 0 script errors!" -ForegroundColor Green
exit 0
