<#
.SYNOPSIS
  Builds the myDex MSI from a Flutter Windows release build.

.EXAMPLE
  ./tools/packaging/windows/build_msi.ps1 -Bundle apps/pokedex/build/windows/x64/runner/Release `
    -Version 1.3.0 -Out dist

  Needs the WiX Toolset 5 command line (`dotnet tool install --global wix --version 5.0.2`)
  and its UI extension (`wix extension add --global WixToolset.UI.wixext/5.0.2`).
  Prints the path of the MSI.
#>
param(
  [Parameter(Mandatory)] [string] $Bundle,
  [Parameter(Mandatory)] [string] $Version,
  [Parameter(Mandatory)] [string] $Out,
  [string] $Arch = 'x64',
  # Appended to the file name, e.g. "-unsigned".
  [string] $Suffix = ''
)
$ErrorActionPreference = 'Stop'
if ($Version -notmatch '^\d+\.\d+\.\d+$') { throw "Version must be X.Y.Z, got '$Version'" }
$here = $PSScriptRoot
$bundleDir = (Resolve-Path $Bundle).Path
if (-not (Test-Path (Join-Path $bundleDir 'mydex_app.exe'))) {
  throw "No mydex_app.exe in $bundleDir (run 'flutter build windows --release')"
}
New-Item -ItemType Directory -Force -Path $Out | Out-Null
$outDir = (Resolve-Path $Out).Path
$work = Join-Path ([IO.Path]::GetTempPath()) ("mydex-msi-" + [guid]::NewGuid())
New-Item -ItemType Directory -Path $work | Out-Null

try {
  # One component per file, directories mirrored below INSTALLFOLDER.
  $dirIds = @{ '' = 'INSTALLFOLDER' }
  $xml = New-Object Text.StringBuilder
  [void]$xml.AppendLine('<?xml version="1.0" encoding="utf-8"?>')
  [void]$xml.AppendLine('<Wix xmlns="http://wixtoolset.org/schemas/v4/wxs"><Fragment>')
  $dirs = Get-ChildItem -Path $bundleDir -Recurse -Directory | Sort-Object FullName
  [void]$xml.AppendLine('<DirectoryRef Id="INSTALLFOLDER">')
  function Add-Dirs([string] $parentRel) {
    $parentFull = if ($parentRel) { Join-Path $bundleDir $parentRel } else { $bundleDir }
    foreach ($d in Get-ChildItem -Path $parentFull -Directory | Sort-Object Name) {
      $rel = if ($parentRel) { "$parentRel\$($d.Name)" } else { $d.Name }
      $id = 'd' + [BitConverter]::ToString(
        [Security.Cryptography.SHA1]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($rel.ToLowerInvariant()))
      ).Replace('-', '').Substring(0, 30)
      $script:dirIds[$rel] = $id
      [void]$script:xml.AppendLine("<Directory Id=`"$id`" Name=`"$([Security.SecurityElement]::Escape($d.Name))`">")
      Add-Dirs $rel
      [void]$script:xml.AppendLine('</Directory>')
    }
  }
  Add-Dirs ''
  [void]$xml.AppendLine('</DirectoryRef>')
  [void]$xml.AppendLine('<ComponentGroup Id="BundleFiles">')
  foreach ($f in Get-ChildItem -Path $bundleDir -Recurse -File | Sort-Object FullName) {
    $relFile = $f.FullName.Substring($bundleDir.Length).TrimStart('\', '/')
    $relDir = Split-Path $relFile -Parent
    $dirId = $dirIds[$relDir]
    $src = [Security.SecurityElement]::Escape($f.FullName)
    [void]$xml.AppendLine("<Component Directory=`"$dirId`"><File Source=`"$src`" KeyPath=`"yes`" /></Component>")
  }
  [void]$xml.AppendLine('</ComponentGroup></Fragment></Wix>')
  $filesWxs = Join-Path $work 'Files.wxs'
  Set-Content -Path $filesWxs -Value $xml.ToString() -Encoding UTF8

  $icon = (Resolve-Path (Join-Path $here '..\..\..\apps\pokedex\windows\runner\resources\app_icon.ico')).Path
  $msi = Join-Path $outDir "mydex-$Version-windows-$Arch$Suffix.msi"
  & wix build -arch $Arch `
    -ext WixToolset.UI.wixext `
    -d "Version=$Version" -d "IconFile=$icon" -d "LicenseFile=$(Join-Path $here 'notice.rtf')" `
    -out $msi (Join-Path $here 'mydex.wxs') $filesWxs
  if ($LASTEXITCODE -ne 0) { throw "wix build failed ($LASTEXITCODE)" }
  Remove-Item -Force -ErrorAction SilentlyContinue ([IO.Path]::ChangeExtension($msi, '.wixpdb'))
  Write-Output $msi
}
finally {
  Remove-Item -Recurse -Force $work -ErrorAction SilentlyContinue
}
