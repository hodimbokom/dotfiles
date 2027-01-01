# Dotfiles

macOS on Apple Silicon. The checkout lives at `~/.config`. The terminal, shell, editor, Git and tmux work without an AI client.

## Installation

Install Xcode Command Line Tools and Homebrew for Apple Silicon. Install Alacritty separately from a source you trust. On a new machine with no existing `~/.config` directory, clone the repository there. On an existing machine, inspect the checkout and keep a backup before updating it.

```sh
cd ~/.config
./bootstrap.sh --dry-run
./bootstrap.sh
exec zsh -l
```

The default bootstrap checks the Brewfile, installs missing dependencies, sets a Node LTS default if fnm has none, installs missing tmux plugins and configures the local Git hook for this repository. Homebrew may update dependencies required for an install. Existing tools need Neovim 0.12+ and tree-sitter-cli 0.26.1+.

The bootstrap creates `~/.zshenv` only if absent. If it finds an incompatible startup file, merge these lines into that file after reviewing your local settings.

```zsh
export ZDOTDIR="$HOME/.config/zsh"
. "$ZDOTDIR/.zshenv"
```

Zsh then loads the repository's login and interactive files. Keep machine-specific settings in `zsh/.zshrc.local` and `zsh/aliases.local`. Keep Git identity and credentials outside this public repository. Git reads `git/config` alongside `~/.gitconfig`.

The bootstrap checks all selected module destinations before making changes. It backs up the Git configuration under `~/.local/state/dotfiles` (or `$XDG_STATE_HOME/dotfiles`) before setting the repo-local hooks path. Rerun it with the same options to complete setup or verify the existing links.

## Optional modules

Flags can be combined. A plain rerun leaves previously enabled modules in place.

| Flag | Effect |
| --- | --- |
| `--claude` | Installs Claude Code if absent, connects settings, agents, skills, and enables shell and tmux integration. |
| `--codex` | Sets up Codex configuration, agents, and skills. Use `--codex-only` for standalone setup. See the [Codex module guide](codex/README.md). |
| `--obsidian` | Links appearance, plugin settings and snippets into an existing vault. Put its absolute path in `obsidian/vault-path.local` first. |
| `--dry-run` | Reports planned configuration and installation steps without applying them. |

Claude-specific commands live in `claude/bin`. Enabling Claude creates the ignored links `zsh/agent.local.zsh` and `tmux/agent.local.conf`. The Claude module provides `cctask` and Claude session resumption. `cctask dots` forwards to `dots claude`. To copy a local file such as `.env` when starting a worktree, list its relative path in the project's `.worktreeinclude` and make sure Git ignores it in the worktree. Run `claude/mcp-setup.sh` separately after Claude login if you use those integrations. Local instructions belong in `CLAUDE.local.md`.

## Using the terminal

Run `dots` or `dots codex` to open `root` and select `dotfiles`. The launcher creates any missing `notes` and `dotfiles` windows. To restore a saved layout with tmux-resurrect, wait for the restore to finish before running `dots`.

In `dotfiles`, Neovim sits above a shell on the left, with Codex on the right. In `notes`, a shell and Codex start side by side in the absolute directory from `~/.local/state/dotfiles/notes-dir` (mode `600`). This setting is required when creating `notes`. Preview with `dots --dry-run`.

`dots claude` and `dots none` open only their own windows in `root`. `claude` uses Claude Code with the Neovim and shell layout. `none` opens just Neovim and a shell.

Run `projects codex` to open the `projects` session with one window per project, a shell on the left and Codex on the right. Keep your list in `~/.local/state/dotfiles/projects.tsv` with mode `600`, one window name, tab and absolute directory per line. Preview with `projects --dry-run codex`.

In a new interactive Zsh, run `<project-name> codex` to select one project window. Keep `~/.local/state/dotfiles` at mode `700`. For a new name, the launcher creates an empty directory under the absolute path in `~/.local/state/dotfiles/projects-root` (mode `600`) and adds it to the private list. Use `projects open NAME` if the name is already a shell command, or `projects --dry-run open NAME` to preview.

Start tmux and run `tmux-layout` to open a new window with Neovim above a shell. A module can pass an empty window ID, its working directory, and an optional agent command to the same layout helper. The optional agent occupies the right half. Agent hooks call `tmux-agent-state` with `idle`, `running`, `wait`, `done`, or `end`.

The tmux prefix is **Ctrl+a**. Use the following keys after the prefix.

| Key | Action |
| --- | --- |
| `h j k l` | Select a pane |
| `Ctrl+h/j/k/l` | Resize a pane |
| `t`, `a`, `C` | Toggle the shell, editor or existing agent pane |
| `c`, `s` | New window or session chooser |
| `g`, `B` | Lazygit or btop |
| `r`, `o`, `e` | Reload tmux config, open the pane directory, or close other panes |
| `Ctrl+s`, `Ctrl+r` | Save or restore via tmux-resurrect |

The status watcher compiles on first tmux start. Resurrect saves the layout, pane roles and hidden-pane assignments. Continuum restores the last snapshot on startup and starts Codex again when it was running in the snapshot. For snapshots that predate window assignments, hidden panes with ambiguous owners are still available in the `_panes_hidden` or `_cctask_hidden` session.

To opt in to storing terminal scrollback, add `set -g @resurrect-capture-pane-contents on` to the ignored `tmux/resurrect.local.conf` and keep snapshots private. Earlier snapshots may still contain scrollback.

Neovim uses `lazy-lock.json`. Use `:Lazy restore` to align an existing plugin installation. Treesitter installs parsers and Mason manages language servers. The Brewfile provides StyLua and Prettier. Local project formatters can still take precedence.

## Checks

```sh
brew bundle check --no-upgrade --file="$HOME/.config/Brewfile"
~/.config/bootstrap.sh --dry-run
git -C ~/.config diff --check
```
