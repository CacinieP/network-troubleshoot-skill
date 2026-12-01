# network-troubleshoot-skill

An Agent Skill for debugging developer network failures across DNS, TCP, proxies, TLS, HTTP, package registries, Docker, and Git. It starts with read-only, redacted evidence from the failing process and re-checks that same context after an approved fix.

[中文文档](README_CN.md) · [Troubleshooting guide](docs/TROUBLESHOOTING_GUIDE.md) · [Patterns from agents](docs/PATTERNS_FROM_AGENTS.md) · [Releases](https://github.com/CacinieP/network-troubleshoot-skill/releases)

## Install a released version

Run from the target project for project-scoped installs. Replace `codex` with a target from the table. These examples fetch the installer and the skill from `v0.3.0`.

**macOS, Linux, or Windows Git Bash**

```bash
curl -fsSL https://raw.githubusercontent.com/CacinieP/network-troubleshoot-skill/v0.3.0/install.sh -o install-network-troubleshoot.sh &&
  NETWORK_TROUBLESHOOT_REF=v0.3.0 bash install-network-troubleshoot.sh codex
```

**Windows PowerShell**

```powershell
$url = 'https://raw.githubusercontent.com/CacinieP/network-troubleshoot-skill/v0.3.0/install.ps1'
Invoke-WebRequest -UseBasicParsing $url -OutFile install-network-troubleshoot.ps1 -ErrorAction Stop
$previousRef = $env:NETWORK_TROUBLESHOOT_REF
$env:NETWORK_TROUBLESHOOT_REF = 'v0.3.0'
try { .\install-network-troubleshoot.ps1 -Agent codex }
finally { $env:NETWORK_TROUBLESHOOT_REF = $previousRef }
```

`NETWORK_TROUBLESHOOT_REF` defaults to `main`. Match it to the installer ref to pin both. An identical reinstall succeeds. When a destination contains different content, the installer stops and leaves it in place. Review and back up that file before replacing a previous version.

### Install from a local checkout

Copy the complete [`skills/network-troubleshoot`](skills/network-troubleshoot) folder into the appropriate skill directory. For a client that uses instruction files, use the corresponding Markdown or MDC file in [`adapters/`](adapters), merging it into any existing instructions as needed.

## Installer targets

Each native path in the table receives `network-troubleshoot/SKILL.md`. Paths without a home directory are relative to the project.

| Target | Destination |
| --- | --- |
| `codex`, `cursor`, `copilot`, `opencode`, `gemini`, `augment` | `.agents/skills/` |
| `claude-code` | `~/.claude/skills/`, or `$CLAUDE_CONFIG_DIR/skills/` |
| `hermes` | `~/.hermes/skills/`, or `$HERMES_HOME/skills/` |
| `windsurf` | `.windsurf/skills/` |
| `cline` | `.cline/skills/` |
| `kiro` | `.kiro/skills/` |
| `continue` | `.claude/skills/` |
| `aider` | `CONVENTIONS-network.md`, referenced in `.aider.conf.yml` via `read` |
| `trae` | `.trae/skills/` |
| `codebuddy` | `.codebuddy/skills/` |
| `cody` | `.cody.md` |
| `amazon-q` | `.amazonq/rules/network-troubleshoot.md` |
| `generic` | `network-troubleshoot.md`, loaded through your client's instruction settings |

## Use the skill

Start a new session in the project and select `network-troubleshoot` in the client's skill picker, or describe the failure in chat. Include the command, a redacted error, and where it ran. For example, “`npm ci` times out while fetching one scoped package in CI. Diagnose it using read-only checks.”

The workflow separates the affected process's DNS and proxy path from the host's settings, checks the client's certificate trust, and classifies HTTP responses separately from transport failures. It distinguishes Docker Desktop from Engine and remote contexts, HTTPS Git from SSH, and package metadata from downloads and install scripts. See the [reference guide](docs/TROUBLESHOOTING_GUIDE.md) for platform commands.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for the canonical skill, compatibility files, and installer checks. The project includes [nine patterns](docs/PATTERNS_FROM_AGENTS.md) drawn from coding-agent sessions.

[MIT license](LICENSE)
