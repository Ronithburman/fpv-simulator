param([ValidateSet('Pass','Fail','SoftError','Timeout','Warning')][string]$Mode, [string]$Payload = '')
switch ($Mode) {
    'Pass' { Write-Output $Payload; Write-Output 'PASS: fixture' }
    'Fail' { [Console]::Error.WriteLine('intentional failure'); exit 7 }
    'SoftError' { Write-Output 'ERROR: intentional zero-exit diagnostic' }
    'Timeout' { Start-Sleep -Seconds 5 }
    'Warning' { Write-Output 'WARNING: intentional test warning'; Write-Output 'PASS: fixture' }
}
