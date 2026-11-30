# Build and verify Grey Crown without relying on PATH.
param(
    [string]$Godot = 'C:\GodotNET\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64_console.exe',
    [switch]$SkipTests
)
$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root
if (-not (Test-Path $Godot)) { throw "Godot binary not found: $Godot" }
New-Item -ItemType Directory -Force 'build/windows','tests' | Out-Null
& $Godot --headless --path $Root --import 2>&1 | Tee-Object 'tests/build-import.log'
if ($LASTEXITCODE -ne 0) { throw 'Godot import failed' }
if (-not $SkipTests) {
    foreach ($Test in @('compile','test_core','test_ui','test_layout','test_resources','test_invalid_save','test_story_conditions','test_failure_flow')) {
        $Log = "tests/build-$Test.log"
        & $Godot --headless --path $Root --script "res://tests/$Test.gd" 2>&1 | Tee-Object $Log
        if ($LASTEXITCODE -ne 0 -or (Select-String -Path $Log -Pattern 'SCRIPT ERROR|SHADER ERROR|^ERROR:' -Quiet)) { throw "Failed: $Test" }
    }
}
& $Godot --headless --path $Root --export-release 'Windows Desktop' 'build/windows/GreyCrown.exe' 2>&1 | Tee-Object 'tests/build-export.log'
if ($LASTEXITCODE -ne 0) { throw 'Export failed' }
Copy-Item START_HERE.md,README.md,CREDITS.md,LICENSE,GDD.md,STORY.md,DECISIONS.md,PROGRESS.md,ACCEPTANCE.md 'build/windows/'
Copy-Item assets/fonts/OFL.txt 'build/windows/OFL.txt'
Write-Host 'Built build/windows/GreyCrown.exe'
