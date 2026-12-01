# network-troubleshoot-skill

用于开发环境的网络排障 Agent Skill，覆盖 DNS、TCP、代理、TLS、HTTP、包仓库、Docker 和 Git。先从故障进程收集只读、脱敏的证据，经确认修复后在同一环境复测。

[English](README.md) · [排障参考](docs/TROUBLESHOOTING_GUIDE.md) · [典型排障案例](docs/PATTERNS_FROM_AGENTS.md) · [发布版本](https://github.com/CacinieP/network-troubleshoot-skill/releases)

## 安装发布版

如果要按项目安装，请在目标项目目录执行，并将 `codex` 换成下表中的目标。下面的命令从 `v0.3.0` 获取安装器和技能。

**macOS、Linux 或 Windows Git Bash**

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

`NETWORK_TROUBLESHOOT_REF` 默认取 `main`。将它与安装器 URL 里的版本设为一致，即可固定两者。重复安装相同内容会成功。如果目标文件内容不同，安装器会停下并保留原文件。升级旧文件时，先检查并备份原文件。

### 从本地仓库安装

将 [`skills/network-troubleshoot`](skills/network-troubleshoot) 整个目录复制到对应的技能目录。使用指令文件的客户端，可选用 [`adapters/`](adapters) 中的 Markdown 或 MDC 文件，按需与已有项目指令合并。

## 安装目标

下表中的原生技能目录会收到 `network-troubleshoot/SKILL.md`。未写主目录的路径均相对于项目根目录。

| 目标 | 安装位置 |
| --- | --- |
| `codex`、`cursor`、`copilot`、`opencode`、`gemini`、`augment` | `.agents/skills/` |
| `claude-code` | `~/.claude/skills/`，或 `$CLAUDE_CONFIG_DIR/skills/` |
| `hermes` | `~/.hermes/skills/`，或 `$HERMES_HOME/skills/` |
| `windsurf` | `.windsurf/skills/` |
| `cline` | `.cline/skills/` |
| `kiro` | `.kiro/skills/` |
| `continue` | `.claude/skills/` |
| `aider` | `CONVENTIONS-network.md`，通过 `.aider.conf.yml` 的 `read` 引用 |
| `trae` | `.trae/skills/` |
| `codebuddy` | `.codebuddy/skills/` |
| `cody` | `.cody.md` |
| `amazon-q` | `.amazonq/rules/network-troubleshoot.md` |
| `generic` | `network-troubleshoot.md`，通过客户端的指令设置加载 |

## 使用

在项目中开启新会话，从客户端的技能列表选择 `network-troubleshoot`，也可以直接描述故障。带上执行命令、脱敏错误和运行环境，例如「CI 跑 `npm ci` 时只有一个 scoped package 拉取超时，请先用只读方式定位」。

排障会核对故障进程实际使用的 DNS 和代理、客户端信任的证书，以及 HTTP 响应和传输状态。Docker Desktop、Engine 和远端 context 分开检查，Git 按 HTTPS 与 SSH 分流，包管理器则追到实际仓库、下载地址或安装脚本。平台命令见[排障参考](docs/TROUBLESHOOTING_GUIDE.md)。

## 贡献

主技能、适配器和安装验证见 [CONTRIBUTING.md](CONTRIBUTING.md)。仓库另有从 Agent 会话归纳的 [9 类排障案例](docs/PATTERNS_FROM_AGENTS.md)。

[MIT 许可证](LICENSE)
