# Logic test for the GenieACS helpers in windows/stb.ps1.
#
# It starts a throwaway HTTP server (windows/tests/mock-acs.py), loads only
# Wait-ForDevice / Clear-Tasks / Queue-Adb from stb.ps1, and checks the calls
# they make. No Docker, no admin, no STB needed.
#
#   pwsh -File windows/tests/queue-test.ps1
#
# Exit code 0 = pass, 1 = fail.

$ErrorActionPreference = 'Stop'

$repo = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$scriptPath = Join-Path (Join-Path $repo 'windows') 'stb.ps1'
$mockPath = Join-Path $PSScriptRoot 'mock-acs.py'
$logPath = Join-Path ([System.IO.Path]::GetTempPath()) ("stb-queue-test-" + [guid]::NewGuid().ToString('N') + ".log")
$port = 7557

if (-not (Test-Path $scriptPath)) { throw "stb.ps1 not found at $scriptPath" }

$python = $null
foreach ($candidate in @('python', 'python3', 'py')) {
    $cmd = Get-Command $candidate -ErrorAction SilentlyContinue
    if ($cmd) { $python = $cmd.Source; break }
}
if (-not $python) { throw 'Python 3 is required to run the mock server.' }

$failures = New-Object System.Collections.Generic.List[string]
function Check([bool]$Condition, [string]$Name) {
    if ($Condition) { Write-Host "  ok   $Name" -ForegroundColor Green }
    else { Write-Host "  FAIL $Name" -ForegroundColor Red; $failures.Add($Name) }
}

# --- start the mock -------------------------------------------------------
$startArgs = @{
    FilePath     = $python
    ArgumentList = @($mockPath, $logPath, $port)
    PassThru     = $true
}
if ($IsWindows -or $env:OS -eq 'Windows_NT') { $startArgs.WindowStyle = 'Hidden' }
$proc = Start-Process @startArgs
try {
    $ready = $false
    $deadline = (Get-Date).AddSeconds(20)
    while ((Get-Date) -lt $deadline) {
        try {
            $client = New-Object System.Net.Sockets.TcpClient
            $client.Connect('127.0.0.1', $port)
            $client.Close()
            $ready = $true
            break
        }
        catch { Start-Sleep -Milliseconds 250 }
    }
    if (-not $ready) { throw "mock server did not start on port $port" }

    # --- load just the three functions under test -------------------------
    $NbiUrl = "http://127.0.0.1:$port"
    function Write-Ok([string]$m) { Write-Host "       $m" }
    function Write-Step([string]$m) { Write-Host "       $m" }
    function Stop-WithError([string]$m) { throw $m }

    $tokens = $null
    $errors = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($scriptPath, [ref]$tokens, [ref]$errors)
    if ($errors.Count -gt 0) { throw "stb.ps1 does not parse: $($errors[0].Message)" }

    foreach ($name in @('Wait-ForDevice', 'Clear-Tasks', 'Queue-Adb')) {
        $fn = $ast.FindAll({
            param($node)
            $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name
        }, $true) | Select-Object -First 1
        if (-not $fn) { throw "function $name not found in stb.ps1" }
        . ([scriptblock]::Create($fn.Extent.Text))
    }

    # --- exercise them ----------------------------------------------------
    $device = Wait-ForDevice 10
    Check ($device -eq 'dev-1') "Wait-ForDevice returns the newest _lastInform (got '$device')"

    Clear-Tasks $device
    Queue-Adb $device

    $log = Get-Content -Path $logPath -Raw
    Check ($log -match 'GET /devices/\?projection=_id,_lastInform') 'polled the device list'
    Check (([regex]::Matches($log, 'DELETE /tasks/task-1')).Count -eq 1) 'deleted task-1'
    Check (([regex]::Matches($log, 'DELETE /tasks/task-2')).Count -eq 1) 'deleted task-2'
    Check ($log -match 'POST /devices/dev-1/tasks') 'posted the task to the right device'
    Check ($log -match '"Device\.JioSTB\.USB\.USBDebugging",true') 'queued USBDebugging=true'
    Check ($log -match '"xsd:boolean"') 'used the xsd:boolean type'
    Check ($log -notmatch 'FOTA') 'did not queue a FOTA parameter'
    Check ($log -notmatch 'DebugValidityDate') 'did not queue DebugValidityDate'
}
finally {
    if ($proc -and -not $proc.HasExited) { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue }
    Remove-Item -Path $logPath -ErrorAction SilentlyContinue
}

Write-Host ''
if ($failures.Count -gt 0) {
    Write-Host ("{0} check(s) failed" -f $failures.Count) -ForegroundColor Red
    exit 1
}
Write-Host 'all queue checks passed' -ForegroundColor Green
exit 0
