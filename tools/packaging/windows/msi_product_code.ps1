# Prints the ProductCode of an MSI ({GUID}).
#
#   ./tools/packaging/windows/msi_product_code.ps1 -Msi dist\mydex-1.3.0-windows-x64.msi
#
# WiX generates a new ProductCode for every build. WinGet needs it in the
# manifest to recognise the installed package again (upgrade, uninstall), so
# it is read from the MSI that was actually built.
param([Parameter(Mandatory)][string]$Msi)
$ErrorActionPreference = 'Stop'

$installer = New-Object -ComObject WindowsInstaller.Installer
function Call($obj, $name, $kind, $argv) {
  $obj.GetType().InvokeMember($name, $kind, $null, $obj, $argv)
}
$db = Call $installer 'OpenDatabase' 'InvokeMethod' @((Resolve-Path $Msi).Path, 0)
$view = Call $db 'OpenView' 'InvokeMethod' @("SELECT ``Value`` FROM ``Property`` WHERE ``Property``='ProductCode'")
Call $view 'Execute' 'InvokeMethod' $null | Out-Null
$record = Call $view 'Fetch' 'InvokeMethod' $null
if (-not $record) { throw "No ProductCode in $Msi" }
$code = Call $record 'StringData' 'GetProperty' @(1)
Call $view 'Close' 'InvokeMethod' $null | Out-Null
if ($code -notmatch '^\{[0-9A-F-]{36}\}$') { throw "Unexpected ProductCode '$code'" }
$code
