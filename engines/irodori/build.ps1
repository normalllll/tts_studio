param(
    [switch]$Cuda,
    [string]$CudaArchitectures = "native",
    # CUDA Toolkit root; nvcc is taken from its bin folder.
    [string]$CudaRoot = $env:CUDA_PATH,
    [ValidateRange(1, 64)]
    [int]$Jobs = 8,
    # An audio.cpp tree to build from as it is, instead of the submodule.
    [string]$AudioCppDir,
    # Where to install the engine; defaults to bin/irodori under the repository.
    [string]$InstallDir,
    # Build the CPU kernels for generic x86-64 with AVX2 instead of for the build machine, so the binaries run on other machines.
    [switch]$PortableCpu
)

$ErrorActionPreference = "Stop"
$studioDir = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
. (Join-Path $PSScriptRoot '../audio-cpp.ps1')

$backend = if ($Cuda) { 'cuda' } else { 'cpu' }
# Portable builds keep their own build folder so a native build does not rebuild from scratch.
if ($PortableCpu) { $backend += '-portable' }
if ($AudioCppDir) {
    $source = (Resolve-Path -LiteralPath $AudioCppDir).Path
    $build = Join-Path $studioDir "build/irodori/$backend-local"
} else {
    $source = Get-AudioCppSource $studioDir
    $build = Join-Path $studioDir "build/irodori/$backend"
}

$enableCuda = if ($Cuda) { 'ON' } else { 'OFF' }
$install = if ($InstallDir) { [IO.Path]::GetFullPath($InstallDir, (Get-Location).ProviderPath) } else { Join-Path $studioDir 'bin/irodori' }
$options = @(
    '-DCMAKE_BUILD_TYPE=Release',
    '-DENGINE_ENABLE_VULKAN=OFF',
    "-DENGINE_ENABLE_CUDA=$enableCuda",
    "-DAUDIOCPP_SOURCE_DIR=$($source -replace '\\', '/')"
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
if ($LASTEXITCODE) { throw "Cannot configure the Irodori-TTS engine" }
cmake --build $build --target irodori --parallel $Jobs
if ($LASTEXITCODE) { throw "Cannot build the Irodori-TTS engine" }
cmake --install $build --prefix $install
if ($LASTEXITCODE) { throw "Cannot install the Irodori-TTS engine" }
