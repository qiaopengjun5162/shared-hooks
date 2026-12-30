#!/usr/bin/env bash
# Acceptance test (docs/spec.md AC-2): partial commit formatting.
#
# Same file, staged version + unstaged edit on top:
#   - pre-commit formats ONLY the staged version and re-stages the fix
#   - the unstaged edit is restored verbatim: not formatted, not committed
# Exits nonzero on any assertion failure.
set -euo pipefail

HK="${HK:-hk}"
command -v "$HK" >/dev/null || { echo "FAIL: hk not on PATH (set HK=/path/to/hk)"; exit 1; }
command -v rustfmt >/dev/null || { echo "FAIL: rustfmt not on PATH"; exit 1; }
command -v taplo >/dev/null || { echo "FAIL: taplo not on PATH"; exit 1; }

SHARED_DIR="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
cd "$TMP"
git init -q -b main
git config user.email test@example.invalid
git config user.name "shared-hooks test"
# Some machines set core.hooksPath=/dev/null globally; this throwaway
# repo must use its own hooks dir or the hook silently never runs.
git config core.hooksPath "$TMP/.git/hooks"

# Consumer config: same shape as a real repo, but amending the local
# checkout instead of the tagged Git module so CI tests this commit.
cat > hk.pkl <<EOF
amends "$SHARED_DIR/hk/rust.pkl"
EOF

# Baseline commit (hook not installed yet).
printf 'fn main() {}\n' > main.rs
printf 'a = 1\n' > x.toml
git add main.rs x.toml hk.pkl
git commit -qm baseline

"$HK" install >/dev/null

# Staged version: unformatted. Unstaged edit on top: also unformatted,
# with a marker line that must survive verbatim and stay out of the commit.
printf 'fn  main( ) { let x=1; println!("{}",x); }\n' > main.rs
printf 'b=2\na=1\n' > x.toml
git add main.rs x.toml
printf 'fn  main( ) { let x=1; println!("{}",x); }\n// UNSTAGED-MARKER   keep   me\n' > main.rs
printf 'b=2\na=1\n# UNSTAGED-TOML-MARKER   keep   me\n' > x.toml

# Run the same hook entry git would call, then commit. (Some sandboxes
# force core.hooksPath=/dev/null so git itself never triggers hooks;
# `hk run pre-commit` is the identical code path.)
"$HK" run pre-commit
git commit -qm "partial commit" --no-verify

committed="$(git show HEAD:main.rs)"
worktree="$(cat main.rs)"

echo "--- committed ---"; printf '%s\n' "$committed"
echo "--- worktree ---"; printf '%s\n' "$worktree"

# 1. Committed version is rustfmt-clean.
printf '%s\n' "$committed" > committed.rs
rustfmt --edition 2021 --check committed.rs \
  || { echo "FAIL: committed version is not formatted"; exit 1; }

# 2. Unstaged marker not in commit.
case "$committed" in
  *UNSTAGED-MARKER*) echo "FAIL: unstaged edit leaked into commit"; exit 1 ;;
esac

# 3. Unstaged edit restored verbatim on top of the formatted staged
#    version: marker line byte-identical (trailing spaces kept), base
#    is the formatted committed version.
expected_worktree="$committed
// UNSTAGED-MARKER   keep   me"
[ "$worktree" = "$expected_worktree" ] \
  || { echo "FAIL: unstaged edit was not restored verbatim"; exit 1; }

# 4. Working tree still shows the unstaged change pending.
git diff --quiet && { echo "FAIL: unstaged change vanished"; exit 1; }

# 5. TOML: committed version formatted WITH reorder_keys (a before b),
#    unstaged marker restored verbatim and kept out of the commit.
committed_toml="$(git show HEAD:x.toml)"
worktree_toml="$(cat x.toml)"
echo "--- committed x.toml ---"; printf '%s\n' "$committed_toml"
echo "--- worktree x.toml ---"; printf '%s\n' "$worktree_toml"
[ "$committed_toml" = "a = 1
b = 2" ] || { echo "FAIL: committed TOML not formatted with reorder_keys"; exit 1; }
case "$committed_toml" in
  *UNSTAGED-TOML-MARKER*) echo "FAIL: unstaged TOML edit leaked into commit"; exit 1 ;;
esac
[ "$worktree_toml" = "$committed_toml
# UNSTAGED-TOML-MARKER   keep   me" ] \
  || { echo "FAIL: unstaged TOML edit was not restored verbatim"; exit 1; }

echo "PASS: partial commit formatted staged version only; unstaged edit restored verbatim"
