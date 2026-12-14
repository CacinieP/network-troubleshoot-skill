#!/usr/bin/env bash
# Exercise NETWORK_TROUBLESHOOT_REF validation without touching the network.
# install.sh interpolates the ref into a raw.githubusercontent.com URL, so a value
# that can leave that path or add URL syntax is a traversal/injection class, not a
# typo: it must be refused before any request, with the documented message.
set -euo pipefail

repo_root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
sandbox=$(mktemp -d)
cleanup() {
  # Leave the temporary tree first: some systems refuse to remove the current directory.
  cd / 2>/dev/null || true
  rm -rf -- "$sandbox" || true
}
trap cleanup EXIT
mkdir "$sandbox/bin"

# Serve a fixture and record the URL the installer would have fetched.
cat > "$sandbox/bin/curl" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
url=''
out=''
while [[ $# -gt 0 ]]; do
  case "$1" in
    https://*) url=$1 ;;
    -o) out=${2:-}; shift ;;
  esac
  shift
done
printf '%s\n' "$url" >> "$CURL_LOG"
if [[ -n "$out" ]]; then
  cp -- "$FIXTURE" "$out"
fi
exit 0
MOCK
printf '#!/usr/bin/env bash\nexit 1\n' > "$sandbox/bin/wget"
chmod +x "$sandbox/bin/curl" "$sandbox/bin/wget"

export PATH="$sandbox/bin:$PATH"
export CURL_LOG="$sandbox/curl.log"
export FIXTURE="$repo_root/skills/network-troubleshoot/SKILL.md"
installer="$repo_root/install.sh"
work="$sandbox/work"
mkdir "$work"
cd "$work"

reject_ref() {
  local ref=$1
  rm -f "$CURL_LOG"
  rm -rf .agents
  if NETWORK_TROUBLESHOOT_REF="$ref" bash "$installer" codex >"$sandbox/refusal.log" 2>&1; then
    printf 'Accepted a ref that must be refused: %q\n' "$ref" >&2
    exit 1
  fi
  if ! grep -qF 'must be a Git tag, branch, or commit' "$sandbox/refusal.log"; then
    printf 'Refusal message changed for: %q\n' "$ref" >&2
    cat "$sandbox/refusal.log" >&2
    exit 1
  fi
  if [[ -e "$CURL_LOG" ]]; then
    printf 'Refused ref still reached the network: %q\n' "$ref" >&2
    exit 1
  fi
  if [[ -e .agents/skills/network-troubleshoot/SKILL.md ]]; then
    printf 'Refused ref still published a file: %q\n' "$ref" >&2
    exit 1
  fi
}

# 1-5: path traversal and dot segments.
reject_ref '..'
reject_ref '../bad'
reject_ref 'a/../b'
reject_ref './main'
reject_ref 'a/./b'

# 6-8: structural URL damage.
reject_ref '/main'
reject_ref 'main/'
reject_ref 'main//a'

# 9-12: encoding and URL syntax that could shift the path or add parameters.
reject_ref 'main%2F..%2Fevil'
reject_ref 'main?x=1'
reject_ref 'main#frag'
reject_ref 'ma in'

# 13: a newline would split the request line.
reject_ref $'main\nx'

accept_ref() {
  local ref=$1
  local expected="https://raw.githubusercontent.com/CacinieP/network-troubleshoot-skill/$ref/skills/network-troubleshoot/SKILL.md"
  rm -rf "$work/accept"
  mkdir "$work/accept"
  (
    cd "$work/accept"
    rm -f "$CURL_LOG"
    if ! NETWORK_TROUBLESHOOT_REF="$ref" bash "$installer" codex >"$sandbox/install.log" 2>&1; then
      printf 'Refused a valid ref: %q\n' "$ref" >&2
      cat "$sandbox/install.log" >&2
      exit 1
    fi
    if [[ "$(cat "$CURL_LOG")" != "$expected" ]]; then
      printf 'Unexpected request URL for %q: %s\n' "$ref" "$(cat "$CURL_LOG")" >&2
      exit 1
    fi
    if ! cmp -s "$FIXTURE" .agents/skills/network-troubleshoot/SKILL.md; then
      printf 'Installed file differs from the fixture for %q\n' "$ref" >&2
      exit 1
    fi
  )
}

# Positive controls: tag, branch, and dotted refs must still install.
accept_ref 'main'
accept_ref 'v0.3.0'
accept_ref 'release/2026-12'

printf '%s\n' 'Bash: 13 traversal-class refs refused, 3 valid refs installed.'
