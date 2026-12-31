#!/usr/bin/env bash
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
dry_run=0
claude=0
obsidian=0
codex_module=0
codex_only=0
codex_replace=0
codex_rollback=0
for arg in "$@"; do
  case "$arg" in
    --dry-run) dry_run=1 ;;
    --claude) claude=1 ;;
    --codex) codex_module=1 ;;
    --codex-only) codex_module=1; codex_only=1 ;;
    --replace-codex-config) codex_replace=1 ;;
    --rollback-codex) codex_module=1; codex_only=1; codex_rollback=1 ;;
    --obsidian) obsidian=1 ;;
    -h|--help) echo "Usage: ./bootstrap.sh [--dry-run] [--claude] [--obsidian] [--codex | --codex-only] [--replace-codex-config] | --rollback-codex [--dry-run]"; exit 0 ;;
    *) echo "Unknown option: $arg" >&2; exit 2 ;;
  esac
done

source "$repo/bootstrap/common.sh"
[ -d "$HOME/.config" ] && [ "$repo" = "$(cd "$HOME/.config" && pwd -P)" ] || fail 'Expected this repository at ~/.config'
[ "$(uname -sm)" = "Darwin arm64" ] || fail "Requires macOS on Apple Silicon"
export PATH="/opt/homebrew/bin:/opt/homebrew/sbin:$HOME/.local/bin:$PATH"
export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 HOMEBREW_NO_INSTALLED_DEPENDENTS_CHECK=1

if (( codex_replace && (!codex_module || codex_rollback) )); then fail "Select Codex installation for replacement"; fi
if (( codex_only && (obsidian || claude) )); then fail "Standalone Codex mode excludes other modules"; fi
if (( codex_module )); then source "$repo/bootstrap/codex.sh"; fi
if [ "$claude" = 1 ]; then source "$repo/claude/bootstrap.sh"; fi
if [ "$obsidian" = 1 ]; then source "$repo/bootstrap/obsidian.sh"; fi

checking=1
if (( codex_module )); then codex_files; fi
if [ "$claude" = 1 ]; then claude_files; fi
if [ "$obsidian" = 1 ]; then obsidian_files; fi

checking=0
if (( !codex_only )); then source "$repo/bootstrap/core.sh"; fi
if (( codex_module )); then codex_files; fi
if [ "$claude" = 1 ]; then
  claude_install
  claude_files
fi
if [ "$obsidian" = 1 ]; then obsidian_files; fi
if [ "$dry_run" = 1 ]; then echo "Dry run complete."; else echo "Ready. Open a new login shell."; fi
