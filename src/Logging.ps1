Set-StrictMode -Version Latest

$script:LogFilePath = $null

function Initialize-Logger {
    param(
        [string]$Path
    )

    if ([string]::IsNullOrWhiteSpace($Path)) {
        $defaultDirectory = Join-Path -Path $PSScriptRoot -ChildPath "..\\logs"
        if (-not (Test-Path -Path $defaultDirectory)) {
            New-Item -Path $defaultDirectory -ItemType Directory -Force | Out-Null
        }

        $fileName = "otimizador-{0}.log" -f (Get-Date -Format "yyyyMMdd-HHmmss")
        $Path = Join-Path -Path $defaultDirectory -ChildPath $fileName
    }

    $resolvedDirectory = Split-Path -Path $Path -Parent
    if (-not [string]::IsNullOrWhiteSpace($resolvedDirectory) -and -not (Test-Path -Path $resolvedDirectory)) {
        New-Item -Path $resolvedDirectory -ItemType Directory -Force | Out-Null
    }

    $script:LogFilePath = $Path
    New-Item -Path $script:LogFilePath -ItemType File -Force | Out-Null

    Write-Log -Level "INFO" -Message "Log inicializado em: $script:LogFilePath"
}

function Write-Log {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Message,

        [ValidateSet("INFO", "WARN", "ERROR", "DEBUG")]
        [string]$Level = "INFO"
    )

    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $line = "[{0}] [{1}] {2}" -f $timestamp, $Level, $Message
    Write-Host $line

    if (-not [string]::IsNullOrWhiteSpace($script:LogFilePath)) {
        Add-Content -Path $script:LogFilePath -Value $line
    }
}

function Get-LogPath {
    return $script:LogFilePath
}
