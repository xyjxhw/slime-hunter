$ErrorActionPreference = "Stop"

$projectRoot = Split-Path -Parent $PSScriptRoot
$runNames = @("Godot_v4.7.2-stable_win64_console.exe", "godot.exe")
$godot = $env:GODOT_BIN
if (-not $godot) {
    $searchRoots = @(
        (Join-Path (Split-Path -Parent $projectRoot) "tools"),
        $projectRoot
    )
    foreach ($root in $searchRoots) {
        foreach ($runName in $runNames) {
            $candidate = Join-Path $root $runName
            if (Test-Path -LiteralPath $candidate) {
                $godot = $candidate
                break
            }
        }
        if ($godot) {
            break
        }
    }
}
if (-not $godot) {
    $command = Get-Command godot -ErrorAction SilentlyContinue
    if ($command) {
        $godot = $command.Source
    }
}
if (-not $godot) {
    throw "Godot executable not found. Set GODOT_BIN to the console executable path."
}

$tests = @(
    "res://tests/qa_v2.gd",
    "res://tests/qa_v3_content.gd",
    "res://tests/qa_pacing.gd",
    "res://tests/qa_ui_layout.gd",
    "res://tests/qa_performance.gd"
)

Push-Location $projectRoot
try {
    foreach ($test in $tests) {
        Write-Host "RUNNING $test"
        & $godot --headless --path . --script $test
        if ($LASTEXITCODE -ne 0) {
            throw "QA failed: $test"
        }
    }
    Write-Host "ALL_ACTIVE_QA_PASSED"
}
finally {
    Pop-Location
}
