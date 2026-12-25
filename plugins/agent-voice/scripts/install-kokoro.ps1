# Downloads the Kokoro natural voices (about 157 MB) into the plugin's data folder.
# Both files come from the sherpa-onnx project's GitHub releases and are checked
# against pinned SHA-256 hashes before anything is unpacked.
param([Parameter(Mandatory)][string]$DataDir)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'   # the progress bar makes downloads very slow
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$base = 'https://github.com/k2-fsa/sherpa-onnx/releases/download'
# Stay on 1.x: version 2.0 skips words missing from its dictionary and can't run Piper models.
$files = @(
    @{ Folder = 'model'; Url = "$base/tts-models/kokoro-int8-multi-lang-v1_0.tar.bz2"
       Hash = '72c347230107ef8a31098ec4d468a605244beef5f1ed00db97efa13518800653' }
    @{ Folder = 'engine'; Url = "$base/v1.13.8/sherpa-onnx-v1.13.8-win-x64-shared-MT-Release.tar.bz2"
       Hash = '6dffdc715a4465b989446a6105265d2cb345e7101591a17d35534b6758f6e8df' }
)

$target = Join-Path $DataDir 'kokoro'
$staging = Join-Path $DataDir 'kokoro-download'
if (Test-Path -LiteralPath $staging) { Remove-Item -LiteralPath $staging -Recurse -Force }

try {
    foreach ($f in $files) {
        $folder = Join-Path $staging $f.Folder
        [void](New-Item -ItemType Directory -Force $folder)
        $archive = "$folder.tar.bz2"
        Write-Output "Downloading $($f.Url)"
        Invoke-WebRequest -UseBasicParsing -Uri $f.Url -OutFile $archive
        if ((Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash -ne $f.Hash) {
            throw "Checksum mismatch for $($f.Url). Nothing was installed."
        }
        & "$env:SystemRoot\System32\tar.exe" -xjf $archive -C $folder --strip-components=1
        if ($LASTEXITCODE) { throw "Could not unpack $archive" }
        Remove-Item -LiteralPath $archive
    }
    if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Recurse -Force }
    Move-Item -LiteralPath $staging -Destination $target
    Write-Output "Installed. Announcements now use Kokoro."
} finally {
    if (Test-Path -LiteralPath $staging) { Remove-Item -LiteralPath $staging -Recurse -Force }
}
