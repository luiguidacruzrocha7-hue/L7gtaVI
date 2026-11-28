param(
    [switch]$Check,
    [ValidateRange(1, 8)]
    [int]$Jobs = 2
)

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
if (-not (Test-Path -LiteralPath (Join-Path $root 'engine\victory.exe')) -and
    (Test-Path -LiteralPath (Join-Path $root '..\engine\victory.exe'))) {
    $root = (Resolve-Path -LiteralPath (Join-Path $root '..')).Path
}

$configPath = Join-Path $root 'launcher-config.json'
$config = $null
if (Test-Path -LiteralPath $configPath) {
    $config = Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json
}

function Resolve-RequiredPath {
    param([string]$Value, [string]$Prompt, [ValidateSet('Leaf', 'Container')][string]$Kind)
    $candidate = $Value
    while ($true) {
        if ([string]::IsNullOrWhiteSpace($candidate)) {
            $candidate = Read-Host $Prompt
        }
        if ([string]::IsNullOrWhiteSpace($candidate)) {
            throw "Caminho nao informado: $Prompt"
        }
        $candidate = [Environment]::ExpandEnvironmentVariables($candidate.Trim().Trim('"'))
        if (-not [IO.Path]::IsPathRooted($candidate)) {
            $candidate = Join-Path $root $candidate
        }
        $valid = if ($Kind -eq 'Leaf') {
            Test-Path -LiteralPath $candidate -PathType Leaf
        } else {
            Test-Path -LiteralPath $candidate -PathType Container
        }
        if ($valid) {
            return (Resolve-Path -LiteralPath $candidate).Path
        }
        Write-Host "Nao encontrei: $candidate"
        $candidate = ''
    }
}

$engineDefault = Join-Path $root 'engine\victory.exe'
$cacheDefault = Join-Path $root 'data\shader-cache'
$dataDefault = Join-Path $root 'data\perfil'
$engineValue = [string]$config.EngineExe
if (([string]::IsNullOrWhiteSpace($engineValue) -or -not (Test-Path -LiteralPath $engineValue -PathType Leaf)) -and
    (Test-Path -LiteralPath $engineDefault -PathType Leaf)) { $engineValue = $engineDefault }
$cacheValue = [string]$config.CacheDir
if (([string]::IsNullOrWhiteSpace($cacheValue) -or -not (Test-Path -LiteralPath $cacheValue -PathType Container)) -and
    (Test-Path -LiteralPath $cacheDefault -PathType Container)) { $cacheValue = $cacheDefault }
$dataValue = [string]$config.DataDir
if (([string]::IsNullOrWhiteSpace($dataValue) -or -not (Test-Path -LiteralPath $dataValue -PathType Container)) -and
    (Test-Path -LiteralPath $dataDefault -PathType Container)) { $dataValue = $dataDefault }
$engine = Resolve-RequiredPath $engineValue 'Caminho do victory.exe' Leaf
$game = Resolve-RequiredPath ([string]$config.GameExe) 'Caminho de game_scarlett_master.exe' Leaf
$cache = Resolve-RequiredPath $cacheValue 'Caminho da pasta de cache VICTORY_CACHE_DIR' Container
$data = Resolve-RequiredPath $dataValue 'Caminho da pasta de perfil VICTORY_DATA_DIR' Container

$logsDir = Join-Path $root 'logs'
New-Item -ItemType Directory -Force -Path $logsDir | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$script:LogPath = Join-Path $logsDir "prepare-pipelines-$stamp.log"
Set-Content -LiteralPath $script:LogPath -Value "VIctory pipeline warm-up | $((Get-Date).ToString('s'))" -Encoding UTF8

function Write-Log {
    param([string]$Message)
    Write-Host $Message
    Add-Content -LiteralPath $script:LogPath -Value $Message -Encoding UTF8
}

try {
    if ($Jobs -gt [Environment]::ProcessorCount) {
        throw "--jobs $Jobs excede os $([Environment]::ProcessorCount) processadores logicos disponiveis."
    }
    $gameName = [IO.Path]::GetFileName($game)
    if ($gameName -ine 'game_scarlett_master.exe') {
        throw "O executavel configurado nao e game_scarlett_master.exe: $game"
    }
    if (Get-Process -Name 'victory', 'game_scarlett_master' -ErrorAction SilentlyContinue) {
        throw 'Feche o jogo e qualquer processo victory.exe antes de preparar pipelines.'
    }

    $pipelineDir = Join-Path $cache 'pipelines'
    $recordFiles = @(
        (Join-Path $pipelineDir 'known-pipelines.bin'),
        (Join-Path $pipelineDir 'known-shaders.bin'),
        (Join-Path $pipelineDir 'early-pipelines.txt')
    )
    $missing = @($recordFiles | Where-Object { -not (Test-Path -LiteralPath $_ -PathType Leaf) })
    if ($missing.Count -gt 0) {
        throw "Faltam registros de pipelines/shaders: $($missing -join ', '). Inicie o jogo pelo launcher com VICTORY_PIPELINE_BOOK=1, percorra as areas que quer aquecer, feche o jogo normalmente e rode este BAT novamente."
    }
    $empty = @($recordFiles | Where-Object { (Get-Item -LiteralPath $_).Length -le 0 })
    if ($empty.Count -gt 0) {
        throw "Registros vazios: $($empty -join ', '). Gere-os executando o jogo pelo launcher com VICTORY_PIPELINE_BOOK=1, percorra as areas desejadas e saia normalmente."
    }
    $earlyCount = @(
        Get-Content -LiteralPath (Join-Path $pipelineDir 'early-pipelines.txt') |
            Where-Object { $_.Trim().Length -gt 0 -and -not $_.Trim().StartsWith('#') }
    ).Count
    if ($earlyCount -eq 0) {
        throw 'early-pipelines.txt nao tem entradas usadas. Rode o jogo com VICTORY_PIPELINE_BOOK=1 e encerre normalmente para registrar pipelines.'
    }

    $presets = @(
        [pscustomobject]@{ DisplayMode = '1920x1080'; RenderScale = '0.5';    Sharpen = '0.65'; Upscaler = '1' },
        [pscustomobject]@{ DisplayMode = '1920x1080'; RenderScale = '0.6667'; Sharpen = '0.45'; Upscaler = '1' },
        [pscustomobject]@{ DisplayMode = '1920x1080'; RenderScale = '0.4';    Sharpen = '0.75'; Upscaler = '1' },
        [pscustomobject]@{ DisplayMode = '1920x1080'; RenderScale = '1.0';    Sharpen = '0.25'; Upscaler = '1' }
    )
    $presetIndex = 0
    if ($null -ne $config.PresetIndex) { $presetIndex = [int]$config.PresetIndex }
    $preset = $presets[[Math]::Max(0, [Math]::Min($presets.Count - 1, $presetIndex))]
    $envMap = [ordered]@{}
    $streamCachePath = [string]$config.StreamCacheDir
    if (-not [string]::IsNullOrWhiteSpace($streamCachePath)) {
        $streamCachePath = [Environment]::ExpandEnvironmentVariables($streamCachePath.Trim().Trim('"'))
        if (-not [IO.Path]::IsPathRooted($streamCachePath)) { $streamCachePath = Join-Path $root $streamCachePath }
        $streamCachePath = [IO.Path]::GetFullPath($streamCachePath)
    }
    $envMap['VICTORY_GAME_DIR'] = Split-Path -Parent $game
    $envMap['VICTORY_DATA_DIR'] = $data
    $envMap['VICTORY_CACHE_DIR'] = $cache
    if ([int]$config.StreamCacheGb -gt 0 -and -not [string]::IsNullOrWhiteSpace($streamCachePath)) {
        $envMap['VICTORY_DSTORAGE_CACHE_DIR'] = $streamCachePath
        $envMap['VICTORY_DSTORAGE_CACHE_MB'] = ([int]$config.StreamCacheGb * 1024).ToString([Globalization.CultureInfo]::InvariantCulture)
        $envMap['VICTORY_DSTORAGE_RAM_CACHE_MB'] = '64'
        $envMap['VICTORY_DSTORAGE_IO_CONCURRENCY'] = '4'
        $envMap['VICTORY_DSTORAGE_ELEVATOR'] = '1'
    }
    $envMap['VICTORY_DISPLAY_MODE'] = $preset.DisplayMode
    $envMap['VICTORY_RENDER_SCALE'] = $preset.RenderScale
    $envMap['VICTORY_OWN_UPSCALER'] = $preset.Upscaler
    $envMap['VICTORY_SHARPEN'] = $preset.Sharpen
    if ([int]$config.FpsMax -gt 0) { $envMap['VICTORY_FPS_MAX'] = ([int]$config.FpsMax).ToString([Globalization.CultureInfo]::InvariantCulture) }
    $envMap['VICTORY_PANEL'] = if ($config.ShowPanel) { '1' } else { '0' }
    $envMap['VICTORY_LOG'] = if ($config.LogLevel) { [string]$config.LogLevel } else { 'warn' }
    if ($config.FrameGen) { $envMap['VICTORY_FRAMEGEN'] = '1' }

    $envMap['VICTORY_AMBIENT'] = '0.9'
    $envMap['VICTORY_AMBIENT_AIR'] = '1.5'
    $envMap['VICTORY_AMBIENT_MOST'] = '2'
    $envMap['VICTORY_AMBIENT_REFLECT'] = '1'
    $envMap['VICTORY_AMBIENT_FIREFLY'] = '1'
    $envMap['VICTORY_NAN_SCRUB'] = '1'
    $envMap['VICTORY_D3D12_BACKGROUND'] = '0'
    $envMap['VICTORY_PICKED_WRITES'] = '1'
    $envMap['VICTORY_FETCH_CHECK'] = '1'
    $envMap['VICTORY_PLACED_ORDER'] = '1'
    $envMap['VICTORY_ASK_EARLY'] = '2'
    $envMap['VICTORY_BVH_MISS'] = '1'
    $envMap['VICTORY_CARD_AWAKE'] = '1'
    $envMap['VICTORY_CARD_BUFFERS_MB'] = ([int]$config.CardBuffersMb).ToString([Globalization.CultureInfo]::InvariantCulture)
    $envMap['VICTORY_CARD_BUFFERS_MIN_KB'] = '64'
    $envMap['VICTORY_CARD_REHASH_RUNS'] = '1'
    $envMap['VICTORY_CARD_ROOM_FOR_TARGETS_MB'] = '1792'
    $envMap['VICTORY_CARD_STEPS'] = '2'
    $envMap['VICTORY_DYNAMIC_SLOTS'] = '524288'
    $envMap['VICTORY_INDIRECT_BATCH'] = '2'
    $envMap['VICTORY_INDIRECT_WINDOW'] = '1'
    $envMap['VICTORY_JOIN_COPIES'] = '1'
    $envMap['VICTORY_JOIN_PARTS'] = '8'
    $envMap['VICTORY_LEVELS_ON_DEMAND'] = '0'
    $envMap['VICTORY_MAP_THREADS'] = '1'
    $envMap['VICTORY_POOL_FULLEST'] = '1'
    $envMap['VICTORY_PRESSURE_CLEAR_MB'] = ([int]$config.PressureFreeMb * 2).ToString([Globalization.CultureInfo]::InvariantCulture)
    $envMap['VICTORY_PRESSURE_FREE_MB'] = ([int]$config.PressureFreeMb).ToString([Globalization.CultureInfo]::InvariantCulture)
    $envMap['VICTORY_RELAY'] = '2'
    $envMap['VICTORY_RELAY_COPY'] = '1'
    $envMap['VICTORY_RIPE_BLOCKS'] = '4'
    $envMap['VICTORY_SHOW_AFTER'] = '1'
    $rtSkipPath = [string]$config.RtSkipFile
    if (-not [string]::IsNullOrWhiteSpace($rtSkipPath)) {
        $rtSkipPath = [Environment]::ExpandEnvironmentVariables($rtSkipPath.Trim().Trim('"'))
        if (-not [IO.Path]::IsPathRooted($rtSkipPath)) { $rtSkipPath = Join-Path $root $rtSkipPath }
        $rtSkipPath = [IO.Path]::GetFullPath($rtSkipPath)
    }
    if (-not [string]::IsNullOrWhiteSpace($rtSkipPath) -and (Test-Path -LiteralPath $rtSkipPath)) {
        $envMap['VICTORY_SKIP_PIPELINES'] = '@' + $rtSkipPath.Replace('\', '/')
    }
    $envMap['VICTORY_TEXTURE_MAX'] = ([int]$config.TextureMax).ToString([Globalization.CultureInfo]::InvariantCulture)
    $envMap['VICTORY_TEXTURE_NO_WAIT'] = '1'
    $envMap['VICTORY_TEXTURE_RAM_GUARD'] = '1'
    $envMap['VICTORY_TEXTURE_STAGE_MB'] = '384'
    $envMap['VICTORY_THIN'] = '1'
    $envMap['VICTORY_UPLOAD_AHEAD'] = '1'
    $envMap['VICTORY_VRAM_RESERVE'] = 'max'
    $envMap['VICTORY_WAVE_WIDE_DIGESTS'] = '7099a57fded142613b44f410463d6be6'
    $envMap['VICTORY_WIDE_BACK'] = '1'
    $envMap['VICTORY_WIDE_THREADS'] = ([int]$config.WideThreads).ToString([Globalization.CultureInfo]::InvariantCulture)
    $envMap['VICTORY_WINDOWS_BAR_MB'] = '1024'
    if ($config.AntiStutterExtra) {
        $envMap['VICTORY_RECHECK_SOON'] = '0'
        $envMap['VICTORY_LAND_SKIP'] = '1'
    }
    foreach ($line in ([string]$config.ExtraEnvLines -split "`r?`n")) {
        $trimmed = $line.Trim()
        if (-not $trimmed -or $trimmed.StartsWith('#') -or $trimmed.StartsWith(';')) { continue }
        $at = $trimmed.IndexOf('=')
        if ($at -gt 0) { $envMap[$trimmed.Substring(0, $at).Trim()] = $trimmed.Substring($at + 1).Trim() }
    }
    # This setting is forced by the updated launcher so a run records new pipelines.
    $envMap['VICTORY_PIPELINE_BOOK'] = '1'
    foreach ($key in $envMap.Keys) {
        [Environment]::SetEnvironmentVariable([string]$key, [string]$envMap[$key], 'Process')
    }
    Set-Location -LiteralPath (Split-Path -Parent $engine)

    $cpuName = (Get-ItemProperty 'HKLM:\HARDWARE\DESCRIPTION\System\CentralProcessor\0').ProcessorNameString.Trim()
    $logical = [Environment]::ProcessorCount
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class PipelineMemoryProbe {
    [StructLayout(LayoutKind.Sequential)] public struct MEMORYSTATUSEX {
        public uint dwLength, dwMemoryLoad;
        public ulong ullTotalPhys, ullAvailPhys, ullTotalPageFile, ullAvailPageFile;
        public ulong ullTotalVirtual, ullAvailVirtual, ullAvailExtendedVirtual;
    }
    [DllImport("kernel32.dll", CharSet=CharSet.Auto, SetLastError=true)]
    public static extern bool GlobalMemoryStatusEx(ref MEMORYSTATUSEX state);
}
'@
    $memory = New-Object PipelineMemoryProbe+MEMORYSTATUSEX
    $memory.dwLength = [Runtime.InteropServices.Marshal]::SizeOf($memory)
    if (-not [PipelineMemoryProbe]::GlobalMemoryStatusEx([ref]$memory)) { throw 'Nao foi possivel consultar a RAM.' }

    Write-Log '--- Ambiente ---'
    Write-Log "CPU: $cpuName | processadores logicos: $logical"
    Write-Log ('RAM: {0:N1} GiB total | {1:N1} GiB livre' -f ($memory.ullTotalPhys / 1GB), ($memory.ullAvailPhys / 1GB))
    Write-Log "GPU/driver pelo VIctory:"
    $gpuOutput = @(& $engine gpu 2>&1)
    $gpuExit = $LASTEXITCODE
    foreach ($line in $gpuOutput) { Write-Log ([string]$line) }
    if ($gpuExit -ne 0 -or -not ($gpuOutput -match '^device=ok$')) { throw 'O comando victory gpu nao confirmou um dispositivo D3D12 utilizavel.' }
    $drivers = @(Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\*' -ErrorAction SilentlyContinue | Where-Object { $_.DriverDesc })
    foreach ($driver in $drivers) {
        Write-Log ("Driver: {0} | {1} | versao {2} | data {3}" -f $driver.DriverDesc, $driver.ProviderName, $driver.DriverVersion, $driver.DriverDate)
    }
    Write-Log "Engine: $engine"
    Write-Log "Jogo: $game"
    Write-Log "Cache: $cache"
    Write-Log "Workers: $Jobs"
    Write-Log "early-pipelines.txt entradas: $earlyCount"
    foreach ($file in $recordFiles) {
        Write-Log ("Registro: {0} ({1:N0} bytes)" -f (Split-Path -Leaf $file), (Get-Item -LiteralPath $file).Length)
    }

    $generalHelp = @(& $engine --help 2>&1)
    $generalExit = $LASTEXITCODE
    if ($generalExit -ne 0 -or -not ($generalHelp -match '^  warm\s')) {
        throw 'Este victory.exe nao oferece o subcomando warm.'
    }
    $warmHelp = @(& $engine warm --help 2>&1)
    $warmHelpExit = $LASTEXITCODE
    if ($warmHelpExit -ne 0 -or -not ($warmHelp -match '--used') -or -not ($warmHelp -match '--jobs')) {
        throw 'Esta versao nao oferece victory warm --used --jobs N; nao vou usar um comando aproximado.'
    }
    Write-Log 'Comando confirmado: victory.exe warm --used --jobs N'
    Write-Log "Cache local da GPU/driver atual; o host valida a biblioteca por adaptador e driver."

    if ($Check) {
        Write-Log '--check aprovado: caminhos, registros, GPU e sintaxe validados; nenhuma compilacao iniciada.'
        exit 0
    }

    if (Get-Process -Name 'victory', 'game_scarlett_master' -ErrorAction SilentlyContinue) {
        throw 'O jogo ou victory.exe foi iniciado durante a validacao. Feche-o e tente novamente.'
    }
    Write-Log 'Iniciando aquecimento; progresso e saida serao gravados neste log.'
    $warmOutput = New-Object 'System.Collections.Generic.List[string]'
    & $engine warm --used --jobs $Jobs 2>&1 | ForEach-Object {
        $line = [string]$_
        Write-Host $line
        Add-Content -LiteralPath $script:LogPath -Value $line -Encoding UTF8
        $warmOutput.Add($line)
    }
    $warmExit = $LASTEXITCODE
    $warmLog = $warmOutput.ToArray()
    $doneFile = Join-Path $pipelineDir 'warm-done.txt'
    $badFile = Join-Path $pipelineDir 'warm-bad.txt'
    $slowFile = Join-Path $pipelineDir 'slow-pipelines.txt'
    $doneCount = 0
    if (Test-Path -LiteralPath $doneFile -PathType Leaf) {
        $doneCount = @((Get-Content -LiteralPath $doneFile | Where-Object { $_.Trim() })).Count
        Write-Log "Registro warm-done.txt: $doneCount entradas concluidas."
    }
    $badEntries = @()
    if (Test-Path -LiteralPath $badFile -PathType Leaf) {
        $badEntries = @(Get-Content -LiteralPath $badFile | Where-Object { $_.Trim() })
        Write-Log "Registro warm-bad.txt: $($badEntries.Count) entradas recusadas/falhas."
    }
    if (Test-Path -LiteralPath $slowFile -PathType Leaf) {
        $slowCount = @((Get-Content -LiteralPath $slowFile | Where-Object { $_.Trim() })).Count
        Write-Log "Registro slow-pipelines.txt: $slowCount entradas lentas (informativo)."
    }
    $positiveSummary = @($warmLog | Where-Object {
        $_ -match '(?i)\b[1-9][0-9,]*\s+to make\b' -or
        $_ -match '(?i)\b[1-9][0-9,]*\s+made\s+in\b' -or
        $_ -match '(?i)\b[1-9][0-9,]*\s+(pipelines?\s+)?(prepared|compiled|built|created)\b'
    })
    if ($warmExit -ne 0) { throw "victory warm terminou com codigo $warmExit. Consulte $script:LogPath" }
    if ($positiveSummary.Count -eq 0 -and $doneCount -eq 0) { throw "O comando terminou sem confirmar pipelines para preparar; zero nao sera tratado como sucesso. Consulte $script:LogPath" }
    if ($warmLog -match '(?i)pipelines?\s+matched\s+0\s+of\s+\d+' -or
        $warmLog -match '(?im)^\s*0\s+(pipelines?\s+)?(prepared|compiled|built|created)\b' -or
        $warmLog -match '(?i)\b0\s+to make\b') {
        throw "O aquecimento nao confirmou pipelines efetivamente preparados (o lote pode estar vazio ou todos podem ja estar no cache). Zero nao sera tratado como sucesso. Consulte $script:LogPath"
    }
    $issues = @($warmLog | Where-Object { $_ -match '(?i)\b[1-9][0-9,]*\s+bad\b|refused|rejected|skipped:|failed' })
    if ($badEntries.Count -gt 0) { $issues += $badEntries }
    if ($issues.Count -gt 0) {
        Write-Log 'Falhas/recusas informadas pelo VIctory:'
        foreach ($issue in $issues) { Write-Log ([string]$issue) }
        throw "O VIctory relatou falhas ou recusas durante o aquecimento. Consulte $script:LogPath"
    } else {
        Write-Log 'Nenhuma recusa/falha de pipeline apareceu no resumo do comando.'
    }
    Write-Log "Aquecimento concluido; consulte o resumo e as recusas em $script:LogPath"
    exit 0
}
catch {
    $message = $_.Exception.Message
    Write-Host "FALHA: $message" -ForegroundColor Red
    if ($script:LogPath) { Add-Content -LiteralPath $script:LogPath -Value "FALHA: $message" -Encoding UTF8 }
    exit 1
}
