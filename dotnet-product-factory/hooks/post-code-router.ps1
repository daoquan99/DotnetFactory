param(
    [ValidateSet('track', 'stop')]
    [string]$Mode = 'stop'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

try {
    [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
} catch {
    # Ignore console encoding errors in redirected hosts
}

function Read-StdinJsonText {
    if (-not [Console]::IsInputRedirected) {
        return ''
    }
    $reader = [System.IO.StreamReader]::new([Console]::OpenStandardInput(), [System.Text.UTF8Encoding]::new($false))
    $text = $reader.ReadToEnd()
    if ($null -eq $text) { return '' }
    return $text.Trim().TrimStart([char]0xFEFF)
}

function Write-AllowStop {
    Write-Output '{}'
    exit 0
}

function Get-JsonProp {
    param(
        $Obj,
        [string]$Name
    )
    if ($null -eq $Obj) { return $null }
    $match = $Obj.PSObject.Properties.Match($Name)
    if ($match.Count -gt 0) {
        return $match[0].Value
    }
    return $null
}

function Get-StateDir {
    if (-not [string]::IsNullOrWhiteSpace($env:PLUGIN_DATA)) {
        return $env:PLUGIN_DATA
    }
    return (Join-Path ([System.IO.Path]::GetTempPath()) 'dotnet-product-factory-hooks')
}

function Get-ConvKey {
    param($Payload)
    $raw = Get-JsonProp $Payload 'conversationId'
    if ([string]::IsNullOrWhiteSpace([string]$raw)) {
        $raw = Get-JsonProp $Payload 'session_id'
    }
    if ([string]::IsNullOrWhiteSpace([string]$raw)) {
        return 'default'
    }
    $clean = ([string]$raw) -replace '[^A-Za-z0-9_-]', '_'
    if ([string]::IsNullOrWhiteSpace($clean)) { return 'default' }
    return $clean
}

function Read-JsonFileSafe {
    param([string]$FilePath)
    if ([string]::IsNullOrWhiteSpace($FilePath) -or -not (Test-Path -LiteralPath $FilePath)) {
        return $null
    }
    try {
        $raw = [System.IO.File]::ReadAllText($FilePath, [System.Text.UTF8Encoding]::new($false))
        if ([string]::IsNullOrWhiteSpace($raw)) { return $null }
        return ($raw.Trim().TrimStart([char]0xFEFF) | ConvertFrom-Json)
    } catch {
        return $null
    }
}

function Get-AgentRoutingHints {
    param([string]$WorkspaceRoot)
    $hints = @{
        'security-code-reviewer'  = @{ subagent = 'pro';     primary = 'Claude Opus 5.5 (High)';     fallback = 'Gemini 4 Carbon (High)' }
        'migration-engineer'      = @{ subagent = 'inherit'; primary = 'Gemini 4 Neon (XHigh)';      fallback = 'Claude Sonnet 5.5 (High)' }
        'contract-guardian'       = @{ subagent = 'inherit'; primary = 'Claude Sonnet 5.5 (Medium)'; fallback = 'Gemini 4 Neon (High)' }
        'qa-verifier'             = @{ subagent = 'flash';   primary = 'Gemini 4 Hydrogen (High)';   fallback = 'Gemini 4 Neon (Medium)' }
        'devops-release-engineer' = @{ subagent = 'flash';   primary = 'Gemini 4 Hydrogen (High)';   fallback = 'Gemini 4 Neon (Medium)' }
    }

    $baseCfg = Read-JsonFileSafe (Join-Path $PSScriptRoot 'model-routing.json')
    $globalPath = if (-not [string]::IsNullOrWhiteSpace($env:PRODUCT_FACTORY_MODEL_FILE)) {
        $env:PRODUCT_FACTORY_MODEL_FILE
    } else {
        Join-Path $env:USERPROFILE '.gemini\config\product-factory-models.json'
    }
    $gCfg = Read-JsonFileSafe $globalPath
    $wCfg = if (-not [string]::IsNullOrWhiteSpace($WorkspaceRoot)) {
        Read-JsonFileSafe (Join-Path $WorkspaceRoot '.agents\model-routing.json')
    } else { $null }

    $profileName = 'cross-family'
    foreach ($c in @($baseCfg, $gCfg, $wCfg)) {
        $dp = [string](Get-JsonProp $c 'defaultProfile')
        if (-not [string]::IsNullOrWhiteSpace($dp)) { $profileName = $dp }
    }

    $profilesObj = Get-JsonProp $baseCfg 'profiles'
    $selectedProf = Get-JsonProp $profilesObj $profileName
    if ($null -eq $selectedProf) { $selectedProf = Get-JsonProp $profilesObj 'cross-family' }
    $baseRoles = Get-JsonProp $selectedProf 'roles'
    if ($null -ne $baseRoles) {
        foreach ($prop in $baseRoles.PSObject.Properties) {
            $val = $prop.Value
            $fbs = @((Get-JsonProp $val 'fallbacks'))
            $hints[$prop.Name] = @{
                subagent = [string](Get-JsonProp $val 'subagentModel')
                primary  = [string](Get-JsonProp $val 'primary')
                fallback = $(if ($fbs.Count -gt 0) { [string]$fbs[0] } else { '' })
            }
        }
    }

    foreach ($ov in @($gCfg, $wCfg)) {
        $ovRoles = Get-JsonProp $ov 'roles'
        if ($null -eq $ovRoles) { continue }
        foreach ($prop in $ovRoles.PSObject.Properties) {
            $val = $prop.Value
            if (-not $hints.ContainsKey($prop.Name)) {
                $hints[$prop.Name] = @{ subagent = 'inherit'; primary = ''; fallback = '' }
            }
            $sm = [string](Get-JsonProp $val 'subagentModel')
            if (-not [string]::IsNullOrWhiteSpace($sm)) { $hints[$prop.Name].subagent = $sm }
            $p = [string](Get-JsonProp $val 'primary')
            if (-not [string]::IsNullOrWhiteSpace($p)) { $hints[$prop.Name].primary = $p }
            $fbs = @((Get-JsonProp $val 'fallbacks'))
            if ($fbs.Count -gt 0 -and -not [string]::IsNullOrWhiteSpace([string]$fbs[0])) { $hints[$prop.Name].fallback = [string]$fbs[0] }
        }
    }

    return $hints
}

try {
    $rawInput = Read-StdinJsonText
    if ([string]::IsNullOrWhiteSpace($rawInput)) {
        Write-AllowStop
    }

    $payload = $rawInput | ConvertFrom-Json
    if ($null -eq $payload) {
        Write-AllowStop
    }

    $stateDir = Get-StateDir
    $convKey = Get-ConvKey $payload
    $stateFile = Join-Path $stateDir "$convKey.log"

    if ($Mode -eq 'track') {
        $err = Get-JsonProp $payload 'error'
        if (-not [string]::IsNullOrWhiteSpace([string]$err)) {
            Write-AllowStop
        }

        $editedPath = $null
        $toolCall = Get-JsonProp $payload 'toolCall'
        $argsObj = Get-JsonProp $toolCall 'args'
        if ($null -eq $argsObj) {
            $argsObj = Get-JsonProp $payload 'tool_input'
        }

        foreach ($key in @('Path', 'TargetFile', 'file_path', 'path', 'FilePath')) {
            $candidate = Get-JsonProp $argsObj $key
            if (-not [string]::IsNullOrWhiteSpace([string]$candidate)) {
                $editedPath = [string]$candidate
                break
            }
        }

        $editedPaths = New-Object 'System.Collections.Generic.List[string]'
        if (-not [string]::IsNullOrWhiteSpace($editedPath)) {
            $editedPaths.Add($editedPath.Trim())
        }

        # Codex CLI: apply_patch carries file paths inside the patch text.
        foreach ($key in @('command', 'patch', 'input')) {
            $patchText = Get-JsonProp $argsObj $key
            if ($patchText -is [array]) { $patchText = ($patchText -join "`n") }
            if (-not [string]::IsNullOrWhiteSpace([string]$patchText)) {
                foreach ($m in [regex]::Matches([string]$patchText, '(?m)^\*\*\* (?:Add|Update|Delete) File: (.+?)\s*$')) {
                    $editedPaths.Add($m.Groups[1].Value.Trim())
                }
            }
        }

        if ($editedPaths.Count -gt 0) {
            if (-not (Test-Path -LiteralPath $stateDir)) {
                New-Item -ItemType Directory -Force -Path $stateDir | Out-Null
            }
            Add-Content -LiteralPath $stateFile -Value $editedPaths -Encoding UTF8
        }

        Write-AllowStop
    }

    # Mode = stop
    $contActive = Get-JsonProp $payload 'continuationActive'
    $stopActive = Get-JsonProp $payload 'stop_hook_active'
    if (($contActive -eq $true) -or ($stopActive -eq $true)) {
        if (Test-Path -LiteralPath $stateFile) {
            Remove-Item -LiteralPath $stateFile -Force -ErrorAction SilentlyContinue
        }
        Write-AllowStop
    }

    $termReason = [string](Get-JsonProp $payload 'terminationReason')
    if (-not [string]::IsNullOrWhiteSpace($termReason) -and $termReason -ne 'NO_TOOL_CALL') {
        Write-AllowStop
    }

    if (-not (Test-Path -LiteralPath $stateFile)) {
        Write-AllowStop
    }

    $rawLines = @(Get-Content -LiteralPath $stateFile -Encoding UTF8 | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    Remove-Item -LiteralPath $stateFile -Force -ErrorAction SilentlyContinue

    if ($rawLines.Count -eq 0) {
        Write-AllowStop
    }

    $uniquePaths = New-Object 'System.Collections.Generic.List[string]'
    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($line in $rawLines) {
        $norm = $line.Trim().Replace('\', '/')
        if ($norm -match '(^|/)(dotnet-product-factory|rust-product-factory)/') { continue }
        if ($norm -match '\.(md|txt|png|jpg|jpeg|svg|gif|ico|pdf)$') { continue }
        if ($seen.Add($norm)) {
            $uniquePaths.Add($norm)
        }
    }

    if ($uniquePaths.Count -eq 0) {
        Write-AllowStop
    }

    $cwd = [string](Get-JsonProp $payload 'cwd')
    if ([string]::IsNullOrWhiteSpace($cwd)) {
        $wsPaths = Get-JsonProp $payload 'workspacePaths'
        if ($wsPaths -and $wsPaths.Count -gt 0) {
            $cwd = [string]$wsPaths[0]
        }
    }

    $isDotNetWorkspace = $false
    if (-not [string]::IsNullOrWhiteSpace($cwd) -and (Test-Path -LiteralPath $cwd)) {
        $isDotNetWorkspace = (
            ((Get-ChildItem -LiteralPath $cwd -Filter '*.sln' -ErrorAction SilentlyContinue | Measure-Object).Count -gt 0) -or
            ((Get-ChildItem -LiteralPath $cwd -Filter '*.slnx' -ErrorAction SilentlyContinue | Measure-Object).Count -gt 0) -or
            (Test-Path -LiteralPath (Join-Path $cwd 'Directory.Build.props'))
        )
    }

    $hasDotNetCode = $false
    $hasRustCode = $false
    foreach ($p in $uniquePaths) {
        if ($p -match '\.(cs|csproj|sln|slnx|props|targets|xaml|cshtml|razor)$' -or $p -match '(^|/)src/(Modules|Hosts|BuildingBlocks)/') {
            $hasDotNetCode = $true
        }
        if ($p -match '\.(rs|toml|lock)$' -or $p -match '(^|/)(crates/modules|crates/hosts|crates/building-blocks|\.rust-anything)/' -or $p -match '(^|/)migrations/.*\.sql$') {
            $hasRustCode = $true
        }
    }

    if (-not $hasDotNetCode) {
        if ($hasRustCode -or (-not $isDotNetWorkspace)) {
            Write-AllowStop
        }
    }

    $agents = New-Object 'System.Collections.Generic.List[string]'
    function Add-Agent([string]$Name) {
        if (-not $agents.Contains($Name)) {
            $agents.Add($Name)
        }
    }

    foreach ($p in $uniquePaths) {
        if ($p -match '(^|/)(Migrations|sql|infra/sql)/' -or $p -match '(DbContext|Configuration)\.cs$' -or $p -match '\.sql$') {
            Add-Agent 'migration-engineer'
        }
        if ($p -match '\.(cs|csproj|props|targets|xaml|cshtml|razor)$' -or $p -match '(^|/)src/(Modules|Hosts|BuildingBlocks)/' -or $p -match 'appsettings.*\.json$') {
            Add-Agent 'security-code-reviewer'
            Add-Agent 'qa-verifier'
        }
        if ($p -match '(\.Presentation|\.Contracts)(/|$)' -or $p -match '(^|/)(Presentation|Endpoints|Requests|Hubs|Contracts|Controllers|ViewModels|Components|Views|web)/' -or $p -match '(Endpoint|DtoV\d+)\.cs$' -or $p -match '\.(cshtml|razor)$') {
            Add-Agent 'contract-guardian'
            Add-Agent 'qa-verifier'
        }
        if ($p -match '(^|/)Dockerfile' -or $p -match '(^|/)(infra|\.github|src/Aspire)/' -or $p -match 'docker-compose.*\.ya?ml$') {
            Add-Agent 'devops-release-engineer'
        }
    }

    if ($agents.Count -eq 0) {
        Write-AllowStop
    }

    $previewList = @($uniquePaths | Select-Object -First 4 | ForEach-Object { Split-Path -Leaf $_ })
    $filesSummary = ($previewList -join ', ')
    if ($uniquePaths.Count -gt 4) {
        $filesSummary += " (+$($uniquePaths.Count - 4) file khác)"
    }

    $agentHints = Get-AgentRoutingHints -WorkspaceRoot $cwd
    $formattedAgents = @($agents | ForEach-Object {
        $h = $agentHints[$_]
        if ($null -ne $h) {
            $swarmHint = if (-not [string]::IsNullOrWhiteSpace($h.primary)) {
                if (-not [string]::IsNullOrWhiteSpace($h.fallback)) {
                    " | Swarm: $($h.primary) -> $($h.fallback)"
                } else {
                    " | Swarm: $($h.primary)"
                }
            } else { '' }
            "$_ (Model: $($h.subagent)$swarmHint)"
        } else {
            $_
        }
    })
    $agentsText = ($formattedAgents -join ', ')
    $reason = "Post-Code Auto-Routing (.NET): Phát hiện thay đổi ở [$filesSummary]. Trước khi báo cáo hoàn tất, hãy gọi đúng các agent kiểm định sau (bỏ qua agent bạn vừa chạy xong ở lượt này): $agentsText."

    # Claude Code / Codex CLI (payload has hook_event_name) continue the turn with decision=block;
    # Antigravity uses decision=continue.
    $isClaudeStyle = -not [string]::IsNullOrWhiteSpace([string](Get-JsonProp $payload 'hook_event_name'))
    $outObj = [ordered]@{
        decision = $(if ($isClaudeStyle) { 'block' } else { 'continue' })
        reason   = $reason
    }
    Write-Output ($outObj | ConvertTo-Json -Compress)
    exit 0
} catch {
    Write-AllowStop
}
