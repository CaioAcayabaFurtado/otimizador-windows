Set-StrictMode -Version Latest

function Invoke-TweakStep {
    param(
        [Parameter(Mandatory = $true)]
        [hashtable]$Step,

        [Parameter(Mandatory = $true)]
        [bool]$DryRun
    )

    $commandText = $Step.Command
    if ([string]::IsNullOrWhiteSpace($commandText)) {
        $commandText = "(ação interna)"
    }

    if ($DryRun) {
        Write-Log -Level "INFO" -Message "[dry-run] $commandText"
        return
    }

    Write-Log -Level "INFO" -Message "Executando: $commandText"
    try {
        & $Step.Script 2>&1 | ForEach-Object {
            Write-Log -Level "INFO" -Message "  $_"
        }
    }
    catch {
        Write-Log -Level "ERROR" -Message "Falha ao executar etapa: $commandText"
        throw
    }
}

function Test-IsAdministrator {
    try {
        $currentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
        $principal = [Security.Principal.WindowsPrincipal]::new($currentIdentity)
        return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    }
    catch {
        return $false
    }
}

function Set-RegistryDword {
    param(
        [string]$Path,
        [string]$Name,
        [int]$Value
    )

    if (-not (Test-Path -Path $Path)) {
        New-Item -Path $Path -Force | Out-Null
    }

    New-ItemProperty -Path $Path -Name $Name -Value $Value -PropertyType DWord -Force | Out-Null
}

function Set-RegistryString {
    param(
        [string]$Path,
        [string]$Name,
        [string]$Value
    )

    if (-not (Test-Path -Path $Path)) {
        New-Item -Path $Path -Force | Out-Null
    }

    New-ItemProperty -Path $Path -Name $Name -Value $Value -PropertyType String -Force | Out-Null
}

function Remove-RegistryValue {
    param(
        [string]$Path,
        [string]$Name
    )

    if (Test-Path -Path $Path) {
        Remove-ItemProperty -Path $Path -Name $Name -ErrorAction SilentlyContinue
    }
}

function Get-TweakCatalog {
    $services = @('FDResPub', 'fdPHost', 'SSDPSRV', 'upnphost')

    return @(
        @{
            Id = 'startup.recoveryenabled'
            Category = 'Controle de Inicialização e Reparo'
            Description = 'Desativa recuperação automática de inicialização.'
            Reversible = $true
            RequiresReboot = $true
            RequiresAdmin = $true
            Optional = $true
            Risk = 'Pode afetar recuperação automática em caso de falha.'
            ApplySteps = @(
                @{ Command = 'bcdedit /set "{current}" recoveryenabled no'; Script = { & bcdedit /set '{current}' recoveryenabled no | Out-Null } }
            )
            RevertSteps = @(
                @{ Command = 'bcdedit /set "{current}" recoveryenabled yes'; Script = { & bcdedit /set '{current}' recoveryenabled yes | Out-Null } }
            )
        },
        @{
            Id = 'startup.bootmenupolicy'
            Category = 'Controle de Inicialização e Reparo'
            Description = 'Define menu de boot em modo Legacy.'
            Reversible = $true
            RequiresReboot = $true
            RequiresAdmin = $true
            Optional = $true
            Risk = 'Pode impactar comportamento do boot em anti-cheats sensíveis.'
            ApplySteps = @(
                @{ Command = 'bcdedit /set "{default}" bootmenupolicy legacy'; Script = { & bcdedit /set '{default}' bootmenupolicy legacy | Out-Null } }
            )
            RevertSteps = @(
                @{ Command = 'bcdedit /set "{default}" bootmenupolicy standard'; Script = { & bcdedit /set '{default}' bootmenupolicy standard | Out-Null } }
            )
        },
        @{
            Id = 'gpu.disable_mpo'
            Category = 'Desempenho de GPU'
            Description = 'Desativa Multi-Plane Overlay (MPO).'
            Reversible = $true
            RequiresReboot = $true
            RequiresAdmin = $true
            Optional = $false
            ApplySteps = @(
                @{ Command = 'Set OverlayTestMode=5 em HKLM:\SOFTWARE\Microsoft\Windows\Dwm'; Script = { Set-RegistryDword -Path 'HKLM:\SOFTWARE\Microsoft\Windows\Dwm' -Name 'OverlayTestMode' -Value 5 } }
            )
            RevertSteps = @(
                @{ Command = 'Remove OverlayTestMode em HKLM:\SOFTWARE\Microsoft\Windows\Dwm'; Script = { Remove-RegistryValue -Path 'HKLM:\SOFTWARE\Microsoft\Windows\Dwm' -Name 'OverlayTestMode' } }
            )
        },
        @{
            Id = 'gpu.hags'
            Category = 'Desempenho de GPU'
            Description = 'Habilita HAGS (agendamento acelerado por hardware).'
            Reversible = $true
            RequiresReboot = $true
            RequiresAdmin = $true
            Optional = $false
            ApplySteps = @(
                @{ Command = 'Set HwSchMode=2 em HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; Script = { Set-RegistryDword -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' -Name 'HwSchMode' -Value 2 } }
            )
            RevertSteps = @(
                @{ Command = 'Set HwSchMode=1 em HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; Script = { Set-RegistryDword -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' -Name 'HwSchMode' -Value 1 } }
            )
        },
        @{
            Id = 'power.ultimate_plan'
            Category = 'Plano de Energia e Latência'
            Description = 'Ativa plano de energia de desempenho máximo.'
            Reversible = $true
            RequiresReboot = $false
            RequiresAdmin = $true
            Optional = $false
            ApplySteps = @(
                @{ Command = 'Salvar plano de energia atual no state'; Script = {
                    $active = & powercfg /getactivescheme
                    if ($active -match '([a-fA-F0-9\-]{36})') {
                        Set-StateValue -Key 'power.previousPlan' -Value $Matches[1]
                    }
                } },
                @{ Command = 'powercfg -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61'; Script = { & powercfg -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61 | Out-Null } },
                @{ Command = 'powercfg -setactive e9a42b02-d5df-448d-aa00-03f14749eb61'; Script = { & powercfg -setactive e9a42b02-d5df-448d-aa00-03f14749eb61 | Out-Null } }
            )
            RevertSteps = @(
                @{ Command = 'Restaurar plano anterior salvo, ou Balanced'; Script = {
                    $previous = Get-StateValue -Key 'power.previousPlan'
                    if ($previous) {
                        & powercfg -setactive $previous | Out-Null
                    }
                    else {
                        & powercfg -setactive 381b4222-f694-41f0-9685-ff5bb260df2e | Out-Null
                    }
                    Remove-StateValue -Key 'power.previousPlan'
                } }
            )
        },
        @{
            Id = 'power.disable_dynamic_ticks'
            Category = 'Plano de Energia e Latência'
            Description = 'Desativa dynamic ticks para reduzir latência.'
            Reversible = $true
            RequiresReboot = $true
            RequiresAdmin = $true
            Optional = $true
            Risk = 'Pode elevar consumo e causar incompatibilidade com alguns jogos/anti-cheat.'
            ApplySteps = @(
                @{ Command = 'bcdedit /set disabledynamictick yes'; Script = { & bcdedit /set disabledynamictick yes | Out-Null } }
            )
            RevertSteps = @(
                @{ Command = 'bcdedit /deletevalue disabledynamictick'; Script = { & bcdedit /deletevalue disabledynamictick | Out-Null } }
            )
        },
        @{
            Id = 'network.autotuning_normal'
            Category = 'Otimização de Rede'
            Description = 'Define autotuninglevel como normal.'
            Reversible = $true
            RequiresReboot = $false
            RequiresAdmin = $true
            Optional = $false
            ApplySteps = @(
                @{ Command = 'netsh int tcp set global autotuninglevel=normal'; Script = { & netsh int tcp set global autotuninglevel=normal | Out-Null } }
            )
            RevertSteps = @(
                @{ Command = 'netsh int tcp set global autotuninglevel=normal'; Script = { & netsh int tcp set global autotuninglevel=normal | Out-Null } }
            )
            Notes = 'normal já é o padrão em muitas instalações.'
        },
        @{
            Id = 'network.nonbesteffortlimit'
            Category = 'Otimização de Rede'
            Description = 'Configura NonBestEffortLimit=0.'
            Reversible = $true
            RequiresReboot = $true
            RequiresAdmin = $true
            Optional = $false
            ApplySteps = @(
                @{ Command = 'Set NonBestEffortLimit=0 em HKLM:\SOFTWARE\Policies\Microsoft\Windows\Psched'; Script = { Set-RegistryDword -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Psched' -Name 'NonBestEffortLimit' -Value 0 } }
            )
            RevertSteps = @(
                @{ Command = 'Remover NonBestEffortLimit em HKLM:\SOFTWARE\Policies\Microsoft\Windows\Psched'; Script = { Remove-RegistryValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Psched' -Name 'NonBestEffortLimit' } }
            )
        },
        @{
            Id = 'network.disable_lso'
            Category = 'Otimização de Rede'
            Description = 'Desativa LSO para todos adaptadores.'
            Reversible = $true
            RequiresReboot = $false
            RequiresAdmin = $true
            Optional = $true
            Risk = 'Pode piorar throughput em alguns cenários e afetar estabilidade.'
            ApplySteps = @(
                @{ Command = 'Disable-NetAdapterLso -Name "*"'; Script = {
                    if (Get-Command -Name Disable-NetAdapterLso -ErrorAction SilentlyContinue) {
                        Disable-NetAdapterLso -Name '*' -ErrorAction Stop | Out-Null
                    }
                    else {
                        throw 'Cmdlet Disable-NetAdapterLso não está disponível neste sistema.'
                    }
                } }
            )
            RevertSteps = @(
                @{ Command = 'Enable-NetAdapterLso -Name "*"'; Script = {
                    if (Get-Command -Name Enable-NetAdapterLso -ErrorAction SilentlyContinue) {
                        Enable-NetAdapterLso -Name '*' -ErrorAction Stop | Out-Null
                    }
                    else {
                        Write-Log -Level 'WARN' -Message 'Enable-NetAdapterLso não disponível. Reversão manual pode ser necessária.'
                    }
                } }
            )
        },
        @{
            Id = 'integrity.winget_upgrade_all'
            Category = 'Integridade e Atualizações'
            Description = 'Executa winget upgrade --all.'
            Reversible = $false
            RequiresReboot = $false
            RequiresAdmin = $true
            Optional = $false
            ApplySteps = @(
                @{ Command = 'winget upgrade --all'; Script = { & winget upgrade --all | Out-Null } }
            )
            RevertSteps = @()
        },
        @{
            Id = 'integrity.sfc_scannow'
            Category = 'Integridade e Atualizações'
            Description = 'Executa sfc /scannow.'
            Reversible = $false
            RequiresReboot = $false
            RequiresAdmin = $true
            Optional = $false
            ApplySteps = @(
                @{ Command = 'sfc /scannow'; Script = { & sfc /scannow | Out-Null } }
            )
            RevertSteps = @()
        },
        @{
            Id = 'integrity.chkdsk_c'
            Category = 'Integridade e Atualizações'
            Description = 'Executa chkdsk C: /f /r /x.'
            Reversible = $false
            RequiresReboot = $true
            RequiresAdmin = $true
            Optional = $false
            ApplySteps = @(
                @{ Command = 'chkdsk C: /f /r /x'; Script = { & chkdsk C: /f /r /x | Out-Null } }
            )
            RevertSteps = @()
        },
        @{
            Id = 'dism.checkhealth'
            Category = 'DISM'
            Description = 'DISM /Online /Cleanup-Image /CheckHealth.'
            Reversible = $false
            RequiresReboot = $false
            RequiresAdmin = $true
            Optional = $false
            ApplySteps = @(
                @{ Command = 'DISM /Online /Cleanup-Image /CheckHealth'; Script = { & DISM /Online /Cleanup-Image /CheckHealth | Out-Null } }
            )
            RevertSteps = @()
        },
        @{
            Id = 'dism.scanhealth'
            Category = 'DISM'
            Description = 'DISM /Online /Cleanup-Image /ScanHealth.'
            Reversible = $false
            RequiresReboot = $false
            RequiresAdmin = $true
            Optional = $false
            ApplySteps = @(
                @{ Command = 'DISM /Online /Cleanup-Image /ScanHealth'; Script = { & DISM /Online /Cleanup-Image /ScanHealth | Out-Null } }
            )
            RevertSteps = @()
        },
        @{
            Id = 'dism.restorehealth'
            Category = 'DISM'
            Description = 'DISM /Online /Cleanup-Image /RestoreHealth.'
            Reversible = $false
            RequiresReboot = $false
            RequiresAdmin = $true
            Optional = $false
            ApplySteps = @(
                @{ Command = 'DISM /Online /Cleanup-Image /RestoreHealth'; Script = { & DISM /Online /Cleanup-Image /RestoreHealth | Out-Null } }
            )
            RevertSteps = @()
        },
        @{
            Id = 'dism.analyze_component_store'
            Category = 'DISM'
            Description = 'DISM /Online /Cleanup-Image /AnalyzeComponentStore.'
            Reversible = $false
            RequiresReboot = $false
            RequiresAdmin = $true
            Optional = $false
            ApplySteps = @(
                @{ Command = 'DISM /Online /Cleanup-Image /AnalyzeComponentStore'; Script = { & DISM /Online /Cleanup-Image /AnalyzeComponentStore | Out-Null } }
            )
            RevertSteps = @()
        },
        @{
            Id = 'dism.start_component_cleanup'
            Category = 'DISM'
            Description = 'DISM /Online /Cleanup-Image /StartComponentCleanup /ResetBase.'
            Reversible = $false
            RequiresReboot = $false
            RequiresAdmin = $true
            Optional = $false
            ApplySteps = @(
                @{ Command = 'DISM /Online /Cleanup-Image /StartComponentCleanup /ResetBase'; Script = { & DISM /Online /Cleanup-Image /StartComponentCleanup /ResetBase | Out-Null } }
            )
            RevertSteps = @()
        },
        @{
            Id = 'disk.hibernate_off'
            Category = 'Espaço em Disco'
            Description = 'Desativa hibernação para liberar espaço.'
            Reversible = $true
            RequiresReboot = $false
            RequiresAdmin = $true
            Optional = $false
            ApplySteps = @(
                @{ Command = 'powercfg /hibernate off'; Script = { & powercfg /hibernate off | Out-Null } }
            )
            RevertSteps = @(
                @{ Command = 'powercfg /hibernate on'; Script = { & powercfg /hibernate on | Out-Null } }
            )
        },
        @{
            Id = 'io.win32_priority_separation'
            Category = 'Resposta e I/O'
            Description = 'Define Win32PrioritySeparation=38.'
            Reversible = $true
            RequiresReboot = $true
            RequiresAdmin = $true
            Optional = $false
            ApplySteps = @(
                @{ Command = 'Set Win32PrioritySeparation=38'; Script = { Set-RegistryDword -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl' -Name 'Win32PrioritySeparation' -Value 38 } }
            )
            RevertSteps = @(
                @{ Command = 'Set Win32PrioritySeparation=2'; Script = { Set-RegistryDword -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl' -Name 'Win32PrioritySeparation' -Value 2 } }
            )
        },
        @{
            Id = 'cursor.mouse_speed_default'
            Category = 'Precisão de Cursor'
            Description = 'Define MouseSpeed=0 em HKU\.DEFAULT.'
            Reversible = $true
            RequiresReboot = $false
            RequiresAdmin = $true
            Optional = $false
            ApplySteps = @(
                @{ Command = 'Set MouseSpeed=0'; Script = { Set-RegistryString -Path 'Registry::HKEY_USERS\.DEFAULT\Control Panel\Mouse' -Name 'MouseSpeed' -Value '0' } }
            )
            RevertSteps = @(
                @{ Command = 'Set MouseSpeed=1'; Script = { Set-RegistryString -Path 'Registry::HKEY_USERS\.DEFAULT\Control Panel\Mouse' -Name 'MouseSpeed' -Value '1' } }
            )
        },
        @{
            Id = 'power.power_throttling_off'
            Category = 'Power Throttling'
            Description = 'Define PowerThrottlingOff=1.'
            Reversible = $true
            RequiresReboot = $true
            RequiresAdmin = $true
            Optional = $false
            ApplySteps = @(
                @{ Command = 'Set PowerThrottlingOff=1'; Script = { Set-RegistryDword -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling' -Name 'PowerThrottlingOff' -Value 1 } }
            )
            RevertSteps = @(
                @{ Command = 'Remove PowerThrottlingOff'; Script = { Remove-RegistryValue -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling' -Name 'PowerThrottlingOff' } }
            )
        },
        @{
            Id = 'ntfs.memory_usage'
            Category = 'Cache NTFS'
            Description = 'Define fsutil behavior set memoryusage 2.'
            Reversible = $true
            RequiresReboot = $true
            RequiresAdmin = $true
            Optional = $false
            ApplySteps = @(
                @{ Command = 'fsutil behavior set memoryusage 2'; Script = { & fsutil behavior set memoryusage 2 | Out-Null } }
            )
            RevertSteps = @(
                @{ Command = 'fsutil behavior set memoryusage 1'; Script = { & fsutil behavior set memoryusage 1 | Out-Null } }
            )
        },
        @{
            Id = 'game.game_dvr_fse'
            Category = 'Game Mode / Fullscreen Optimizations'
            Description = 'Define GameDVR_FSEBehavior=2.'
            Reversible = $true
            RequiresReboot = $false
            RequiresAdmin = $false
            Optional = $false
            ApplySteps = @(
                @{ Command = 'Set GameDVR_FSEBehavior=2'; Script = { Set-RegistryDword -Path 'HKCU:\System\GameConfigStore' -Name 'GameDVR_FSEBehavior' -Value 2 } }
            )
            RevertSteps = @(
                @{ Command = 'Set GameDVR_FSEBehavior=0'; Script = { Set-RegistryDword -Path 'HKCU:\System\GameConfigStore' -Name 'GameDVR_FSEBehavior' -Value 0 } }
            )
        },
        @{
            Id = 'memory.large_system_cache'
            Category = 'LargeSystemCache'
            Description = 'Define LargeSystemCache=1.'
            Reversible = $true
            RequiresReboot = $true
            RequiresAdmin = $true
            Optional = $false
            ApplySteps = @(
                @{ Command = 'Set LargeSystemCache=1'; Script = { Set-RegistryDword -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management' -Name 'LargeSystemCache' -Value 1 } }
            )
            RevertSteps = @(
                @{ Command = 'Set LargeSystemCache=0'; Script = { Set-RegistryDword -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management' -Name 'LargeSystemCache' -Value 0 } }
            )
        },
        @{
            Id = 'services.network_discovery'
            Category = 'Network Discovery services'
            Description = 'Ativa serviços de descoberta de rede.'
            Reversible = $true
            RequiresReboot = $false
            RequiresAdmin = $true
            Optional = $false
            ApplySteps = @(
                @{ Command = 'Set-Service Automatic + Start para FDResPub/fdPHost/SSDPSRV/upnphost'; Script = {
                    foreach ($svc in $services) {
                        Set-Service -Name $svc -StartupType Automatic -ErrorAction SilentlyContinue
                        Start-Service -Name $svc -ErrorAction SilentlyContinue
                    }
                } }
            )
            RevertSteps = @(
                @{ Command = 'Set-Service Manual + Stop para FDResPub/fdPHost/SSDPSRV/upnphost'; Script = {
                    foreach ($svc in $services) {
                        Set-Service -Name $svc -StartupType Manual -ErrorAction SilentlyContinue
                        Stop-Service -Name $svc -Force -ErrorAction SilentlyContinue
                    }
                } }
            )
        }
    )
}

function Resolve-TweaksFromTarget {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Target,

        [Parameter(Mandatory = $true)]
        [array]$Catalog,

        [string]$ProfilesDirectory
    )

    if ($Target -eq 'all') {
        return $Catalog
    }

    $byId = $Catalog | Where-Object { $_.Id -eq $Target }
    if ($byId) {
        return @($byId)
    }

    if (-not [string]::IsNullOrWhiteSpace($ProfilesDirectory)) {
        $profileFile = Join-Path -Path $ProfilesDirectory -ChildPath ("{0}.json" -f $Target)
        if (Test-Path -Path $profileFile) {
            $profile = Get-Content -Path $profileFile -Raw | ConvertFrom-Json
            $ids = @()
            if ($profile.tweaks) { $ids += @($profile.tweaks) }
            if ($profile.optionalTweaks) { $ids += @($profile.optionalTweaks) }
            $resolved = @()
            foreach ($id in $ids | Select-Object -Unique) {
                $tweak = $Catalog | Where-Object { $_.Id -eq $id }
                if ($tweak) {
                    $resolved += $tweak
                }
            }
            return $resolved
        }
    }

    throw "Alvo '$Target' não encontrado como ID de tweak, 'all' ou perfil."
}

function Show-Tweaks {
    param(
        [array]$Catalog
    )

    Write-Host 'ID | Categoria | Descrição | Reversível | Reboot | Opcional'
    Write-Host '---|---|---|---|---|---'
    foreach ($tweak in ($Catalog | Sort-Object Category, Id)) {
        $line = '{0} | {1} | {2} | {3} | {4} | {5}' -f `
            $tweak.Id, `
            $tweak.Category, `
            $tweak.Description, `
            $(if ($tweak.Reversible) { 'sim' } else { 'não' }), `
            $(if ($tweak.RequiresReboot) { 'sim' } else { 'não' }), `
            $(if ($tweak.Optional) { 'sim' } else { 'não' })
        Write-Host $line
    }
}

function Invoke-TweakSet {
    param(
        [Parameter(Mandatory = $true)]
        [array]$Tweaks,

        [ValidateSet('apply', 'revert')]
        [string]$Mode,

        [bool]$DryRun = $false
    )

    foreach ($tweak in $Tweaks) {
        Write-Log -Level 'INFO' -Message "[$Mode] $($tweak.Id) - $($tweak.Description)"

        if ($tweak.Optional) {
            Write-Log -Level 'WARN' -Message "Tweak opcional com potencial impacto em anti-cheat/estabilidade: $($tweak.Id). $($tweak.Risk)"
            if (-not $DryRun) {
                $answer = Read-Host "Deseja continuar com o tweak opcional '$($tweak.Id)'? (s/N)"
                if ($answer -notin @('s', 'S', 'sim', 'SIM')) {
                    Write-Log -Level 'INFO' -Message "Tweak opcional ignorado pelo usuário: $($tweak.Id)"
                    continue
                }
            }
        }

        $steps = if ($Mode -eq 'apply') { $tweak.ApplySteps } else { $tweak.RevertSteps }

        if (-not $steps -or $steps.Count -eq 0) {
            Write-Log -Level 'WARN' -Message "Sem etapas de $Mode para $($tweak.Id)."
            continue
        }

        foreach ($step in $steps) {
            Invoke-TweakStep -Step $step -DryRun $DryRun
        }
    }
}
