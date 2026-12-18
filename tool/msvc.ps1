# Dot-sourced by the packaging scripts. Needs a Visual Studio developer shell.

function Assert-MsvcEnvironment {
    if (-not (Get-Command cl -ErrorAction SilentlyContinue) -or -not $env:VCToolsRedistDir) {
        throw "The MSVC tools are not on PATH. Run this from a Visual Studio Developer PowerShell (Launch-VsDevShell.ps1 -Arch amd64 -HostArch amd64)."
    }
}

# The x64 redistributable folders of the active toolset, such as Microsoft.VC145.CRT.
function Get-MsvcRuntimeDirectories {
    Assert-MsvcEnvironment
    Get-ChildItem -LiteralPath (Join-Path $env:VCToolsRedistDir 'x64') -Directory |
        Where-Object { $_.Name -match '^Microsoft\.VC\d+\.(CRT|OpenMP)$' }
}

# Copies the C++ runtime DLLs that executables built with this toolset load, so the
# program runs on a machine without the Visual C++ Redistributable.
function Copy-MsvcRuntime([string]$Destination, [switch]$OpenMP) {
    New-Item -ItemType Directory -Force $Destination | Out-Null
    $patterns = @('vcruntime140*.dll', 'msvcp140*.dll')
    if ($OpenMP) { $patterns += 'vcomp140.dll' }
    foreach ($directory in Get-MsvcRuntimeDirectories) {
        foreach ($pattern in $patterns) {
            Get-ChildItem -LiteralPath $directory.FullName -Filter $pattern -File |
                Copy-Item -Destination $Destination -Force
        }
    }
}
