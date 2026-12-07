<#
.SYNOPSIS
  Acceptance test for the MSI (issue #18). Run elevated on a disposable
  Windows machine (CI runner):

  ./tools/packaging/windows/test_msi.ps1 -Msi dist/mydex-1.3.0-windows-x64.msi -Version 1.3.0 `
    -NextMsi dist/test/mydex-1.3.1-windows-x64.msi -NextVersion 1.3.1

  1. unattended install of N: program files, Start menu entry, "Installed apps" entry
  2. app starts from the installed location and creates its data folder
  3. personal data marker; upgrade to N+1 replaces N (one entry), data kept
  4. uninstall removes program files and shortcut, personal data stays
#>
param(
  [Parameter(Mandatory)] [string] $Msi,
  [Parameter(Mandatory)] [string] $Version,
  [Parameter(Mandatory)] [string] $NextMsi,
  [Parameter(Mandatory)] [string] $NextVersion
)
$ErrorActionPreference = 'Stop'
$installDir = Join-Path $env:ProgramFiles 'myDex'
$exe = Join-Path $installDir 'mydex_app.exe'
$shortcut = Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs\myDex.lnk'
$dataDir = Join-Path $env:APPDATA 'myDex\myDex\mydex'

function Step($m) { Write-Host "`n== $m" }
function Fail($m) { throw "FAILED: $m" }
function Invoke-Msi([string[]] $arguments, [string] $log) {
  # Start-Process joins the list with spaces: quote paths with spaces.
  $quoted = @($arguments + @('/qn', '/norestart', '/l*v', $log)) | ForEach-Object {
    if ($_ -match '\s') { '"' + $_ + '"' } else { $_ }
  }
  $p = Start-Process msiexec.exe -ArgumentList ($quoted -join ' ') -Wait -PassThru
  if ($p.ExitCode -ne 0) { Get-Content $log -Tail 60; Fail "msiexec $arguments exited with $($p.ExitCode)" }
}
function Get-Entries {
  $keys = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
          'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
  @(Get-ItemProperty $keys -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -eq 'myDex' })
}

Step "Install $Version (unattended)"
Invoke-Msi @('/i', (Resolve-Path $Msi).Path) "$env:RUNNER_TEMP\install.log"
if (-not (Test-Path $exe)) { Fail 'mydex_app.exe not installed' }
if (-not (Test-Path $shortcut)) { Fail 'Start menu shortcut missing' }
$entries = Get-Entries
if ($entries.Count -ne 1) { Fail "expected one 'Installed apps' entry, found $($entries.Count)" }
if ($entries[0].DisplayVersion -ne $Version) { Fail "DisplayVersion $($entries[0].DisplayVersion)" }

Step 'Start from the Start menu target'
$target = (New-Object -ComObject WScript.Shell).CreateShortcut($shortcut).TargetPath
if ($target -ne $exe) { Fail "shortcut points to $target" }
$app = Start-Process $target -PassThru
Start-Sleep -Seconds 15
if ($app.HasExited) { Fail "app exited with $($app.ExitCode)" }
Stop-Process -Id $app.Id -Force
if (-not (Test-Path $dataDir)) { Fail "no data folder at $dataDir" }

Step 'Personal data'
Set-Content -Path (Join-Path $dataDir 'upgrade-marker.txt') -Value 'keep me'

Step "Upgrade to $NextVersion"
Invoke-Msi @('/i', (Resolve-Path $NextMsi).Path) "$env:RUNNER_TEMP\upgrade.log"
$entries = Get-Entries
if ($entries.Count -ne 1) { Fail "expected one entry after upgrade, found $($entries.Count)" }
if ($entries[0].DisplayVersion -ne $NextVersion) { Fail "DisplayVersion $($entries[0].DisplayVersion) after upgrade" }
if (-not (Test-Path (Join-Path $dataDir 'upgrade-marker.txt'))) { Fail 'personal data lost on upgrade' }

Step 'Uninstall'
$code = $entries[0].PSChildName
Invoke-Msi @('/x', $code) "$env:RUNNER_TEMP\uninstall.log"
if (Test-Path $exe) { Fail 'program files left behind' }
if (Test-Path $shortcut) { Fail 'shortcut left behind' }
if ((Get-Entries).Count -ne 0) { Fail "'Installed apps' entry left behind" }
if (-not (Test-Path (Join-Path $dataDir 'upgrade-marker.txt'))) { Fail 'uninstall deleted personal data' }

Write-Host "`nOK: install, start, upgrade with data kept, clean uninstall."
