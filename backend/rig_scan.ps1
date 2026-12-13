[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$ErrorActionPreference = "SilentlyContinue"

function Start-HiddenProcess([string]$exe, [string]$argLine) {
    if (-not $exe -or -not (Test-Path -LiteralPath $exe -PathType Leaf)) {
        return $null
    }
    try {
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = $exe
        $psi.Arguments = $argLine
        $psi.UseShellExecute = $false
        $psi.CreateNoWindow = $true
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError = $true
        $proc = [System.Diagnostics.Process]::Start($psi)
        if ($null -eq $proc) { return $null }
        return @{
            Proc = $proc
            OutTask = $proc.StandardOutput.ReadToEndAsync()
            ErrTask = $proc.StandardError.ReadToEndAsync()
        }
    } catch {
        return $null
    }
}

function Read-ProcessResult($handle, [int]$timeoutMs = 4000) {
    if ($null -eq $handle) {
        return @{ ok = $false; code = -1; out = ""; err = "" }
    }
    try {
        $exited = $handle.Proc.WaitForExit($timeoutMs)
        if (-not $exited) {
            try { $handle.Proc.Kill() } catch {}
            return @{ ok = $false; code = -1; out = ""; err = "timeout" }
        }
        [void]$handle.OutTask.Wait(1000)
        [void]$handle.ErrTask.Wait(1000)
        $outStr = [string]$handle.OutTask.Result
        $errStr = [string]$handle.ErrTask.Result
        $code = [int]$handle.Proc.ExitCode
        $handle.Proc.Dispose()
        return @{ ok = ($code -eq 0); code = $code; out = $outStr; err = $errStr }
    } catch {
        return @{ ok = $false; code = -1; out = ""; err = [string]$_.Exception.Message }
    }
}

$sys32 = Join-Path $env:SystemRoot "System32"
$nvSmi = Join-Path $sys32 "nvidia-smi.exe"
if (-not (Test-Path -LiteralPath $nvSmi -PathType Leaf)) {
    $nvCmd = Get-Command nvidia-smi.exe -ErrorAction SilentlyContinue
    if ($nvCmd) { $nvSmi = $nvCmd.Source } else { $nvSmi = "" }
}
$powerCfgExe = Join-Path $sys32 "powercfg.exe"
if (-not (Test-Path -LiteralPath $powerCfgExe -PathType Leaf)) {
    $powerCfgExe = "powercfg.exe"
}

# Launch external CLI queries in parallel
$hNvDriver = Start-HiddenProcess $nvSmi "--query-gpu=driver_version,pcie.link.gen.current,pcie.link.gen.max --format=csv,noheader"
$hNvMem    = Start-HiddenProcess $nvSmi "-q -d MEMORY"
$hPowerCfg = Start-HiddenProcess $powerCfgExe "/getactivescheme"

# Query Win32_PhysicalMemory ConfiguredClockSpeed on main thread while CLI procs run
$ramResult = @{ ok = $false; speeds = @(); minMt = 0; maxMt = 0; dimmCount = 0; source = "cim"; error = "" }
try {
    $dimms = @(Get-CimInstance -ClassName Win32_PhysicalMemory -ErrorAction Stop)
    $speeds = @()
    foreach ($d in $dimms) {
        $cap = 0
        try { $cap = [int64]$d.Capacity } catch {}
        $cs = 0
        try { $cs = [int]$d.ConfiguredClockSpeed } catch {}
        if ($cs -le 0) {
            try { $cs = [int]$d.Speed } catch {}
        }
        if (($cap -gt 0 -or $dimms.Count -gt 0) -and $cs -gt 0) {
            $speeds += $cs
        }
    }
    if ($speeds.Count -gt 0) {
        $m = $speeds | Measure-Object -Minimum -Maximum
        $ramResult = @{
            ok = $true
            speeds = $speeds
            minMt = [int]$m.Minimum
            maxMt = [int]$m.Maximum
            dimmCount = $speeds.Count
            source = "cim"
            error = ""
        }
    } else {
        $ramResult.error = "No physical memory speed reported"
    }
} catch {
    $ramResult.error = [string]$_.Exception.Message
}

# Collect nvidia-smi driver & PCIe link
$rNvDriver = Read-ProcessResult $hNvDriver 4000
$nvDriverResult = @{ ok = $false; driverVersion = ""; pcieCurrent = 0; pcieMax = 0; raw = ""; error = "" }
if ($rNvDriver.ok -and $rNvDriver.out) {
    $firstLine = ($rNvDriver.out -split "[\r\n]+" | Where-Object { $_.Trim() -ne "" } | Select-Object -First 1)
    if ($firstLine) {
        $parts = $firstLine -split ","
        if ($parts.Count -ge 3) {
            $drv = $parts[0].Trim()
            $cur = 0
            $max = 0
            [void][int]::TryParse($parts[1].Trim(), [ref]$cur)
            [void][int]::TryParse($parts[2].Trim(), [ref]$max)
            $nvDriverResult = @{
                ok = ($drv -ne "")
                driverVersion = $drv
                pcieCurrent = $cur
                pcieMax = $max
                raw = $firstLine.Trim()
                error = ""
            }
        }
    }
} else {
    $nvDriverResult.error = if ($nvSmi -eq "") { "nvidia-smi.exe not found" } else { "nvidia-smi query failed" }
}

# Collect ReBAR BAR1 aperture
$rNvMem = Read-ProcessResult $hNvMem 4000
$rebarResult = @{ ok = $false; bar1MiB = 0; source = "unavailable"; error = "" }
if ($rNvMem.ok -and $rNvMem.out) {
    if ($rNvMem.out -match "BAR1 Memory Usage[\s\S]*?Total\s*:\s*(\d+)\s*MiB") {
        $bar1 = [int]$Matches[1]
        if ($bar1 -gt 0) {
            $rebarResult = @{
                ok = $true
                bar1MiB = $bar1
                source = "nvidia-smi"
                error = ""
            }
        }
    }
}
if (-not $rebarResult.ok) {
    try {
        $maxWin = (Get-CimInstance -ClassName Win32_DeviceMemoryAddress -ErrorAction Stop | ForEach-Object {
            [math]::Round(($_.EndingAddress - $_.StartingAddress + 1) / 1048576)
        } | Measure-Object -Maximum).Maximum
        if ($maxWin -and [int]$maxWin -gt 0) {
            $rebarResult = @{
                ok = $true
                bar1MiB = [int]$maxWin
                source = "pci-resource"
                error = ""
            }
        }
    } catch {
        if (-not $rebarResult.error) { $rebarResult.error = [string]$_.Exception.Message }
    }
}

# Collect Power Plan
$rPower = Read-ProcessResult $hPowerCfg 4000
$powerResult = @{ ok = $false; guid = ""; name = ""; raw = ""; error = "" }
if ($rPower.ok -and $rPower.out) {
    $line = $rPower.out.Trim()
    $guid = ""
    $name = ""
    if ($line -match "([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})") {
        $guid = $Matches[1].ToLowerInvariant()
    }
    if ($line -match "\(([^)]+)\)") {
        $name = $Matches[1].Trim()
    }
    $powerResult = @{
        ok = ($guid -ne "" -or $name -ne "")
        guid = $guid
        name = $name
        raw = $line
        error = ""
    }
} else {
    $powerResult.error = "powercfg failed"
}

$payload = @{
    ram = $ramResult
    nvDriver = $nvDriverResult
    rebar = $rebarResult
    powerPlan = $powerResult
}

[Console]::Out.Write(($payload | ConvertTo-Json -Compress -Depth 4))
