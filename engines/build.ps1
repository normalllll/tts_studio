<#
.SYNOPSIS
Builds every engine program and the libraries they share into one folder.

.DESCRIPTION
Run it from a Visual Studio Developer PowerShell with CMake, Ninja and git on PATH. A build with -Cuda
also runs on the CPU: without ggml-cuda.dll and the two cuBLAS files its output is the CPU version.
#>
param(
    [switch]$Cuda,
    [string]$CudaArchitectures = "native",
    # CUDA Toolkit root; nvcc is taken from its bin folder.
    [string]$CudaRoot = $env:CUDA_PATH,
    [ValidateRange(1, 64)]
    [int]$Jobs = 8,
    # An audio.cpp tree to build from as it is, instead of the submodule.
    [string]$AudioCppDir,
    # Where to install the programs; defaults to bin/engines under the repository.
    [string]$InstallDir,
    # Build the CPU kernels for generic x86-64 with AVX2 instead of for the build machine, so the binaries run on other machines.
    [switch]$PortableCpu
)

$ErrorActionPreference = "Stop"
$studioDir = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'audio-cpp.ps1')

# Puts a checkout of $repository at exactly $revision, never discarding local changes.
function Sync-Source([string]$path, [string]$repository, [string]$revision) {
    if (-not (Test-Path -LiteralPath (Join-Path $path '.git'))) {
        git clone --filter=blob:none --no-checkout $repository $path
        if ($LASTEXITCODE) { throw "Cannot clone $repository" }
    } elseif ((git -C $path rev-parse HEAD) -ne $revision) {
        $changes = git -C $path status --porcelain --untracked-files=no
        if ($LASTEXITCODE -or $changes) { throw "The checkout at $path has local changes; move it aside and build again" }
    }
    git -C $path cat-file -e "$revision^{commit}" 2>$null
    if ($LASTEXITCODE) {
        git -C $path fetch $repository $revision
        if ($LASTEXITCODE) { throw "Cannot fetch $revision from $repository" }
    }
    git -C $path checkout --quiet --detach $revision
    if ($LASTEXITCODE -or (git -C $path rev-parse HEAD) -ne $revision) {
        throw "Cannot check out $revision in $path"
    }
}

$backend = if ($Cuda) { 'cuda' } else { 'cpu' }
# Portable builds keep their own build folder so a native build does not rebuild from scratch.
if ($PortableCpu) { $backend += '-portable' }
if ($AudioCppDir) {
    $source = (Resolve-Path -LiteralPath $AudioCppDir).Path
    $backend += '-local'
} else {
    $source = Get-AudioCppSource $studioDir
}
$build = Join-Path $studioDir "build/engines/$backend"
$install = if ($InstallDir) { [IO.Path]::GetFullPath($InstallDir, (Get-Location).ProviderPath) } else { Join-Path $studioDir 'bin/engines' }

# libsoxr 0.1.3. audio.cpp loads soxr.dll at run time to resample reference audio.
$soxrSource = Join-Path $studioDir 'build/soxr/source'
$soxrBuild = Join-Path $studioDir 'build/soxr/build'
Sync-Source $soxrSource 'https://github.com/chirlu/soxr.git' '945b592b70470e29f917f4de89b4281fbbd540c0'
cmake -S $soxrSource -B $soxrBuild -G Ninja -DCMAKE_BUILD_TYPE=Release '-DCMAKE_POLICY_VERSION_MINIMUM=3.5' `
    -DBUILD_SHARED_LIBS=ON -DBUILD_TESTS=OFF -DBUILD_EXAMPLES=OFF -DWITH_OPENMP=OFF -DWITH_LSR_BINDINGS=OFF
if ($LASTEXITCODE) { throw "Cannot configure libsoxr" }
cmake --build $soxrBuild --target soxr --parallel $Jobs
if ($LASTEXITCODE) { throw "Cannot build libsoxr" }
$soxr = Get-ChildItem -LiteralPath $soxrBuild -Recurse -Filter soxr.dll | Select-Object -First 1
if (-not $soxr) { throw "The libsoxr build produced no soxr.dll" }

$options = @(
    '-DCMAKE_BUILD_TYPE=Release',
    '-DENGINE_ENABLE_VULKAN=OFF',
    "-DENGINE_ENABLE_CUDA=$($Cuda ? 'ON' : 'OFF')",
    "-DAUDIOCPP_SOURCE_DIR=$($source -replace '\\', '/')",
    "-DSTUDIO_SOXR_DLL=$($soxr.FullName -replace '\\', '/')"
)
if ($PortableCpu) { $options += '-DENGINE_ENABLE_NATIVE_CPU=OFF' }
if ($Cuda) {
    $nvcc = if ($CudaRoot) { Join-Path $CudaRoot 'bin/nvcc.exe' }
    if (-not $nvcc -or -not (Test-Path -LiteralPath $nvcc)) {
        throw "No CUDA Toolkit: pass -CudaRoot or set CUDA_PATH to a folder with bin/nvcc.exe"
    }
    $root = (Resolve-Path -LiteralPath $CudaRoot).Path
    $options += "-DCMAKE_CUDA_ARCHITECTURES=$CudaArchitectures"
    $options += "-DCMAKE_CUDA_COMPILER=$((Join-Path $root 'bin/nvcc.exe') -replace '\\', '/')"
    $options += "-DCUDAToolkit_ROOT=$($root -replace '\\', '/')"
}
cmake -S $PSScriptRoot -B $build -G Ninja @options
if ($LASTEXITCODE) { throw "Cannot configure the engines" }
cmake --build $build --parallel $Jobs
if ($LASTEXITCODE) { throw "Cannot build the engines" }
# A CPU build leaves no CUDA library of an earlier build behind, which its programs would not accept.
if (-not $Cuda) {
    foreach ($pattern in 'ggml-cuda.dll', 'cublas64_*.dll', 'cublasLt64_*.dll') {
        Remove-Item -Path (Join-Path $install $pattern) -ErrorAction SilentlyContinue
    }
}
cmake --install $build --prefix $install
if ($LASTEXITCODE) { throw "Cannot install the engines" }
foreach ($program in Get-ChildItem -LiteralPath $install -Filter *.exe) {
    & $program.FullName --check-libraries | Out-Null
    if ($LASTEXITCODE) { throw "$($program.Name) does not accept the libraries in $install" }
}
