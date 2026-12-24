# Run: powershell -ExecutionPolicy Bypass -File windows.tests.ps1
# Works only on shortcuts it creates in its own temporary folder.
$ErrorActionPreference = 'Stop'
if (-not [Environment]::Is64BitProcess) { throw 'Run this in 64-bit PowerShell: the script removes less in 32-bit.' }
$dir = Join-Path ([System.IO.Path]::GetTempPath()) "shortcut-test-$([guid]::NewGuid())"
New-Item -ItemType Directory -Path $dir | Out-Null

try {
    Set-Content -LiteralPath "$dir\a%OS%.txt" -Value 'x'
    $gone = 'removed-app-for-test\app.exe'
    $keep = @{
        'variable, exists'    = '%windir%\System32\notepad.exe'
        'percent sign in name' = "$dir\a%OS%.txt"
        'per-user variable'   = "%APPDATA%\$gone"
        'two variables'       = "%ProgramData%\%USERNAME%\$gone"
    }
    $remove = @{
        'plain, gone'         = "$dir\gone.txt"
        'variable, gone'      = "%ProgramFiles%\$gone"
        'variable x86, gone'  = "%ProgramFiles(x86)%\$gone"
    }

    $shell = New-Object -ComObject WScript.Shell
    foreach ($set in $keep, $remove) {
        foreach ($name in $set.Keys) {
            $link = $shell.CreateShortcut("$dir\$name.lnk")
            $link.TargetPath = $set[$name]
            $link.Save()
        }
    }

    # Stands in for the prompt at the end of the script.
    function Read-Host { $dir }
    . "$PSScriptRoot\windows.ps1" 6>$null

    $left   = @(Get-ChildItem -LiteralPath $dir -Filter '*.lnk' | ForEach-Object BaseName | Sort-Object)
    $wanted = @($keep.Keys | Sort-Object)
    if (($left -join '|') -ne ($wanted -join '|')) {
        throw "Expected to keep: $($wanted -join '; '). Kept: $($left -join '; ')"
    }
    Write-Host 'Passed'
}
finally {
    Remove-Item -LiteralPath $dir -Recurse -Force
}
