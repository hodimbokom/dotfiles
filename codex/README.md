# Personal Codex workspace

One interactive CLI owns planning, decisions and acceptance. The public checkout contains reusable guidance and tools. Auth, private notes, usage state and mutable Codex configuration live elsewhere. See the [behavioral evaluation](tests/EVALS.md).

## Install and verify

Target macOS arm64, Codex CLI 0.180.0, ChatGPT login. Check `codex --version`, `codex login status` and the interactive `/model` list first. No package installs or agent launches in standalone mode.

```sh
cd ~/.config
./bootstrap.sh --codex-only --dry-run
./bootstrap.sh --codex-only
```

For an existing different config, preview and explicitly authorize replacement with `--replace-codex-config` on both commands. This resets TUI, trust entries and any other old TOML settings. The old file remains in the private rollback directory. For full machine bootstrap use `--codex` alongside the normal flags. Plain bootstrap and the Claude and Obsidian modules stay independent.

The installer targets `$CODEX_HOME` (default ~/.codex), with individual skills in ~/.agents/skills. It links global.md as AGENTS.md, the dialogue profile and five skill directories. Config and role files are regular copies. This CLI can advertise a symlinked role but refuse to run it. Check ownership before changing existing files. Never link the entire home. Use the same HOME, CODEX_HOME and XDG_STATE_HOME for rollback.

```sh
./bootstrap.sh --codex-only --dry-run
codex --strict-config app-server --print-startup-config | jq 'keys'
codex debug prompt-input probe | jq -r '..|objects|select(.name?=="spawn_agent")|.parameters.properties.agent_type.description'
```

Keep full debug output private. In non-interactive evaluations include `codex exec --subagents` when testing routing. Open a **fresh** session with `dots codex` or `codex`. dots reuses an existing window. Start a new CLI there when needed. Review local hooks under `/hooks` before trusting them. Session start, prompt, permission, stop and end invoke the existing tmux-agent-state helper for idle, running, wait, done and clear. Indicators are best effort. A wait glyph may persist until stop. No changes to layout, pane restoration or shell startup.

## Routing and effort

| Request | Behavior |
|---|---|
| Что такое TTL? | Answer directly |
| Давай обсудим идею бота | Root plans, no premature implementation |
| Реализуй согласованный план | implementer tests the approved change |
| Запиши решение | knowledge searches before writing |
| Исправь tmux layout | dotfiles checks relevant module and dry run |

Use a [task packet](templates/task-packet.md) and one stable ID across retries and resumes. Keep [plans](templates/project-plan.md) with the project. Use `codex resume` for related work. Native context inheritance can vary. Scope and one-writer instructions still apply. The current V1 backend counts two open workers in addition to root and limits depth to one. V2 ignores max_depth, so revalidate before enabling it. No automatic reviewer. If unavailable, report the failure and use an explicitly identified separate Codex session for that packet.

Root, implementer and dotfiles start at gpt-6.2-sol medium. Knowledge uses gpt-6-luna high for routine curation. Send ambiguous synthesis back to root. Use `codex --profile dialogue` for low, or `/model` for high on architecture and difficult work. Escalate to Astra only by explicit choice after verifying availability. Role model and effort are pinned together in agents/*.toml. For hard migrations or bootstrap risk review a targeted role edit and rerun the module. A root model change alone cannot override pinned roles. If a model disappears, report it, inspect the picker and choose an available standard-tier alternative explicitly. Never switch to API keys or a paid mode to get around limits.

## Private notes

Use a dedicated directory outside the checkout. Set KNOWLEDGE_VAULT in your private environment or put one absolute path in ignored codex/vault-path.local. Do not reuse the Obsidian settings path automatically. Create a new vault only if wanted.

```sh
export KNOWLEDGE_VAULT="$HOME/Documents/Knowledge"
~/.config/codex/bin/notes init
~/.config/codex/bin/notes validate
~/.config/codex/bin/notes search domain=career type=application status=saved
codex -C "$KNOWLEDGE_VAULT"
```

For a mixed task grant explicit access to both relevant trees only if appropriate. Native roles inherit the session sandbox. A role prompt alone cannot isolate private files. Files read into Codex can reach the model service. No automatic migration, indexing, upload or sync.

The [schema and workflow](skills/manage-notes/SKILL.md) use system Ruby and Psych safe loading. Root and domain maps are ordinary Markdown. Project README files are notes. Use the [template](templates/note.md) with stdin to create or update. The helper serializes cooperative writers, checks SHA256 revisions and identity, rejects unsafe paths and validates simple inline Markdown links and related paths. Keep the vault private, avoid concurrent external edits, use canonical paths and no symlinked content. It is not a complete Markdown renderer. For malformed notes fix the reported file manually before retrying. No automatic deletion.

## Context7 Free

Optional, Node with built-in TypeScript support (tested on 26.15.1). No MCP or provider CLI. Use [context7-docs](skills/context7-docs/SKILL.md) for one unresolved public API question only. For opt-in access create a generic password item with service `dotfiles-context7-free` via macOS Keychain Access outside Codex, using a Free key. Keep it out of shell history and environment. Without access, sandbox permission, a verified tag or sufficient evidence use version-matched official documentation. The CLI only contacts https://context7.com over HTTPS, blocks redirects and returns a bounded excerpt with a cache hash. The provider can treat some newer patches as equivalent without telling the caller. Check exact patch-sensitive behavior against official sources.

All clients sharing ~/.local/state/dotfiles/context7 share one directory lock, checksummed attempt ledger and private full-result cache. IDs last 30 days, answers seven. Expired entries remain on disk. Each outbound attempt reserves before dispatch. One transient connection retry, none on HTTP errors. Two attempts normally, root approval for a named gap up to four, 30/day and 900/calendar month UTC. A 429 stops the task and sets shared cooldown. Never delete the ledger to reset limits. After a crash confirm no wrapper is running before removing an empty stale lock directory. Restore damaged state from a reliable backup or fall back.

Role names, approval flags and sanitized questions rely on caller honesty. Same-user processes can bypass the wrapper or tamper with state and Keychain access. No machine-wide quota enforcement. Do not approve arbitrary network or credential commands.

## Checks and rollback

```sh
bash codex/tests/bootstrap.sh
ruby codex/tests/notes.rb
node --test codex/tests/context7.mjs
git diff --check
./bootstrap.sh --rollback-codex --dry-run
# After reviewing the manifest and preview
./bootstrap.sh --rollback-codex
```

The per-file manifest lives in `$XDG_STATE_HOME/dotfiles/codex` (default ~/.local/state/dotfiles/codex). Rollback leaves unmanaged files and directories, vault and wrapper state alone. Codex may append a notice, trust entry or TUI preference. Reinstall accepts these additions while the managed prefix is unchanged. Rollback deliberately stops on any byte difference. Inspect locally, save local changes privately, and restore the exact installed.toml snapshot only after reviewing the diff. Then preview rollback again. If interrupted by a hard kill, check for active bootstrap processes before clearing a stale empty .lock directory under the manifest. Do not publish backups, raw prompts or usage logs.
