claude_install() {
  if command -v claude >/dev/null; then return 0; fi
  if [ "$dry_run" = 1 ]; then
    echo "would install Claude Code"
  else
    curl -fsSL https://claude.ai/install.sh | bash
  fi
}

claude_files() {
  local claude_home="$HOME/.claude" f d n
  create_file "$claude_home/CLAUDE.md" "@$repo/claude/baseline.md"
  link claude/settings.json "$claude_home/settings.json"
  for f in "$repo"/claude/agents/*.md; do
    link "claude/agents/${f##*/}" "$claude_home/agents/${f##*/}"
  done
  for d in "$repo"/claude/skills/*/; do
    n="$(basename "$d")"
    link "claude/skills/$n/SKILL.md" "$claude_home/skills/$n/SKILL.md"
  done
  link claude/tmux.conf "$repo/tmux/agent.local.conf"
  link claude/zsh.zsh "$repo/zsh/agent.local.zsh"
}
