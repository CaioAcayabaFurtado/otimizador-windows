Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. (Join-Path -Path $PSScriptRoot -ChildPath 'src/Logging.ps1')
. (Join-Path -Path $PSScriptRoot -ChildPath 'src/State.ps1')
. (Join-Path -Path $PSScriptRoot -ChildPath 'src/Tweaks.ps1')

function Show-Usage {
    @'
Otimizador Windows (PT-BR)

Uso:
  .\otimizador.ps1 --list [--log <caminho>]
  .\otimizador.ps1 --apply <id|all|perfil> [--dry-run] [--log <caminho>] [--restore-point]
  .\otimizador.ps1 --revert <id|all|perfil> [--dry-run] [--log <caminho>]

Flags:
  --list                 Lista tweaks disponíveis.
  --apply <alvo>         Aplica tweak por ID, all, ou perfil (arquivo JSON em profiles/).
  --revert <alvo>        Reverte tweak por ID, all, ou perfil.
  --dry-run              Exibe comandos sem executar.
  --log <caminho>        Define caminho de log detalhado.
  --restore-point        Cria ponto de restauração antes de aplicar.
'@ | Write-Host
}

function Parse-Arguments {
    param([string[]]$ArgsList)

    $parsed = [ordered]@{
        List = $false
        Apply = $null
        Revert = $null
        DryRun = $false
        LogPath = $null
        RestorePoint = $false
    }

    for ($i = 0; $i -lt $ArgsList.Count; $i++) {
        $arg = $ArgsList[$i]
        switch ($arg) {
            '--list' { $parsed.List = $true }
            '-list' { $parsed.List = $true }
            '--dry-run' { $parsed.DryRun = $true }
            '-dry-run' { $parsed.DryRun = $true }
            '--restore-point' { $parsed.RestorePoint = $true }
            '-restore-point' { $parsed.RestorePoint = $true }
            '--apply' {
                $i++
                if ($i -ge $ArgsList.Count) { throw 'Valor ausente para --apply.' }
                $parsed.Apply = $ArgsList[$i]
            }
            '-apply' {
                $i++
                if ($i -ge $ArgsList.Count) { throw 'Valor ausente para -apply.' }
                $parsed.Apply = $ArgsList[$i]
            }
            '--revert' {
                $i++
                if ($i -ge $ArgsList.Count) { throw 'Valor ausente para --revert.' }
                $parsed.Revert = $ArgsList[$i]
            }
            '-revert' {
                $i++
                if ($i -ge $ArgsList.Count) { throw 'Valor ausente para -revert.' }
                $parsed.Revert = $ArgsList[$i]
            }
            '--log' {
                $i++
                if ($i -ge $ArgsList.Count) { throw 'Valor ausente para --log.' }
                $parsed.LogPath = $ArgsList[$i]
            }
            '-log' {
                $i++
                if ($i -ge $ArgsList.Count) { throw 'Valor ausente para -log.' }
                $parsed.LogPath = $ArgsList[$i]
            }
            default {
                throw "Argumento inválido: $arg"
            }
        }
    }

    return $parsed
}

function New-RestorePointIfNeeded {
    param(
        [bool]$Enabled,
        [bool]$DryRun
    )

    if (-not $Enabled) {
        return
    }

    if ($DryRun) {
        Write-Log -Level 'INFO' -Message '[dry-run] Checkpoint-Computer -Description "OtimizadorWindows" -RestorePointType "MODIFY_SETTINGS"'
        return
    }

    Write-Log -Level 'INFO' -Message 'Criando ponto de restauração...'
    try {
        Checkpoint-Computer -Description 'OtimizadorWindows' -RestorePointType 'MODIFY_SETTINGS' | Out-Null
        Write-Log -Level 'INFO' -Message 'Ponto de restauração criado com sucesso.'
    }
    catch {
        Write-Log -Level 'WARN' -Message "Não foi possível criar ponto de restauração: $($_.Exception.Message)"
    }
}

try {
    $parsed = Parse-Arguments -ArgsList $args
    Initialize-Logger -Path $parsed.LogPath

    $statePath = Join-Path -Path $PSScriptRoot -ChildPath 'state.json'
    Initialize-State -CustomPath $statePath
    Write-Log -Level 'DEBUG' -Message "Arquivo de estado: $(Get-StatePath)"

    $catalog = Get-TweakCatalog
    $profilesDirectory = Join-Path -Path $PSScriptRoot -ChildPath 'profiles'

    if ($parsed.List) {
        Show-Tweaks -Catalog $catalog
        exit 0
    }

    $operation = $null
    $target = $null

    if ($parsed.Apply -and $parsed.Revert) {
        throw 'Use apenas uma operação por vez: --apply ou --revert.'
    }
    elseif ($parsed.Apply) {
        $operation = 'apply'
        $target = $parsed.Apply
    }
    elseif ($parsed.Revert) {
        $operation = 'revert'
        $target = $parsed.Revert
    }
    else {
        Show-Usage
        exit 0
    }

    $selected = Resolve-TweaksFromTarget -Target $target -Catalog $catalog -ProfilesDirectory $profilesDirectory

    if ($selected.Count -eq 0) {
        throw "Nenhum tweak encontrado para o alvo: $target"
    }

    $requiresAdmin = ($selected | Where-Object { $_.RequiresAdmin } | Measure-Object).Count -gt 0
    if ($requiresAdmin -and -not $parsed.DryRun -and -not (Test-IsAdministrator)) {
        throw 'Esta operação requer privilégios de administrador. Execute o PowerShell como Administrador.'
    }

    if ($operation -eq 'apply') {
        New-RestorePointIfNeeded -Enabled $parsed.RestorePoint -DryRun $parsed.DryRun
    }

    Invoke-TweakSet -Tweaks $selected -Mode $operation -DryRun $parsed.DryRun

    Write-Log -Level 'INFO' -Message 'Operação finalizada com sucesso.'
    Write-Log -Level 'INFO' -Message "Log salvo em: $(Get-LogPath)"
    exit 0
}
catch {
    Write-Host "[ERRO] $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
