# otimizador-windows

Otimizador de Windows 11 para FPS competitivo (PT-BR), executado via terminal PowerShell.

## Requisitos

- Windows 11
- PowerShell 5.1+ ou PowerShell 7+
- Executar como administrador para aplicar/reverter a maioria dos tweaks

## Uso

```powershell
# Listar tweaks disponíveis
.\otimizador.ps1 --list

# Aplicar todos os tweaks
.\otimizador.ps1 --apply all

# Aplicar perfil competitivo em simulação
.\otimizador.ps1 --apply competitivo --dry-run

# Reverter um tweak específico
.\otimizador.ps1 --revert gpu.hags

# Salvar log em caminho customizado
.\otimizador.ps1 --apply all --log C:\Logs\otimizador.log

# Criar ponto de restauração antes de aplicar
.\otimizador.ps1 --apply competitivo --restore-point
```

## Estrutura

- `otimizador.ps1`: CLI principal
- `src/Logging.ps1`: logging com timestamp
- `src/State.ps1`: estado local para reversões (ex.: plano de energia anterior)
- `src/Tweaks.ps1`: catálogo e execução dos tweaks
- `profiles/competitivo.json`: perfil sugerido para FPS competitivo

## Lista de tweaks

| ID | Categoria | Reversível | Reboot |
|---|---|---|---|
| `startup.recoveryenabled` | Controle de Inicialização e Reparo | Sim | Sim |
| `startup.bootmenupolicy` | Controle de Inicialização e Reparo | Sim | Sim |
| `gpu.disable_mpo` | Desempenho de GPU | Sim | Sim |
| `gpu.hags` | Desempenho de GPU | Sim | Sim |
| `power.ultimate_plan` | Plano de Energia e Latência | Sim | Não |
| `power.disable_dynamic_ticks` | Plano de Energia e Latência | Sim | Sim |
| `network.autotuning_normal` | Otimização de Rede | Sim | Não |
| `network.nonbesteffortlimit` | Otimização de Rede | Sim | Sim |
| `network.disable_lso` | Otimização de Rede | Sim* | Não |
| `integrity.winget_upgrade_all` | Integridade e Atualizações | Não | Não |
| `integrity.sfc_scannow` | Integridade e Atualizações | Não | Não |
| `integrity.chkdsk_c` | Integridade e Atualizações | Não | Sim |
| `dism.checkhealth` | DISM | Não | Não |
| `dism.scanhealth` | DISM | Não | Não |
| `dism.restorehealth` | DISM | Não | Não |
| `dism.analyze_component_store` | DISM | Não | Não |
| `dism.start_component_cleanup` | DISM | Não | Não |
| `disk.hibernate_off` | Espaço em Disco | Sim | Não |
| `io.win32_priority_separation` | Resposta e I/O | Sim | Sim |
| `cursor.mouse_speed_default` | Precisão de Cursor | Sim | Não |
| `power.power_throttling_off` | Power Throttling | Sim | Sim |
| `ntfs.memory_usage` | Cache NTFS | Sim | Sim |
| `game.game_dvr_fse` | Game Mode / Fullscreen Optimizations | Sim | Não |
| `memory.large_system_cache` | LargeSystemCache | Sim | Sim |
| `services.network_discovery` | Network Discovery services | Sim | Não |

\* Reversão de LSO depende de disponibilidade do cmdlet `Enable-NetAdapterLso`.

## Avisos importantes

- Alguns tweaks exigem reinicialização para efeito completo.
- Tweaks opcionais exibem aviso por possível impacto em estabilidade/anti-cheat (Valorant/Fortnite).
- Modificações de boot, rede e registro podem causar instabilidade em cenários específicos.
- Sempre revise com `--dry-run` antes de aplicar em produção.

## Estado e logs

- Estado local: `state.json` no diretório do projeto (usado para reversão de plano de energia)
- Logs com timestamp e saída de cada etapa (padrão em `logs/`, ou com `--log <path>`)
