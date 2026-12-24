#requires -Version 7
<#
.SYNOPSIS
Fails when an application package contains Python: scripts, an interpreter, or a script inside a program.

.EXAMPLE
./tool/check-package.ps1 build/package/work/package
#>
param([Parameter(Mandatory)][string]$Folder)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath $Folder).Path
$names = '\.(py|pyc|pyo|pyd|pyw|pyz|whl)$|^requirements.*\.txt$|^pythonw?\d*\.(exe|dll)$'
$source = [regex]::new('if __name__ ==|(?m)^import (sys|os|json|torch)\b', 'Compiled')
$found = [System.Collections.Generic.List[string]]::new()
foreach ($file in Get-ChildItem -LiteralPath $root -Recurse -File -Force) {
    $path = [IO.Path]::GetRelativePath($root, $file.FullName)
    if ($file.Name -match $names) { $found.Add($path); continue }
    # NVIDIA's libraries are large and come as they are.
    if ($file.Extension -notin '.exe', '.dll', '.so' -or $file.Name -like 'cublas*') { continue }
    if ($source.IsMatch([IO.File]::ReadAllText($file.FullName, [Text.Encoding]::Latin1))) {
        $found.Add("$path contains a Python script")
    }
}
if ($found.Count) { throw "The package contains Python:`n  $($found -join "`n  ")" }
Write-Host 'No Python in the package'
