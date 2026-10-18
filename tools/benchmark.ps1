#requires -Version 7.0
param([ValidateSet('720','1080')][string]$Resolution='720', [ValidateRange(3,30)][int]$Seconds=20,
      [switch]$Headless, [string]$GodotPath='C:\Apps\Godot\Godot_v4.7.2-stable_win64.exe')
$ErrorActionPreference='Stop'
$projectRoot=Split-Path -Parent $PSScriptRoot
. "$PSScriptRoot/automation/process.ps1"
$run=Join-Path $projectRoot ('generated/automation/benchmark-'+(Get-Date -Format yyyyMMdd-HHmmss)+'-'+[Guid]::NewGuid().ToString('N').Substring(0,8))
[void][IO.Directory]::CreateDirectory($run)
$arguments=@('--path',$projectRoot,'--script','res://tests/performance_diagnostics.gd')
if ($Headless) { $arguments+= '--headless' }
$arguments+=@('--',"--seconds=$Seconds",'--cycles=5')
if ($Resolution -eq '1080') { $arguments+='--1080' }
Invoke-LocalTool $GodotPath $arguments "$run/diagnostics" 110 'PASS: Stage 6 diagnostics' | Out-Null
$line=Get-Content "$run/diagnostics.stdout.log" | Where-Object { $_.StartsWith('DIAGNOSTIC_JSON: ') } | Select-Object -Last 1
if (-not $line) { throw 'Missing measurement report' }
$report=$line.Substring(17) | ConvertFrom-Json
$report | ConvertTo-Json -Depth 12 | Set-Content "$run/report.json"
@("Mode: $($report.mode)","Resolution: $($report.resolution)","Average frame ms: $($report.frame_intervals.average_ms)","P99 frame ms: $($report.frame_intervals.p99_ms)","Report: $run/report.json") | Set-Content "$run/SUMMARY.txt"
Get-Content "$run/SUMMARY.txt"
