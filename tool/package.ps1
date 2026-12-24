#requires -Version 7
<#
.SYNOPSIS
Builds the portable Windows packages and the model converter package.

.DESCRIPTION
Run it from a Visual Studio Developer PowerShell with Flutter, Rust, CMake, Ninja and git on PATH
(and the CUDA Toolkit for -Variant all). It writes
  tts-studio-<version>-windows-x64-cuda.zip      (-Variant all)
  tts-studio-<version>-windows-x64-cpu.zip
  tts-studio-convert-<version>-windows-x64.zip
to -OutDir. Both application packages come from one build: the CPU package is the CUDA package
without ggml-cuda.dll and the two cuBLAS files. They are built without the Jianying injector.
The engines are built for generic x86-64 with AVX2 so the packages run on other machines.
With -ReleaseTag the application packages are uploaded to the existing draft release of that tag, after
checking that HEAD is the tag's commit, the tracked files are unmodified and the tag matches the
pubspec version.

.EXAMPLE
D:\VisualStudio\IDE\Common7\Tools\Launch-VsDevShell.ps1 -Arch amd64 -HostArch amd64
./tool/package.ps1 -Variant cpu
#>
param(
    [Parameter(Mandatory)]
    [ValidateSet('cpu', 'all')]
    [string]$Variant,
    # x.y.z; defaults to the version in pubspec.yaml.
    [string]$Version,
    [string]$OutDir = 'build/package',
    # all: the GPU architectures to compile for.
    [string]$CudaArchitectures = '75;80;86;89;120',
    # all: the CUDA Toolkit root.
    [string]$CudaRoot = $env:CUDA_PATH,
    [ValidateRange(1, 64)]
    [int]$Jobs = 8,
    # Interpreter that runs tool/convert/package.py; any Python 3.10 or newer.
    [string]$Python,
    # Keep the staging folder next to the archives.
    [switch]$KeepStaging,
    # Upload the application packages to the existing GitHub release with this tag (v<version>).
    # Needs a clean checkout of the tag and a signed-in gh.
    [string]$ReleaseTag
)

$ErrorActionPreference = 'Stop'
$studioDir = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'msvc.ps1')

function Invoke-Native([string]$description) {
    & $args[0] @($args | Select-Object -Skip 1)
    if ($LASTEXITCODE) { throw "$description failed with exit code $LASTEXITCODE" }
}

if (-not $Version) {
    $match = Select-String -LiteralPath (Join-Path $studioDir 'pubspec.yaml') -Pattern '^version:\s*(\d+\.\d+\.\d+)'
    if (-not $match) { throw 'Cannot read the version from pubspec.yaml; pass -Version' }
    $Version = $match.Matches[0].Groups[1].Value
}
$fullVersion = (Select-String -LiteralPath (Join-Path $studioDir 'pubspec.yaml') -Pattern '^version:\s*(\S+)').Matches[0].Groups[1].Value
if ($Version -notmatch '^\d+\.\d+\.\d+$') { throw "-Version must look like 0.1.0, not '$Version'" }

# The release checks run before anything is built.
if ($ReleaseTag) {
    if ($ReleaseTag -ne "v$fullVersion") { throw "-ReleaseTag $ReleaseTag does not match the pubspec version v$fullVersion" }
    $tagCommit = git -C $studioDir rev-parse --verify --quiet "$ReleaseTag^{commit}"
    if ($LASTEXITCODE -or -not $tagCommit) { throw "The tag $ReleaseTag does not exist in this checkout" }
    $head = git -C $studioDir rev-parse HEAD
    if ($head -ne $tagCommit) { throw "HEAD is not the commit of $ReleaseTag; check out the tag first" }
    $changes = git -C $studioDir status --porcelain --untracked-files=no
    if ($changes) { throw "The working tree has changes to tracked files; use a clean checkout of $ReleaseTag" }
    gh release view $ReleaseTag --json tagName | Out-Null
    if ($LASTEXITCODE) { throw "No GitHub release exists for $ReleaseTag, or gh is not signed in; the draft release is created by CI when the tag is pushed" }
}
Assert-MsvcEnvironment
if ($Variant -eq 'all') {
    if (-not $CudaRoot -or -not (Test-Path -LiteralPath (Join-Path $CudaRoot 'bin/nvcc.exe'))) {
        throw 'No CUDA Toolkit: pass -CudaRoot or set CUDA_PATH to a folder with bin/nvcc.exe'
    }
}
if (-not $Python) {
    foreach ($candidate in 'python', 'python3', 'py') {
        $command = Get-Command $candidate -ErrorAction SilentlyContinue
        if (-not $command) { continue }
        & $command.Source -c 'import sys; sys.exit(sys.version_info < (3, 10))' 2>$null
        if ($LASTEXITCODE -eq 0) { $Python = $command.Source; break }
    }
    if (-not $Python) { throw 'No Python 3.10 or newer found; pass -Python' }
}

$OutDir = [IO.Path]::GetFullPath($OutDir, (Get-Location).ProviderPath)
$work = Join-Path $OutDir 'work'
$stage = Join-Path $work 'package'
if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force }
New-Item -ItemType Directory -Force $stage | Out-Null

# Flutter application, built without the Jianying injector.
$noInjector = Join-Path $studioDir '.dart_tool/no-jianying-injector'
$hookCache = Join-Path $studioDir '.dart_tool/hooks_runner/shared/tts_studio'
New-Item -ItemType Directory -Force (Split-Path $noInjector) | Out-Null
New-Item -ItemType File -Force $noInjector | Out-Null
Push-Location $studioDir
try {
    # The native-assets hook is cached without regard to this marker.
    if (Test-Path -LiteralPath $hookCache) { Remove-Item -LiteralPath $hookCache -Recurse -Force }
    $env:JIANYING_NATIVE_DIR = Split-Path $noInjector
    Invoke-Native 'flutter build windows' flutter build windows --release
    # The headless server and the MCP server.
    Invoke-Native 'cargo build' cargo build --release --locked --bin studio-server --bin studio-mcp --manifest-path rust/Cargo.toml
} finally {
    Pop-Location
    Remove-Item -LiteralPath $noInjector -Force -ErrorAction SilentlyContinue
    Remove-Item Env:JIANYING_NATIVE_DIR -ErrorAction SilentlyContinue
    if (Test-Path -LiteralPath $hookCache) { Remove-Item -LiteralPath $hookCache -Recurse -Force }
}

# Engines. irodori-v5 runs the irodori program.
$engineDir = Join-Path $stage 'bin/engines'
$engineOptions = @{ PortableCpu = $true; Jobs = $Jobs }
if ($Variant -eq 'all') {
    $engineOptions += @{ Cuda = $true; CudaArchitectures = $CudaArchitectures; CudaRoot = $CudaRoot }
}
& (Join-Path $studioDir 'engines/build.ps1') -InstallDir $engineDir @engineOptions

# Model converter, in the layout of its own package.
$converterBuild = Join-Path $work 'converter-build'
Invoke-Native 'build.py' $Python (Join-Path $studioDir 'tool/convert/build.py') $converterBuild --jobs $Jobs
Invoke-Native 'package.py' $Python (Join-Path $studioDir 'tool/convert/package.py') `
    --converter-dir $converterBuild --version $Version --platform windows-x64 --out $OutDir
$converterZip = Join-Path $OutDir "tts-studio-convert-$Version-windows-x64.zip"
$converterExtract = Join-Path $work 'converter'
Expand-Archive -LiteralPath $converterZip -DestinationPath $converterExtract
New-Item -ItemType Directory -Force (Join-Path $stage 'tool') | Out-Null
Move-Item -LiteralPath (Get-ChildItem -LiteralPath $converterExtract -Directory | Select-Object -First 1).FullName `
    -Destination (Join-Path $stage 'tool/convert')

# Assemble the rest of the package.
$release = Join-Path $studioDir 'build/windows/x64/runner/Release'
Copy-Item -Path (Join-Path $release '*') -Destination $stage -Recurse -Force
# dartjni.dll comes from the Android-only JNI plugin of shared_preferences and imports jvm.dll,
# which a Windows machine without Java lacks. Nothing on Windows loads it.
Remove-Item -LiteralPath (Join-Path $stage 'dartjni.dll') -ErrorAction SilentlyContinue
foreach ($program in 'studio-server.exe', 'studio-mcp.exe') {
    Copy-Item -LiteralPath (Join-Path $studioDir "rust/target/release/$program") -Destination $stage
}
foreach ($directory in Get-ChildItem -LiteralPath (Join-Path $studioDir 'engines') -Directory) {
    $manifest = Join-Path $directory.FullName 'engine.json'
    if (-not (Test-Path -LiteralPath $manifest)) { continue }
    $target = Join-Path $stage "engines/$($directory.Name)"
    New-Item -ItemType Directory -Force $target | Out-Null
    Copy-Item -LiteralPath $manifest, (Join-Path $directory.FullName 'params.json') -Destination $target
}
Copy-Item -LiteralPath (Join-Path $studioDir 'sdk/python') -Destination (Join-Path $stage 'sdk/python') -Recurse
Get-ChildItem -LiteralPath (Join-Path $stage 'sdk') -Recurse -Force -Directory -Filter __pycache__ |
    Remove-Item -Recurse -Force
foreach ($document in 'README.md', 'README_zh.md') {
    $path = Join-Path $studioDir $document
    if (Test-Path -LiteralPath $path) { Copy-Item -LiteralPath $path -Destination $stage }
}
# Relative links from the README files resolve into docs/.
Copy-Item -LiteralPath (Join-Path $studioDir 'docs') -Destination (Join-Path $stage 'docs') -Recurse
New-Item -ItemType Directory -Force (Join-Path $stage 'models'), (Join-Path $stage 'library') | Out-Null

# The C++ runtime travels with the program, so it runs without the Redistributable installed.
$runtimeFolders = @($stage) + @(Get-ChildItem -LiteralPath (Join-Path $stage 'bin') -Directory | ForEach-Object FullName)
foreach ($folder in $runtimeFolders) { Copy-MsvcRuntime $folder }

# Installing Irodori-TTS models in the application runs the converter's writer.
if (-not (Test-Path -LiteralPath (Join-Path $stage 'tool/convert/audiocpp_gguf.exe'))) {
    throw 'The package lacks tool/convert/audiocpp_gguf.exe'
}

# Every dependency of every executable and library must sit beside it; only Windows itself and the
# NVIDIA driver may be missing.
function Get-Dependents([string]$file) {
    $lines = dumpbin /dependents $file 2>&1
    if ($LASTEXITCODE) { return $null }
    $lines | ForEach-Object { if ($_ -match '^\s+(\S+\.dll)\s*$') { $Matches[1] } }
}
$system32 = Join-Path $env:windir 'System32'
# Loaded from the system folder only when the Redistributable is installed, so they are not system DLLs here.
$redistributable = '^(vcruntime|msvcp|vcomp|concrt|vccorlib|mfc|atl)\d'
$openMpRuntime = Get-MsvcRuntimeDirectories | Where-Object Name -Match 'OpenMP$' |
    ForEach-Object { Get-ChildItem -LiteralPath $_.FullName -Filter vcomp140.dll } | Select-Object -First 1
$problems = [System.Collections.Generic.List[string]]::new()
foreach ($file in Get-ChildItem -LiteralPath $stage -Recurse -File | Where-Object { $_.Extension -in '.exe', '.dll' }) {
    $dependents = Get-Dependents $file.FullName
    if ($null -eq $dependents) { continue }
    foreach ($dependent in $dependents) {
        $local = Join-Path $file.DirectoryName $dependent
        if (Test-Path -LiteralPath $local) { continue }
        if ($dependent -ieq 'vcomp140.dll' -and $openMpRuntime) {
            Copy-Item -LiteralPath $openMpRuntime.FullName -Destination $file.DirectoryName
            continue
        }
        if ($dependent -match '^(api|ext)-ms-win-' -or $dependent -ieq 'nvcuda.dll') { continue }
        if ($dependent -notmatch $redistributable -and (Test-Path -LiteralPath (Join-Path $system32 $dependent))) { continue }
        $problems.Add("$($file.FullName.Substring($stage.Length + 1)) needs $dependent")
    }
}
if ($problems.Count) {
    throw "Missing dependencies:`n  $($problems -join "`n  ")"
}
Write-Host 'Dependency check passed'

# Every engine starts a program of the package.
foreach ($manifest in Get-ChildItem -Path (Join-Path $stage 'engines/*/engine.json')) {
    $command = (Get-Content -LiteralPath $manifest.FullName -Raw | ConvertFrom-Json).launch.command
    $program = $command.Replace('${studio_dir}', $stage)
    if (-not (Test-Path -LiteralPath $program)) { throw "The package lacks $command of $($manifest.Directory.Name)" }
}

# The programs verify that the library files are complete and of their own build, and name the package
# those make up. Then the staging folder is archived with a single top folder; empty folders are kept.
Add-Type -AssemblyName System.IO.Compression.FileSystem
function New-Package([string]$kind) {
    foreach ($program in Get-ChildItem -LiteralPath $engineDir -Filter *.exe) {
        $found = & $program.FullName --check-libraries
        if ($LASTEXITCODE -or $found -ne $kind) {
            throw "$($program.Name) does not find the libraries of the $kind package: $found"
        }
    }
    $name = "tts-studio-$Version-windows-x64-$kind"
    $folder = Join-Path $work $name
    $archive = Join-Path $OutDir "$name.zip"
    if (Test-Path -LiteralPath $archive) { Remove-Item -LiteralPath $archive -Force }
    Move-Item -LiteralPath $stage -Destination $folder
    [IO.Compression.ZipFile]::CreateFromDirectory($folder, $archive, [IO.Compression.CompressionLevel]::Optimal, $true)
    Move-Item -LiteralPath $folder -Destination $stage
    $size = (Get-Item -LiteralPath $archive).Length
    Write-Host ("{0}: {1:N1} MiB" -f $archive, ($size / 1MB))
    if ($size -ge 2GB) { throw "$archive is larger than 2 GiB, the limit for a GitHub release asset" }
    $archive
}
$archives = @()
if ($Variant -eq 'all') {
    $archives += New-Package 'cuda'
    foreach ($pattern in 'ggml-cuda.dll', 'cublas64_*.dll', 'cublasLt64_*.dll') {
        Remove-Item -Path (Join-Path $engineDir $pattern)
    }
}
$archives += New-Package 'cpu'
if (-not $KeepStaging) { Remove-Item -LiteralPath $work -Recurse -Force }

if ($ReleaseTag) {
    Invoke-Native 'gh release upload' gh release upload $ReleaseTag @archives --clobber
    Write-Host "Uploaded $($archives | Split-Path -Leaf | Join-String -Separator ' and ') to the release $ReleaseTag"
}
