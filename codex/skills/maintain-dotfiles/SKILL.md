---
name: maintain-dotfiles
description: Change or audit macOS dotfiles, shell, tmux, Neovim and bootstrap integration.
---

Read repository rules, status and relevant module callers. Check BSD utility and Bash 3.2 compatibility. Quote paths, preflight collisions and broken links, preserve unmanaged files and back up approved replacements. Keep dry runs free of writes, installs and launches. Exercise reruns and collisions in a temporary HOME with no real installs.

Run applicable bash -n, zsh -n, Lua loadfile syntax checks, git diff --check, ./bootstrap.sh --dry-run with relevant flags and brew bundle check --no-upgrade --file="$HOME/.config/Brewfile". For bin/tmux-status-watch.c use /usr/bin/clang -Os -framework Carbon -framework CoreServices with temporary output. Never source live configuration.
