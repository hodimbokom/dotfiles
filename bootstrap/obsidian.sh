vault="$(cat "$repo/obsidian/vault-path.local" 2>/dev/null || true)"
[[ "$vault" = /* ]] && [ -d "$vault/.obsidian" ] || fail 'Set obsidian/vault-path.local to an existing absolute vault path'
obsidian_files() {
  local path
  for path in appearance.json community-plugins.json plugins/{obsidian-style-settings,obsidian-minimal-settings,obsidian-hider,tags-color-files}/data.json snippets/{active-file-contrast,scrollbar,muted-text}.css; do
    link "obsidian/$path" "$vault/.obsidian/$path"
  done
}
