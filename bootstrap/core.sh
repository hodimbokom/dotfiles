zshenv="$HOME/.zshenv"
init='export ZDOTDIR="$HOME/.config/zsh"
. "$ZDOTDIR/.zshenv"'
if [ -e "$zshenv" ] || [ -L "$zshenv" ]; then
  [ -f "$zshenv" ] || fail "Review $zshenv"
  grep -Fxq 'export ZDOTDIR="$HOME/.config/zsh"' "$zshenv" &&
    grep -Fxq '. "$ZDOTDIR/.zshenv"' "$zshenv" ||
    fail "Keep your existing ~/.zshenv and merge the ZDOTDIR setup manually"
fi
hooks="$(git -C "$repo" config --get core.hooksPath || true)"
case "$hooks" in
  ""|githooks|"$repo/githooks") ;;
  *) fail "Existing Git hooksPath needs review" ;;
esac
if [ -z "$hooks" ]; then
  for hook in "$repo"/.git/hooks/*; do
    case "$hook" in *.sample) continue ;; esac
    [ ! -x "$hook" ] || fail "Review active hook $hook"
  done
fi

xcode-select -p >/dev/null || fail "Install Xcode Command Line Tools first"
[ -x /opt/homebrew/bin/brew ] || fail "Install Apple Silicon Homebrew first"
if [ "$dry_run" = 1 ]; then
  echo "Would check the Brewfile and install missing dependencies."
  echo "Would install Node LTS and set the fnm default if none is configured."
else
  if ! brew bundle check --no-upgrade --file="$repo/Brewfile" >/dev/null; then
    brew bundle install --no-upgrade --file="$repo/Brewfile"
  fi
  NVIM_LOG_FILE=/dev/null nvim --version | version_at_least 0.12.0 || fail 'Upgrade Neovim to >=0.12'
  tree-sitter --version | version_at_least 0.26.1 || fail 'Upgrade tree-sitter-cli to >=0.26.1'
  if ! fnm default >/dev/null 2>&1; then
    fnm install --lts
    fnm default lts-latest
  fi
fi

for p in tmux-resurrect tmux-continuum; do
  dest="$repo/tmux/plugins/$p"
  [ -x "$dest/${p#tmux-}.tmux" ] && continue
  [ ! -e "$dest" ] && [ ! -L "$dest" ] || fail "Review existing $dest"
  run git clone "https://github.com/tmux-plugins/$p" "$dest"
done

if [ -z "$hooks" ]; then
  config="$(git -C "$repo" rev-parse --path-format=absolute --git-path config)"
  if [ "$dry_run" = 0 ]; then backup "$config"; fi
  run git -C "$repo" config --local core.hooksPath githooks
fi
if [ ! -e "$zshenv" ]; then create_file "$zshenv" "$init"; fi
