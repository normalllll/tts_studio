# Enters the Visual Studio x64 developer environment in the current PowerShell process.
# Finds the newest Visual Studio with the C++ tools through vswhere, so it works on
# GitHub-hosted runners and on machines with Visual Studio in a custom location.
#
# usage: . ./tool/ci/vs-shell.ps1
$ErrorActionPreference = 'Stop'
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/vswhere.exe'
if (-not (Test-Path -LiteralPath $vswhere)) { throw "vswhere.exe not found at $vswhere; install Visual Studio with the C++ workload" }
$installation = & $vswhere -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if ($LASTEXITCODE -or -not $installation) { throw 'No Visual Studio with the C++ x64 tools found' }
$launcher = Join-Path $installation 'Common7/Tools/Launch-VsDevShell.ps1'
if (-not (Test-Path -LiteralPath $launcher)) { throw "Missing $launcher" }
& $launcher -Arch amd64 -HostArch amd64 -SkipAutomaticLocation | Out-Null
if (-not (Get-Command cl -ErrorAction SilentlyContinue)) { throw "cl.exe is not on PATH after entering the developer shell of $installation" }
Write-Host "Visual Studio developer shell: $installation"
