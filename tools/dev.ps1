#requires -Version 7.0
[CmdletBinding()]
param(
    [ValidateSet('Doctor','Validate','Asset')][string]$Task = 'Doctor',
    [string]$Spec = '', [string]$AssetName = '',
    [string]$OutputDirectory = 'generated/automation',
    [string]$GodotPath = '', [string]$BlenderPath = ''
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$projectRoot = Split-Path -Parent $PSScriptRoot
. "$PSScriptRoot/automation/process.ps1"

# Reject escaped paths and junctions before creating ANY output directories.
$generatedRoot = [IO.Path]::GetFullPath((Join-Path $projectRoot 'generated'))
$outputRoot = [IO.Path]::GetFullPath($OutputDirectory, $projectRoot)
if (-not $outputRoot.StartsWith($generatedRoot + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
    throw 'OutputDirectory must be a subdirectory of this repository''s generated directory.'
}
$ancestor = $outputRoot
while ($ancestor -and $ancestor.Length -ge $projectRoot.Length) {
    if (Test-Path -LiteralPath $ancestor) {
        $item = Get-Item -LiteralPath $ancestor -Force
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Output path contains a link/junction: $ancestor" }
    }
    $ancestor = Split-Path -Parent $ancestor
}
$godot = Find-LocalTool $GodotPath @('godot','godot4') @('C:\Apps\Godot\Godot_v4.7.2-stable_win64.exe')
$blender = ''
if ($Task -in @('Doctor','Asset')) {
    $blenderCandidates = @(Get-ChildItem 'C:\Program Files\Blender Foundation','C:\Apps\Blender' -Filter blender.exe -Recurse -ErrorAction SilentlyContinue | Sort-Object FullName -Descending | ForEach-Object FullName)
    $blender = Find-LocalTool $BlenderPath @('blender') $blenderCandidates
}
$assetSpec = $null
if ($Task -eq 'Asset') {
    if (-not $Spec) { $Spec = 'tools/automation/specs/racing_gate.json' }
    $specPath = [IO.Path]::GetFullPath($Spec, $projectRoot)
    $assetSpec = Get-Content -LiteralPath $specPath -Raw | ConvertFrom-Json -AsHashtable
    $allowed = @('asset_name','opening_width_m','opening_height_m','beam_m','foot_depth_m','preview')
    foreach ($key in $assetSpec.Keys) { if ($key -notin $allowed) { throw "Unknown spec key: $key" } }
    foreach ($key in $allowed) { if (-not $assetSpec.ContainsKey($key)) { throw "Missing spec key: $key" } }
    if ($AssetName) { $assetSpec.asset_name = $AssetName }
    if ($assetSpec.asset_name -isnot [string] -or $assetSpec.asset_name -cnotmatch '^[a-z][a-z0-9_]{0,47}$' -or $assetSpec.asset_name -match '^(con|prn|aux|nul|com[0-9]|lpt[0-9])$') { throw 'Invalid asset_name; use a short lowercase identifier, not a path or reserved device name.' }
    foreach ($key in @('opening_width_m','opening_height_m','beam_m','foot_depth_m')) {
        $value = $assetSpec[$key]
        if ($value -isnot [ValueType] -or $value -is [bool] -or -not [double]::IsFinite([double]$value) -or $value -le 0 -or $value -gt 20) { throw "Invalid positive dimension <=20m: $key" }
    }
    if ($assetSpec.preview -isnot [bool]) { throw 'preview must be a JSON boolean' }
    if ($assetSpec.beam_m -ge [Math]::Min($assetSpec.opening_width_m,$assetSpec.opening_height_m) / 2 -or $assetSpec.foot_depth_m -lt $assetSpec.beam_m) { throw 'Beam/foot dimensions are incompatible with opening dimensions.' }
}

[void][IO.Directory]::CreateDirectory($generatedRoot)
$ignorePath = Join-Path $generatedRoot '.gdignore'
if (-not (Test-Path -LiteralPath $ignorePath)) { [IO.File]::WriteAllText($ignorePath, '') }
$runName = (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [Guid]::NewGuid().ToString('N').Substring(0,8)
$run = Join-Path $outputRoot $runName
[void][IO.Directory]::CreateDirectory($run)
$report = [ordered]@{ task=$Task; status='RUNNING'; godot=$godot; blender=$blender; steps=@(); manual_review=@(); failure=$null }
try {
    $report.steps += Invoke-LocalTool $godot @('--version') "$run/godot-version" 30 '4.7.2'
    if ($blender) { $report.steps += Invoke-LocalTool $blender @('--version') "$run/blender-version" 30 'Blender' }
    if ($Task -eq 'Validate') {
        # Preserve and execute the existing suite, including uncommitted Stage 1.
        $report.steps += Invoke-LocalTool (Join-Path $PSHOME 'pwsh.exe') @('-NoProfile','-File',"$projectRoot/tests/validate.ps1",'-GodotPath',$godot) "$run/project-validation" 240 'PASS: import validation, menu smoke tests, and flight math tests.'
    }
    if ($Task -eq 'Asset') {
        $snapshot = Join-Path $run 'spec.json'
        $assetSpec | ConvertTo-Json | Set-Content -LiteralPath $snapshot
        $fixture = Join-Path $run 'godot_fixture'
        [void][IO.Directory]::CreateDirectory($fixture)
        Copy-Item -LiteralPath "$PSScriptRoot/automation/godot/project.godot" -Destination "$fixture/project.godot"
        Copy-Item -LiteralPath "$PSScriptRoot/automation/godot/validate_asset.gd" -Destination "$fixture/validate_asset.gd"
        $report.steps += Invoke-LocalTool $blender @('--background','--factory-startup','--python-exit-code','1','--python',"$PSScriptRoot/automation/blender/generate_gate.py",'--','--spec',$snapshot,'--output',$fixture) "$run/blender-generation" 180 'PASS: Blender asset export and GLB checks'
        $glb = Join-Path $fixture ($assetSpec.asset_name + '.glb')
        if (-not (Test-Path -LiteralPath $glb -PathType Leaf) -or (Get-Item -LiteralPath $glb).Length -le 20) { throw 'Missing or empty GLB' }
        $report.steps += Invoke-LocalTool $godot @('--headless','--path',$fixture,'--editor','--import') "$run/asset-import" 120
        $report.steps += Invoke-LocalTool $godot @('--headless','--path',$fixture,'--script','res://validate_asset.gd') "$run/asset-validation" 60 'PASS: Godot asset geometry and fixture'
        if (-not (Test-Path -LiteralPath "$fixture/asset_report.json") -or -not (Test-Path -LiteralPath "$fixture/asset_preview.tscn")) { throw 'Missing Godot validation artifacts' }
        $report.manual_review = @('Inspect preview.png when requested; no automatic visual approval.','Open the isolated godot_fixture/project.godot and asset_preview.tscn to review editor presentation.','Production integration requires a separate approved task.')
        $report.asset = $glb
    }
    $report.status = 'PASS'
} catch {
    $report.status = 'FAIL'
    $report.failure = $_.Exception.Message
} finally {
    $report | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath "$run/report.json"
    $summary = @("# THRUSTARC local pipeline", "", "Task: $Task", "Result: $($report.status)", "Godot: $godot", "Blender: $blender", "", "Completed tool steps: $($report.steps.Count)", "Logs: $run")
    if ($report.failure) { $summary += "Failure: $($report.failure)" }
    $summary += $report.manual_review
    $summary | Set-Content -LiteralPath "$run/SUMMARY.md"
    Write-Output "$($report.status): $Task. Report: $run/SUMMARY.md"
}
if ($report.status -ne 'PASS') { throw $report.failure }
