#!/usr/bin/env bash
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
dry_run=0
claude=0
obsidian=0
for arg in "$@"; do
  case "$arg" in
    --dry-run) dry_run=1 ;;
    --claude) claude=1 ;;
    --obsidian) obsidian=1 ;;
    -h|--help) echo "Usage: ./bootstrap.sh [--dry-run] [--claude] [--obsidian]"; exit 0 ;;
    *) echo "Unknown option: $arg" >&2; exit 2 ;;
  esac
done

source "$repo/bootstrap/common.sh"
[ -d "$HOME/.config" ] && [ "$repo" = "$(cd "$HOME/.config" && pwd -P)" ] || fail 'Expected this repository at ~/.config'
[ "$(uname -sm)" = "Darwin arm64" ] || fail "Requires macOS on Apple Silicon"
export PATH="/opt/homebrew/bin:/opt/homebrew/sbin:$HOME/.local/bin:$PATH"
export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 HOMEBREW_NO_INSTALLED_DEPENDENTS_CHECK=1

if [ "$claude" = 1 ]; then source "$repo/claude/bootstrap.sh"; fi
if [ "$obsidian" = 1 ]; then source "$repo/bootstrap/obsidian.sh"; fi

checking=1
if [ "$claude" = 1 ]; then claude_files; fi
if [ "$obsidian" = 1 ]; then obsidian_files; fi

checking=0
source "$repo/bootstrap/core.sh"
if [ "$claude" = 1 ]; then
  claude_install
  claude_files
fi
if [ "$obsidian" = 1 ]; then obsidian_files; fi
if [ "$dry_run" = 1 ]; then echo "Dry run complete."; else echo "Ready. Open a new login shell."; fi
