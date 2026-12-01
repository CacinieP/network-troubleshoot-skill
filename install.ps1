# Usage: .\install.ps1 -Agent codex
# From a URL: & ([scriptblock]::Create((Invoke-RestMethod $url))) -Agent codex
# Set NETWORK_TROUBLESHOOT_REF to select the GitHub tag, branch, or commit to install.

param(
    [Parameter(Position = 0)]
    [string]$Agent = ""
)

function Show-InstallHelp {
    @'
Usage: .\install.ps1 -Agent <agent>

Native skills: augment, claude-code, cline, codebuddy, codex, continue, copilot, cursor, gemini, hermes, kiro, opencode, trae, windsurf
Markdown and rules: aider, amazon-q, cody, generic
Use -Agent list to show these options.
Set NETWORK_TROUBLESHOOT_REF to a tag, branch, or commit (default: main).
'@ | Write-Host
}

if (-not $Agent) {
    $Agent = Read-Host "Enter agent name (or 'list' to see all)"
}

$skill = 'network-troubleshoot/SKILL.md'
$source = "skills/$skill"
switch -Regex ($Agent) {
    '^cline$' {
        $destination = ".cline/skills/$skill"
    }
    '^(augment|codex|copilot|github|cursor|gemini|opencode)$' {
        $destination = ".agents/skills/$skill"
    }
    '^(claude-code|claude)$' {
        $claudeDirectory = $env:CLAUDE_CONFIG_DIR
        if (-not $claudeDirectory) {
            $claudeDirectory = Join-Path $HOME '.claude'
        }
        $destination = Join-Path $claudeDirectory "skills/$skill"
    }
    '^codebuddy$' {
        $destination = ".codebuddy/skills/$skill"
    }
    '^continue$' {
        $destination = ".claude/skills/$skill"
    }
    '^hermes$' {
        $hermesDirectory = $env:HERMES_HOME
        if (-not $hermesDirectory) {
            $hermesDirectory = Join-Path $HOME '.hermes'
        }
        $destination = Join-Path $hermesDirectory "skills/$skill"
    }
    '^kiro$' {
        $destination = ".kiro/skills/$skill"
    }
    '^trae$' {
        $destination = ".trae/skills/$skill"
    }
    '^windsurf$' {
        $destination = ".windsurf/skills/$skill"
    }
    '^aider$' {
        $destination = 'CONVENTIONS-network.md'
        $source = "adapters/aider/$destination"
    }
    '^(amazon-q|amazonq)$' {
        $destination = '.amazonq/rules/network-troubleshoot.md'
        $source = "adapters/amazon-q/$destination"
    }
    '^cody$' {
        $destination = '.cody.md'
        $source = "adapters/cody/$destination"
    }
    '^(generic|other)$' {
        $destination = 'network-troubleshoot.md'
        $source = "adapters/generic/$destination"
    }
    '^(list|--list|-l|help|--help|-h)$' {
        Show-InstallHelp
        return
    }
    default {
        Show-InstallHelp
        throw "Unknown agent: $Agent"
    }
}

$ref = $env:NETWORK_TROUBLESHOOT_REF
if (-not $ref) {
    $ref = 'main'
}
if ($ref -cnotmatch '\A[a-zA-Z0-9_.-]+(/[a-zA-Z0-9_.-]+)*\z' -or $ref.Contains('..') -or "/$ref/".Contains('/./')) {
    throw 'NETWORK_TROUBLESHOOT_REF must be a Git tag, branch, or commit.'
}

$target = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($destination)
$directory = [IO.Path]::GetDirectoryName($target)
[IO.Directory]::CreateDirectory($directory) | Out-Null
$staged = Join-Path $directory ".network-troubleshoot.$([guid]::NewGuid().ToString('N')).tmp"
$url = "https://raw.githubusercontent.com/CacinieP/network-troubleshoot-skill/$ref/$source"

try {
    try {
        Invoke-WebRequest -Uri $url -OutFile $staged -TimeoutSec 60 -UseBasicParsing -ErrorAction Stop
    } catch {
        throw "Could not download $source at ${ref}: $($_.Exception.Message)"
    }
    if (-not [IO.File]::Exists($staged) -or [IO.FileInfo]::new($staged).Length -eq 0) {
        throw "Downloaded $source at $ref was empty."
    }

    # Move within the same directory. File.Move fails if the destination exists.
    $status = 'Installed'
    try {
        [IO.File]::Move($staged, $target)
    } catch {
        $existing = Get-Item -LiteralPath $target -Force -ErrorAction SilentlyContinue
        if (-not $existing) {
            throw
        }
        $conflict = "$destination already exists. Review or move it before installing a different copy."
        if ($existing.PSIsContainer -or ($existing.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw $conflict
        }
        $stagedHash = (Get-FileHash -LiteralPath $staged -ErrorAction Stop).Hash
        $existingHash = (Get-FileHash -LiteralPath $target -ErrorAction Stop).Hash
        if ($stagedHash -ne $existingHash) {
            throw $conflict
        }
        $status = 'Already installed'
    }
    Write-Host "$status $destination"

    switch -Regex ($Agent) {
        '^aider$' { Write-Host 'To load this file, add it to the read list in .aider.conf.yml.' }
        '^(generic|other)$' { Write-Host 'Load this Markdown file using the instruction settings for your agent.' }
    }
} finally {
    Remove-Item -LiteralPath $staged -Force -ErrorAction SilentlyContinue
}
