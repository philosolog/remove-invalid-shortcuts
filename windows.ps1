function Remove-BrokenShortcuts {
    [CmdletBinding()]
    param (
        [Parameter(Mandatory)]
        [string]$Path
    )

    $Path = $Path.Trim('"').Trim()

    if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
        throw "Directory does not exist: $Path"
    }

    $shell = New-Object -ComObject WScript.Shell

    Get-ChildItem -LiteralPath $Path -Recurse -Filter '*.lnk' -Force |
	ForEach-Object {

    $shortcut = $shell.CreateShortcut($_.FullName)
    $target   = $shortcut.TargetPath

    if ([string]::IsNullOrWhiteSpace($target)) {
        Write-Host "Removing invalid shortcut with empty target: $($_.FullName)"
        Remove-Item $_.FullName -Force
        return
    }

    if (-not (Test-Path -LiteralPath $target)) {
        Write-Host "Removing broken shortcut: $($_.FullName)"
        Remove-Item $_.FullName -Force
    }
    else {
        Write-Host "Valid shortcut: $($_.Name)"
    }
}
}

$directory = Read-Host "Enter path to scan"
Remove-BrokenShortcuts -Path $directory
