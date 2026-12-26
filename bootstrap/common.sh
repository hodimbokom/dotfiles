fail() { echo "bootstrap: $*" >&2; exit 1; }

version_at_least() {
  awk -v required="$1" '
    NR == 1 { sub(/^v/, "", $2); split($2, actual, "[.]"); split(required, min, "[.]") }
    END {
      if (!NR) exit 1
      for (i = 1; i <= 3; ++i)
        if (actual[i]+0 != min[i]+0) exit (actual[i]+0 < min[i]+0)
    }'
}

run() {
  if [ "$dry_run" = 1 ]; then
    printf 'would run:'; printf ' %q' "$@"; printf '\n'
  else
    "$@"
  fi
}

check_parent() {
  local parent
  parent="$(dirname "$1")"
  while [ ! -d "$parent" ]; do
    if [ -e "$parent" ] || [ -L "$parent" ]; then fail "Review existing $parent"; fi
    parent="$(dirname "$parent")"
  done
}

# Never overwrite an existing file or redirect an existing symlink.
link() {
  local src="$repo/$1" dest="$2"
  [ -e "$src" ] || fail "Missing $src"
  if [ -L "$dest" ] && [ "$dest" -ef "$src" ]; then return 0; fi
  if [ -e "$dest" ] || [ -L "$dest" ]; then fail "Review existing $dest before linking"; fi
  if [ "$checking" = 1 ]; then check_parent "$dest"; return; fi
  run mkdir -p "$(dirname "$dest")"
  run ln -s "$src" "$dest"
}

create_file() {
  local dest="$1" content="$2"
  if [ -f "$dest" ] && [ "$(cat "$dest")" = "$content" ]; then return 0; fi
  if [ -e "$dest" ] || [ -L "$dest" ]; then fail "Review existing $dest before writing"; fi
  if [ "$checking" = 1 ]; then check_parent "$dest"; return; fi
  if [ "$dry_run" = 1 ]; then echo "would create $dest"; return; fi
  mkdir -p "$(dirname "$dest")"
  (umask 077; set -C; printf '%s\n' "$content" > "$dest")
}

backup_dir=
backup() {
  local file="$1" dest
  if [ -z "$backup_dir" ]; then
    local state="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles"
    mkdir -p "$state"
    backup_dir="$(mktemp -d "$state/backup-$(date +%Y%m%d-%H%M%S).XXXXXX")"
  fi
  dest="$backup_dir/${file#"$HOME"/}"
  mkdir -p "$(dirname "$dest")"
  cp -pP "$file" "$dest"
  echo "Backup $dest"
}
