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

    # WScript.Shell cannot read names or targets outside the system code page.
    $shell = New-Object -ComObject Shell.Application

    Get-ChildItem -LiteralPath $Path -Recurse -Filter '*.lnk' -Force |
	ForEach-Object {

    $file = $_
    try {
        # The shell reports an unreadable file as an empty shortcut, so read it first.
        $bytes  = [System.IO.File]::ReadAllBytes($file.FullName)
        $entry  = $shell.NameSpace($file.DirectoryName).ParseName($file.Name)
        if ($null -eq $entry) { throw 'not readable' }
        $link   = $entry.GetLink
        $target = [string]$link.Path
        $item   = [string]$link.Target.Path
    }
    catch {
        Write-Host "Skipping unreadable shortcut: $($file.FullName)"
        return
    }

    if ([string]::IsNullOrWhiteSpace($target)) {
        # Store apps, Control Panel, web links and the like have no file path.
        # Bit 0 of the flags at offset 20 says that a target follows the 76-byte header.
        $hasTarget = $bytes.Length -gt 78 -and $bytes[0] -eq 0x4C -and ($bytes[20] -band 1)
        if ($hasTarget -or -not [string]::IsNullOrWhiteSpace($item)) {
            Write-Host "Skipping shortcut to a non-file target: $($file.FullName)"
            return
        }
        Write-Host "Removing invalid shortcut with empty target: $($file.FullName)"
        Remove-Item -LiteralPath $file.FullName -Force
        return
    }

    try {
        $exists = Test-Path -LiteralPath $target -ErrorAction Stop
        # Bit 9 of the flags marks a target with percent signs. Windows expands them even in a
        # real file name such as "a%OS%.txt", so a missing target proves nothing there, unless the
        # stored text is one variable that means the same for every user, followed by a plain path.
        # 32-bit PowerShell sees other folders under these names, so there it proves nothing either.
        if (-not $exists -and ($bytes[21] -band 2)) {
            $stored = '\x14\x03\0\0\x01\0\0\xA0(%(?:SystemRoot|windir|ProgramData|ProgramFiles|ProgramFiles\(x86\))%[^%\0]*)\0'
            if (-not [Environment]::Is64BitProcess -or
                [System.Text.Encoding]::GetEncoding(28591).GetString($bytes) -notmatch $stored -or
                [Environment]::ExpandEnvironmentVariables($Matches[1]) -ne $target) { throw 'ambiguous target' }
        }
        # On a network path an offline server looks like a missing file, so its folder must answer.
        $root      = if ($target.StartsWith('\\')) { [System.IO.Path]::GetDirectoryName($target) } else { [System.IO.Path]::GetPathRoot($target) }
        $reachable = $exists -or ($root -and (Test-Path -LiteralPath $root -ErrorAction Stop))
    }
    catch {
        Write-Host "Skipping shortcut whose target cannot be checked: $($file.FullName)"
        return
    }

    if (-not $reachable) {
        Write-Host "Skipping shortcut to an unavailable drive or share: $($file.FullName)"
    }
    elseif (-not $exists) {
        Write-Host "Removing broken shortcut: $($file.FullName)"
        Remove-Item -LiteralPath $file.FullName -Force
    }
    else {
        Write-Host "Valid shortcut: $($file.Name)"
    }
}
}

$directory = Read-Host "Enter path to scan"
Remove-BrokenShortcuts -Path $directory
