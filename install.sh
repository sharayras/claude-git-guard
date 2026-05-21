#!/usr/bin/env bash
# ============================================================================
# git-guard installer
# ============================================================================
# Copies bin/git to a directory on your PATH and makes it executable.
# Default target: ~/bin (already first on PATH in Git Bash).
#
# Usage:
#   ./install.sh                 # install to ~/bin
#   ./install.sh /custom/dir     # install to a custom directory
# ============================================================================
set -u

script_dir="$(cd "$(dirname "$0")" && pwd)"
src="$script_dir/bin/git"
target_dir="${1:-$HOME/bin}"
target="$target_dir/git"

if [ ! -f "$src" ]; then
  echo "install: source wrapper not found at $src" >&2
  exit 1
fi

mkdir -p "$target_dir"
cp "$src" "$target"
chmod +x "$target"
echo "git-guard installed: $target"

# --- PATH sanity check ------------------------------------------------------
resolved="$(command -v git 2>/dev/null || true)"
case "$resolved" in
  "$target")
    echo "PATH OK: 'git' resolves to the wrapper."
    ;;
  *)
    echo ""
    echo "WARNING: 'git' currently resolves to: ${resolved:-<none>}"
    echo "The wrapper will only take effect once '$target_dir' is EARLY"
    echo "on your PATH (before the real git directory)."
    echo ""
    echo "Git Bash adds ~/bin to the front of PATH automatically - open a"
    echo "new shell and re-check with: which git"
    echo "For other shells, add to your shell rc:"
    echo "    export PATH=\"$target_dir:\$PATH\""
    ;;
esac
