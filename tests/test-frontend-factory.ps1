Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$pluginRoot = Join-Path $repoRoot 'frontend-product-factory'
$routingFile = Join-Path $pluginRoot 'hooks\model-routing.json'
$intentScript = Join-Path $pluginRoot 'hooks\fe-intent-auto-orchestrator.ps1'
$postCodeScript = Join-Path $pluginRoot 'hooks\fe-post-code-router.ps1'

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

Write-Output '=== 1. Validate frontend-product-factory/hooks/model-routing.json ==='
Assert-True (Test-Path -LiteralPath $routingFile) 'FE model-routing.json exists'
if (Test-Path -LiteralPath $routingFile) {
    $rawJson = [System.IO.File]::ReadAllText($routingFile, [System.Text.UTF8Encoding]::new($false))
    $cfg = $rawJson | ConvertFrom-Json
    Assert-True ($rawJson -notmatch 'Gemini 4 Argon') 'FE model-routing.json contains no stale Gemini 4 Argon'
    Assert-True ($cfg.defaultProfile -eq 'cross-family') 'FE defaultProfile is cross-family'
    Assert-True ($cfg.fallbackPolicy.avoidAiCreditsWhenFallbackAvailable -eq $true) 'FE default fallbackPolicy avoids AI Credits when fallback is available'

    $expectedRoles = @(
        'coordinator',
        'fe-product-analyst',
        'fe-architect',
        'fe-ui-engineer',
        'fe-state-api-engineer',
        'fe-security-code-reviewer',
        'fe-contract-guardian',
        'fe-qa-e2e-verifier',
        'fe-performance-a11y-auditor',
        'fe-devops-release'
    )
    foreach ($profileName in @('cross-family', 'gemini-only', 'budget')) {
        $prof = $cfg.profiles.PSObject.Properties[$profileName]
        Assert-True ($null -ne $prof) "FE profile '$profileName' exists"
        if ($null -ne $prof) {
            foreach ($role in $expectedRoles) {
                $r = $prof.Value.roles.PSObject.Properties[$role]
                Assert-True ($null -ne $r -and -not [string]::IsNullOrWhiteSpace($r.Value.primary) -and $r.Value.fallbacks.Count -ge 1) "FE profile '$profileName' defines primary + fallback for '$role'"
            }
            foreach ($odRole in @('fe-performance-a11y-auditor', 'fe-devops-release')) {
                $od = $prof.Value.roles.PSObject.Properties[$odRole]
                Assert-True ($null -ne $od -and $od.Value.onDemand -eq $true) "FE profile '$profileName' marks $odRole as onDemand"
            }
        }
    }
}

Write-Output '=== 2. Test fe-intent-auto-orchestrator.ps1 ==='
$tmpRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("fe-factory-test-" + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $tmpRoot | Out-Null
$isolatedEnv = @{
    PRODUCT_FACTORY_MODE_FILE     = (Join-Path $tmpRoot 'no-global-mode.json')
    FE_FACTORY_MODEL_FILE         = (Join-Path $tmpRoot 'no-global-fe-models.json')
}

try {
    if (Test-Path -LiteralPath $intentScript) {
        # 2a. Framework intent detection: React+Vite, Next.js, Angular
        $fwCases = @(
            @{ Prompt = 'Xây dựng web dashboard quản lý bán hàng bằng React Vite';     ExpectedFw = 'react-vite'; ExpectedSkill = 'fe-react-vite' }
            @{ Prompt = 'Tạo ứng dụng thương mại điện tử SEO bằng Next.js App Router'; ExpectedFw = 'nextjs';     ExpectedSkill = 'fe-nextjs-app-router' }
            @{ Prompt = 'Xây dựng portal quản trị nhân sự bằng Angular';               ExpectedFw = 'angular';    ExpectedSkill = 'fe-angular-modern' }
        )
        foreach ($fc in $fwCases) {
            $pJson = @{ invocationNum = 1; lastUserInput = $fc.Prompt; cwd = $tmpRoot } | ConvertTo-Json -Compress
            $res = Invoke-HookWithStdin -ScriptPath $intentScript -StdinText $pJson -EnvVars $isolatedEnv
            $ok = ($res.ExitCode -eq 0 -and $res.StdOut -ne '{}')
            $msg = ''
            if ($ok) { $msg = ($res.StdOut | ConvertFrom-Json).injectSteps[0].systemMessage.systemMessage }
            Assert-True ($ok -and $msg -match ("Frontend Framework:\s*" + $fc.ExpectedFw) -and $msg -match $fc.ExpectedSkill) "Framework '$($fc.ExpectedFw)' detected and hints '$($fc.ExpectedSkill)'"
        }

        # 2b. Workspace auto-detection from angular.json & next.config.mjs & vite.config.ts
        $wsAng = Join-Path $tmpRoot 'ws-angular'
        New-Item -ItemType Directory -Force -Path $wsAng | Out-Null
        [System.IO.File]::WriteAllText((Join-Path $wsAng 'package.json'), '{"name":"ang-app"}', [System.Text.UTF8Encoding]::new($false))
        [System.IO.File]::WriteAllText((Join-Path $wsAng 'angular.json'), '{}', [System.Text.UTF8Encoding]::new($false))
        $pAng = @{ invocationNum = 1; lastUserInput = 'Thêm màn hình quản lý sản phẩm'; cwd = $wsAng } | ConvertTo-Json -Compress
        $rAng = Invoke-HookWithStdin -ScriptPath $intentScript -StdinText $pAng -EnvVars $isolatedEnv
        $mAng = ($rAng.StdOut | ConvertFrom-Json).injectSteps[0].systemMessage.systemMessage
        Assert-True ($mAng -match 'Frontend Framework:\s*angular' -and $mAng -match 'fe-angular-modern') 'angular.json workspace auto-detects angular framework'

        $wsNext = Join-Path $tmpRoot 'ws-next'
        New-Item -ItemType Directory -Force -Path $wsNext | Out-Null
        [System.IO.File]::WriteAllText((Join-Path $wsNext 'package.json'), '{"name":"next-app"}', [System.Text.UTF8Encoding]::new($false))
        [System.IO.File]::WriteAllText((Join-Path $wsNext 'next.config.mjs'), 'export default {};', [System.Text.UTF8Encoding]::new($false))
        $pNext = @{ invocationNum = 1; lastUserInput = 'Thêm tính năng giỏ hàng'; cwd = $wsNext } | ConvertTo-Json -Compress
        $rNext = Invoke-HookWithStdin -ScriptPath $intentScript -StdinText $pNext -EnvVars $isolatedEnv
        $mNext = ($rNext.StdOut | ConvertFrom-Json).injectSteps[0].systemMessage.systemMessage
        Assert-True ($mNext -match 'Frontend Framework:\s*nextjs' -and $mNext -match 'fe-nextjs-app-router') 'next.config.mjs workspace auto-detects nextjs framework'

        # 2c. .agents/fe-profile.json + [gemini-only] + [allow-ai-credits] + [use-fallback]
        $wsProf = Join-Path $tmpRoot 'ws-profile'
        New-Item -ItemType Directory -Force -Path (Join-Path $wsProf '.agents') | Out-Null
        [System.IO.File]::WriteAllText((Join-Path $wsProf 'package.json'), '{"name":"spa"}', [System.Text.UTF8Encoding]::new($false))
        [System.IO.File]::WriteAllText((Join-Path $wsProf '.agents\fe-profile.json'), '{"framework":"react-vite","tenancyMode":"user-scoped","styling":"tailwind"}', [System.Text.UTF8Encoding]::new($false))
        $pProf = @{ invocationNum = 1; lastUserInput = '[gemini-only] [allow-ai-credits] [use-fallback] Thêm tính năng hồ sơ cá nhân'; cwd = $wsProf } | ConvertTo-Json -Compress
        $rProf = Invoke-HookWithStdin -ScriptPath $intentScript -StdinText $pProf -EnvVars $isolatedEnv
        $mProf = ($rProf.StdOut | ConvertFrom-Json).injectSteps[0].systemMessage.systemMessage
        Assert-True ($mProf -match 'Frontend Framework:\s*react-vite' -and $mProf -match 'user-scoped') 'fe-profile.json injects react-vite and user-scoped'
        Assert-True ($mProf -match 'gemini-only' -and $mProf -match 'allow-ai-credits' -and $mProf -match 'use-fallback') 'prompt overrides [gemini-only], [allow-ai-credits], [use-fallback] work'

        # 2d. Claude Code UserPromptSubmit mode
        $pClaude = @{ hook_event_name = 'UserPromptSubmit'; prompt = 'Tạo web React Vite mới'; cwd = $tmpRoot } | ConvertTo-Json -Compress
        $rClaude = Invoke-HookWithStdin -ScriptPath $intentScript -StdinText $pClaude -EnvVars $isolatedEnv
        $oClaude = $rClaude.StdOut | ConvertFrom-Json
        Assert-True ($oClaude.hookSpecificOutput.hookEventName -eq 'UserPromptSubmit' -and $oClaude.hookSpecificOutput.additionalContext -match 'cross-family') 'FE Claude UserPromptSubmit returns valid hookSpecificOutput'

        # 2e. Zero collision: pure .NET backend prompt & meta question -> no-op {}
        $pDotNet = @{ invocationNum = 1; lastUserInput = 'Xây dựng hệ thống Backend API bằng .NET C#'; cwd = $tmpRoot } | ConvertTo-Json -Compress
        $rDotNet = Invoke-HookWithStdin -ScriptPath $intentScript -StdinText $pDotNet -EnvVars $isolatedEnv
        Assert-True ($rDotNet.StdOut -eq '{}') 'pure .NET backend prompt returns no-op {} (no collision)'

        $pMeta = @{ invocationNum = 1; lastUserInput = 'Giải thích React Server Components trong Next.js là gì?'; cwd = $tmpRoot } | ConvertTo-Json -Compress
        $rMeta = Invoke-HookWithStdin -ScriptPath $intentScript -StdinText $pMeta -EnvVars $isolatedEnv
        Assert-True ($rMeta.StdOut -eq '{}') 'FE meta question returns no-op {}'
    } else {
        Assert-True $false 'fe-intent-auto-orchestrator.ps1 exists'
    }

    Write-Output '=== 3. Test fe-post-code-router.ps1 ==='
    if (Test-Path -LiteralPath $postCodeScript) {
        $stateDir = Join-Path $tmpRoot 'fe-state'
        $postEnv = @{
            PLUGIN_DATA           = $stateDir
            FE_FACTORY_MODEL_FILE = (Join-Path $tmpRoot 'no-global-fe-models.json')
        }

        # 3a. React TSX + API client TS -> security + contract + qa-e2e
        $t1 = @{ conversationId = 'fe-1'; toolCall = @{ args = @{ Path = 'D:/WebApp/src/features/orders/api/ordersClient.ts' } } } | ConvertTo-Json -Depth 6 -Compress
        $t2 = @{ conversationId = 'fe-1'; toolCall = @{ args = @{ Path = 'D:/WebApp/src/features/orders/OrdersPage.tsx' } } } | ConvertTo-Json -Depth 6 -Compress
        [void](Invoke-HookWithStdin -ScriptPath $postCodeScript -ScriptArgs @('-Mode', 'track') -StdinText $t1 -EnvVars $postEnv)
        [void](Invoke-HookWithStdin -ScriptPath $postCodeScript -ScriptArgs @('-Mode', 'track') -StdinText $t2 -EnvVars $postEnv)

        $s1 = @{ conversationId = 'fe-1'; terminationReason = 'NO_TOOL_CALL'; cwd = $tmpRoot } | ConvertTo-Json -Compress
        $rs1 = Invoke-HookWithStdin -ScriptPath $postCodeScript -ScriptArgs @('-Mode', 'stop') -StdinText $s1 -EnvVars $postEnv
        $os1 = $rs1.StdOut | ConvertFrom-Json
        Assert-True ($os1.decision -eq 'continue') 'fe-post-code-router returns continue for Antigravity'
        Assert-True ($os1.reason -match 'fe-security-code-reviewer' -and $os1.reason -match 'fe-contract-guardian' -and $os1.reason -match 'fe-qa-e2e-verifier') 'fe-post-code-router routes security, contract, and qa-e2e agents'
        Assert-True ($os1.reason -match 'Claude Opus 5\.5 \(High\)') 'fe-post-code-router injects Swarm primary model from model-routing.json'

        # 3b. Claude Code mode -> decision=block
        $t3 = @{ session_id = 'fe-claude'; tool_input = @{ file_path = 'D:/WebApp/src/app/orders/orders.component.html' } } | ConvertTo-Json -Depth 6 -Compress
        [void](Invoke-HookWithStdin -ScriptPath $postCodeScript -ScriptArgs @('-Mode', 'track') -StdinText $t3 -EnvVars $postEnv)
        $s3 = @{ session_id = 'fe-claude'; hook_event_name = 'Stop'; cwd = $tmpRoot } | ConvertTo-Json -Compress
        $rs3 = Invoke-HookWithStdin -ScriptPath $postCodeScript -ScriptArgs @('-Mode', 'stop') -StdinText $s3 -EnvVars $postEnv
        $os3 = $rs3.StdOut | ConvertFrom-Json
        Assert-True ($os3.decision -eq 'block' -and $os3.reason -match 'fe-qa-e2e-verifier') 'fe-post-code-router returns block for Claude Code on Angular HTML edit'

        # 3c. Pure C# edit -> no-op {} (no collision with dotnet-product-factory)
        $tCs = @{ conversationId = 'fe-cs'; toolCall = @{ args = @{ Path = 'D:/Repo/src/Modules/Orders/Order.cs' } } } | ConvertTo-Json -Depth 6 -Compress
        [void](Invoke-HookWithStdin -ScriptPath $postCodeScript -ScriptArgs @('-Mode', 'track') -StdinText $tCs -EnvVars $postEnv)
        $sCs = @{ conversationId = 'fe-cs'; terminationReason = 'NO_TOOL_CALL'; cwd = $tmpRoot } | ConvertTo-Json -Compress
        $rsCs = Invoke-HookWithStdin -ScriptPath $postCodeScript -ScriptArgs @('-Mode', 'stop') -StdinText $sCs -EnvVars $postEnv
        Assert-True ($rsCs.StdOut -eq '{}') 'fe-post-code-router ignores pure .cs edits (no collision)'
    } else {
        Assert-True $false 'fe-post-code-router.ps1 exists'
    }

    Write-Output '=== 4. Validate FE plugin inventory, JSON, frontmatter, and Markdown links ==='
    $requiredSkills = @(
        'fe-architecture-bootstrap',
        'fe-react-vite',
        'fe-nextjs-app-router',
        'fe-angular-modern',
        'fe-design-craft',
        'fe-react-performance-composition',
        'fe-tailwind-shadcn-ui',
        'fe-playwright-e2e',
        'fe-typescript-strict-patterns',
        'fe-forms-tables-crud',
        'fe-seo-i18n-bundling',
        'fe-api-contract-state',
        'fe-responsive-a11y-ui',
        'fe-testing-verification',
        'fe-sdlc-orchestrator'
    )
    foreach ($sk in $requiredSkills) {
        $p = Join-Path $pluginRoot "skills\$sk\SKILL.md"
        $ok = (Test-Path -LiteralPath $p)
        if ($ok) {
            $txt = [System.IO.File]::ReadAllText($p, [System.Text.UTF8Encoding]::new($false))
            $ok = ($txt -match "(?ms)^---\r?\nname:\s*$sk\r?\ndescription:")
        }
        Assert-True $ok "FE Skill '$sk/SKILL.md' exists with valid YAML frontmatter"
    }

    $requiredAgents = @(
        'fe-product-analyst',
        'fe-architect',
        'fe-ui-engineer',
        'fe-state-api-engineer',
        'fe-security-code-reviewer',
        'fe-contract-guardian',
        'fe-qa-e2e-verifier',
        'fe-performance-a11y-auditor',
        'fe-devops-release'
    )
    foreach ($ag in $requiredAgents) {
        $p = Join-Path $pluginRoot "agents\$ag.md"
        $ok = (Test-Path -LiteralPath $p)
        if ($ok) {
            $txt = [System.IO.File]::ReadAllText($p, [System.Text.UTF8Encoding]::new($false))
            $ok = ($txt -match "(?ms)^---\r?\nname:\s*$ag\r?\ndescription:") -and ($txt -notmatch '(?m)^model:')
        }
        Assert-True $ok "FE Agent '$ag.md' exists with valid frontmatter and no conflicting model: field"
    }

    if (Test-Path -LiteralPath $pluginRoot) {
        foreach ($j in Get-ChildItem -Path $pluginRoot -Recurse -Filter '*.json') {
            $jsonOk = $true
            try { [System.IO.File]::ReadAllText($j.FullName, [System.Text.UTF8Encoding]::new($false)) | ConvertFrom-Json | Out-Null } catch { $jsonOk = $false }
            Assert-True $jsonOk "Valid JSON: $($j.Name)"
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
        Assert-True ($brokenLinks.Count -eq 0) ("All FE relative Markdown links resolve (broken: " + ($brokenLinks -join '; ') + ")")
    }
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
