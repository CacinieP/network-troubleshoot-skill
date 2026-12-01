#!/usr/bin/env bash
# Exercise installer behavior without contacting GitHub or modifying real agent settings.
set -euo pipefail

repo_root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
sandbox=$(mktemp -d)
trap 'rm -rf -- "$sandbox"' EXIT
mkdir "$sandbox/bin"

cat > "$sandbox/bin/curl" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
while [[ "$1" != https://* ]]; do shift; done
url=$1
shift
[[ "$1" == -o ]]
# A missing or incorrect ref, or an unexpected adapter source, fails the fixture.
[[ "$url" == "https://raw.githubusercontent.com/CacinieP/network-troubleshoot-skill/$NETWORK_TROUBLESHOOT_REF/$INSTALL_EXPECTED_SOURCE" ]]
case "${INSTALL_TEST_MODE:-success}" in
  failed) printf '%s\n' 'incomplete response' > "$2"; exit 1 ;;
  empty) : > "$2" ;;
  *) cp -- "$INSTALL_TEST_REPO/$INSTALL_EXPECTED_SOURCE" "$2" ;;
esac
MOCK
cat > "$sandbox/bin/wget" <<'MOCK'
#!/usr/bin/env bash
exit 1
MOCK
chmod +x "$sandbox/bin/curl" "$sandbox/bin/wget"

export PATH="$sandbox/bin:$PATH"
export INSTALL_TEST_REPO="$repo_root"
export NETWORK_TROUBLESHOOT_REF=0123456789abcdef0123456789abcdef01234567
export INSTALL_EXPECTED_SOURCE
installer="$repo_root/install.sh"
help=$(bash "$installer" --list)

while IFS=$'\t' read -r agent source destination; do
  [[ "$agent" == agent ]] && continue
  workspace="$sandbox/$agent workspace"
  mkdir -- "$workspace"
  (
    cd -- "$workspace"
    export CLAUDE_CONFIG_DIR="$workspace/claude-config"
    export HERMES_HOME="$workspace/hermes-config"
    INSTALL_EXPECTED_SOURCE="$source"

    # These repository-owned files must survive the native skill installs.
    mkdir .github
    printf 'custom Copilot instructions\n' > .github/copilot-instructions.md
    printf 'custom project instructions\n' > AGENTS.md
    printf 'custom Gemini instructions\n' > GEMINI.md
    printf 'custom Windsurf rules\n' > .windsurfrules
    printf 'custom Cline rules\n' > .clinerules

    grep -Eq "(^|[ ,])${agent}([ ,]|$)" <<<"$help"
    bash "$installer" "$agent"
    cmp "$repo_root/$source" "$destination"
    bash "$installer" "$agent"
    cmp "$repo_root/$source" "$destination"
    grep -qxF 'custom Copilot instructions' .github/copilot-instructions.md
    grep -qxF 'custom project instructions' AGENTS.md
    grep -qxF 'custom Gemini instructions' GEMINI.md
    grep -qxF 'custom Windsurf rules' .windsurfrules
    grep -qxF 'custom Cline rules' .clinerules
  )
done < "$repo_root/scripts/install-targets.tsv"

expect_failure() {
  local expected_message=$1
  shift
  if "$@" > "$sandbox/failed.log" 2>&1; then
    printf 'Expected failure: %s\n' "$*" >&2
    exit 1
  fi
  grep -F "$expected_message" "$sandbox/failed.log"
}

cd -- "$sandbox"
INSTALL_EXPECTED_SOURCE=skills/network-troubleshoot/SKILL.md
target=.agents/skills/network-troubleshoot/SKILL.md
expect_failure 'Unknown agent' bash "$installer" imaginary
expect_failure 'must be a Git' env NETWORK_TROUBLESHOOT_REF=../bad bash "$installer" codex
expect_failure 'Could not download' env INSTALL_TEST_MODE=failed bash "$installer" codex
[[ ! -e "$target" ]]
expect_failure 'was empty' env INSTALL_TEST_MODE=empty bash "$installer" codex
[[ ! -e "$target" ]]

printf 'custom skill\n' > "$target"
expect_failure 'already exists' bash "$installer" codex
grep -qxF 'custom skill' "$target"
expect_failure 'Could not download' env INSTALL_TEST_MODE=failed bash "$installer" codex
grep -qxF 'custom skill' "$target"
if [[ -n "$(find "$sandbox" -name '.network-troubleshoot.*' -print -quit)" ]]; then
  printf 'A staged download was left behind.\n' >&2
  exit 1
fi
printf '%s\n' 'Bash: all adapter destinations and install safety checks passed.'
