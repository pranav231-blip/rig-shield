[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$ErrorActionPreference = "SilentlyContinue"

$targets = @{
    msiafterburner = @("MSIAfterburner.exe")
    rtss           = @("RTSS.exe")
}

$found = @{}

function Try-SetResult([string]$id, [string]$exePath) {
    if ($found.ContainsKey($id)) { return }
    if (-not $exePath) { return }
    $clean = $exePath.Trim().Trim('"')
    if ($clean -and (Test-Path -LiteralPath $clean -PathType Leaf)) {
        $found[$id] = @{ exe = $clean }
    }
}

# 1. Running processes
foreach ($proc in (Get-Process)) {
    $p = $proc.Path
    if (-not $p) { continue }
    $leaf = [System.IO.Path]::GetFileName($p)
    foreach ($k in $targets.Keys) {
        if (-not $found.ContainsKey($k) -and ($targets[$k] -contains $leaf)) {
            Try-SetResult $k $p
        }
    }
}

# 2. App Paths
foreach ($root in @(
    "HKCU:\Software\Microsoft\Windows\CurrentVersion\App Paths",
    "HKLM:\Software\Microsoft\Windows\CurrentVersion\App Paths"
)) {
    foreach ($k in $targets.Keys) {
        if ($found.ContainsKey($k)) { continue }
        foreach ($exeName in $targets[$k]) {
            $regKey = Join-Path $root $exeName
            if (Test-Path $regKey) {
                $val = (Get-ItemProperty -Path $regKey).'(default)'
                if ($val) { Try-SetResult $k $val }
            }
        }
    }
}

# 3. Uninstall entries
$uninstallRoots = @(
    "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*",
    "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*",
    "HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*"
)
foreach ($u in (Get-ItemProperty -Path $uninstallRoots)) {
    $icon = [string]$u.DisplayIcon
    $loc = [string]$u.InstallLocation
    foreach ($k in $targets.Keys) {
        if ($found.ContainsKey($k)) { continue }
        foreach ($exeName in $targets[$k]) {
            if ($icon -and $icon -match [regex]::Escape($exeName)) {
                $candidate = ($icon -split ',')[0].Trim().Trim('"')
                Try-SetResult $k $candidate
            }
            if (-not $found.ContainsKey($k) -and $loc -and (Test-Path -LiteralPath $loc -PathType Container)) {
                Try-SetResult $k (Join-Path $loc $exeName)
            }
        }
    }
}

# 4. Start Menu shortcuts
$wsh = $null
try { $wsh = New-Object -ComObject WScript.Shell } catch {}
if ($wsh) {
    foreach ($smDir in @(
        (Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs"),
        (Join-Path $env:ProgramData "Microsoft\Windows\Start Menu\Programs")
    )) {
        if (-not (Test-Path -LiteralPath $smDir)) { continue }
        foreach ($lnk in (Get-ChildItem -LiteralPath $smDir -Filter "*.lnk" -Recurse)) {
            try {
                $sc = $wsh.CreateShortcut($lnk.FullName)
                $tp = [string]$sc.TargetPath
                if (-not $tp) { continue }
                $leaf = [System.IO.Path]::GetFileName($tp)
                foreach ($k in $targets.Keys) {
                    if (-not $found.ContainsKey($k) -and ($targets[$k] -contains $leaf)) {
                        Try-SetResult $k $tp
                    }
                }
            } catch {}
        }
    }
}

[Console]::Out.Write(($found | ConvertTo-Json -Compress))
