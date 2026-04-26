param(
    [string]$DownloadLink = "https://github.com/JosuePadillaUnivalle/ZetaCore/releases/latest/download/zetacore.zip",
    [string]$PluginName = "zetacore"
)

$Host.UI.RawUI.WindowTitle = "ZetaCore Installer"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$ProgressPreference = 'SilentlyContinue'
Add-Type -AssemblyName System.IO.Compression.FileSystem

function Log {
    param(
        [string]$Prefix,
        [string]$Message,
        [string]$Color = "White"
    )
    Write-Host "[ZetaCore] $Prefix $Message" -ForegroundColor $Color
}

function Get-SteamPath {
    $registryPaths = @(
        "HKLM:\SOFTWARE\WOW6432Node\Valve\Steam",
        "HKLM:\SOFTWARE\Valve\Steam",
        "HKCU:\SOFTWARE\Valve\Steam"
    )
    foreach ($regPath in $registryPaths) {
        try {
            if (Test-Path $regPath) {
                $props = Get-ItemProperty -Path $regPath -ErrorAction Stop
                if ($props.InstallPath -and (Test-Path (Join-Path $props.InstallPath "steam.exe"))) {
                    return $props.InstallPath
                }
                if ($props.SteamPath -and (Test-Path (Join-Path $props.SteamPath "steam.exe"))) {
                    return $props.SteamPath
                }
            }
        } catch {}
    }
    return $null
}

function Ensure-EnabledInExtConfig {
    param(
        [string]$SteamPath,
        [string]$Name
    )
    $configPath = Join-Path $SteamPath "ext\config.json"
    if (-not (Test-Path $configPath)) {
        $config = @{
            plugins = @{
                enabledPlugins = @($Name)
            }
            general = @{
                checkForMillenniumUpdates = $false
            }
        }
        New-Item -Path (Split-Path $configPath) -ItemType Directory -Force | Out-Null
        $config | ConvertTo-Json -Depth 10 | Set-Content $configPath -Encoding UTF8
        return
    }

    $config = (Get-Content $configPath -Raw -Encoding UTF8) | ConvertFrom-Json
    if (-not $config.plugins) {
        $config | Add-Member -MemberType NoteProperty -Name "plugins" -Value @{ enabledPlugins = @() } -Force
    }
    if (-not $config.plugins.enabledPlugins) {
        $config.plugins | Add-Member -MemberType NoteProperty -Name "enabledPlugins" -Value @() -Force
    }
    $enabled = @($config.plugins.enabledPlugins)
    if ($enabled -notcontains $Name) {
        $enabled += $Name
        $config.plugins.enabledPlugins = $enabled
    }
    if (-not $config.general) {
        $config | Add-Member -MemberType NoteProperty -Name "general" -Value @{} -Force
    }
    $config.general.checkForMillenniumUpdates = $false
    $config | ConvertTo-Json -Depth 10 | Set-Content $configPath -Encoding UTF8
}

try {
    Log "[•]" "Bienvenido al instalador de ZetaCore." "Cyan"
    Log "[•]" "Detectando Steam..." "Cyan"
    $steam = Get-SteamPath
    if (-not $steam) {
        Log "[ERR]" "No se pudo detectar Steam. Instálalo o ábrelo una vez e inténtalo de nuevo." "Red"
        exit 1
    }
    Log "[✔]" "Steam detectado en: $steam" "Green"

    Log "[•]" "Cerrando Steam..." "Cyan"
    Get-Process steam -ErrorAction SilentlyContinue | Stop-Process -Force

    $name = $PluginName.ToLower()
    $pluginsRoot = Join-Path $steam "plugins"
    $installPath = Join-Path $pluginsRoot $name
    $tempZip = Join-Path $env:TEMP "$name.zip"

    if (-not (Test-Path $pluginsRoot)) {
        New-Item -Path $pluginsRoot -ItemType Directory -Force | Out-Null
    }

    Log "[•]" "Instalando ZetaCore..." "Cyan"
    Log "[•]" "Descargando paquete..." "Cyan"
    Invoke-WebRequest -Uri $DownloadLink -OutFile $tempZip -UseBasicParsing -ErrorAction Stop
    if (-not (Test-Path $tempZip)) {
        throw "No se pudo descargar $DownloadLink"
    }

    Log "[•]" "Extrayendo paquete..." "Cyan"
    if (Test-Path $installPath) {
        Remove-Item $installPath -Recurse -Force -ErrorAction SilentlyContinue
    }
    New-Item -Path $installPath -ItemType Directory -Force | Out-Null
    Expand-Archive -Path $tempZip -DestinationPath $installPath -Force

    $required = @("plugin.json", "backend", "public", "requirements.txt")
    foreach ($item in $required) {
        if (-not (Test-Path (Join-Path $installPath $item))) {
            throw "Paquete inválido: falta '$item' en la raíz de zetacore.zip"
        }
    }

    Ensure-EnabledInExtConfig -SteamPath $steam -Name $name

    Remove-Item $tempZip -Force -ErrorAction SilentlyContinue

    Log "[✔]" "Instalación completada." "Green"
    Log "[✔]" "ZetaCore instalado en: $installPath" "Green"
    Log "[•]" "Abre Steam para usar ZetaCore." "Cyan"
}
catch {
    Log "[ERR]" "Instalación fallida: $($_.Exception.Message)" "Red"
    exit 1
}


