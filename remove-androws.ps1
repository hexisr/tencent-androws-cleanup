#Requires -RunAsAdministrator
<#
.SYNOPSIS
  Remove Tencent Androws (腾讯移动应用引擎) and its U校园 app data.

.DESCRIPTION
  Deletes Androws processes, services, Appx packages, registry keys, install files
  and shortcuts. Review the script before running and back up the registry.

.PARAMETER InstallRoot
  Folder that contains Androws and AndrowsData. Default: D:\Program Files\Tencent

.PARAMETER Force
  Skip the interactive confirmation prompt.

.EXAMPLE
  .\remove-androws.ps1 -InstallRoot "D:\Program Files\Tencent"
#>
[CmdletBinding()]
param(
    [string]$InstallRoot = 'D:\Program Files\Tencent',
    [switch]$Force
)

$ErrorActionPreference = 'Continue'
$root = $PSScriptRoot
$log  = Join-Path $PSScriptRoot 'remove-androws.log'
if (Test-Path $log) { Remove-Item $log -Force }
function Log([string]$m) {
    Add-Content -LiteralPath $log -Value ("{0}  {1}" -f (Get-Date -Format 'HH:mm:ss'), $m) -Encoding UTF8
}
$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$isAdmin = (New-Object Security.Principal.WindowsPrincipal($id)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
Log "START user=$($id.Name) admin=$isAdmin"
if (-not $Force) {
    Write-Host ''
    Write-Host 'This will remove Tencent Androws, its services/registry keys, and U校园 data.' -ForegroundColor Yellow
    Write-Host 'Review the script and back up the registry first.' -ForegroundColor Yellow
    $answer = Read-Host 'Type YES to continue'
    if ($answer -cne 'YES') { Log 'cancelled'; exit 0 }
}

# ---------- 1. kill Androws processes ----------
Log "--- step 1: kill processes ---"
$names = 'Androws','AndrowsSvr','AndrowsStore','AndrowsVm','AndrowsBox','AndrowsAssistant',
         'AndrowsAssistantToast','AndrowsLauncher','AndrowsUpdate','AndrowsP2P','AndrowsDlSvr',
         'AndrowsVfs','AndrowsXyAcc','AndrowsFG','AndrowsInstaller',
         'PCyybContextMenuApp','PCyybContextMenuHost'
foreach ($n in $names) {
    $p = Get-Process -Name $n -ErrorAction SilentlyContinue
    if ($p) { $p | Stop-Process -Force -ErrorAction SilentlyContinue; Log "killed $n x$($p.Count)" }
}
Start-Sleep -Milliseconds 1000

# ---------- 2. stop + delete services (AndrowsSvr, ABoxSup driver) ----------
Log "--- step 2: services ---"
foreach ($s in 'AndrowsSvr','ABoxSup') {
    $o = (& sc.exe stop $s 2>&1 | Out-String).Trim() -replace '\s+',' '
    Log "stop $s => $o"
}
Start-Sleep -Seconds 2
foreach ($s in 'AndrowsSvr','ABoxSup') {
    $o = (& sc.exe delete $s 2>&1 | Out-String).Trim() -replace '\s+',' '
    Log "delete $s => $o"
}

# ---------- 3. remove AppX packages (应用宝右键菜单插件) ----------
Log "--- step 3: appx packages ---"
try {
    $pkgs = Get-AppxPackage -AllUsers -ErrorAction Stop | Where-Object { $_.Name -match 'PCyyb|Androws' }
    if (-not $pkgs) { Log "no appx packages matched" }
    foreach ($pkg in $pkgs) {
        Log "appx found: $($pkg.Name) $($pkg.Version)"
        try { Remove-AppxPackage -Package $pkg.PackageFullName -AllUsers -ErrorAction Stop; Log "  removed $($pkg.Name)" }
        catch { Log "  remove failed $($pkg.Name): $($_.Exception.Message)" }
    }
    $prov = Get-AppxProvisionedPackage -Online -ErrorAction Stop | Where-Object { $_.DisplayName -match 'PCyyb|Androws' }
    foreach ($p in $prov) {
        Log "provisioned: $($p.DisplayName)"
        try { Remove-AppxProvisionedPackage -Online -PackageName $p.PackageName -ErrorAction Stop; Log "  unprovisioned" }
        catch { Log "  unprovision failed: $($_.Exception.Message)" }
    }
} catch { Log "appx query failed: $($_.Exception.Message)" }

# ---------- 4. registry ----------
Log "--- step 4: registry ---"
$regKeys = @(
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Androws-ms',
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\cn.unipus.ucampus.student',
    'HKLM:\SOFTWARE\Tencent\Androws',
    'HKLM:\SOFTWARE\WOW6432Node\Tencent\Androws',
    'HKCU:\Software\Tencent\Androws',
    'HKLM:\SOFTWARE\Classes\.apk',
    'HKLM:\SOFTWARE\Classes\Androws.apk',
    'HKCU:\Software\Classes\.apk',
    'HKCU:\Software\Classes\Androws.apk',
    'HKCU:\Software\Classes\Applications\Androws.exe',
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\Androws.exe'
)
foreach ($k in $regKeys) {
    if (Test-Path $k) {
        try { Remove-Item $k -Recurse -Force -ErrorAction Stop; Log "removed reg $k" }
        catch { Log "FAILED reg $k : $($_.Exception.Message)" }
    } else { Log "absent reg $k" }
}

# ---------- 5. files / folders ----------
Log "--- step 5: files ---"
$targets = @(
    (Join-Path $InstallRoot 'Androws'),
    (Join-Path $InstallRoot 'AndrowsData'),
    "$env:APPDATA\Tencent\Androws",
    'C:\ProgramData\Microsoft\Windows\Start Menu\Programs\U校园.lnk',
    "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\U校园.lnk",
    "$env:PUBLIC\Desktop\U校园.lnk",
    "$env:USERPROFILE\Desktop\U校园.lnk",
    "$env:APPDATA\Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar\U校园.lnk"
)
$failed = @()
foreach ($t in $targets) {
    if (Test-Path -LiteralPath $t) {
        for ($try = 1; $try -le 3; $try++) {
            try { Remove-Item -LiteralPath $t -Recurse -Force -ErrorAction Stop; Log "deleted $t (try $try)"; break }
            catch {
                if ($try -eq 3) { Log "FAILED delete $t : $($_.Exception.Message)"; $failed += $t }
                else { Start-Sleep -Seconds 2 }
            }
        }
    } else { Log "absent $t" }
}

# ---------- 6. schedule reboot-delete for leftovers ----------
if ($failed.Count -gt 0) {
    Log "--- step 6: pending reboot deletes ---"
    $key = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager'
    $cur = @((Get-ItemProperty $key -Name PendingFileRenameOperations -ErrorAction SilentlyContinue).PendingFileRenameOperations) | Where-Object { $_ }
    foreach ($f in $failed) { $cur += "\??\$f", "" }
    Set-ItemProperty $key -Name PendingFileRenameOperations -Value ([string[]]$cur) -Type MultiString
    Log "scheduled $($failed.Count) path(s) for delete on reboot"
}

# ---------- 7. empty parent folder ----------
$parent = $InstallRoot
if (Test-Path $parent) {
    $left = Get-ChildItem $parent -Force -ErrorAction SilentlyContinue
    if (-not $left) { Remove-Item $parent -Force -ErrorAction SilentlyContinue; Log "removed empty $parent" }
    else { Log "kept $parent (still has: $($left.Name -join ', '))" }
}

# ---------- 8. verify ----------
Log "--- step 7: verify ---"
$checks = @(
    (Join-Path $InstallRoot 'Androws'),
    (Join-Path $InstallRoot 'AndrowsData'),
    "$env:APPDATA\Tencent\Androws",
    'C:\ProgramData\Microsoft\Windows\Start Menu\Programs\U校园.lnk',
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Androws-ms',
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\cn.unipus.ucampus.student',
    'HKLM:\SOFTWARE\Tencent\Androws',
    'HKCU:\Software\Tencent\Androws',
    'HKLM:\SOFTWARE\Classes\Androws.apk',
    'HKCU:\Software\Classes\Androws.apk'
)
$resid = 0
foreach ($c in $checks) { if (Test-Path $c) { Log "RESIDUAL: $c"; $resid++ } }
foreach ($s in 'AndrowsSvr','ABoxSup') {
    $q = (& sc.exe query $s 2>&1 | Out-String)
    if ($q -notmatch '1060') { Log "RESIDUAL service: $s"; $resid++ }
}
$procs = Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -match '^Androws|^PCyyb' }
if ($procs) { Log "RESIDUAL processes: $($procs.ProcessName -join ', ')"; $resid++ }
Log "DONE residual_count=$resid"
