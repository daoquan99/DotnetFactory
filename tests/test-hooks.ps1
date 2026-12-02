Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$pluginRoot = Join-Path $repoRoot 'dotnet-product-factory'
$routingFile = Join-Path $pluginRoot 'hooks\model-routing.json'
$intentScript = Join-Path $pluginRoot 'hooks\intent-auto-orchestrator.ps1'
$postCodeScript = Join-Path $pluginRoot 'hooks\post-code-router.ps1'
$scaffoldScript = Join-Path $pluginRoot 'skills\dotnet-module-scaffold\scripts\new-module.ps1'

$script:Passed = 0
$script:Failed = 0

function Assert-True {
    param(
        [bool]$Condition,
        [string]$Message
    )
    if ($Condition) {
        $script:Passed++
        Write-Output "  [PASS] $Message"
    } else {
        $script:Failed++
        Write-Output "  [FAIL] $Message"
    }
}

function Invoke-HookWithStdin {
    param(
        [string]$ScriptPath,
        [string[]]$ScriptArgs = @(),
        [string]$StdinText,
        [hashtable]$EnvVars = @{}
    )
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = 'powershell.exe'
    $argParts = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + $ScriptPath + '"')) + $ScriptArgs
    $psi.Arguments = ($argParts -join ' ')
    $psi.UseShellExecute = $false
    $psi.RedirectStandardInput = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.StandardOutputEncoding = [System.Text.UTF8Encoding]::new($false)
    $psi.StandardErrorEncoding = [System.Text.UTF8Encoding]::new($false)

    foreach ($k in $EnvVars.Keys) {
        $psi.EnvironmentVariables[$k] = [string]$EnvVars[$k]
    }

    $proc = New-Object System.Diagnostics.Process
    $proc.StartInfo = $psi
    [void]$proc.Start()

    $utf8NoBom = [System.Text.UTF8Encoding]::new($false)
    $writer = New-Object System.IO.StreamWriter($proc.StandardInput.BaseStream, $utf8NoBom)
    $writer.Write($StdinText)
    $writer.Flush()
    $writer.Close()

    $stdout = $proc.StandardOutput.ReadToEnd()
    $stderr = $proc.StandardError.ReadToEnd()
    $proc.WaitForExit()

    return [PSCustomObject]@{
        ExitCode = $proc.ExitCode
        StdOut   = $stdout.Trim()
        StdErr   = $stderr.Trim()
    }
}

Write-Output '=== 1. Validate hooks/model-routing.json schema ==='
Assert-True (Test-Path -LiteralPath $routingFile) 'model-routing.json exists'
if (Test-Path -LiteralPath $routingFile) {
    $rawJson = [System.IO.File]::ReadAllText($routingFile, [System.Text.UTF8Encoding]::new($false))
    $cfg = $rawJson | ConvertFrom-Json
    Assert-True ($rawJson -notmatch 'Gemini 4 Argon') 'model-routing.json contains no stale Gemini 4 Argon'
    Assert-True ($cfg.defaultProfile -eq 'cross-family') 'defaultProfile is cross-family'
    Assert-True ($cfg.fallbackPolicy.avoidAiCreditsWhenFallbackAvailable -eq $true) 'default fallbackPolicy avoids AI Credits when fallback is available'

    $expectedRoles = @(
        'coordinator',
        'solution-architect',
        'security-code-reviewer',
        'root-cause-investigator',
        'backend-engineer',
        'migration-engineer',
        'frontend-engineer',
        'product-analyst',
        'contract-guardian',
        'qa-verifier',
        'devops-release-engineer',
        'e2e-browser-tester',
        'performance-reliability-engineer',
        'dotnet-desktop-engineer',
        'dotnet-web-ui-engineer'
    )
    foreach ($profileName in @('cross-family', 'gemini-only', 'budget')) {
        $prof = $cfg.profiles.PSObject.Properties[$profileName]
        Assert-True ($null -ne $prof) "Profile '$profileName' exists"
        if ($null -ne $prof) {
            foreach ($role in $expectedRoles) {
                $r = $prof.Value.roles.PSObject.Properties[$role]
                Assert-True ($null -ne $r -and -not [string]::IsNullOrWhiteSpace($r.Value.primary) -and $r.Value.fallbacks.Count -ge 1) "Profile '$profileName' defines primary + fallback for '$role'"
            }
            foreach ($odRole in @('e2e-browser-tester', 'performance-reliability-engineer', 'dotnet-desktop-engineer', 'dotnet-web-ui-engineer')) {
                $od = $prof.Value.roles.PSObject.Properties[$odRole]
                Assert-True ($null -ne $od -and $od.Value.onDemand -eq $true) "Profile '$profileName' marks $odRole as onDemand"
            }
        }
    }
}

Write-Output '=== 2. Test intent-auto-orchestrator.ps1 (model routing + flexible tenancy) ==='
$tmpRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("dotnet-factory-test-" + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $tmpRoot | Out-Null
$isolatedEnv = @{
    PRODUCT_FACTORY_MODE_FILE  = (Join-Path $tmpRoot 'no-global-mode.json')
    PRODUCT_FACTORY_MODEL_FILE = (Join-Path $tmpRoot 'no-global-models.json')
}

try {
    # 2a. Default Antigravity PreInvocation -> cross-family + undecided tenancy reminder
    $payloadDefault = @{
        invocationNum = 1
        lastUserInput = 'Xây dựng hệ thống quản lý bán hàng bằng .NET'
        cwd           = $tmpRoot
    } | ConvertTo-Json -Compress

    $resDefault = Invoke-HookWithStdin -ScriptPath $intentScript -StdinText $payloadDefault -EnvVars $isolatedEnv
    Assert-True ($resDefault.ExitCode -eq 0) 'intent hook exits 0 for default .NET build prompt'
    $objDefault = $resDefault.StdOut | ConvertFrom-Json
    $msgDefault = $objDefault.injectSteps[0].systemMessage.systemMessage
    Assert-True ($msgDefault -match 'cross-family') 'default output uses cross-family profile'
    Assert-True ($msgDefault -match 'Claude Opus 5\.5 \(High\)') 'default output includes Claude Opus 5.5 (High)'
    Assert-True ($msgDefault -match 'Gemini 4 Carbon \(High\)') 'default output includes Gemini 4 Carbon (High)'
    Assert-True ($msgDefault -match 'Gemini 4 Neon \(XHigh\)') 'default output includes Gemini 4 Neon (XHigh)'
    Assert-True ($msgDefault -match 'Gemini 4 Hydrogen \(High\)') 'default output includes Gemini 4 Hydrogen (High)'
    Assert-True ($msgDefault -notmatch 'Gemini 4 Argon') 'default output has no stale Gemini 4 Argon'
    Assert-True ($msgDefault -match 'AI Credits') 'default output states AI Credits fallback rule'
    Assert-True ($msgDefault -match 'single-tenant.*user-scoped.*multi-tenant' -and $msgDefault -match 'KHONG tu bia') 'default output reminds team to choose tenancyMode and never invent WorkspaceId/TenantId'

    # 2b. Prompt tag [single-tenant]
    $payloadSingle = @{
        invocationNum = 1
        lastUserInput = '[single-tenant] Xây dựng hệ thống ERP nội bộ bằng .NET'
        cwd           = $tmpRoot
    } | ConvertTo-Json -Compress
    $resSingle = Invoke-HookWithStdin -ScriptPath $intentScript -StdinText $payloadSingle -EnvVars $isolatedEnv
    $msgSingle = ($resSingle.StdOut | ConvertFrom-Json).injectSteps[0].systemMessage.systemMessage
    Assert-True ($msgSingle -match 'Tenancy / Isolation Scope: single-tenant') '[single-tenant] sets tenancyMode to single-tenant'

    # 2c. Workspace .agents/project-profile.json with custom multi-tenant key (OrganizationId)
    $wsMulti = Join-Path $tmpRoot 'ws-multi'
    New-Item -ItemType Directory -Force -Path (Join-Path $wsMulti '.agents') | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $wsMulti '.agents\project-profile.json'), '{"tenancyMode":"multi-tenant","tenantKeyName":"OrganizationId","authMode":"jwt"}', [System.Text.UTF8Encoding]::new($false))
    $payloadMulti = @{
        invocationNum = 1
        lastUserInput = 'Xây dựng hệ thống B2B SaaS bằng .NET'
        cwd           = $wsMulti
    } | ConvertTo-Json -Compress
    $resMulti = Invoke-HookWithStdin -ScriptPath $intentScript -StdinText $payloadMulti -EnvVars $isolatedEnv
    $msgMulti = ($resMulti.StdOut | ConvertFrom-Json).injectSteps[0].systemMessage.systemMessage
    Assert-True ($msgMulti -match 'Tenancy / Isolation Scope: multi-tenant' -and $msgMulti -match 'OrganizationId') 'project-profile.json injects multi-tenant with custom tenantKeyName OrganizationId'

    # 2d. Prompt tag [gemini-only] + [allow-ai-credits]
    $payloadGemini = @{
        invocationNum = 1
        lastUserInput = '[gemini-only] [allow-ai-credits] Xây dựng hệ thống quản lý kho bằng .NET'
        cwd           = $tmpRoot
    } | ConvertTo-Json -Compress
    $resGemini = Invoke-HookWithStdin -ScriptPath $intentScript -StdinText $payloadGemini -EnvVars $isolatedEnv
    $msgGemini = ($resGemini.StdOut | ConvertFrom-Json).injectSteps[0].systemMessage.systemMessage
    Assert-True ($msgGemini -match 'gemini-only') '[gemini-only] switches profile to gemini-only'
    Assert-True ($msgGemini -match 'security-code-reviewer[^\r\n]*Gemini 4 Carbon \(High\)[^\r\n]*Claude Opus 5\.5 \(High\)') '[gemini-only] sets security-code-reviewer primary to Gemini 4 Carbon (High)'
    Assert-True ($msgGemini -match 'allow-ai-credits') '[allow-ai-credits] enables AI Credits priority policy'

    # 2e. Prompt tag [use-fallback] + [user-scoped]
    $payloadFallback = @{
        invocationNum = 1
        lastUserInput = '[use-fallback] [user-scoped] Xây dựng ứng dụng học tiếng Anh bằng .NET'
        cwd           = $tmpRoot
    } | ConvertTo-Json -Compress
    $resFallback = Invoke-HookWithStdin -ScriptPath $intentScript -StdinText $payloadFallback -EnvVars $isolatedEnv
    $msgFallback = ($resFallback.StdOut | ConvertFrom-Json).injectSteps[0].systemMessage.systemMessage
    Assert-True ($msgFallback -match 'use-fallback') '[use-fallback] instructs Coordinator to start with fallback models'
    Assert-True ($msgFallback -match 'Tenancy / Isolation Scope: user-scoped') '[user-scoped] sets tenancyMode to user-scoped'

    # 2f. Workspace override .agents/model-routing.json
    $wsDir = Join-Path $tmpRoot 'ws-override'
    New-Item -ItemType Directory -Force -Path (Join-Path $wsDir '.agents') | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $wsDir '.agents\model-routing.json'), '{"defaultProfile":"budget"}', [System.Text.UTF8Encoding]::new($false))
    $payloadWs = @{
        invocationNum = 1
        lastUserInput = 'Xây dựng ứng dụng kế toán bằng .NET'
        cwd           = $wsDir
    } | ConvertTo-Json -Compress
    $resWs = Invoke-HookWithStdin -ScriptPath $intentScript -StdinText $payloadWs -EnvVars $isolatedEnv
    $msgWs = ($resWs.StdOut | ConvertFrom-Json).injectSteps[0].systemMessage.systemMessage
    Assert-True ($msgWs -match 'budget') 'workspace .agents/model-routing.json overrides defaultProfile to budget'

    # 2g. Migrate prompt mentions dotnet-legacy-migration skill
    $payloadMigrate = @{
        invocationNum = 1
        lastUserInput = 'Migrate dự án cũ sang .NET'
        cwd           = $tmpRoot
    } | ConvertTo-Json -Compress
    $resMigrate = Invoke-HookWithStdin -ScriptPath $intentScript -StdinText $payloadMigrate -EnvVars $isolatedEnv
    $msgMigrate = ($resMigrate.StdOut | ConvertFrom-Json).injectSteps[0].systemMessage.systemMessage
    Assert-True ($msgMigrate -match 'dotnet-legacy-migration') 'migration prompt hints dotnet-legacy-migration skill'

    # 2g2. Multi-archetype detection: WinForms, WPF, Class Library, MVC, Blazor
    $archetypeCases = @(
        @{ Prompt = 'Tạo ứng dụng WinForms quản lý kho bằng C#';            ExpectedType = 'winforms';      ExpectedSkill = 'dotnet-winforms' }
        @{ Prompt = 'Xây dựng app WPF chỉnh sửa video bằng .NET';           ExpectedType = 'wpf';           ExpectedSkill = 'dotnet-wpf' }
        @{ Prompt = 'Tạo thư viện NuGet xử lý Excel bằng .NET';             ExpectedType = 'class-library'; ExpectedSkill = 'dotnet-class-library' }
        @{ Prompt = 'Xây dựng web ASP.NET MVC quản lý nhân sự bằng .NET';   ExpectedType = 'aspnet-mvc';    ExpectedSkill = 'dotnet-aspnet-mvc' }
        @{ Prompt = 'Tạo web Blazor quản lý đơn hàng bằng C#';              ExpectedType = 'blazor';        ExpectedSkill = 'dotnet-blazor' }
    )
    foreach ($ac in $archetypeCases) {
        $pJson = @{ invocationNum = 1; lastUserInput = $ac.Prompt; cwd = $tmpRoot } | ConvertTo-Json -Compress
        $rObj = Invoke-HookWithStdin -ScriptPath $intentScript -StdinText $pJson -EnvVars $isolatedEnv
        $okParse = ($rObj.ExitCode -eq 0 -and $rObj.StdOut -ne '{}')
        $mText = ''
        if ($okParse) { $mText = ($rObj.StdOut | ConvertFrom-Json).injectSteps[0].systemMessage.systemMessage }
        Assert-True ($okParse -and $mText -match ("Project Archetype:\s*" + $ac.ExpectedType) -and $mText -match $ac.ExpectedSkill) "Archetype '$($ac.ExpectedType)' detected and hints '$($ac.ExpectedSkill)'"
    }

    # 2g3. project-profile.json explicit projectType = class-library
    $wsLib = Join-Path $tmpRoot 'ws-lib'
    New-Item -ItemType Directory -Force -Path (Join-Path $wsLib '.agents') | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $wsLib '.agents\project-profile.json'), '{"projectType":"class-library","tenancyMode":"single-tenant"}', [System.Text.UTF8Encoding]::new($false))
    $payloadLibProfile = @{ invocationNum = 1; lastUserInput = 'Xây dựng công cụ chuẩn hóa chuỗi bằng .NET'; cwd = $wsLib } | ConvertTo-Json -Compress
    $resLibProfile = Invoke-HookWithStdin -ScriptPath $intentScript -StdinText $payloadLibProfile -EnvVars $isolatedEnv
    $msgLibProfile = ($resLibProfile.StdOut | ConvertFrom-Json).injectSteps[0].systemMessage.systemMessage
    Assert-True ($msgLibProfile -match 'Project Archetype:\s*class-library' -and $msgLibProfile -match 'dotnet-class-library') 'project-profile.json overrides projectType to class-library'

    # 2h. Claude Code UserPromptSubmit mode
    $payloadClaude = @{
        hook_event_name = 'UserPromptSubmit'
        prompt          = 'Xây dựng hệ thống CRM bằng .NET'
        cwd             = $tmpRoot
    } | ConvertTo-Json -Compress
    $resClaude = Invoke-HookWithStdin -ScriptPath $intentScript -StdinText $payloadClaude -EnvVars $isolatedEnv
    $objClaude = $resClaude.StdOut | ConvertFrom-Json
    Assert-True ($objClaude.hookSpecificOutput.hookEventName -eq 'UserPromptSubmit') 'Claude UserPromptSubmit returns hookSpecificOutput'
    Assert-True ($objClaude.hookSpecificOutput.additionalContext -match 'cross-family') 'Claude output contains routing profile'

    # 2i. Meta question -> no-op
    $payloadMeta = @{
        invocationNum = 1
        lastUserInput = 'Giải thích cách xây dựng hệ thống .NET là gì?'
        cwd           = $tmpRoot
    } | ConvertTo-Json -Compress
    $resMeta = Invoke-HookWithStdin -ScriptPath $intentScript -StdinText $payloadMeta -EnvVars $isolatedEnv
    Assert-True ($resMeta.StdOut -eq '{}') 'meta question returns no-op {}'

    Write-Output '=== 3. Test post-code-router.ps1 ==='
    $stateDir = Join-Path $tmpRoot 'hook-state'
    $postEnv = @{
        PLUGIN_DATA                = $stateDir
        PRODUCT_FACTORY_MODEL_FILE = (Join-Path $tmpRoot 'no-global-models.json')
    }
    $trackPayload = @{
        conversationId = 'conv-123'
        toolCall       = @{
            args = @{
                Path = 'D:/Repo/src/Modules/Billing/Acme.Modules.Billing.Presentation/Endpoints/CreateInvoiceEndpoint.cs'
            }
        }
    } | ConvertTo-Json -Depth 6 -Compress

    $resTrack = Invoke-HookWithStdin -ScriptPath $postCodeScript -ScriptArgs @('-Mode', 'track') -StdinText $trackPayload -EnvVars $postEnv
    Assert-True ($resTrack.ExitCode -eq 0 -and $resTrack.StdOut -eq '{}') 'post-code-router track exits 0 with {}'

    $stopPayload = @{
        conversationId    = 'conv-123'
        terminationReason = 'NO_TOOL_CALL'
        cwd               = $tmpRoot
    } | ConvertTo-Json -Compress

    $resStop = Invoke-HookWithStdin -ScriptPath $postCodeScript -ScriptArgs @('-Mode', 'stop') -StdinText $stopPayload -EnvVars $postEnv
    $objStop = $resStop.StdOut | ConvertFrom-Json
    Assert-True ($objStop.decision -eq 'continue') 'post-code-router stop returns continue for Antigravity'
    Assert-True ($objStop.reason -match 'security-code-reviewer') 'post-code-router routes security-code-reviewer'
    Assert-True ($objStop.reason -match 'contract-guardian') 'post-code-router routes contract-guardian for Presentation endpoint'
    Assert-True ($objStop.reason -match 'qa-verifier') 'post-code-router routes qa-verifier'
    Assert-True ($objStop.reason -match 'Claude Opus 5\.5 \(High\)') 'post-code-router includes Swarm primary model hint from model-routing.json'

    # 3b. post-code-router recognizes WPF .xaml and Blazor .razor files
    $trackXaml = @{
        conversationId = 'conv-xaml'
        toolCall       = @{ args = @{ Path = 'D:/Repo/src/MyApp.Wpf/Views/MainWindow.xaml' } }
    } | ConvertTo-Json -Depth 6 -Compress
    [void](Invoke-HookWithStdin -ScriptPath $postCodeScript -ScriptArgs @('-Mode', 'track') -StdinText $trackXaml -EnvVars $postEnv)
    $stopXaml = @{ conversationId = 'conv-xaml'; terminationReason = 'NO_TOOL_CALL'; cwd = $tmpRoot } | ConvertTo-Json -Compress
    $resStopXaml = Invoke-HookWithStdin -ScriptPath $postCodeScript -ScriptArgs @('-Mode', 'stop') -StdinText $stopXaml -EnvVars $postEnv
    $objStopXaml = $resStopXaml.StdOut | ConvertFrom-Json
    Assert-True ($objStopXaml.decision -eq 'continue' -and $objStopXaml.reason -match 'qa-verifier') 'post-code-router recognizes WPF .xaml edits'

    $trackRazor = @{
        conversationId = 'conv-razor'
        toolCall       = @{ args = @{ Path = 'D:/Repo/src/MyApp.Web/Components/Pages/Orders.razor' } }
    } | ConvertTo-Json -Depth 6 -Compress
    [void](Invoke-HookWithStdin -ScriptPath $postCodeScript -ScriptArgs @('-Mode', 'track') -StdinText $trackRazor -EnvVars $postEnv)
    $stopRazor = @{ conversationId = 'conv-razor'; terminationReason = 'NO_TOOL_CALL'; cwd = $tmpRoot } | ConvertTo-Json -Compress
    $resStopRazor = Invoke-HookWithStdin -ScriptPath $postCodeScript -ScriptArgs @('-Mode', 'stop') -StdinText $stopRazor -EnvVars $postEnv
    $objStopRazor = $resStopRazor.StdOut | ConvertFrom-Json
    Assert-True ($objStopRazor.decision -eq 'continue' -and $objStopRazor.reason -match 'security-code-reviewer' -and $objStopRazor.reason -match 'contract-guardian') 'post-code-router recognizes Blazor .razor edits'

    Write-Output '=== 4. Test new-module.ps1 scaffold fixes ==='
    $scafRoot = Join-Path $tmpRoot 'scaffold-out'
    New-Item -ItemType Directory -Force -Path $scafRoot | Out-Null
    & powershell -NoProfile -ExecutionPolicy Bypass -File $scaffoldScript -ProjectName 'Acme' -ModuleName 'Orders' -OutputRoot $scafRoot | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'new-module.ps1 succeeds generating Orders module'

    $modDir = Join-Path $scafRoot 'src\Modules\Orders'
    $uowIface = Join-Path $modDir 'Acme.Modules.Orders.Application\Abstractions\Persistence\IOrdersUnitOfWork.cs'
    $infraDi = Join-Path $modDir 'Acme.Modules.Orders.Infrastructure\DependencyInjection.cs'
    $infraCsproj = Join-Path $modDir 'Acme.Modules.Orders.Infrastructure\Acme.Modules.Orders.Infrastructure.csproj'
    $dbCtx = Join-Path $modDir 'Acme.Modules.Orders.Infrastructure\Persistence\OrdersDbContext.cs'
    $archTest = Join-Path $modDir 'Acme.Modules.Orders.ArchitectureTests\Dependencies\OrdersArchitectureRulesTests.cs'

    Assert-True (Test-Path -LiteralPath $uowIface) 'new-module.ps1 generates module-scoped IOrdersUnitOfWork.cs'
    if (Test-Path -LiteralPath $infraDi) {
        $diText = [System.IO.File]::ReadAllText($infraDi)
        Assert-True ($diText -match 'AddScoped<IOrdersUnitOfWork>' -and $diText -notmatch 'AddScoped<IUnitOfWork>') 'Infrastructure DI registers IOrdersUnitOfWork instead of colliding global IUnitOfWork'
    }
    if (Test-Path -LiteralPath $dbCtx) {
        $ctxText = [System.IO.File]::ReadAllText($dbCtx)
        Assert-True ($ctxText -match 'IOrdersUnitOfWork') 'OrdersDbContext implements IOrdersUnitOfWork'
    }
    if (Test-Path -LiteralPath $infraCsproj) {
        $csprojText = [System.IO.File]::ReadAllText($infraCsproj)
        Assert-True ($csprojText -notmatch 'Microsoft\.AspNetCore\.App') 'Infrastructure csproj does not reference Microsoft.AspNetCore.App'
    }
    if (Test-Path -LiteralPath $archTest) {
        $archText = [System.IO.File]::ReadAllText($archTest)
        Assert-True ($archText -match 'Module_ShouldNotDependOn_OtherModulesInternalLayers') 'ArchitectureRulesTests enforces cross-module isolation'
    }
    $generatedFiles = Get-ChildItem -Path $modDir -Recurse -File
    $hasBom = $false
    foreach ($gf in $generatedFiles) {
        $b = [System.IO.File]::ReadAllBytes($gf.FullName)
        if ($b.Length -ge 3 -and $b[0] -eq 0xEF -and $b[1] -eq 0xBB -and $b[2] -eq 0xBF) { $hasBom = $true; break }
    }
    Assert-True (-not $hasBom) 'new-module.ps1 writes UTF-8 without BOM for all generated files'

    Write-Output '=== 5. Validate plugin inventory, frontmatter, and relative Markdown links ==='
    $requiredSkills = @(
        'dotnet-modular-monolith-bootstrap',
        'dotnet-module-scaffold',
        'dotnet-cqrs-vertical-slice',
        'dotnet-minimal-api-contracts',
        'dotnet-efcore-module-persistence',
        'dotnet-multi-tenant-auth',
        'dotnet-outbox-messaging-workers',
        'dotnet-modular-verification',
        'dotnet-legacy-migration',
        'dotnet-observability-resilience',
        'dotnet-performance-caching',
        'dotnet-class-library',
        'dotnet-nuget-publishing',
        'dotnet-roslyn-source-generators',
        'dotnet-wpf',
        'dotnet-wpf-xaml-styling',
        'dotnet-winforms',
        'dotnet-winforms-binding-controls',
        'dotnet-mvvm-toolkit-di',
        'dotnet-desktop-packaging-interop',
        'dotnet-aspnet-mvc',
        'dotnet-aspnet-mvc-razor-ui',
        'dotnet-aspnet-mvc-security-testing',
        'dotnet-blazor',
        'dotnet-blazor-forms-validation',
        'dotnet-blazor-data-state',
        'dotnet-blazor-auth-jsinterop',
        'dotnet-blazor-testing',
        'dotnet-csharp-concurrency',
        'dotnet-aot-serialization',
        'dotnet-test-quality-antipatterns',
        'dotnet-benchmarking-diagnostics',
        'dotnet-msbuild-cpm',
        'dotnet-aspire-testing-containers',
        'dotnet-ai-ml-integration',
        'dotnet-version-upgrade',
        'sdlc-orchestrator'
    )
    foreach ($sk in $requiredSkills) {
        $p = Join-Path $pluginRoot "skills\$sk\SKILL.md"
        $ok = (Test-Path -LiteralPath $p)
        if ($ok) {
            $txt = [System.IO.File]::ReadAllText($p, [System.Text.UTF8Encoding]::new($false))
            $ok = ($txt -match "(?ms)^---\r?\nname:\s*$sk\r?\ndescription:")
        }
        Assert-True $ok "Skill '$sk/SKILL.md' exists with valid YAML frontmatter"
    }

    $requiredAgents = @(
        'product-analyst', 'solution-architect', 'backend-engineer', 'migration-engineer',
        'frontend-engineer', 'security-code-reviewer', 'contract-guardian', 'qa-verifier',
        'root-cause-investigator', 'devops-release-engineer',
        'e2e-browser-tester', 'performance-reliability-engineer',
        'dotnet-desktop-engineer', 'dotnet-web-ui-engineer'
    )
    foreach ($ag in $requiredAgents) {
        $p = Join-Path $pluginRoot "agents\$ag.md"
        $ok = (Test-Path -LiteralPath $p)
        if ($ok) {
            $txt = [System.IO.File]::ReadAllText($p, [System.Text.UTF8Encoding]::new($false))
            $ok = ($txt -match "(?ms)^---\r?\nname:\s*$ag\r?\ndescription:") -and ($txt -notmatch '(?m)^model:')
        }
        Assert-True $ok "Agent '$ag.md' exists with valid frontmatter and no conflicting model: field"
    }

    $brokenLinks = New-Object 'System.Collections.Generic.List[string]'
    foreach ($md in Get-ChildItem -Path $pluginRoot -Recurse -Filter '*.md') {
        $content = [System.IO.File]::ReadAllText($md.FullName, [System.Text.UTF8Encoding]::new($false))
        $dir = Split-Path -Parent $md.FullName
        foreach ($m in [regex]::Matches($content, '\[[^\]]+\]\(([^)#]+)(?:#[^)]+)?\)')) {
            $target = $m.Groups[1].Value.Trim()
            if ($target -match '^(https?://|mailto:|file:///)') { continue }
            $resolved = Join-Path $dir $target
            if (-not (Test-Path -LiteralPath $resolved)) {
                $brokenLinks.Add("$($md.Name) -> $target")
            }
        }
    }
    Assert-True ($brokenLinks.Count -eq 0) ("All relative Markdown links resolve (broken: " + ($brokenLinks -join '; ') + ")")
} finally {
    if (Test-Path -LiteralPath $tmpRoot) {
        Remove-Item -LiteralPath $tmpRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Write-Output "=== Summary: Passed=$($script:Passed), Failed=$($script:Failed) ==="
if ($script:Failed -gt 0) {
    exit 1
}
exit 0
