#!/usr/bin/env bash
# ============================================================================
# git-guard test suite
# ============================================================================
# Verifies that the wrapper blocks destructive commands and delegates the
# rest. Destructive commands are tested inside a throw-away temp repo so the
# suite is safe to run even if a rule is broken.
#
# Usage:  ./test/test.sh
# ============================================================================
set -u

script_dir="$(cd "$(dirname "$0")" && pwd)"
WG="$script_dir/../bin/git"
chmod +x "$WG" 2>/dev/null || true

pass=0
fail=0

# check <label> <BLOCK|PASS> <exit_code> <output>
check() {
  local label="$1" expect="$2" code="$3" out="$4"
  if [ "$expect" = "BLOCK" ]; then
    if [ "$code" != "0" ] && printf '%s' "$out" | grep -q "BLOCKED"; then
      echo "  OK   $label"; pass=$((pass + 1))
    else
      echo "  FAIL $label (exit=$code, expected block)"; fail=$((fail + 1))
    fi
  else
    if ! printf '%s' "$out" | grep -q "BLOCKED"; then
      echo "  OK   $label"; pass=$((pass + 1))
    else
      echo "  FAIL $label (blocked, expected pass)"; fail=$((fail + 1))
    fi
  fi
}

echo "git-guard test suite"
echo "===================="

echo ""
echo "[delegation - non-destructive commands]"
o="$("$WG" --version 2>&1)";                 check "git --version"        PASS $? "$o"
o="$("$WG" rev-parse --abbrev-ref HEAD 2>&1)"; check "git rev-parse"      PASS $? "$o"
o="$("$WG" status --short 2>&1)";            check "git status"           PASS $? "$o"
o="$("$WG" log --oneline -1 2>&1)";          check "git log"              PASS $? "$o"

echo ""
echo "[blocking - inside a throw-away temp repo]"
tmp="$(mktemp -d 2>/dev/null || echo "/tmp/gitguard_test_$$")"
mkdir -p "$tmp"
real_git="$(command -v git)"
# resolve a real git that is NOT the wrapper
case "$real_git" in
  *"/bin/git") real_git="$(PATH=/usr/bin:/mingw64/bin:/bin command -v git)" ;;
esac
( cd "$tmp" && "$real_git" init -q 2>/dev/null )
cd "$tmp" || exit 1

o="$("$WG" stash 2>&1)";              check "git stash"               BLOCK $? "$o"
o="$("$WG" stash pop 2>&1)";          check "git stash pop"           BLOCK $? "$o"
o="$("$WG" stash list 2>&1)";         check "git stash list"          PASS  $? "$o"
o="$("$WG" reset --hard 2>&1)";       check "git reset --hard"        BLOCK $? "$o"
o="$("$WG" reset HEAD 2>&1)";         check "git reset (soft)"        PASS  $? "$o"
o="$("$WG" restore foo 2>&1)";        check "git restore foo"         BLOCK $? "$o"
o="$("$WG" restore --staged foo 2>&1)"; check "git restore --staged"  PASS  $? "$o"
o="$("$WG" checkout -- foo 2>&1)";    check "git checkout -- foo"     BLOCK $? "$o"
o="$("$WG" checkout main 2>&1)";      check "git checkout <branch>"   PASS  $? "$o"
o="$("$WG" push --force 2>&1)";       check "git push --force"        BLOCK $? "$o"
o="$("$WG" push -f 2>&1)";            check "git push -f"             BLOCK $? "$o"
o="$("$WG" clean -fd 2>&1)";          check "git clean -fd"           BLOCK $? "$o"
o="$("$WG" branch -D foo 2>&1)";      check "git branch -D"           BLOCK $? "$o"
o="$(GIT_GUARD_OFF=1 "$WG" stash list 2>&1)"; check "GIT_GUARD_OFF bypass" PASS $? "$o"

cd / && rm -rf "$tmp"

echo ""
echo "===================="
echo "RESULT: $pass passed / $fail failed"
[ "$fail" -eq 0 ] && exit 0 || exit 1
