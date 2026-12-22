# Wrap the local HAP in a Windows-only DevEco preview window (no game logic).
param(
  [string] $Hap = "$PSScriptRoot\..\..\entry\build\default\outputs\default\entry-default-unsigned.hap",
  [string] $OutputDirectory = "$PSScriptRoot\..\..\artifacts"
)
$ErrorActionPreference = 'Stop'
$compiler = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
$package = (Resolve-Path -LiteralPath $Hap).Path
$folder = New-Item -ItemType Directory -Force -Path $OutputDirectory
$target = Join-Path $folder.FullName 'Tide2048-Preview.exe'

& $compiler /nologo /target:winexe /platform:x64 /codepage:65001 /optimize+ "/out:$target" `
  /reference:System.IO.Compression.dll /reference:System.IO.Compression.FileSystem.dll `
  "/win32icon:$PSScriptRoot\TidePreview.ico" "/resource:$package,game.hap" "$PSScriptRoot\TidePreview.cs"
if ($LASTEXITCODE -ne 0) { throw "Failed to compile TidePreview.cs: $LASTEXITCODE" }
Write-Output $target
