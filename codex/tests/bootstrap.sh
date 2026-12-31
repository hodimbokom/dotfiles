#!/usr/bin/env bash
set -euo pipefail
repo="$(cd "$(dirname "$0")/../.." && pwd -P)"
tmp="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/Home with spaces"
export CODEX_HOME="$HOME/Custom Codex" XDG_STATE_HOME="$HOME/State"
dest="$HOME/.config"
skills="$HOME/.agents/skills"
roles="$CODEX_HOME/agents"
state="$XDG_STATE_HOME/dotfiles/codex"
source_roles="$dest/codex/agents"
mkdir -p "$dest" "$CODEX_HOME" "$skills/unmanaged"
cp -R "$repo/bootstrap.sh" "$repo/bootstrap" "$repo/codex" "$dest/"
printf 'model = "fixture"\n' > "$CODEX_HOME/config.toml"
cp "$CODEX_HOME/config.toml" "$tmp/before"
boot() { "$dest/bootstrap.sh" "$@" >/dev/null; }
reject() { if boot "$@" 2>/dev/null; then echo "Unexpected success: $*" >&2; exit 1; fi; }
install=(--codex-only --replace-codex-config)
reject --codex-only
boot "${install[@]}" --dry-run
[ ! -e "$XDG_STATE_HOME" ] && [ ! -e "$CODEX_HOME/agents" ] || exit 1
mkdir "$roles"
cp "$source_roles/knowledge.toml" "$roles/knowledge.toml"
reject "${install[@]}"
cmp "$source_roles/knowledge.toml" "$roles/knowledge.toml"
unlink "$roles/knowledge.toml"
for target in "$source_roles/knowledge.toml" missing; do
  ln -s "$target" "$roles/knowledge.toml"
  reject "${install[@]}"
  [ "$(readlink "$roles/knowledge.toml")" = "$target" ]
  unlink "$roles/knowledge.toml"
done
ln -s missing "$skills/manage-notes"
reject "${install[@]}"
[ ! -e "$XDG_STATE_HOME" ]
cmp "$CODEX_HOME/config.toml" "$tmp/before"
unlink "$skills/manage-notes"
ln -s "$dest/codex/skills/plan-project" "$skills/plan-project"
boot "${install[@]}"
for name in implementer knowledge dotfiles; do
  [ -f "$roles/$name.toml" ] && [ ! -L "$roles/$name.toml" ] || exit 1
  cmp "$source_roles/$name.toml" "$roles/$name.toml"
  cmp "$roles/$name.toml" "$state/agent-$name.installed"
done
inode="$(stat -f '%i' "$roles/knowledge.toml")"
boot --codex-only
[ "$(stat -f '%i' "$roles/knowledge.toml")" = "$inode" ]
cmp "$CODEX_HOME/config.toml" "$repo/codex/config.toml"
[ -L "$skills/manage-notes" ]
[ -L "$CODEX_HOME/AGENTS.md" ]
printf 'name = "custom"\n' > "$roles/custom.toml"

for table in '[notice]' '[tui.fixture]' '[projects."/fixture"]'; do
  cp "$state/installed.toml" "$CODEX_HOME/config.toml"
  printf '\n%s\nenabled = true\n' "$table" >> "$CODEX_HOME/config.toml"
  cp "$CODEX_HOME/config.toml" "$tmp/appended-config"
  boot --codex-only --dry-run
  cmp "$CODEX_HOME/config.toml" "$tmp/appended-config"
  boot --codex-only
  reject --rollback-codex --dry-run
  reject --rollback-codex
  cmp "$CODEX_HOME/config.toml" "$tmp/appended-config"
  cmp "$state/installed.toml" "$repo/codex/config.toml"
  cmp "$state/original.toml" "$tmp/before"
done
printf '\n# source config edit\n' >> "$dest/codex/config.toml"
reject --codex-only --dry-run
cp "$repo/codex/config.toml" "$dest/codex/config.toml"
{ printf '# local config edit\n'; tail -n +2 "$tmp/appended-config"; } > "$CODEX_HOME/config.toml"
reject --codex-only
cp "$state/installed.toml" "$CODEX_HOME/config.toml"

# Recreate legacy roles using their original path-only manifest records.
for name in knowledge dotfiles; do
  unlink "$state/agent-$name.installed"
  unlink "$roles/$name.toml"
  ln -s "$source_roles/$name.toml" "$roles/$name.toml"
done
mv "$source_roles/dotfiles.toml" "$tmp/dotfiles.toml"
reject --codex-only
[ -L "$roles/knowledge.toml" ] && [ -L "$roles/dotfiles.toml" ] || exit 1
mv "$tmp/dotfiles.toml" "$source_roles/dotfiles.toml"
unlink "$roles/knowledge.toml"
ln -s missing "$roles/knowledge.toml"
reject --codex-only
reject --rollback-codex
[ "$(readlink "$roles/knowledge.toml")" = missing ]
unlink "$roles/knowledge.toml"
ln -s "$source_roles/knowledge.toml" "$roles/knowledge.toml"
boot --codex-only --dry-run
[ -L "$roles/knowledge.toml" ] && [ ! -e "$state/agent-knowledge.installed" ] || exit 1
boot --codex-only
[ ! -L "$roles/knowledge.toml" ] && [ ! -L "$roles/dotfiles.toml" ] || exit 1
cmp "$source_roles/knowledge.toml" "$roles/knowledge.toml"
boot --codex-only

echo '# source update' >> "$source_roles/knowledge.toml"
boot --codex-only --dry-run
cmp "$repo/codex/agents/knowledge.toml" "$roles/knowledge.toml"
cmp "$roles/knowledge.toml" "$state/agent-knowledge.installed"
[ ! -e "$state/agent-knowledge.pending" ]
boot --codex-only
cmp "$source_roles/knowledge.toml" "$roles/knowledge.toml"
cmp "$roles/knowledge.toml" "$state/agent-knowledge.installed"

# Fail after publishing the role, then retry with a newer source.
mkdir -p "$HOME/.local/bin"
cat > "$HOME/.local/bin/mv" <<'EOF'
#!/bin/bash
if [[ "$2" = */agent-knowledge.pending && "$3" = */agent-knowledge.installed ]]; then exit 1; fi
exec /bin/mv "$@"
EOF
chmod +x "$HOME/.local/bin/mv"
echo '# pending update' >> "$source_roles/knowledge.toml"
reject --codex-only
unlink "$HOME/.local/bin/mv"
cmp "$source_roles/knowledge.toml" "$roles/knowledge.toml"
cmp "$roles/knowledge.toml" "$state/agent-knowledge.pending"
echo '# newer update' >> "$source_roles/knowledge.toml"
boot --codex-only
cmp "$source_roles/knowledge.toml" "$roles/knowledge.toml"
cmp "$roles/knowledge.toml" "$state/agent-knowledge.installed"
[ ! -e "$state/agent-knowledge.pending" ]
echo '# local role edit' >> "$roles/knowledge.toml"
cp "$roles/knowledge.toml" "$tmp/edited-role"
reject --codex-only
reject --rollback-codex
cmp "$tmp/edited-role" "$roles/knowledge.toml"
cp "$state/agent-knowledge.installed" "$roles/knowledge.toml"
boot --rollback-codex --dry-run
[ -L "$CODEX_HOME/AGENTS.md" ]
cmp "$roles/knowledge.toml" "$state/agent-knowledge.installed"
echo '# unmanaged edit' >> "$CODEX_HOME/config.toml"
reject --rollback-codex
reject "${install[@]}"
cp "$repo/codex/config.toml" "$CODEX_HOME/config.toml"
unlink "$skills/manage-notes"
ln -s changed "$skills/manage-notes"
reject --rollback-codex
[ -L "$CODEX_HOME/AGENTS.md" ]
unlink "$skills/manage-notes"
# Rollback also handles a recorded legacy link whose source disappeared.
unlink "$state/agent-dotfiles.installed"
unlink "$roles/dotfiles.toml"
ln -s "$source_roles/dotfiles.toml" "$roles/dotfiles.toml"
mv "$source_roles/dotfiles.toml" "$tmp/dotfiles.toml"
boot --rollback-codex
boot --rollback-codex
mv "$tmp/dotfiles.toml" "$source_roles/dotfiles.toml"
cmp "$CODEX_HOME/config.toml" "$tmp/before"
[ -d "$skills/unmanaged" ]
[ -L "$skills/plan-project" ]
[ ! -L "$CODEX_HOME/AGENTS.md" ]
for name in implementer knowledge dotfiles; do
  [ ! -e "$roles/$name.toml" ] && [ ! -L "$roles/$name.toml" ] || exit 1
  [ ! -e "$state/agent-$name" ] && [ ! -e "$state/agent-$name.installed" ] || exit 1
done
[ -f "$roles/custom.toml" ]
unset CODEX_HOME
boot --codex-only
boot --codex-only
[ -f "$HOME/.codex/config.toml" ]
boot --rollback-codex
[ ! -e "$HOME/.codex/config.toml" ]
echo "Bootstrap fixtures passed"
