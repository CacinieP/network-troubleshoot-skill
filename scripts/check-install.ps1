# Exercise installer behavior without contacting GitHub or modifying real agent settings.
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path $PSScriptRoot -Parent
$installer = Join-Path $repoRoot 'install.ps1'
$testRef = '0123456789abcdef0123456789abcdef01234567'
$env:NETWORK_TROUBLESHOOT_REF = $testRef
$rows = Import-Csv -Delimiter "`t" -LiteralPath (Join-Path $PSScriptRoot 'install-targets.tsv')
$temporary = Join-Path ([IO.Path]::GetTempPath()) "network-troubleshoot-test-$([guid]::NewGuid().ToString('N'))"
$null = New-Item -ItemType Directory -Path $temporary

function Invoke-WebRequest {
    param($Uri, $OutFile, $TimeoutSec, [switch]$UseBasicParsing, $ErrorAction)

    $expected = "https://raw.githubusercontent.com/CacinieP/network-troubleshoot-skill/$testRef/$expectedSource"
    if ($Uri -cne $expected) {
        throw "Unexpected fixture URL: $Uri"
    }

    switch ($downloadMode) {
        'failed' {
            [IO.File]::WriteAllText($OutFile, 'incomplete response')
            throw 'Fixture download interrupted'
        }
        'empty' {
            [IO.File]::WriteAllText($OutFile, '')
        }
        default {
            [IO.File]::Copy((Join-Path $repoRoot $expectedSource), $OutFile)
        }
    }
}

function Assert-Failure($ExpectedMessage, [scriptblock]$Command) {
    try {
        & $Command
    } catch {
        if ($_.Exception.Message -notlike "*$ExpectedMessage*") {
            throw "Expected '$ExpectedMessage'. Got '$($_.Exception.Message)'."
        }
        return
    }
    throw "Expected failure: $ExpectedMessage"
}

function Assert-Content($Path, $Expected) {
    if ((Get-Content -LiteralPath $Path -Raw).Trim() -cne $Expected) {
        throw "Unexpected file content in $Path"
    }
}

function Assert-Installed($Source, $Destination) {
    $sourceHash = (Get-FileHash -LiteralPath (Join-Path $repoRoot $Source)).Hash
    if ((Get-FileHash -LiteralPath $Destination).Hash -ne $sourceHash) {
        throw "Unexpected installed content in $Destination"
    }
}

try {
    $helpText = (& $installer -Agent list 6>&1 | ForEach-Object { $_.ToString() }) -join "`n"
    foreach ($row in $rows) {
        $workspace = Join-Path $temporary "$($row.agent) workspace"
        $null = New-Item -ItemType Directory -Path $workspace
        Push-Location -LiteralPath $workspace
        try {
            $env:CLAUDE_CONFIG_DIR = Join-Path $workspace 'claude-config'
            $env:HERMES_HOME = Join-Path $workspace 'hermes-config'
            $expectedSource = $row.source
            $downloadMode = 'success'

            $null = New-Item -ItemType Directory -Path '.github'
            'custom Copilot instructions' | Set-Content -LiteralPath '.github/copilot-instructions.md'
            'custom project instructions' | Set-Content -LiteralPath 'AGENTS.md'
            'custom Gemini instructions' | Set-Content -LiteralPath 'GEMINI.md'
            'custom Windsurf rules' | Set-Content -LiteralPath '.windsurfrules'
            'custom Cline rules' | Set-Content -LiteralPath '.clinerules'

            if ($helpText -notmatch "(?m)(^|[ ,])$($row.agent)([ ,]|$)") {
                throw "Agent missing from help: $($row.agent)"
            }
            Get-Content -Raw -LiteralPath $installer | ForEach-Object {
                & ([scriptblock]::Create($_)) -Agent $row.agent
            }
            Assert-Installed $row.source $row.destination
            & $installer -Agent $row.agent
            Assert-Installed $row.source $row.destination
            Assert-Content '.github/copilot-instructions.md' 'custom Copilot instructions'
            Assert-Content 'AGENTS.md' 'custom project instructions'
            Assert-Content 'GEMINI.md' 'custom Gemini instructions'
            Assert-Content '.windsurfrules' 'custom Windsurf rules'
            Assert-Content '.clinerules' 'custom Cline rules'
        } finally {
            Pop-Location
        }
    }

    Push-Location -LiteralPath $temporary
    try {
        $expectedSource = 'skills/network-troubleshoot/SKILL.md'
        $target = '.agents/skills/network-troubleshoot/SKILL.md'
        Assert-Failure 'Unknown agent' { & $installer -Agent imaginary }
        $env:NETWORK_TROUBLESHOOT_REF = '../bad'
        Assert-Failure 'must be a Git' { & $installer -Agent codex }
        $env:NETWORK_TROUBLESHOOT_REF = $testRef

        $downloadMode = 'failed'
        Assert-Failure 'Could not download' { & $installer -Agent codex }
        if (Test-Path -LiteralPath $target) { throw 'A failed download published a file.' }

        $downloadMode = 'empty'
        Assert-Failure 'was empty' { & $installer -Agent codex }
        if (Test-Path -LiteralPath $target) { throw 'An empty download published a file.' }

        'custom skill' | Set-Content -LiteralPath $target
        $downloadMode = 'success'
        Assert-Failure 'already exists' { & $installer -Agent codex }
        Assert-Content $target 'custom skill'
        $downloadMode = 'failed'
        Assert-Failure 'Could not download' { & $installer -Agent codex }
        Assert-Content $target 'custom skill'
    } finally {
        Pop-Location
    }

    if (Get-ChildItem -LiteralPath $temporary -Recurse -Force -Filter '.network-troubleshoot.*') {
        throw 'A staged download was left behind.'
    }
    Write-Host 'PowerShell: all adapter destinations and install safety checks passed.'
} finally {
    Remove-Item -LiteralPath $temporary -Recurse -Force
}
