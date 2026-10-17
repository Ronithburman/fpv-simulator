# PowerShell 7: no command-string evaluation, shell execution, or background jobs.
function Invoke-LocalTool {
    param([string]$Executable, [string[]]$Arguments, [string]$LogPrefix,
          [int]$TimeoutSeconds = 120, [string]$ExpectedText = '')
    $start = [Diagnostics.ProcessStartInfo]::new()
    $start.FileName = $Executable
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.WindowStyle = [Diagnostics.ProcessWindowStyle]::Hidden
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    foreach ($argument in $Arguments) { $start.ArgumentList.Add($argument) }
    $process = [Diagnostics.Process]::new()
    $process.StartInfo = $start
    $attempt = 0
    try {
        while ($true) {
            try { [void]$process.Start(); break }
            catch [ComponentModel.Win32Exception] {
                # Retry only pre-launch sharing/lock violations. Never retry a
                # started process, timeout, invalid spec, or failed validation.
                $code = $_.Exception.NativeErrorCode
                if ($code -notin @(32,33) -or $attempt -ge 2) { throw }
                $attempt++
                Add-Content "$LogPrefix.retries.log" "Transient launch error $code; retry $attempt of 2"
                Start-Sleep -Milliseconds (250 * $attempt)
            }
        }
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        $timedOut = -not $process.WaitForExit($TimeoutSeconds * 1000)
        if ($timedOut) { $process.Kill($true); $process.WaitForExit() }
        $outText = $stdout.GetAwaiter().GetResult()
        $errText = $stderr.GetAwaiter().GetResult()
        [IO.File]::WriteAllText("$LogPrefix.stdout.log", $outText)
        [IO.File]::WriteAllText("$LogPrefix.stderr.log", $errText)
        $combined = $outText + "`n" + $errText
        $warnings = @($combined -split '\r?\n' | Where-Object { $_ -match '(?i)warning' })
        [IO.File]::WriteAllLines("$LogPrefix.warnings.log", [string[]]$warnings)
        if ($timedOut) { throw "Timeout after ${TimeoutSeconds}s: $Executable (logs: $LogPrefix)" }
        if ($process.ExitCode -ne 0 -or $combined -match '(?m)(\bERROR\b|^\s*Error:|^Traceback \(most recent call last\))') {
            throw "Tool failed with exit $($process.ExitCode): $Executable (logs: $LogPrefix)"
        }
        if ($ExpectedText -and -not $combined.Contains($ExpectedText)) {
            throw "Missing success marker '$ExpectedText' (logs: $LogPrefix)"
        }
        return [pscustomobject]@{ executable=$Executable; arguments=$Arguments; exit_code=$process.ExitCode; retries=$attempt; warnings=$warnings; logs=$LogPrefix }
    } finally { $process.Dispose() }
}

function Find-LocalTool {
    param([string]$ExplicitPath, [string[]]$CommandNames, [string[]]$Candidates)
    if ($ExplicitPath) {
        if (-not (Test-Path -LiteralPath $ExplicitPath -PathType Leaf)) { throw "Executable not found: $ExplicitPath" }
        return (Resolve-Path -LiteralPath $ExplicitPath).Path
    }
    foreach ($name in $CommandNames) {
        $command = Get-Command $name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($command) { return $command.Source }
    }
    foreach ($candidate in $Candidates) {
        if (Test-Path -LiteralPath $candidate -PathType Leaf) { return (Resolve-Path -LiteralPath $candidate).Path }
    }
    throw "Required tool missing ($($CommandNames -join ', ')). Supply its executable path; no software will be installed."
}
