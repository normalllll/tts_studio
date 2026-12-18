# Dot-sourced by the engine build and conversion scripts.

# The audio.cpp submodule, fetched on first use. A checkout at a commit other
# than the recorded one is used as it is, with a warning, so work in progress
# inside the submodule is never reset.
function Get-AudioCppSource([string]$studioDir) {
    $source = Join-Path $studioDir 'third_party/audio.cpp'
    if (-not (Test-Path -LiteralPath (Join-Path $source 'CMakeLists.txt'))) {
        git -C $studioDir submodule update --init third_party/audio.cpp
        if ($LASTEXITCODE) { throw "Cannot fetch the audio.cpp submodule" }
    }
    $status = git -C $studioDir submodule status third_party/audio.cpp
    if ($status -match '^\+') {
        Write-Warning "third_party/audio.cpp is not at the commit this repository records; using it as it is"
    }
    return (Resolve-Path -LiteralPath $source).Path
}
