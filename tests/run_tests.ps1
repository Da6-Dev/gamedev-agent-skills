param(
	[string]$GodotExe = "C:\Godot\Godot_v4.8-stable_win64_console.exe",
	[switch]$Fast
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path $GodotExe)) {
	Write-Error "Godot console executable not found at: $GodotExe"
	exit 1
}

$logFile = Join-Path $PSScriptRoot "last_test_run.log"
$ErrorActionPreference = "Continue"
if (-not $Fast) {
	Write-Host "Running Godot headless import..."
	& $GodotExe --headless --path (Split-Path $PSScriptRoot -Parent) --import 2>&1 | Out-Null
}

Write-Host "Running headless test suite..."
$rawOutput = & $GodotExe --headless --path (Split-Path $PSScriptRoot -Parent) --script res://tests/test_runner.gd 2>&1
$exitCode = $LASTEXITCODE
$ErrorActionPreference = "Stop"
$output = $rawOutput | ForEach-Object { $_.ToString() }
$output | Out-File -FilePath $logFile -Encoding utf8
$output | ForEach-Object { Write-Host $_ }

$badLines = $output | Select-String -Pattern '^\s*(SCRIPT ERROR:|ERROR:|Parse Error:)'
if ($badLines) {
	Write-Error "Godot logged errors during headless test run."
	exit 1
}

if ($exitCode -ne 0) {
	Write-Error "Test suite failed with exit code $exitCode."
	exit $exitCode
}

if (-not ($output -match '^Results:\s+[1-9]\d*\s+passed,\s+0\s+failed')) {
	Write-Error "Did not find expected passing Results line."
	exit 1
}

Write-Host "All headless tests passed with 0 errors!"
exit 0
