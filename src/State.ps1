Set-StrictMode -Version Latest

$script:StatePath = $null
$script:State = @{}

function Initialize-State {
    param(
        [string]$CustomPath
    )

    if (-not [string]::IsNullOrWhiteSpace($CustomPath)) {
        $script:StatePath = $CustomPath
    }
    else {
        $programData = [Environment]::GetFolderPath('CommonApplicationData')
        if ([string]::IsNullOrWhiteSpace($programData) -or -not (Test-Path $programData)) {
            $programData = Join-Path -Path $PSScriptRoot -ChildPath ".."
        }

        $baseDirectory = Join-Path -Path $programData -ChildPath "OtimizadorWindows"
        if (-not (Test-Path -Path $baseDirectory)) {
            New-Item -Path $baseDirectory -ItemType Directory -Force | Out-Null
        }

        $script:StatePath = Join-Path -Path $baseDirectory -ChildPath "state.json"
    }

    if (Test-Path -Path $script:StatePath) {
        try {
            $raw = Get-Content -Path $script:StatePath -Raw -ErrorAction Stop
            if (-not [string]::IsNullOrWhiteSpace($raw)) {
                $script:State = ConvertFrom-Json -InputObject $raw -AsHashtable
            }
            else {
                $script:State = @{}
            }
        }
        catch {
            $script:State = @{}
        }
    }
    else {
        $script:State = @{}
        Save-State
    }
}

function Save-State {
    if ([string]::IsNullOrWhiteSpace($script:StatePath)) {
        return
    }

    $directory = Split-Path -Path $script:StatePath -Parent
    if (-not (Test-Path -Path $directory)) {
        New-Item -Path $directory -ItemType Directory -Force | Out-Null
    }

    $script:State | ConvertTo-Json -Depth 8 | Set-Content -Path $script:StatePath -Encoding UTF8
}

function Set-StateValue {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Key,

        [Parameter(Mandatory = $true)]
        [AllowNull()]
        [object]$Value
    )

    $script:State[$Key] = $Value
    Save-State
}

function Get-StateValue {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Key,

        [object]$Default = $null
    )

    if ($script:State.ContainsKey($Key)) {
        return $script:State[$Key]
    }

    return $Default
}

function Remove-StateValue {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Key
    )

    if ($script:State.ContainsKey($Key)) {
        $script:State.Remove($Key) | Out-Null
        Save-State
    }
}

function Get-StatePath {
    return $script:StatePath
}
