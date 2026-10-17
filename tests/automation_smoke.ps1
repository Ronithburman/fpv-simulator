#requires -Version 7.0
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = Split-Path -Parent $PSScriptRoot
. "$root/tools/automation/process.ps1"
$run = Join-Path $root ('generated/automation/selftest-' + [Guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($run)
if (-not (Test-Path -LiteralPath "$root/generated/.gdignore")) { [IO.File]::WriteAllText("$root/generated/.gdignore", '') }
$pwsh = Join-Path $PSHOME 'pwsh.exe'
$fixture = "$root/tools/automation/process_fixture.ps1"
$checks = 0
function Expect-Failure([scriptblock]$Action, [string]$Message, [string]$Pattern) {
    $caught = $false
    try { & $Action | Out-Null } catch {
        if ($_.Exception.Message -notmatch $Pattern) { throw "Wrong failure for ${Message}: $($_.Exception.Message)" }
        $caught = $true
    }
    if (-not $caught) { throw "Expected failure: $Message" }
    $script:checks++
}
$payload = 'path with spaces & literal $value'
$result = Invoke-LocalTool $pwsh @('-NoProfile','-File',$fixture,'-Mode','Pass','-Payload',$payload) "$run/arguments" 10 'PASS: fixture'
if (-not (Get-Content "$run/arguments.stdout.log" -Raw).Contains($payload)) { throw 'Argument boundaries changed' }
$checks++
Expect-Failure { Invoke-LocalTool $pwsh @('-NoProfile','-File',$fixture,'-Mode','Fail') "$run/nonzero" 10 } 'Nonzero exit' 'Tool failed with exit 7'
Expect-Failure { Invoke-LocalTool $pwsh @('-NoProfile','-File',$fixture,'-Mode','SoftError') "$run/error" 10 } 'Error text with exit zero' 'Tool failed with exit 0'
Expect-Failure { Invoke-LocalTool $pwsh @('-NoProfile','-File',$fixture,'-Mode','Timeout') "$run/timeout" 1 } 'Timeout' 'Timeout after 1s'
Expect-Failure { Invoke-LocalTool $pwsh @('-NoProfile','-File',$fixture,'-Mode','Pass') "$run/marker" 10 'absent success marker' } 'Missing marker' 'Missing success marker'
$result = Invoke-LocalTool $pwsh @('-NoProfile','-File',$fixture,'-Mode','Warning') "$run/warning" 10 'PASS: fixture'
if ($result.warnings.Count -ne 1) { throw 'Warnings not collected' }
$checks++
Expect-Failure { Find-LocalTool "$run/missing.exe" @('missing-thrustarc-tool') @() } 'Missing executable' 'Executable not found'
Expect-Failure { & "$root/tools/dev.ps1" -Task Doctor -OutputDirectory '../outside-generated' } 'Output escape' 'OutputDirectory must be'
$invalidSpec = '{"asset_name":"invalid_gate","opening_width_m":-1,"opening_height_m":2.5,"beam_m":0.12,"foot_depth_m":0.6,"preview":false}'
[IO.File]::WriteAllText("$run/invalid.json", $invalidSpec)
Expect-Failure { & "$root/tools/dev.ps1" -Task Asset -Spec "$run/invalid.json" } 'Invalid specification' 'Invalid positive dimension'
"PASS: automation smoke tests ($checks checks). Logs: $run" | Tee-Object -FilePath "$run/SUMMARY.md"
