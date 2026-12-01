#!/usr/bin/env bash
# Usage: bash install.sh <agent>
# Set NETWORK_TROUBLESHOOT_REF to select the GitHub tag, branch, or commit to install.
set -euo pipefail

show_help() {
  cat <<'HELP'
Usage: bash install.sh <agent>

Native skills: augment, claude-code, cline, codebuddy, codex, continue, copilot, cursor, gemini, hermes, kiro, opencode, trae, windsurf
Markdown and rules: aider, amazon-q, cody, generic
Use --list to show these options.
Set NETWORK_TROUBLESHOOT_REF to a tag, branch, or commit (default: main).
HELP
}

fail() {
  printf 'Installation failed: %s\n' "$*" >&2
  exit 1
}

agent=$(printf '%s' "${1:-}" | tr '[:upper:]' '[:lower:]')
skill='network-troubleshoot/SKILL.md'
source="skills/$skill"
case "$agent" in
  cline)                         destination=".cline/skills/$skill" ;;
  augment|codex|copilot|github|cursor|gemini|opencode)
                                 destination=".agents/skills/$skill" ;;
  claude-code|claude)             destination="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/skills/$skill" ;;
  codebuddy)                     destination=".codebuddy/skills/$skill" ;;
  continue)                      destination=".claude/skills/$skill" ;;
  hermes)                        destination="${HERMES_HOME:-$HOME/.hermes}/skills/$skill" ;;
  kiro)                          destination=".kiro/skills/$skill" ;;
  trae)                          destination=".trae/skills/$skill" ;;
  windsurf)                      destination=".windsurf/skills/$skill" ;;
  aider)                         destination="CONVENTIONS-network.md"; source="adapters/aider/$destination" ;;
  amazon-q|amazonq)               destination=".amazonq/rules/network-troubleshoot.md"; source="adapters/amazon-q/$destination" ;;
  cody)                          destination=".cody.md"; source="adapters/cody/$destination" ;;
  generic|other)                 destination="network-troubleshoot.md"; source="adapters/generic/$destination" ;;
  list|--list|-l|help|--help|-h)  show_help; exit 0 ;;
  '')                            show_help >&2; fail "Specify an agent." ;;
  *)                             show_help >&2; fail "Unknown agent: $agent" ;;
esac

ref=${NETWORK_TROUBLESHOOT_REF:-main}
if [[ ! "$ref" =~ ^[a-zA-Z0-9_.-]+(/[a-zA-Z0-9_.-]+)*$ || "$ref" == *..* || "/$ref/" == */./* ]]; then
  fail "NETWORK_TROUBLESHOOT_REF must be a Git tag, branch, or commit."
fi

directory=$(dirname -- "$destination")
filename=${destination##*/}
mkdir -p -- "$directory" || fail "Cannot create $directory."
staging_directory=$(mktemp -d "$directory/.network-troubleshoot.XXXXXXXX") || fail "Cannot prepare a temporary download in $directory."
staged="$staging_directory/$filename"
trap 'rm -f -- "$staged"; rmdir -- "$staging_directory"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

url="https://raw.githubusercontent.com/CacinieP/network-troubleshoot-skill/$ref/$source"
if command -v curl >/dev/null 2>&1 && curl -fsSL --connect-timeout 10 --max-time 60 "$url" -o "$staged"; then
  :
elif command -v wget >/dev/null 2>&1 && wget -q --timeout=10 --tries=1 "$url" -O "$staged"; then
  :
else
  fail "Could not download $source at $ref. Check connectivity and that curl or wget is installed."
fi
[[ -s "$staged" ]] || fail "Downloaded $source at $ref was empty."

# A hard link publishes the complete file without replacing an existing entry.
if ln -- "$staged" "$directory/" 2>/dev/null; then
  printf 'Installed %s\n' "$destination"
elif [[ -f "$destination" && ! -L "$destination" ]] && cmp -s "$staged" "$destination"; then
  printf 'Already installed %s\n' "$destination"
elif [[ -e "$destination" || -L "$destination" ]]; then
  fail "$destination already exists. Review or move it before installing a different copy."
else
  fail "Cannot publish $destination. The destination filesystem must support hard links."
fi

case "$agent" in
  aider) printf '%s\n' 'To load this file, add it to the read list in .aider.conf.yml.' ;;
  generic|other) printf '%s\n' 'Load this Markdown file using the instruction settings for your agent.' ;;
esac
