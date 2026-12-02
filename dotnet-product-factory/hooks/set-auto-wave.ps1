param(
    [ValidateSet('on', 'off', 'status')]
    [string]$State = 'status',
    [ValidateSet('', 'on', 'off')]
    [string]$HandsOff = '',
    [ValidateSet('', 'on', 'off')]
    [string]$Debate = '',
    [ValidateRange(1, 5)]
    [int]$MaxDebateRounds = 2,
    [ValidateRange(1, 10)]
    [int]$MaxAutoFixRounds = 3,
    [ValidateSet('global', 'workspace')]
    [string]$Scope = 'global',
    [string]$Path = '',
    [switch]$Remove
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

try {
    [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
} catch {
    # Ignore console encoding errors in non-interactive hosts
}

function Read-ConfigFile {
    param([string]$FilePath)
    if ([string]::IsNullOrWhiteSpace($FilePath) -or -not (Test-Path -LiteralPath $FilePath)) {
        return $null
    }
    $utf8NoBom = [System.Text.UTF8Encoding]::new($false)
    $raw = [System.IO.File]::ReadAllText($FilePath, $utf8NoBom)
    if ([string]::IsNullOrWhiteSpace($raw)) {
        return $null
    }
    $clean = $raw.Trim().TrimStart([char]0xFEFF)
    return ($clean | ConvertFrom-Json)
}

function Get-JsonBoolProp {
    param($Obj, [string]$Name, [bool]$DefaultValue)
    if ($null -eq $Obj) { return $DefaultValue }
    $m = $Obj.PSObject.Properties.Match($Name)
    if ($m.Count -gt 0 -and $null -ne $m[0].Value) {
        return [bool]$m[0].Value
    }
    return $DefaultValue
}

function Get-JsonIntProp {
    param($Obj, [string]$Name, [int]$DefaultValue)
    if ($null -eq $Obj) { return $DefaultValue }
    $m = $Obj.PSObject.Properties.Match($Name)
    if ($m.Count -gt 0 -and $null -ne $m[0].Value) {
        return [int]$m[0].Value
    }
    return $DefaultValue
}

$globalPath = Join-Path $env:USERPROFILE '.gemini\config\product-factory-mode.json'
$workspacePath = Join-Path (Get-Location).Path '.agents\factory-mode.json'

$targetPath = if (-not [string]::IsNullOrWhiteSpace($Path)) {
    $Path
} elseif ($Scope -eq 'workspace') {
    $workspacePath
} else {
    $globalPath
}

if ($Remove) {
    if (($Scope -eq 'global') -and [string]::IsNullOrWhiteSpace($Path)) {
        throw 'Refusing to remove global config without explicit -Path. Use -State off or remove workspace override (-Scope workspace -Remove).'
    }
    if (Test-Path -LiteralPath $targetPath) {
        Remove-Item -LiteralPath $targetPath -Force
        Write-Output "Removed override file: $targetPath"
    } else {
        Write-Output "No override file found at: $targetPath"
    }
    exit 0
}

$hasWriteFlag = (
    $PSBoundParameters.ContainsKey('HandsOff') -or
    $PSBoundParameters.ContainsKey('Debate') -or
    $PSBoundParameters.ContainsKey('MaxDebateRounds') -or
    $PSBoundParameters.ContainsKey('MaxAutoFixRounds') -or
    ($State -ne 'status')
)

if (-not $hasWriteFlag) {
    $gCfg = Read-ConfigFile $globalPath
    $wCfg = Read-ConfigFile $workspacePath

    $effAutoWave = Get-JsonBoolProp $gCfg 'autoWaveSignOff' $true
    $effHandsOff = Get-JsonBoolProp $gCfg 'handsOffMode' $true
    $effDebate   = Get-JsonBoolProp $gCfg 'adversarialDebate' $true
    $effDebR     = Get-JsonIntProp  $gCfg 'maxDebateRounds' 2
    $effFixR     = Get-JsonIntProp  $gCfg 'maxAutoFixRounds' 3
    $effCut      = Get-JsonBoolProp $gCfg 'stopOnFinalCutover' $true
    $effSrc      = if ($null -ne $gCfg) { "global ($globalPath)" } else { 'built-in default (ON)' }

    if ($null -ne $wCfg) {
        $effAutoWave = Get-JsonBoolProp $wCfg 'autoWaveSignOff' $effAutoWave
        $effHandsOff = Get-JsonBoolProp $wCfg 'handsOffMode' $effHandsOff
        $effDebate   = Get-JsonBoolProp $wCfg 'adversarialDebate' $effDebate
        $effDebR     = Get-JsonIntProp  $wCfg 'maxDebateRounds' $effDebR
        $effFixR     = Get-JsonIntProp  $wCfg 'maxAutoFixRounds' $effFixR
        $effCut      = Get-JsonBoolProp $wCfg 'stopOnFinalCutover' $effCut
        $effSrc      = "workspace ($workspacePath)"
    }

    Write-Output '=== Product Factory Mode Status ==='
    Write-Output ("Source               : {0}" -f $effSrc)
    Write-Output ("  autoWaveSignOff    : {0}" -f $effAutoWave.ToString().ToLowerInvariant())
    Write-Output ("  handsOffMode       : {0}" -f $effHandsOff.ToString().ToLowerInvariant())
    Write-Output ("  adversarialDebate  : {0}" -f $effDebate.ToString().ToLowerInvariant())
    Write-Output ("  maxDebateRounds    : {0}" -f $effDebR)
    Write-Output ("  maxAutoFixRounds   : {0}" -f $effFixR)
    Write-Output ("  stopOnFinalCutover : {0}" -f $effCut.ToString().ToLowerInvariant())
    Write-Output ("Global file          : {0} (exists={1})" -f $globalPath, (Test-Path -LiteralPath $globalPath))
    Write-Output ("Workspace file       : {0} (exists={1})" -f $workspacePath, (Test-Path -LiteralPath $workspacePath))
    if (-not [string]::IsNullOrWhiteSpace($Path)) {
        $pCfg  = Read-ConfigFile $Path
        $pWave = Get-JsonBoolProp $pCfg 'autoWaveSignOff' $true
        $pHand = Get-JsonBoolProp $pCfg 'handsOffMode' $true
        $pDeb  = Get-JsonBoolProp $pCfg 'adversarialDebate' $true
        $pDebR = Get-JsonIntProp  $pCfg 'maxDebateRounds' 2
        $pFixR = Get-JsonIntProp  $pCfg 'maxAutoFixRounds' 3
        $pCut  = Get-JsonBoolProp $pCfg 'stopOnFinalCutover' $true
        Write-Output ("Explicit -Path       : {0} (exists={1}, autoWaveSignOff={2}, handsOffMode={3}, adversarialDebate={4}, maxDebateRounds={5}, maxAutoFixRounds={6}, stopOnFinalCutover={7})" -f $Path, (Test-Path -LiteralPath $Path), $pWave.ToString().ToLowerInvariant(), $pHand.ToString().ToLowerInvariant(), $pDeb.ToString().ToLowerInvariant(), $pDebR, $pFixR, $pCut.ToString().ToLowerInvariant())
    }
    Write-Output 'Per-prompt overrides : [hands-off] | [approve-plan] | [auto-waves] | [manual-gates] | [debate-off] | [debate-on]'
    exit 0
}

$existing     = Read-ConfigFile $targetPath
$autoWave     = Get-JsonBoolProp $existing 'autoWaveSignOff' $true
$handsOffVal  = Get-JsonBoolProp $existing 'handsOffMode' $true
$debateVal    = Get-JsonBoolProp $existing 'adversarialDebate' $true
$debateRounds = Get-JsonIntProp  $existing 'maxDebateRounds' 2
$fixRounds    = Get-JsonIntProp  $existing 'maxAutoFixRounds' 3
$stopCutover  = Get-JsonBoolProp $existing 'stopOnFinalCutover' $true

if ($State -eq 'off') {
    $autoWave = $false
    if ([string]::IsNullOrWhiteSpace($HandsOff)) {
        $handsOffVal = $false
    }
} elseif ($State -eq 'on') {
    $autoWave = $true
}

if ($HandsOff -eq 'on') {
    $handsOffVal = $true
    if ($State -ne 'off') {
        $autoWave = $true
    }
} elseif ($HandsOff -eq 'off') {
    $handsOffVal = $false
}

if ($Debate -eq 'on') {
    $debateVal = $true
} elseif ($Debate -eq 'off') {
    $debateVal = $false
}

if ($PSBoundParameters.ContainsKey('MaxDebateRounds')) {
    $debateRounds = $MaxDebateRounds
}
if ($PSBoundParameters.ContainsKey('MaxAutoFixRounds')) {
    $fixRounds = $MaxAutoFixRounds
}

$newObj = [ordered]@{
    autoWaveSignOff    = $autoWave
    handsOffMode       = $handsOffVal
    adversarialDebate  = $debateVal
    maxDebateRounds    = $debateRounds
    maxAutoFixRounds   = $fixRounds
    stopOnFinalCutover = $stopCutover
}

$parentDir = Split-Path -Parent $targetPath
if (-not [string]::IsNullOrWhiteSpace($parentDir) -and -not (Test-Path -LiteralPath $parentDir)) {
    New-Item -ItemType Directory -Force -Path $parentDir | Out-Null
}

$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
$jsonText = ($newObj | ConvertTo-Json -Depth 4) + "`n"
[System.IO.File]::WriteAllText($targetPath, $jsonText, $utf8NoBom)

Write-Output ("Updated Product Factory mode in: {0}" -f $targetPath)
Write-Output ("  autoWaveSignOff={0}, handsOffMode={1}, adversarialDebate={2}, maxDebateRounds={3}, maxAutoFixRounds={4}, stopOnFinalCutover={5}" -f $autoWave.ToString().ToLowerInvariant(), $handsOffVal.ToString().ToLowerInvariant(), $debateVal.ToString().ToLowerInvariant(), $debateRounds, $fixRounds, $stopCutover.ToString().ToLowerInvariant())
