param([string]$GodotPath = 'C:\Apps\Godot\Godot_v4.7.2-stable_win64.exe')
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
if (-not (Test-Path -LiteralPath $GodotPath)) { throw "Godot executable not found: $GodotPath" }
function Invoke-GodotCheck([string[]]$GodotArguments) {
    $stdoutFile = [IO.Path]::GetTempFileName()
    $stderrFile = [IO.Path]::GetTempFileName()
    try {
        $process = Start-Process -FilePath $GodotPath -ArgumentList $GodotArguments -PassThru -WindowStyle Hidden -RedirectStandardOutput $stdoutFile -RedirectStandardError $stderrFile
        if (-not $process.WaitForExit(60000)) {
            $process.Kill()
            throw 'Godot validation timed out after 60 seconds.'
        }
        $process.WaitForExit()
        $output = (Get-Content $stdoutFile -Raw) + (Get-Content $stderrFile -Raw)
        Write-Output $output
        if ($process.ExitCode -ne 0 -or $output -match '(?m)(SCRIPT ERROR:|ERROR:|Parse Error)') {
            throw "Godot validation failed (exit $($process.ExitCode))."
        }
    } finally {
        Remove-Item -LiteralPath $stdoutFile,$stderrFile -ErrorAction SilentlyContinue
    }
}
Invoke-GodotCheck @('--headless', '--path', ('"' + $projectRoot + '"'), '--editor', '--import')
Invoke-GodotCheck @('--headless', '--path', ('"' + $projectRoot + '"'), '--script', 'res://tests/main_menu_smoke.gd')
Invoke-GodotCheck @('--headless', '--path', ('"' + $projectRoot + '"'), '--script', 'res://tests/flight_math_tests.gd')
Invoke-GodotCheck @('--headless', '--path', ('"' + $projectRoot + '"'), '--script', 'res://tests/flight_integration_tests.gd')
Invoke-GodotCheck @('--headless', '--path', ('"' + $projectRoot + '"'), '--script', 'res://tests/acro_control_tests.gd')
Invoke-GodotCheck @('--headless', '--path', ('"' + $projectRoot + '"'), '--script', 'res://tests/acro_integration_tests.gd')
Invoke-GodotCheck @('--headless', '--path', ('"' + $projectRoot + '"'), '--script', 'res://tests/flight_session_smoke.gd')
Invoke-GodotCheck @('--headless', '--path', ('"' + $projectRoot + '"'), '--script', 'res://tests/menu_flight_lifecycle.gd')
Invoke-GodotCheck @('--headless', '--path', ('"' + $projectRoot + '"'), '--script', 'res://tests/performance_diagnostics.gd')
Invoke-GodotCheck @('--headless', '--path', ('"' + $projectRoot + '"'), '--script', 'res://tests/radio_diagnostics_tests.gd')
Invoke-GodotCheck @('--headless', '--path', ('"' + $projectRoot + '"'), '--script', 'res://tests/radio_calibration_tests.gd')
Invoke-GodotCheck @('--headless', '--path', ('"' + $projectRoot + '"'), '--script', 'res://tests/radio_flight_tests.gd')
Write-Output 'PASS: import validation, menu smoke tests, and flight math tests. Stage 2 and Stage 3 tests passed.'
