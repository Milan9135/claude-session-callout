# Shared by speak.ps1 and settings.ps1: settings, voices and playback.

# Settings, logs and downloaded voices live in the plugin's data folder, which survives updates.
$dataDir = if ($env:CLAUDE_PLUGIN_DATA) { $env:CLAUDE_PLUGIN_DATA } else { Join-Path $env:TEMP 'session-callout-data' }
$configPath = Join-Path $dataDir 'config.json'
$engineExe = Join-Path $dataDir 'kokoro\engine\bin\sherpa-onnx-offline-tts.exe'
$kokoroModel = Join-Path $dataDir 'kokoro\model'

# Kokoro speaker numbers, from the kokoro-multi-lang-v1_0 model.
$kokoroVoices = [ordered]@{
    george = 26; daniel = 24; fable = 25; lewis = 27; emma = 21; alice = 20; isabella = 22; lily = 23
    heart = 3; bella = 2; nicole = 6; sarah = 9; nova = 7; sky = 10; alloy = 0; aoede = 1; jessica = 4; kore = 5; river = 8
    michael = 16; adam = 11; echo = 12; eric = 13; fenrir = 14; liam = 15; onyx = 17; puck = 18
}

function Write-ErrorLog([string]$Message) {
    try {
        [void](New-Item -ItemType Directory -Force $dataDir)
        "$(Get-Date -Format s) $Message" | Out-File (Join-Path $dataDir 'error.log') -Append -Encoding utf8
    } catch { }
}

function Get-Config([string]$Path = $configPath) {
    # Shipped defaults, overridden by whatever the user has set.
    $config = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\config.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    if (Test-Path -LiteralPath $Path) {
        try {
            $user = Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json
            foreach ($p in $user.PSObject.Properties) { $config | Add-Member -Force -NotePropertyName $p.Name -NotePropertyValue $p.Value }
        } catch { Write-ErrorLog "Ignoring broken config.json: $_" }
    }
    $config
}

function Save-Config($Config, [string]$Path = $configPath) {
    [void](New-Item -ItemType Directory -Force (Split-Path $Path))
    [IO.File]::WriteAllText($Path, (ConvertTo-Json -InputObject $Config -Depth 5))   # UTF-8, no BOM
}

function Get-ModelArguments([string]$Folder) {
    # Engine arguments for a sherpa-onnx voice folder (Kokoro or Piper/VITS). Throws if it isn't one.
    $onnx = Get-ChildItem -LiteralPath $Folder -Filter *.onnx -ErrorAction SilentlyContinue | Select-Object -First 1
    $tokens = Join-Path $Folder 'tokens.txt'
    if (-not $onnx) { throw 'This folder has no .onnx voice model in it.' }
    if (-not (Test-Path -LiteralPath $tokens)) { throw 'This model has no tokens.txt. It needs to be in sherpa-onnx format.' }
    $espeak = Join-Path $Folder 'espeak-ng-data'
    if (-not (Test-Path -LiteralPath $espeak)) { $espeak = Join-Path $kokoroModel 'espeak-ng-data' }
    $voices = Join-Path $Folder 'voices.bin'
    $kind = if (Test-Path -LiteralPath $voices) { 'kokoro' } else { 'vits' }
    "--$kind-model=$($onnx.FullName)", "--$kind-tokens=$tokens", "--$kind-data-dir=$espeak"
    if ($kind -eq 'kokoro') { "--kokoro-voices=$voices" }
}

function New-ModelAudio([string]$Text, $Config) {
    # Returns the path of a wav file, or nothing if the Windows voice should be used instead.
    $kind, $name = ([string]$Config.voice) -split ':', 2
    if ($kind -eq 'windows' -or -not (Test-Path -LiteralPath $engineExe)) { return }
    try {
        if ($kind -eq 'model') { $modelArgs = @(Get-ModelArguments $name) }
        else {
            $id = $kokoroVoices[$name]
            if ($null -eq $id) { $id = $kokoroVoices['george'] }
            $accent = if ($id -ge 20) { 'gb' } else { 'us' }
            $modelArgs = @(Get-ModelArguments $kokoroModel) + "--kokoro-lexicon=$kokoroModel\lexicon-$accent-en.txt" + "--sid=$id"
        }
        $speed = ([double]$Config.speed).ToString([Globalization.CultureInfo]::InvariantCulture)
        $wav = Join-Path $env:TEMP "session-callout-$PID.wav"
        # Quotes and backslashes can't appear in the text, so it always stays one argument.
        $safe = ($Text -replace '["\\]', ' ').TrimStart(' ', '-')
        $ErrorActionPreference = 'Continue'   # the engine logs to stderr even when it works
        & $engineExe @modelArgs '--num-threads=4' "--speed=$speed" "--output-filename=$wav" $safe *> $null
        if ($LASTEXITCODE -eq 0 -and (Test-Path -LiteralPath $wav)) { return $wav }
        throw "the engine stopped with exit code $LASTEXITCODE"
    } catch { Write-ErrorLog "Used the Windows voice because $($Config.voice) failed: $_" }
}

function Start-Speech([string]$Text, [string]$Wav, $Config) {
    if ($Wav) {
        Add-Type -AssemblyName PresentationCore
        $header = New-Object byte[] 44
        $fs = [IO.File]::OpenRead($Wav)
        try { [void]$fs.Read($header, 0, 44) } finally { $fs.Dispose() }
        $seconds = ((Get-Item -LiteralPath $Wav).Length - 44) / [BitConverter]::ToInt32($header, 28)
        $player = New-Object Windows.Media.MediaPlayer   # unlike SoundPlayer, it has a volume
        $player.Volume = $Config.volume / 100
        $player.Open([Uri]$Wav)
        $player.Play()
        Start-Sleep -Milliseconds ($seconds * 1000 + 700)
        $player.Close()
        return
    }
    Add-Type -AssemblyName System.Speech
    $synth = New-Object Speech.Synthesis.SpeechSynthesizer
    $kind, $name = ([string]$Config.voice) -split ':', 2
    if ($kind -ne 'windows') { $name = 'Microsoft Zira Desktop' }
    try { $synth.SelectVoice($name) } catch { }   # otherwise the system default voice
    # Windows speed runs from -10 (a third) to 10 (three times).
    $synth.Rate = [Math]::Max(-10, [Math]::Min(10, [int][Math]::Round(10 * [Math]::Log($Config.speed, 3))))
    $synth.Volume = $Config.volume
    $synth.Speak($Text)
    $synth.Dispose()
}
