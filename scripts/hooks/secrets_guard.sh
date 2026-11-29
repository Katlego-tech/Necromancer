#!/usr/bin/env bash
# Kiro PreToolUse hook (.kiro/hooks/secrets-guard-before-commit.json).
# Reads the tool call as JSON on stdin. Only acts when it contains "git commit" or
# "git push"; otherwise exits 0 at once. Exit 2 blocks the call and shows stderr.
set -u
input=$(cat)
case "$input" in
  *"git commit"*|*"git push"*) ;;
  *) exit 0 ;;
esac
cd "$(git rev-parse --show-toplevel 2>/dev/null || echo .)" || exit 0

# Files that must never be committed, whatever their content.
bad=$(git diff --cached --name-only | grep -E '(^|/)\.env$|\.pem$|^var/|usage\.jsonl$' || true)
if [ -n "$bad" ]; then
  echo "Secrets guard: blocked. These staged files must not be committed:" >&2
  echo "$bad" >&2
  exit 2
fi

if command -v gitleaks >/dev/null 2>&1; then
  if ! out=$(gitleaks git --staged --no-banner --redact . 2>&1); then
    echo "Secrets guard: blocked. gitleaks found a possible secret in staged changes:" >&2
    echo "$out" | tail -20 >&2
    exit 2
  fi
  [ "${input#*git push}" != "$input" ] && ! gitleaks git --no-banner --redact . >/dev/null 2>&1 && {
    echo "Secrets guard: blocked push. gitleaks found a possible secret in history; run: gitleaks git --redact ." >&2
    exit 2
  }
else
  # Fallback without gitleaks: AWS keys and private keys in the staged diff.
  if git diff --cached -U0 | grep -E '^\+' | grep -qE 'AKIA[0-9A-Z]{16}|ASIA[0-9A-Z]{16}|BEGIN [A-Z ]*PRIVATE KEY'; then
    echo "Secrets guard: blocked. Staged diff contains an AWS key or private key." >&2
    exit 2
  fi
fi
exit 0
