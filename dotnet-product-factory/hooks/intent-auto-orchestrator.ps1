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

function Read-ModeJson {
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
    $gCfg = Read-ModeJson $globalPath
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
        $wCfg = Read-ModeJson $wsPath
        if ($null -ne $wCfg) {
            $sources.Add('workspace')
            $v = Get-JsonProp $wCfg 'autoWaveSignOff';   if ($null -ne $v) { $autoWave  = [bool]$v }
            $v = Get-JsonProp $wCfg 'handsOffMode';      if ($null -ne $v) { $handsOff  = [bool]$v }
            $v = Get-JsonProp $wCfg 'adversarialDebate'; if ($null -ne $v) { $debate    = [bool]$v }
            $v = Get-JsonProp $wCfg 'maxDebateRounds';   if ($null -ne $v -and ([int]$v -ge 1)) { $debRounds = [int]$v }
            $v = Get-JsonProp $wCfg 'maxAutoFixRounds';  if ($null -ne $v -and ([int]$v -ge 1)) { $fixRounds = [int]$v }
        }
    }

    $manualPattern      = '(?i)(\[manual-gates?\]|auto-?wave\s*[:=]?\s*(off|false|0)|dừng\s+(hỏi|chờ|lại)\s+(mình\s+|tôi\s+)?(sau|ở)\s+(mỗi|từng)\s+wave|duyệt\s+từng\s+wave|chế\s+độ\s+duyệt\s+thủ\s+công)'
    $handsOffPattern    = '(?i)(\[hands-off\]|\[ceo-mode\]|hands-?off\s*[:=]?\s*(on|true|1)|chỉ\s+giao\s+yêu\s+cầu\s+và\s+nhận\s+kết\s+quả|tự\s+làm\s+từ\s+đầu\s+đến\s+cuối)'
    $approvePlanPattern = '(?i)(\[approve-plan\]|hands-?off\s*[:=]?\s*(off|false|0)|duyệt\s+plan\s+trước)'
    $autoWavePattern    = '(?i)(\[auto-waves?\]|auto-?wave\s*[:=]?\s*(on|true|1)|tự\s+(chạy|duyệt|chuyển)\s+(xuyên\s+suốt|liên\s+tục|giữa\s+các)\s+wave|không\s+(cần\s+)?dừng\s+hỏi\s+(mình\s+|tôi\s+)?giữa\s+các\s+wave)'
    $debateOffPattern   = '(?i)(\[debate-off\]|debate\s*[:=]?\s*(off|false|0)|bỏ\s+qua\s+phản\s+biện)'
    $debateOnPattern    = '(?i)(\[debate-on\]|\[debate\]|debate\s*[:=]?\s*(on|true|1))'

    if ($PromptText -match $manualPattern) {
        $autoWave = $false
        $handsOff = $false
        $sources.Add('prompt([manual-gates])')
    }
    if ($PromptText -match $autoWavePattern) {
        $autoWave = $true
        $sources.Add('prompt([auto-waves])')
    }
    if ($PromptText -match $handsOffPattern) {
        $handsOff = $true
        $autoWave = $true
        $sources.Add('prompt([hands-off])')
    }
    if ($PromptText -match $approvePlanPattern) {
        $handsOff = $false
        $sources.Add('prompt([approve-plan])')
    }
    if ($PromptText -match $debateOffPattern) {
        $debate = $false
        $sources.Add('prompt([debate-off])')
    } elseif ($PromptText -match $debateOnPattern) {
        $debate = $true
        $sources.Add('prompt([debate-on])')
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

function Resolve-ProjectProfile {
    param(
        [string]$PromptText,
        [string]$WorkspaceRoot
    )
    $projectType = ''
    $projectTypeSource = ''
    $tenancyMode = ''
    $tenantKeyName = ''
    $authMode = ''
    $tenancySource = ''

    if (-not [string]::IsNullOrWhiteSpace($WorkspaceRoot)) {
        $profilePath = Join-Path $WorkspaceRoot '.agents\project-profile.json'
        $pCfg = Read-ModeJson $profilePath
        if ($null -ne $pCfg) {
            $pt = [string](Get-JsonProp $pCfg 'projectType')
            if (-not [string]::IsNullOrWhiteSpace($pt)) {
                $projectType = $pt.Trim().ToLowerInvariant()
                $projectTypeSource = '.agents/project-profile.json'
            }
            $tm = [string](Get-JsonProp $pCfg 'tenancyMode')
            if (-not [string]::IsNullOrWhiteSpace($tm)) { $tenancyMode = $tm.Trim().ToLowerInvariant() }
            $tk = [string](Get-JsonProp $pCfg 'tenantKeyName')
            if (-not [string]::IsNullOrWhiteSpace($tk)) { $tenantKeyName = $tk.Trim() }
            $am = [string](Get-JsonProp $pCfg 'authMode')
            if (-not [string]::IsNullOrWhiteSpace($am)) { $authMode = $am.Trim() }
            if (-not [string]::IsNullOrWhiteSpace($tenancyMode)) { $tenancySource = '.agents/project-profile.json' }
        }
    }

    # Explicit prompt tags for projectType win over profile file
    if ($PromptText -match '(?i)\[(?:type:)?(class-library|nuget-lib)\]') {
        $projectType = 'class-library'; $projectTypeSource = 'prompt'
    } elseif ($PromptText -match '(?i)\[(?:type:)?winforms?\]') {
        $projectType = 'winforms'; $projectTypeSource = 'prompt'
    } elseif ($PromptText -match '(?i)\[(?:type:)?wpf\]') {
        $projectType = 'wpf'; $projectTypeSource = 'prompt'
    } elseif ($PromptText -match '(?i)\[(?:type:)?(aspnet-mvc|mvc)\]') {
        $projectType = 'aspnet-mvc'; $projectTypeSource = 'prompt'
    } elseif ($PromptText -match '(?i)\[(?:type:)?blazor\]') {
        $projectType = 'blazor'; $projectTypeSource = 'prompt'
    } elseif ($PromptText -match '(?i)\[(?:type:)?worker-service\]') {
        $projectType = 'worker-service'; $projectTypeSource = 'prompt'
    } elseif ($PromptText -match '(?i)\[(?:type:)?web-api\]') {
        $projectType = 'web-api'; $projectTypeSource = 'prompt'
    } elseif ([string]::IsNullOrWhiteSpace($projectType)) {
        # Lightweight keyword inference when not pinned in project-profile.json
        if ($PromptText -match '(?i)\bwinforms?\b|windows\s+forms') {
            $projectType = 'winforms'; $projectTypeSource = 'prompt-intent'
        } elseif ($PromptText -match '(?i)\bwpf\b') {
            $projectType = 'wpf'; $projectTypeSource = 'prompt-intent'
        } elseif ($PromptText -match '(?i)\bblazor\b') {
            $projectType = 'blazor'; $projectTypeSource = 'prompt-intent'
        } elseif ($PromptText -match '(?i)asp\.net(\s+core)?\s+mvc|\bmvc\b') {
            $projectType = 'aspnet-mvc'; $projectTypeSource = 'prompt-intent'
        } elseif ($PromptText -match '(?i)(class\s+library|nuget|thư\s+viện|thu\s+vien|\bsdk\b|\bpackage\b|\blib\b)') {
            $projectType = 'class-library'; $projectTypeSource = 'prompt-intent'
        } elseif ($PromptText -match '(?i)(worker\s+service|background\s+worker|daemon\s+service)') {
            $projectType = 'worker-service'; $projectTypeSource = 'prompt-intent'
        }
    }

    if ($PromptText -match '(?i)\[single-tenant\]') {
        $tenancyMode = 'single-tenant'
        $tenantKeyName = ''
        $tenancySource = 'prompt([single-tenant])'
    } elseif ($PromptText -match '(?i)\[user-scoped\]') {
        $tenancyMode = 'user-scoped'
        $tenantKeyName = ''
        $tenancySource = 'prompt([user-scoped])'
    } elseif ($PromptText -match '(?i)\[multi-tenant(?::([A-Za-z][A-Za-z0-9_]*))?\]') {
        $tenancyMode = 'multi-tenant'
        if ($Matches.Count -gt 1 -and -not [string]::IsNullOrWhiteSpace($Matches[1])) {
            $tenantKeyName = $Matches[1]
        }
        $tenancySource = 'prompt([multi-tenant])'
    } elseif ($PromptText -match '(?i)\[service-public\]') {
        $tenancyMode = 'service-public'
        $tenantKeyName = ''
        $tenancySource = 'prompt([service-public])'
    }

    $archetypeHintMap = @{
        'class-library'  = 'Nap nhom skill `dotnet-class-library`, `dotnet-nuget-publishing`, `dotnet-aot-serialization` (va `dotnet-roslyn-source-generators` neu can). Giu cau truc gon (src/<Lib> + tests/<Lib>.UnitTests); KHONG ep 8-project Modular Monolith / EF Core / Outbox.'
        'wpf'            = 'Nap nhom skill `dotnet-wpf`, `dotnet-wpf-xaml-styling`, `dotnet-mvvm-toolkit-di` (va `dotnet-desktop-packaging-interop` khi dong goi/interop) cung on-demand agent `dotnet-desktop-engineer`. KHONG ep 8-project Web API / Outbox neu khong can.'
        'winforms'       = 'Nap nhom skill `dotnet-winforms`, `dotnet-winforms-binding-controls`, `dotnet-mvvm-toolkit-di` (va `dotnet-desktop-packaging-interop` khi dong goi/interop) cung on-demand agent `dotnet-desktop-engineer`. KHONG ep 8-project Web API / Outbox.'
        'aspnet-mvc'     = 'Nap nhom skill `dotnet-aspnet-mvc`, `dotnet-aspnet-mvc-razor-ui`, `dotnet-aspnet-mvc-security-testing` cung on-demand agent `dotnet-web-ui-engineer`.'
        'blazor'         = 'Nap nhom skill `dotnet-blazor`, `dotnet-blazor-forms-validation`, `dotnet-blazor-data-state`, `dotnet-blazor-auth-jsinterop`, `dotnet-blazor-testing` cung on-demand agent `dotnet-web-ui-engineer`.'
        'worker-service' = 'Nap skill `dotnet-outbox-messaging-workers`, `dotnet-csharp-concurrency`, `dotnet-observability-resilience`.'
        'web-api'        = 'Nap skill `dotnet-modular-monolith-bootstrap` / `dotnet-cqrs-vertical-slice` / `dotnet-minimal-api-contracts`.'
    }

    $archetypeLine = if ([string]::IsNullOrWhiteSpace($projectType)) {
        'Project Archetype: chua chot (ho tro: web-api | class-library | wpf | winforms | aspnet-mvc | blazor | worker-service). Pha 1 chot ro `projectType` vao `.agents/project-profile.json` va CHI nap skill dung archetype (khong ap kien truc Web API 8-project cho Library/Desktop).'
    } else {
        $hint = if ($archetypeHintMap.ContainsKey($projectType)) { $archetypeHintMap[$projectType] } else { '' }
        "Project Archetype: $projectType (nguon=$projectTypeSource). $hint"
    }

    $tenancyLine = if ([string]::IsNullOrWhiteSpace($tenancyMode)) {
        'Tenancy / Isolation Scope: chua chot (chua co .agents/project-profile.json). Pha 1 (product-analyst + solution-architect) BAT BUOC chot 1 trong 4 che do: single-tenant | user-scoped | multi-tenant | service-public, ghi vao tech-design.md (va .agents/project-profile.json) — KHONG tu bia WorkspaceId/TenantId neu bai toan khong can Multi-Tenant.'
    } else {
        $details = New-Object 'System.Collections.Generic.List[string]'
        if ($tenancyMode -eq 'multi-tenant') {
            $keyLabel = if (-not [string]::IsNullOrWhiteSpace($tenantKeyName)) { $tenantKeyName } else { 'TenantKey (chot ten theo domain, vd. TenantId/WorkspaceId/OrganizationId)' }
            $details.Add("tenantKeyName=$keyLabel")
        } else {
            $details.Add('KHONG them WorkspaceId/TenantId; chi ap dung co lap theo dung che do nay')
        }
        if (-not [string]::IsNullOrWhiteSpace($authMode)) {
            $details.Add("authMode=$authMode")
        }
        $details.Add("nguon=$tenancySource")
        ("Tenancy / Isolation Scope: {0} ({1})." -f $tenancyMode, ($details -join '; '))
    }

    return @{
        ProjectType   = $projectType
        ArchetypeLine = $archetypeLine
        TenancyLine   = $tenancyLine
    }
}

function Resolve-ModelRoutingConfig {
    param(
        [string]$PromptText,
        [string]$WorkspaceRoot
    )
    $defaultPath = Join-Path $PSScriptRoot 'model-routing.json'
    $baseCfg = Read-ModeJson $defaultPath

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

    $globalPath = if (-not [string]::IsNullOrWhiteSpace($env:PRODUCT_FACTORY_MODEL_FILE)) {
        $env:PRODUCT_FACTORY_MODEL_FILE
    } else {
        Join-Path $env:USERPROFILE '.gemini\config\product-factory-models.json'
    }
    $gCfg = Read-ModeJson $globalPath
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
        $wsPath = Join-Path $WorkspaceRoot '.agents\model-routing.json'
        $wCfg = Read-ModeJson $wsPath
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
        $profileName = 'gemini-only'
        $sources.Add('prompt([gemini-only])')
    } elseif ($PromptText -match '(?i)\[(?:profile:)?budget\]') {
        $profileName = 'budget'
        $sources.Add('prompt([budget])')
    } elseif ($PromptText -match '(?i)\[(?:profile:)?cross-family\]') {
        $profileName = 'cross-family'
        $sources.Add('prompt([cross-family])')
    }

    if ($PromptText -match '(?i)\[(use-fallback|fallback-models)\]') {
        $useFallbackStart = $true
        $sources.Add('prompt([use-fallback])')
    }
    if ($PromptText -match '(?i)\[allow-ai-credits\]') {
        $avoidCredits = $false
        $sources.Add('prompt([allow-ai-credits])')
    } elseif ($PromptText -match '(?i)\[save-credits\]') {
        $avoidCredits = $true
        $sources.Add('prompt([save-credits])')
    }

    $rolesMap = [ordered]@{}
    $profilesObj = Get-JsonProp $baseCfg 'profiles'
    $selectedProf = Get-JsonProp $profilesObj $profileName
    if ($null -eq $selectedProf) {
        $selectedProf = Get-JsonProp $profilesObj 'cross-family'
    }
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

    foreach ($ov in @($gCfg, $wCfg)) {
        if ($null -eq $ov) { continue }
        $ovRoles = Get-JsonProp $ov 'roles'
        if ($null -eq $ovRoles) { continue }
        foreach ($prop in $ovRoles.PSObject.Properties) {
            $val = $prop.Value
            if (-not $rolesMap.Contains($prop.Name)) {
                $rolesMap[$prop.Name] = @{ swarmWorker = $prop.Name; subagentModel = 'inherit'; primary = ''; fallbacks = @() }
            }
            $p = [string](Get-JsonProp $val 'primary')
            if (-not [string]::IsNullOrWhiteSpace($p)) { $rolesMap[$prop.Name].primary = $p }
            $fb = Get-JsonProp $val 'fallbacks'
            if ($null -ne $fb -and @($fb).Count -gt 0) { $rolesMap[$prop.Name].fallbacks = @($fb) }
            $sm = [string](Get-JsonProp $val 'subagentModel')
            if (-not [string]::IsNullOrWhiteSpace($sm)) { $rolesMap[$prop.Name].subagentModel = $sm }
        }
    }

    $lines = New-Object 'System.Collections.Generic.List[string]'
    $lines.Add("Chinh sach phan tang Model (profile: $profileName; nguon: $($sources -join ' -> '); file: hooks/model-routing.json; neu prompt chi dinh model khac thi theo prompt):")
    if ($avoidCredits) {
        $lines.Add('- Luat AI Credits & Fallback (save-credits): Goi swarm{action:"models", all:true} truoc khi add. Neu quota thuong cua Model chinh = 0 hoac loi capacity -> chuyen ngay sang Model phu de tiet kiem AI Credits (chi dung AI Credits khi ca chinh lan phu deu het). Khi worker dang chay het quota, dung swarm{action:"model"} doi nong de giu ngu canh.')
    } else {
        $lines.Add('- Luat AI Credits & Fallback (allow-ai-credits): Goi swarm{action:"models", all:true} truoc khi add. Uu tien model chinh ke ca khi dung AI Credits; chi chuyen sang Model phu khi model chinh loi capacity / khong kha dung. Khi can doi giua chung, dung swarm{action:"model"} de giu ngu canh.')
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
    if ([string]::IsNullOrWhiteSpace($rawInput)) {
        Write-NoOp
    }

    $payload = $rawInput | ConvertFrom-Json
    if ($null -eq $payload) {
        Write-NoOp
    }

    # Claude Code / Codex CLI send UserPromptSubmit with `prompt`; Antigravity sends PreInvocation.
    $hookEvent = [string](Get-JsonProp $payload 'hook_event_name')
    $isClaudeStyle = $hookEvent -eq 'UserPromptSubmit'
    if ($isClaudeStyle) {
        $text = [string](Get-JsonProp $payload 'prompt')
    } else {
        $invNum = Get-JsonProp $payload 'invocationNum'
        if ($null -eq $invNum -or ([int]$invNum -ne 1)) {
            Write-NoOp
        }
        $text = [string](Get-JsonProp $payload 'lastUserInput')
    }
    if ([string]::IsNullOrWhiteSpace($text)) {
        Write-NoOp
    }

    $isMetaQuestion = $text -match '(?i)(^(làm\s+sao|tại\s+sao|sao\s+|giải\s+thích|cho\s+(mình\s+)?hỏi|what\s+|why\s+|how\s+do|can\s+you\s+explain)(?=\s|$)|viết\s+ra\s+file|tạo\s+.*file\s+md|báo\s+cáo|prompt\s+như\s+nào|làm\s+thế\s+nào|là\s+gì\??$)'
    if ($isMetaQuestion) {
        Write-NoOp
    }

    $wsRoot = Resolve-WorkspacePath $payload
    $isRustWorkspace = $false
    $isDotNetWorkspace = $false
    if (-not [string]::IsNullOrWhiteSpace($wsRoot) -and (Test-Path -LiteralPath $wsRoot)) {
        $isRustWorkspace = (
            (Test-Path -LiteralPath (Join-Path $wsRoot 'Cargo.toml')) -or
            (Test-Path -LiteralPath (Join-Path $wsRoot '.rust-anything'))
        )
        $isDotNetWorkspace = (
            ((Get-ChildItem -LiteralPath $wsRoot -Filter '*.sln' -ErrorAction SilentlyContinue | Measure-Object).Count -gt 0) -or
            ((Get-ChildItem -LiteralPath $wsRoot -Filter '*.slnx' -ErrorAction SilentlyContinue | Measure-Object).Count -gt 0) -or
            (Test-Path -LiteralPath (Join-Path $wsRoot 'Directory.Build.props'))
        )
    }

    $wantsDotNetMigrate = $text -match '(?i)(migrat\w*|chuyển(\s+đổi)?|port|viết\s+lại|rewrite|convert).{0,100}(?<![A-Za-z0-9_])(\.net|dotnet|c#|csharp|winforms?|wpf|blazor|asp\.net)(?![A-Za-z0-9_])'
    $wantsDotNetBuild   = $text -match '(?i)(xây(\s+(dựng|mới))?|tạo(\s+mới)?|build|dựng|làm|phát\s+triển)\s+(một\s+|1\s+)?(dự\s+án|app|ứng\s+dụng|backend|hệ\s+thống|saas|api|web|thư\s+viện|thu\s+vien|library|lib|package|nuget|desktop|winforms?|wpf|blazor|mvc|công\s+cụ|tool).{0,100}(?<![A-Za-z0-9_])(\.net|dotnet|c#|csharp|winforms?|wpf|blazor|asp\.net)(?![A-Za-z0-9_])'
    $wantsFeaturePrompt = $text -match '(?i)(thêm\s+(tính\s+năng|chức\s+năng|module|api|endpoint|màn\s+hình|form|view|component|luồng)|phát\s+triển\s+(tính\s+năng|chức\s+năng|module)|tích\s+hợp\s+|xây\s+(dựng\s+)?(tính\s+năng|chức\s+năng|module)|implement\s+(a\s+|the\s+)?(feature|module|endpoint|workflow|screen|component)|add\s+(a\s+|new\s+)?(feature|module|endpoint|support\s+for)|build\s+(a\s+|new\s+)?(feature|module)|\[hands-off\]|\[ceo-mode\])'
    $mentionsRust = $text -match '(?i)\brust\b'
    $wantsDotNetFeature = $isDotNetWorkspace -and (-not $isRustWorkspace) -and (-not $mentionsRust) -and $wantsFeaturePrompt

    if (-not ($wantsDotNetMigrate -or $wantsDotNetBuild -or $wantsDotNetFeature)) {
        Write-NoOp
    }

    $cfg = Resolve-FactoryModeConfig -PromptText $text -WorkspaceRoot $wsRoot
    $profileInfo = Resolve-ProjectProfile -PromptText $text -WorkspaceRoot $wsRoot
    $projectProfileLine = $profileInfo.ArchetypeLine + "`n" + $profileInfo.TenancyLine
    $modelRoutingBlock = Resolve-ModelRoutingConfig -PromptText $text -WorkspaceRoot $wsRoot

    $trackHint = if ($wantsDotNetMigrate) {
        'Migration sang .NET (Contract-First + Golden Characterization Tests). Nap ngay skill `sdlc-orchestrator` va `dotnet-legacy-migration`.'
    } elseif ($wantsDotNetBuild) {
        switch ($profileInfo.ProjectType) {
            'class-library'  { 'Greenfield .NET Class Library / NuGet. Nap ngay skill `sdlc-orchestrator` va `dotnet-class-library`.' }
            'wpf'            { 'Greenfield .NET WPF Desktop. Nap ngay skill `sdlc-orchestrator` va `dotnet-wpf`.' }
            'winforms'       { 'Greenfield .NET WinForms Desktop. Nap ngay skill `sdlc-orchestrator` va `dotnet-winforms`.' }
            'aspnet-mvc'     { 'Greenfield ASP.NET Core MVC Web. Nap ngay skill `sdlc-orchestrator` va `dotnet-aspnet-mvc`.' }
            'blazor'         { 'Greenfield ASP.NET Core Blazor Web. Nap ngay skill `sdlc-orchestrator` va `dotnet-blazor`.' }
            'worker-service' { 'Greenfield .NET Worker Service. Nap ngay skill `sdlc-orchestrator`, `dotnet-outbox-messaging-workers` va `dotnet-observability-resilience`.' }
            default          { 'Greenfield .NET Solution. Nap ngay skill `sdlc-orchestrator` va skill dung archetype (`dotnet-modular-monolith-bootstrap` neu la Web API).' }
        }
    } else {
        'Feature Delivery (.NET). Nap ngay skill `sdlc-orchestrator` va skill dung archetype cua du an.'
    }
    $autoWaveLine = if ($cfg.AutoWaveSignOff) {
        "Auto-Wave Sign-off: ON (nguon: $($cfg.Source); toi da $($cfg.MaxAutoFixRounds) vong tu sua). Giua cac Wave KHONG DUNG HOI NGUOI DUNG: @architect + @reviewer + @verifier ky duyet noi bo xong tu dong sang Wave ke."
    } else {
        "Auto-Wave Sign-off: OFF (nguon: $($cfg.Source) - che do Manual Gates). Dung hoi nguoi dung xac nhan o Gate 1 (PRD), Gate 2 (Tech Design) va Gate 3 sau moi Wave."
    }
    $handsOffLine = if ($cfg.HandsOffMode) {
        "Hands-Off Mode: ON — Bo qua dung hoi o Gate 1 & Gate 2. Team tu hop phan bien va chot Plan/Contract, tu chon phuong an mac dinh an toan nhat cho chi tiet phu (ghi vao muc Gia dinh da tu chot) va tra goi Executive Delivery Package cuoi cung. Chi dung hoi nguoi dung o 4 diem cung: (1) vuot $($cfg.MaxAutoFixRounds) vong sua loi, (2) thieu quyet dinh nghiep vu cot loi khong co mac dinh an toan, (3) thieu secret/runtime that, (4) truoc cutover production/hanh dong pha huy."
    } else {
        "Hands-Off Mode: OFF — Dung trinh PRD/Tech Design de nguoi dung duyet truoc khi viet code."
    }
    $debateLine = if ($cfg.AdversarialDebate) {
        "Adversarial Debate: ON (toi da $($cfg.MaxDebateRounds) vong/cua). Ap dung Anti-Sycophancy: 4 cuc phan bien (analyst <-> architect <-> reviewer Red-Team <-> contract/verifier QC) tranh luan [proposal] -> [challenge] (chi BLOCKER/P0/P1 moi chan; NIT/P2 chi ghi chu) -> [revise] -> [approved] hoac Coordinator ra phan quyet [ruling] o CA Plan Debate (truoc code) LAN Code/QA Review (sau code)."
    } else {
        "Adversarial Debate: OFF — Bo qua vong tranh bien, giu kiem tra build/test/ArchitectureTests/security co ban."
    }

    $actionLabel = if ($wantsDotNetMigrate) { 'migrate du an sang .NET / C#' } elseif ($wantsDotNetBuild) { 'xay dung san pham .NET / C#' } else { 'phat trien tinh nang .NET / C#' }
    $template = @'
[Auto-Orchestrator: dotnet-product-factory] Phat hien yeu cau __ACTION__.
__TRACK__
__PROJECT_PROFILE_LINE__
__AUTO_WAVE_LINE__
__HANDS_OFF_LINE__
__DEBATE_LINE__

__MODEL_ROUTING_BLOCK__

Ban dong vai **Coordinator** (khong tu code don le ca du an):
1. Neu dang o che do Swarm (`/swarm` hoac `/teamwork`): goi `swarm{action:"models", all:true}` kiem tra quota, sau do tao doi phan bien dung Model chinh/phu theo bang tren (`analyst`, `architect`, `backend`, `migration`, `frontend` neu co UI, `reviewer`, `contract`, `verifier`; giu `narrator`/`monitor` khong truyen `model`). Quy trinh board: @analyst + @architect dang `[proposal]` -> @reviewer & @verifier phan bien `[challenge]` -> `[revise]` toi da __MAX_DEBATE__ vong (het vong 2 Coordinator ra `[ruling]`) -> moi giao @backend/@migration/@frontend thi cong -> Pha 3 @reviewer & @contract & @verifier audit ca chat luong test -> dat het moi `@coordinator [done]` tra thanh qua cuoi.
2. Neu o che do thuong: dung `invoke_subagent` kem dung tham so `Model` (`pro` / `inherit` / `flash` theo bang tren). Cho reviewer & qa-verifier phan bien Plan truoc khi giao builder thi cong.
3. Trong Pha 3, chay song song 3 agent chi doc `security-code-reviewer` (`Model="pro"`), `contract-guardian` (`Model="inherit"`), `qa-verifier` (`Model="flash"` — chay `dotnet build`, `UnitTests`, `ArchitectureTests`, FE build va audit do that cua test). Neu con BLOCKER/P0/P1 hoac fail, gui `send_message` toi `root-cause-investigator` (`Model="pro"`) va builder sua roi kiem tra lai toi da __MAX_ROUNDS__ vong.
4. Khi giao thanh qua cuoi cho nguoi dung, bat buoc gom 3 muc: (1) Tom tat tinh nang & cach chay/demo, (2) Bien ban phan bien noi bo + quyet dinh `[ruling]` + `Gia dinh da tu chot`, (3) Bang chung QA/QC da chay that.
'@
    $msg = $template.Replace('__ACTION__', $actionLabel).Replace('__TRACK__', $trackHint).Replace('__PROJECT_PROFILE_LINE__', $projectProfileLine).Replace('__AUTO_WAVE_LINE__', $autoWaveLine).Replace('__HANDS_OFF_LINE__', $handsOffLine).Replace('__DEBATE_LINE__', $debateLine).Replace('__MODEL_ROUTING_BLOCK__', $modelRoutingBlock).Replace('__MAX_DEBATE__', [string]$cfg.MaxDebateRounds).Replace('__MAX_ROUNDS__', [string]$cfg.MaxAutoFixRounds)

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
