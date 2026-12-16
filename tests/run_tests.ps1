param(
	[string]$GodotExe = "C:\Godot\Godot_v4.8-stable_win64_console.exe",
	[switch]$Fast,
	[switch]$ForceImport
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path $GodotExe)) {
	Write-Error "Godot console executable not found at: $GodotExe"
	exit 1
}

$projectRoot = Split-Path $PSScriptRoot -Parent
$stampFile = Join-Path $projectRoot ".godot\.last_import_stamp"
$classCacheFile = Join-Path $projectRoot ".godot\global_script_class_cache.cfg"
$logFile = Join-Path $PSScriptRoot "last_test_run.log"

$needsImport = $true
if ($ForceImport) {
	$needsImport = $true
} elseif ($Fast) {
	if ((Test-Path $stampFile) -and (Test-Path $classCacheFile)) {
		$lastImportUtc = (Get-Item $stampFile).LastWriteTimeUtc
		$assetChanged = Get-ChildItem -Path (Join-Path $projectRoot "assets") -Recurse -File -Include *.glb,*.gltf,*.fbx,*.png,*.jpg,*.wav,*.ogg,*.import -ErrorAction SilentlyContinue |
			Where-Object { $_.LastWriteTimeUtc -gt $lastImportUtc } |
			Select-Object -First 1
		$newScripts = @()
		foreach ($dir in @("scripts", "tools")) {
			$dirPath = Join-Path $projectRoot $dir
			if (Test-Path $dirPath) {
				$newScripts += Get-ChildItem -Path $dirPath -Recurse -File -Filter *.gd -ErrorAction SilentlyContinue |
					Where-Object { $_.CreationTimeUtc -gt $lastImportUtc }
			}
		}
		if (-not $assetChanged -and $newScripts.Count -eq 0) {
			$needsImport = $false
		} else {
			Write-Host "[Fast] Detected updated assets or new scripts since last import; refreshing Godot import..."
		}
	} else {
		Write-Host "[Fast] Missing .godot import stamp/cache; running initial --import..."
	}
}

$ErrorActionPreference = "Continue"
if ($needsImport) {
	Write-Host "Running Godot headless import..."
	& $GodotExe --headless --path $projectRoot --import 2>&1 | Out-Null
	$importDir = Split-Path $stampFile -Parent
	if (-not (Test-Path $importDir)) {
		New-Item -ItemType Directory -Path $importDir -Force | Out-Null
	}
	Set-Content -Path $stampFile -Value ([DateTime]::UtcNow.ToString("o")) -Encoding utf8
} else {
	Write-Host "[Fast] Skipping --import (no changed .glb/assets or new scripts)."
}

Write-Host "Running headless test suite..."
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName = $GodotExe
$psi.Arguments = "--headless --path `"$projectRoot`" --script res://tests/test_runner.gd"
$psi.RedirectStandardOutput = $true
$psi.RedirectStandardError = $true
$psi.UseShellExecute = $false
$psi.CreateNoWindow = $true
$proc = New-Object System.Diagnostics.Process
$proc.StartInfo = $psi
[void]$proc.Start()
$stdoutTask = $proc.StandardOutput.ReadToEndAsync()
$stderrTask = $proc.StandardError.ReadToEndAsync()
if (-not $proc.WaitForExit(90000)) {
	try { $proc.Kill() } catch {}
	Write-Error "Godot headless test runner timed out after 90s (check for script compile error)."
	exit 1
}
$exitCode = $proc.ExitCode
$sw.Stop()
$ErrorActionPreference = "Stop"

$combinedText = ($stdoutTask.Result + "`n" + $stderrTask.Result).Trim()
$output = $combinedText -split "\r?\n" | Where-Object { $_ -ne "" }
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

Write-Host ("All headless tests passed with 0 errors in {0:F2}s!" -f $sw.Elapsed.TotalSeconds)
exit 0
