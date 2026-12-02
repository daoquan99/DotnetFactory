Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

try {
    [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
} catch {
    # Ignore console encoding errors in redirected hosts
}

function Write-NoOp {
    Write-Output '{}'
    exit 0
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

function Resolve-WorkspacePath {
    param($Payload)
    $cwd = [string](Get-JsonProp $Payload 'cwd')
    if (-not [string]::IsNullOrWhiteSpace($cwd)) {
        return $cwd
    }
    $wsPaths = Get-JsonProp $Payload 'workspacePaths'
    if ($wsPaths -and $wsPaths.Count -gt 0) {
        $first = [string]$wsPaths[0]
        if ($first -match '^file:///') {
            try { return ([Uri]::new($first)).LocalPath } catch { }
        }
        return $first
    }
    return ''
}

function Resolve-FactoryModeConfig {
    param(
        [string]$PromptText,
        [string]$WorkspaceRoot
    )
    $autoWave = $true
    $handsOff = $true
    $debate   = $true
    $debRounds = 2
    $fixRounds = 3
    $sources  = New-Object 'System.Collections.Generic.List[string]'

    $globalPath = if (-not [string]::IsNullOrWhiteSpace($env:PRODUCT_FACTORY_MODE_FILE)) {
        $env:PRODUCT_FACTORY_MODE_FILE
    } else {
        Join-Path $env:USERPROFILE '.gemini\config\product-factory-mode.json'
    }
    $gCfg = Read-JsonFileSafe $globalPath
    if ($null -ne $gCfg) {
        $sources.Add('global')
        $v = Get-JsonProp $gCfg 'autoWaveSignOff';   if ($null -ne $v) { $autoWave  = [bool]$v }
        $v = Get-JsonProp $gCfg 'handsOffMode';      if ($null -ne $v) { $handsOff  = [bool]$v }
        $v = Get-JsonProp $gCfg 'adversarialDebate'; if ($null -ne $v) { $debate    = [bool]$v }
        $v = Get-JsonProp $gCfg 'maxDebateRounds';   if ($null -ne $v -and ([int]$v -ge 1)) { $debRounds = [int]$v }
        $v = Get-JsonProp $gCfg 'maxAutoFixRounds';  if ($null -ne $v -and ([int]$v -ge 1)) { $fixRounds = [int]$v }
    }

    if (-not [string]::IsNullOrWhiteSpace($WorkspaceRoot)) {
        $wsPath = Join-Path $WorkspaceRoot '.agents\factory-mode.json'
        $wCfg = Read-JsonFileSafe $wsPath
        if ($null -ne $wCfg) {
            $sources.Add('workspace')
            $v = Get-JsonProp $wCfg 'autoWaveSignOff';   if ($null -ne $v) { $autoWave  = [bool]$v }
            $v = Get-JsonProp $wCfg 'handsOffMode';      if ($null -ne $v) { $handsOff  = [bool]$v }
            $v = Get-JsonProp $wCfg 'adversarialDebate'; if ($null -ne $v) { $debate    = [bool]$v }
            $v = Get-JsonProp $wCfg 'maxDebateRounds';   if ($null -ne $v -and ([int]$v -ge 1)) { $debRounds = [int]$v }
            $v = Get-JsonProp $wCfg 'maxAutoFixRounds';  if ($null -ne $v -and ([int]$v -ge 1)) { $fixRounds = [int]$v }
        }
    }

    if ($PromptText -match '(?i)(\[manual-gates?\]|auto-?wave\s*[:=]?\s*(off|false|0))') {
        $autoWave = $false; $handsOff = $false; $sources.Add('prompt([manual-gates])')
    }
    if ($PromptText -match '(?i)(\[auto-waves?\]|auto-?wave\s*[:=]?\s*(on|true|1))') {
        $autoWave = $true; $sources.Add('prompt([auto-waves])')
    }
    if ($PromptText -match '(?i)(\[hands-off\]|\[ceo-mode\])') {
        $handsOff = $true; $autoWave = $true; $sources.Add('prompt([hands-off])')
    }
    if ($PromptText -match '(?i)\[approve-plan\]') {
        $handsOff = $false; $sources.Add('prompt([approve-plan])')
    }
    if ($PromptText -match '(?i)\[debate-off\]') {
        $debate = $false; $sources.Add('prompt([debate-off])')
    } elseif ($PromptText -match '(?i)\[debate-on\]') {
        $debate = $true; $sources.Add('prompt([debate-on])')
    }

    if ($sources.Count -eq 0) { $sources.Add('default') }
    return @{
        AutoWaveSignOff   = $autoWave
        HandsOffMode      = $handsOff
        AdversarialDebate = $debate
        MaxDebateRounds   = $debRounds
        MaxAutoFixRounds  = $fixRounds
        Source            = ($sources -join ' -> ')
    }
}

function Resolve-FeProfile {
    param(
        [string]$PromptText,
        [string]$WorkspaceRoot
    )
    $framework = ''
    $fwSource = ''
    $tenancyMode = ''
    $tenantKeyName = ''
    $styling = ''
    $tenancySource = ''

    if (-not [string]::IsNullOrWhiteSpace($WorkspaceRoot) -and (Test-Path -LiteralPath $WorkspaceRoot)) {
        $feProfile = Read-JsonFileSafe (Join-Path $WorkspaceRoot '.agents\fe-profile.json')
        if ($null -eq $feProfile) {
            $feProfile = Read-JsonFileSafe (Join-Path $WorkspaceRoot '.agents\project-profile.json')
        }
        if ($null -ne $feProfile) {
            $fw = [string](Get-JsonProp $feProfile 'framework')
            if ([string]::IsNullOrWhiteSpace($fw)) { $fw = [string](Get-JsonProp $feProfile 'frontendFramework') }
            if (-not [string]::IsNullOrWhiteSpace($fw)) { $framework = $fw.Trim().ToLowerInvariant(); $fwSource = '.agents/fe-profile.json' }
            $tm = [string](Get-JsonProp $feProfile 'tenancyMode')
            if (-not [string]::IsNullOrWhiteSpace($tm)) { $tenancyMode = $tm.Trim().ToLowerInvariant(); $tenancySource = '.agents/fe-profile.json' }
            $tk = [string](Get-JsonProp $feProfile 'tenantKeyName')
            if (-not [string]::IsNullOrWhiteSpace($tk)) { $tenantKeyName = $tk.Trim() }
            $st = [string](Get-JsonProp $feProfile 'styling')
            if (-not [string]::IsNullOrWhiteSpace($st)) { $styling = $st.Trim() }
        }

        if ([string]::IsNullOrWhiteSpace($framework)) {
            if (Test-Path -LiteralPath (Join-Path $WorkspaceRoot 'angular.json')) {
                $framework = 'angular'; $fwSource = 'angular.json'
            } elseif ((Get-ChildItem -LiteralPath $WorkspaceRoot -Filter 'next.config.*' -ErrorAction SilentlyContinue | Measure-Object).Count -gt 0) {
                $framework = 'nextjs'; $fwSource = 'next.config.*'
            } elseif ((Get-ChildItem -LiteralPath $WorkspaceRoot -Filter 'vite.config.*' -ErrorAction SilentlyContinue | Measure-Object).Count -gt 0) {
                $framework = 'react-vite'; $fwSource = 'vite.config.*'
            }
        }
    }

    if ($PromptText -match '(?i)\[(?:fw:)?angular\]') {
        $framework = 'angular'; $fwSource = 'prompt'
    } elseif ($PromptText -match '(?i)\[(?:fw:)?(nextjs|next)\]') {
        $framework = 'nextjs'; $fwSource = 'prompt'
    } elseif ($PromptText -match '(?i)\[(?:fw:)?(react-vite|react|vite)\]') {
        $framework = 'react-vite'; $fwSource = 'prompt'
    } elseif ([string]::IsNullOrWhiteSpace($framework)) {
        if ($PromptText -match '(?i)\bangular\b') {
            $framework = 'angular'; $fwSource = 'prompt-intent'
        } elseif ($PromptText -match '(?i)\bnext\.?js\b|\bapp\s+router\b') {
            $framework = 'nextjs'; $fwSource = 'prompt-intent'
        } elseif ($PromptText -match '(?i)\breact\b|\bvite\b') {
            $framework = 'react-vite'; $fwSource = 'prompt-intent'
        }
    }

    if ($PromptText -match '(?i)\[single-tenant\]') {
        $tenancyMode = 'single-tenant'; $tenantKeyName = ''; $tenancySource = 'prompt([single-tenant])'
    } elseif ($PromptText -match '(?i)\[user-scoped\]') {
        $tenancyMode = 'user-scoped'; $tenantKeyName = ''; $tenancySource = 'prompt([user-scoped])'
    } elseif ($PromptText -match '(?i)\[multi-tenant(?::([A-Za-z][A-Za-z0-9_]*))?\]') {
        $tenancyMode = 'multi-tenant'
        if ($Matches.Count -gt 1 -and -not [string]::IsNullOrWhiteSpace($Matches[1])) { $tenantKeyName = $Matches[1] }
        $tenancySource = 'prompt([multi-tenant])'
    } elseif ($PromptText -match '(?i)\[service-public\]') {
        $tenancyMode = 'service-public'; $tenantKeyName = ''; $tenancySource = 'prompt([service-public])'
    }

    $fwHintMap = @{
        'react-vite' = 'Nap skill `fe-react-vite`, `fe-api-contract-state`, `fe-responsive-a11y-ui`.'
        'nextjs'     = 'Nap skill `fe-nextjs-app-router`, `fe-api-contract-state`, `fe-responsive-a11y-ui`.'
        'angular'    = 'Nap skill `fe-angular-modern`, `fe-api-contract-state`, `fe-responsive-a11y-ui`.'
    }

    $fwLine = if ([string]::IsNullOrWhiteSpace($framework)) {
        'Frontend Framework: chua chot (ho tro: react-vite | nextjs | angular). Pha 1 (fe-architect) chot ro framework vao `.agents/fe-profile.json`.'
    } else {
        $hint = if ($fwHintMap.ContainsKey($framework)) { $fwHintMap[$framework] } else { '' }
        $extra = if (-not [string]::IsNullOrWhiteSpace($styling)) { "; styling=$styling" } else { '' }
        "Frontend Framework: $framework (nguon=$fwSource$extra). $hint"
    }

    $tenancyLine = if ([string]::IsNullOrWhiteSpace($tenancyMode)) {
        'Tenancy / Isolation Scope: chua chot (single-tenant | user-scoped | multi-tenant | service-public). KHONG tu bia WorkspaceSwitcher hay /workspaces/:id neu backend khong phai Multi-Tenant.'
    } else {
        $tDetail = if ($tenancyMode -eq 'multi-tenant' -and -not [string]::IsNullOrWhiteSpace($tenantKeyName)) {
            "tenantKeyName=$tenantKeyName; nguon=$tenancySource"
        } else {
            "nguon=$tenancySource"
        }
        "Tenancy / Isolation Scope: $tenancyMode ($tDetail)."
    }

    return @{
        Framework   = $framework
        FwLine      = $fwLine
        TenancyLine = $tenancyLine
    }
}

function Resolve-ModelRoutingConfig {
    param(
        [string]$PromptText,
        [string]$WorkspaceRoot
    )
    $defaultPath = Join-Path $PSScriptRoot 'model-routing.json'
    $baseCfg = Read-JsonFileSafe $defaultPath

    $profileName = 'cross-family'
    $avoidCredits = $true
    $useFallbackStart = $false
    $sources = New-Object 'System.Collections.Generic.List[string]'

    if ($null -ne $baseCfg) {
        $sources.Add('plugin-default')
        $dp = [string](Get-JsonProp $baseCfg 'defaultProfile')
        if (-not [string]::IsNullOrWhiteSpace($dp)) { $profileName = $dp }
        $fp = Get-JsonProp $baseCfg 'fallbackPolicy'
        $ac = Get-JsonProp $fp 'avoidAiCreditsWhenFallbackAvailable'
        if ($null -ne $ac) { $avoidCredits = [bool]$ac }
    } else {
        $sources.Add('builtin-fallback')
    }

    $globalPath = if (-not [string]::IsNullOrWhiteSpace($env:FE_FACTORY_MODEL_FILE)) {
        $env:FE_FACTORY_MODEL_FILE
    } else {
        Join-Path $env:USERPROFILE '.gemini\config\fe-factory-models.json'
    }
    $gCfg = Read-JsonFileSafe $globalPath
    if ($null -ne $gCfg) {
        $sources.Add('global')
        $dp = [string](Get-JsonProp $gCfg 'defaultProfile')
        if (-not [string]::IsNullOrWhiteSpace($dp)) { $profileName = $dp }
        $fp = Get-JsonProp $gCfg 'fallbackPolicy'
        $ac = Get-JsonProp $fp 'avoidAiCreditsWhenFallbackAvailable'
        if ($null -ne $ac) { $avoidCredits = [bool]$ac }
    }

    $wCfg = $null
    if (-not [string]::IsNullOrWhiteSpace($WorkspaceRoot)) {
        $wsPath = Join-Path $WorkspaceRoot '.agents\fe-model-routing.json'
        $wCfg = Read-JsonFileSafe $wsPath
        if ($null -ne $wCfg) {
            $sources.Add('workspace')
            $dp = [string](Get-JsonProp $wCfg 'defaultProfile')
            if (-not [string]::IsNullOrWhiteSpace($dp)) { $profileName = $dp }
            $fp = Get-JsonProp $wCfg 'fallbackPolicy'
            $ac = Get-JsonProp $fp 'avoidAiCreditsWhenFallbackAvailable'
            if ($null -ne $ac) { $avoidCredits = [bool]$ac }
        }
    }

    if ($PromptText -match '(?i)\[(?:profile:)?gemini-only\]') {
        $profileName = 'gemini-only'; $sources.Add('prompt([gemini-only])')
    } elseif ($PromptText -match '(?i)\[(?:profile:)?budget\]') {
        $profileName = 'budget'; $sources.Add('prompt([budget])')
    } elseif ($PromptText -match '(?i)\[(?:profile:)?cross-family\]') {
        $profileName = 'cross-family'; $sources.Add('prompt([cross-family])')
    }

    if ($PromptText -match '(?i)\[(use-fallback|fallback-models)\]') {
        $useFallbackStart = $true; $sources.Add('prompt([use-fallback])')
    }
    if ($PromptText -match '(?i)\[allow-ai-credits\]') {
        $avoidCredits = $false; $sources.Add('prompt([allow-ai-credits])')
    } elseif ($PromptText -match '(?i)\[save-credits\]') {
        $avoidCredits = $true; $sources.Add('prompt([save-credits])')
    }

    $rolesMap = [ordered]@{}
    $profilesObj = Get-JsonProp $baseCfg 'profiles'
    $selectedProf = Get-JsonProp $profilesObj $profileName
    if ($null -eq $selectedProf) { $selectedProf = Get-JsonProp $profilesObj 'cross-family' }
    $baseRoles = Get-JsonProp $selectedProf 'roles'
    if ($null -ne $baseRoles) {
        foreach ($prop in $baseRoles.PSObject.Properties) {
            $val = $prop.Value
            $rolesMap[$prop.Name] = @{
                swarmWorker   = [string](Get-JsonProp $val 'swarmWorker')
                subagentModel = [string](Get-JsonProp $val 'subagentModel')
                onDemand      = ([bool](Get-JsonProp $val 'onDemand'))
                primary       = [string](Get-JsonProp $val 'primary')
                fallbacks     = @((Get-JsonProp $val 'fallbacks'))
            }
        }
    }

    $lines = New-Object 'System.Collections.Generic.List[string]'
    $lines.Add("Chinh sach phan tang Model FE (profile: $profileName; nguon: $($sources -join ' -> '); file: hooks/model-routing.json):")
    if ($avoidCredits) {
        $lines.Add('- Luat AI Credits & Fallback (save-credits): Goi swarm{action:"models", all:true} truoc khi add. Quota thuong Model chinh = 0 hoac loi capacity -> chuyen ngay sang Model phu de tiet kiem AI Credits; doi nong bang swarm{action:"model"} giu ngu canh.')
    } else {
        $lines.Add('- Luat AI Credits & Fallback (allow-ai-credits): Goi swarm{action:"models", all:true} truoc khi add. Uu tien model chinh ke ca khi dung AI Credits; chi chuyen Model phu khi loi capacity/khong kha dung.')
    }
    if ($useFallbackStart) {
        $lines.Add('- Che do [use-fallback]: Bat dau thang bang Model phu dau tien trong chuoi fallback cho tat ca worker.')
    }

    foreach ($roleName in $rolesMap.Keys) {
        $r = $rolesMap[$roleName]
        $fbText = (@($r.fallbacks | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) }) -join ' -> ')
        if ($roleName -eq 'coordinator') {
            $lines.Add("- coordinator (Phien chinh): Chinh=$($r.primary) | Phu=$fbText")
        } else {
            $odTag = if ($r.onDemand) { ' | On-demand' } else { '' }
            $lines.Add("- $roleName (Swarm @$($r.swarmWorker) | Subagent Model=`"$($r.subagentModel)`"$odTag): Chinh=$($r.primary) | Phu=$fbText")
        }
    }

    return ($lines -join "`n")
}

try {
    $rawInput = Read-StdinJsonText
    if ([string]::IsNullOrWhiteSpace($rawInput)) { Write-NoOp }

    $payload = $rawInput | ConvertFrom-Json
    if ($null -eq $payload) { Write-NoOp }

    $hookEvent = [string](Get-JsonProp $payload 'hook_event_name')
    $isClaudeStyle = $hookEvent -eq 'UserPromptSubmit'
    if ($isClaudeStyle) {
        $text = [string](Get-JsonProp $payload 'prompt')
    } else {
        $invNum = Get-JsonProp $payload 'invocationNum'
        if ($null -eq $invNum -or ([int]$invNum -ne 1)) { Write-NoOp }
        $text = [string](Get-JsonProp $payload 'lastUserInput')
    }
    if ([string]::IsNullOrWhiteSpace($text)) { Write-NoOp }

    $isMetaQuestion = $text -match '(?i)(^(làm\s+sao|tại\s+sao|sao\s+|giải\s+thích|cho\s+(mình\s+)?hỏi|what\s+|why\s+|how\s+do|can\s+you\s+explain)(?=\s|$)|viết\s+ra\s+file|báo\s+cáo|là\s+gì\??$)'
    if ($isMetaQuestion) { Write-NoOp }

    $wsRoot = Resolve-WorkspacePath $payload
    $isDotNetWorkspace = $false
    $isRustWorkspace = $false
    $isFeWorkspace = $false
    if (-not [string]::IsNullOrWhiteSpace($wsRoot) -and (Test-Path -LiteralPath $wsRoot)) {
        $isRustWorkspace = (Test-Path -LiteralPath (Join-Path $wsRoot 'Cargo.toml'))
        $isDotNetWorkspace = (
            ((Get-ChildItem -LiteralPath $wsRoot -Filter '*.sln' -ErrorAction SilentlyContinue | Measure-Object).Count -gt 0) -or
            ((Get-ChildItem -LiteralPath $wsRoot -Filter '*.slnx' -ErrorAction SilentlyContinue | Measure-Object).Count -gt 0) -or
            (Test-Path -LiteralPath (Join-Path $wsRoot 'Directory.Build.props'))
        )
        $isFeWorkspace = (
            (Test-Path -LiteralPath (Join-Path $wsRoot 'package.json')) -or
            (Test-Path -LiteralPath (Join-Path $wsRoot 'angular.json')) -or
            ((Get-ChildItem -LiteralPath $wsRoot -Filter 'next.config.*' -ErrorAction SilentlyContinue | Measure-Object).Count -gt 0) -or
            ((Get-ChildItem -LiteralPath $wsRoot -Filter 'vite.config.*' -ErrorAction SilentlyContinue | Measure-Object).Count -gt 0)
        )
    }

    $mentionsBackendOnly = ($text -match '(?i)(?<![A-Za-z0-9_])(\.net|dotnet|c#|csharp|rust|winforms?|wpf|blazor)(?![A-Za-z0-9_])') -and ($text -notmatch '(?i)\b(react|next\.?js|angular|vite|frontend|fe)\b')
    if ($mentionsBackendOnly) { Write-NoOp }

    $wantsFeBuild = $text -match '(?i)(xây(\s+(dựng|mới))?|tạo(\s+mới)?|build|dựng|làm|phát\s+triển|migrat\w*).{0,100}\b(react|vite|next\.?js|angular|frontend|spa|landing\s+page)\b'
    $wantsFeFeature = $isFeWorkspace -and (-not $isDotNetWorkspace) -and (-not $isRustWorkspace) -and ($text -match '(?i)(thêm\s+(tính\s+năng|chức\s+năng|màn\s+hình|trang|component|form|luồng)|phát\s+triển\s+|tích\s+hợp\s+|xây\s+(dựng\s+)?|implement\s+|add\s+(a\s+|new\s+)?(feature|page|screen|component)|build\s+|\[hands-off\]|\[ceo-mode\])')

    if (-not ($wantsFeBuild -or $wantsFeFeature)) { Write-NoOp }

    $cfg = Resolve-FactoryModeConfig -PromptText $text -WorkspaceRoot $wsRoot
    $feProf = Resolve-FeProfile -PromptText $text -WorkspaceRoot $wsRoot
    $modelRoutingBlock = Resolve-ModelRoutingConfig -PromptText $text -WorkspaceRoot $wsRoot

    $autoWaveLine = if ($cfg.AutoWaveSignOff) {
        "Auto-Wave Sign-off: ON (nguon: $($cfg.Source); toi da $($cfg.MaxAutoFixRounds) vong tu sua)."
    } else {
        "Auto-Wave Sign-off: OFF (nguon: $($cfg.Source) - Manual Gates)."
    }
    $handsOffLine = if ($cfg.HandsOffMode) {
        "Hands-Off Mode: ON — Tu chot PRD/FE Design (ghi gia dinh vao muc Gia dinh da tu chot) va tra goi Executive Delivery Package cuoi cung."
    } else {
        "Hands-Off Mode: OFF — Dung trinh PRD/FE Design de nguoi dung duyet truoc khi code."
    }
    $debateLine = if ($cfg.AdversarialDebate) {
        "Adversarial Debate: ON (toi da $($cfg.MaxDebateRounds) vong/cua). 4 cuc phan bien: fe-analyst <-> fe-arch <-> fe-reviewer (Red-Team XSS/SSR/Secret) <-> fe-contract & fe-qa."
    } else {
        "Adversarial Debate: OFF."
    }

    $msg = @"
[Auto-Orchestrator: frontend-product-factory] Phat hien yeu cau phat trien Frontend.
Nap skill `fe-sdlc-orchestrator` va `fe-architecture-bootstrap` (neu greenfield).
$($feProf.FwLine)
$($feProf.TenancyLine)
$autoWaveLine
$handsOffLine
$debateLine

$modelRoutingBlock

Ban dong vai **Coordinator** (khong tu code don le ca du an):
1. Neu o che do Swarm (`/swarm` hoac `/teamwork`): goi `swarm{action:"models", all:true}` kiem tra quota, tao doi FE theo bang Model chinh/phu (`fe-analyst`, `fe-arch`, `fe-ui`, `fe-state`, `fe-reviewer`, `fe-contract`, `fe-qa`; chi them `fe-perf` / `fe-devops` khi can).
2. Neu o che do thuong: dung `invoke_subagent` kem dung tham so `Model` (`pro` / `inherit` / `flash`).
3. Pha 3 bat buoc chay song song `fe-security-code-reviewer`, `fe-contract-guardian` (khi co API), `fe-qa-e2e-verifier` (tsc, lint, unit/component test, production build, va Playwright desktop + mobile 390px).
"@

    if ($isClaudeStyle) {
        $claudeOut = [ordered]@{
            hookSpecificOutput = [ordered]@{
                hookEventName     = 'UserPromptSubmit'
                additionalContext = $msg
            }
        }
        Write-Output ($claudeOut | ConvertTo-Json -Depth 6 -Compress)
        exit 0
    }

    $outObj = [ordered]@{
        injectSteps = @(
            @{
                systemMessage = @{
                    systemMessage = $msg
                }
            }
        )
        terminationBehavior = ''
    }
    Write-Output ($outObj | ConvertTo-Json -Depth 6 -Compress)
    exit 0
} catch {
    Write-NoOp
}
