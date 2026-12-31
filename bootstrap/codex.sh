# Sourced by bootstrap.sh. Record ownership individually, including partial installs.
codex_home="${CODEX_HOME:-$HOME/.codex}"
codex_state="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/codex"
[[ "$codex_home" = /* && "$codex_state" = /* ]] || fail "Expected absolute Codex and state paths"
for parent in "$codex_home" "$codex_home/agents" "$HOME/.agents" "$HOME/.agents/skills" "$codex_state"; do
  [ ! -L "$parent" ] || fail "Review symlink $parent"
done
check_parent "$codex_state/manifest"

codex_record() {
  local record="$1" dest="$2"
  if [ -e "$record" ] || [ -L "$record" ]; then
    [ -f "$record" ] && [ ! -L "$record" ] && [ "$(cat "$record")" = "$dest" ] ||
      fail "Review Codex manifest $record"
  fi
}

codex_link() {
  local src="$1" dest="$2" record="$codex_state/$3"
  codex_record "$record" "$dest"
  if (( codex_rollback )); then
    [ -f "$record" ] || return 0
    if [ -e "$dest" ] || [ -L "$dest" ]; then
      [ -L "$dest" ] && [ "$(readlink "$dest")" = "$repo/$src" ] || fail "Changed link $dest"
      if (( !checking )); then run unlink "$dest"; fi
    fi
    if (( !checking )); then run unlink "$record"; fi
    return 0
  fi
  if [ -L "$dest" ] && [ "$(readlink "$dest")" = "$repo/$src" ]; then return 0; fi
  if [ -e "$dest" ] || [ -L "$dest" ]; then fail "Review existing $dest before linking"; fi
  link "$src" "$dest"
  if (( !checking )); then create_file "$record" "$dest"; fi
}

codex_role_matches() {
  local src="$1" dest="$2" installed="$3" pending="${4:-}"
  if [ -L "$dest" ]; then
    [ ! -f "$installed" ] && [ "$(readlink "$dest" && printf .)" = "$src"$'\n.' ]
  else
    [ -f "$dest" ] && { cmp -s "$dest" "$installed" || { [ -n "$pending" ] && cmp -s "$dest" "$pending"; }; }
  fi
}

codex_role() (
  local src="$repo/$1" dest="$2" record="$codex_state/$3"
  local installed="$record.installed" pending="$record.pending" path tmp= replace=0
  codex_record "$record" "$dest"
  check_parent "$dest"
  for path in "$installed" "$pending"; do
    [ ! -L "$path" ] && { [ ! -e "$path" ] || [ -f "$path" ]; } || fail "Review $path"
  done
  if [ ! -f "$record" ]; then
    [ ! -e "$installed" ] && [ ! -e "$pending" ] || fail "Review interrupted install in $codex_state"
    if (( codex_rollback )); then return 0; fi
    [ ! -e "$dest" ] && [ ! -L "$dest" ] || fail "Review existing $dest before installing"
  elif [ -e "$dest" ] || [ -L "$dest" ]; then
    codex_role_matches "$src" "$dest" "$installed" "$pending" ||
      fail "Preserving changed $dest. Review local edits first."
    replace=1
  fi

  if (( codex_rollback )); then
    if (( !checking )); then
      for path in "$dest" "$installed" "$pending" "$record"; do
        if [ -e "$path" ] || [ -L "$path" ]; then run unlink "$path"; fi
      done
    fi
    return 0
  fi
  [ -f "$src" ] && [ ! -L "$src" ] || fail "Expected regular role source $src"
  if (( checking )); then return 0; fi

  # A staged snapshot lets a retry recognize the role on either side of the rename.
  if [ -f "$dest" ] && [ ! -L "$dest" ]; then
    if cmp -s "$dest" "$pending"; then run mv -fh "$pending" "$installed"; fi
    if cmp -s "$src" "$dest"; then
      if [ -f "$pending" ] && ! cmp -s "$dest" "$pending"; then run unlink "$pending"; fi
      return 0
    fi
  fi
  if (( dry_run )); then echo "would install $src as $dest"; return 0; fi

  mkdir -p "$(dirname "$dest")"
  create_file "$record" "$dest"
  trap 'if [ -n "$tmp" ]; then rm -f "$tmp"; fi' EXIT
  tmp="$(mktemp "$codex_state/.role.XXXXXX")"
  cp "$src" "$tmp"
  mv -fh "$tmp" "$pending"
  tmp="$(mktemp "$(dirname "$dest")/.role.XXXXXX")"
  cp "$pending" "$tmp"
  if (( replace )); then
    codex_role_matches "$src" "$dest" "$installed" || fail "Preserving changed $dest"
    mv -fh "$tmp" "$dest"
  else
    /bin/link "$tmp" "$dest"
    unlink "$tmp"
  fi
  mv -fh "$pending" "$installed"
)

codex_config_appended_tables() {
  local installed="$1" dest="$2" size needs_newline=0
  size="$(stat -f '%z' "$installed")" || return 1
  cmp -s "$installed" <(head -c "$size" "$dest") || return 1
  if (( size > 0 )) && ! tail -c 1 "$installed" | cmp -s - <(printf '\n'); then
    needs_newline=1
  fi
  tail -c "+$((size + 1))" "$dest" | LC_ALL=C awk -v needs_newline="$needs_newline" '
    NR == 1 && needs_newline && $0 !~ /^\r?$/ { exit 1 }
    !found && $0 !~ /^[[:space:]]*$/ {
      if ($0 !~ /^[[:blank:]]*\[(notice|tui|projects)(\..+)?\][[:blank:]]*\r?$/) exit 1
      found = 1
    }
    END { if (!found) exit 1 }
  '
}

codex_config() {
  local src="$repo/codex/config.toml" dest="$codex_home/config.toml"
  local record="$codex_state/config" original="$codex_state/original.toml" installed="$codex_state/installed.toml"
  codex_record "$record" "$dest"
  check_parent "$dest"
  for path in "$dest" "$original" "$installed"; do
    [ ! -L "$path" ] && { [ ! -e "$path" ] || [ -f "$path" ]; } || fail "Review $path"
  done
  if [ -f "$record" ]; then
    if ! { [ -f "$installed" ] && cmp -s "$dest" "$installed"; }; then
      if (( !codex_rollback )) && [ -f "$dest" ] && [ -f "$installed" ] &&
          cmp -s "$src" "$installed" && codex_config_appended_tables "$installed" "$dest"; then
        return 0
      fi
      fail "Preserving changed $dest. Review local edits first."
    fi
    if (( codex_rollback )); then
      if (( !checking )); then
        if [ -f "$original" ]; then run mv "$original" "$dest"; else run unlink "$dest"; fi
        run unlink "$installed"
        run unlink "$record"
      fi
    elif ! cmp -s "$src" "$installed"; then
      fail "Template changed. Roll back and reinstall after reviewing the diff."
    fi
    return 0
  fi
  if (( codex_rollback )); then return 0; fi
  [ ! -e "$installed" ] && [ ! -e "$original" ] || fail "Review interrupted install in $codex_state"
  if [ -f "$dest" ]; then
    if cmp -s "$src" "$dest"; then return 0; fi
    (( codex_replace )) || fail "Existing $dest. Preview --replace-codex-config to back up and replace."
  fi
  if (( checking )); then return 0; fi
  run mkdir -p "$codex_home"
  if [ -f "$dest" ]; then run cp -p "$dest" "$original"; fi
  run cp "$src" "$installed"
  if (( dry_run )); then
    echo "would install $src as $dest"
  else
    local tmp
    tmp="$(mktemp "$codex_home/.config.toml.XXXXXX")"
    cp "$installed" "$tmp"
    mv "$tmp" "$dest"
  fi
  create_file "$record" "$dest"
}

codex_files() (
  umask 077
  if (( !codex_rollback )); then
    [ ! -e "$codex_home/AGENTS.override.md" ] || fail "Global override would shadow Codex guidance"
    if (( !checking )) && [ ! -d "$codex_state" ]; then run mkdir -p "$codex_state"; fi
  fi
  if (( !checking && !dry_run )) && [ -d "$codex_state" ]; then
    lock="$codex_state/.lock"
    mkdir "$lock" || fail "Review Codex bootstrap lock $lock"
    trap 'rmdir "$lock"' EXIT
  fi
  codex_config
  codex_link codex/global.md "$codex_home/AGENTS.md" guidance
  codex_link codex/dialogue.config.toml "$codex_home/dialogue.config.toml" dialogue
  for name in implementer knowledge dotfiles; do
    codex_role "codex/agents/$name.toml" "$codex_home/agents/$name.toml" "agent-$name"
  done
  for name in plan-project verify-project manage-notes maintain-dotfiles context7-docs; do
    codex_link "codex/skills/$name" "$HOME/.agents/skills/$name" "skill-$name"
  done
)
