<p align="center">
  <img src="docs/icon.svg" width="128" alt="dotfiles icon">
</p>

<h1 align="center">dotfiles</h1>

<p align="center">My macOS setup, installed with one command on a personal Mac or a work laptop.</p>

One `install.sh` links the config files, installs the Homebrew packages and builds the tools:

- **zsh and prompt** — PATH, nvm, conda auto-detection and syntax highlighting, with a
  prompt showing user@host, path and git state, plus branch, SHA and status on the right.
- **tcomp** — my own inline command completion: a menu under the prompt as you type,
  per-directory history on `↑`, and fuzzy history search on `Ctrl+R`.
- **Abbreviations** — replace aliases: `gst`, `gcb`, `ll` and friends expand to the full
  command when you press Enter, so history shows what actually ran.
- **Homebrew** — shell tools, dev tools (go, nvm, uv, gh, awscli) and three apps:
  1Password, Notion Calendar and OrbStack. Other apps you install yourself.
- **Claude Code and Rex** — Claude Code from Anthropic's installer, so it updates itself,
  and Rex's skill and hook so Rex can resume Claude chats after a restart.
- **Claude Code worktrees on Twig** — [git-twig](https://twig.leostera.dev) makes every
  worktree Claude Code creates a copy-on-write clone, with `node_modules` and anything in
  `.worktreeinclude` cloned in too, and uncommitted work stashed before a worktree is removed.
- **Cargo through cargo-gc** — [cargo-gc](https://cargo-gc.leostera.dev) keeps Rust `target/`
  directories near the size of a clean build. A rule in `~/.claude/CLAUDE.md` tells
  Claude Code to run `cargo gc build` and the like.
- **Antigravity IDE** — if you've installed it, its settings and extensions are kept in
  the repo.
- **tmux and vim** — prefix `Ctrl+Q`, mouse, vi copy mode and Solarized colors.

Safe to re-run, and it only adds things: it never uninstalls packages or deletes files.

## Install

Install [Homebrew](https://brew.sh) first, and [Rex](https://www.superlogical.com/rex) if you
use it (it isn't in Homebrew). Then:

```bash
git clone https://github.com/tajshaik24/dotfiles.git ~/Developer/dotfiles
~/Developer/dotfiles/install.sh
exec zsh
```

Use `git@github.com:tajshaik24/dotfiles.git` instead on a machine you'll push from.
Agents installing this should follow [AGENTS.md](AGENTS.md).

`install.sh`:

1. Links `~/.zshrc`, `~/.zsh_prompt`, `~/.tmux.conf` and `~/.vimrc` to this repo, moving
   any existing real files to `~/dotfiles_backup_<timestamp>/`.
2. Installs everything in `Brewfile`: the shell's dependencies, dev tools, and 1Password,
   Notion Calendar and OrbStack. Packages that aren't listed are left alone, and Homebrew
   won't replace an app you installed yourself.
3. If Antigravity IDE is installed: points `code` at it, links its `settings.json`, and
   installs the extensions in `antigravity/Brewfile`. Skips this step when all of that is
   already in place.
4. Builds tcomp into `~/.local/bin` if its source has changed, links its abbreviations, and indexes your commands once.
5. If Claude Code isn't installed, installs it into `~/.local/bin` with
   [Anthropic's installer](https://claude.ai/install.sh). It updates itself from then on.
6. If Rex is installed, runs `rex skill setup --agent claude`: Rex's skill, plus the Claude
   Code hook that lets Rex resume Claude chats after a restart
   ([Session Restore](https://www.superlogical.com/rex/docs/features/session-restore)).
7. Sets up Claude Code worktrees on Twig (`git-twig` comes from the Brewfile):
   - links the hooks in `claude/hooks/` and `claude/worktreeinclude` into `~/.claude/`,
   - writes Twig's skill to `~/.claude/skills/git-twig/SKILL.md` with `git twig skill`,
   - adds `WorktreeCreate` and `WorktreeRemove` hooks to `~/.claude/settings.json`,
     keeping the rest of the file and other tools' hooks (the previous copy is saved as
     `settings.json.bak`).
8. Adds "Run Cargo through cargo gc" to `~/.claude/CLAUDE.md` if it isn't there
   (`cargo-gc` comes from the Brewfile).
9. Optionally asks for a machine name to show in the prompt.

## Updates

On another machine, `git pull`, then run `./install.sh` if `tcomp/src`, `Brewfile` or
`antigravity/Brewfile` changed. Otherwise just open a new shell.

To see what's installed but in no Brewfile:

```bash
cat Brewfile antigravity/Brewfile | brew bundle cleanup --file=-   # add --force to remove it
```

## tcomp: inline completion

As you type, a menu of candidates appears under the prompt: subcommands, flags with
descriptions, paths, branches, and `◷` rows from commands you've run in the current directory.

| Key | Action |
| --- | --- |
| `Tab` | Expand an abbreviation; else accept the highlighted candidate (skipping `◷` history rows); else native completion |
| `Shift+Tab` | Native zsh completion |
| `↑` / `↓` | Move through the menu |
| `↑` on an empty line | Open this directory's recent commands, newest first. `↑` older, `↓` past the newest closes, `Enter`, `→` or `Tab` puts one on the line to edit (`Enter` again runs it), `Ctrl+G` closes |
| `→` | Accept the highlighted item (a history row fills the whole command) |
| `Ctrl+R` | Search every session's history for what's on the line: commands starting with it, then containing it, then with its letters in order (any case), newest first, with the matched letters in yellow. Typing narrows, `↑`/`↓` move, `Enter`, `→` or `Tab` puts one on the line, `Ctrl+R` again or `Ctrl+G` closes. Failed commands are kept too, marked `✗`; the first use imports zsh's history |
| `Enter` | Expand abbreviations, then run. Never accepts a menu suggestion |

Both history menus show a multi-line command on one row, with `↵` for each line break, and put
it back exactly as typed. A command that starts with a space isn't kept in either. zsh's own
history (`Ctrl+P`) keeps 50,000 commands, saved as you run them.

How it works, and its tests: [tcomp/README.md](tcomp/README.md).

### Abbreviations

Abbreviations replace shell aliases. They live in `tcomp/abbr.tsv`: an abbreviation, a tab,
then the expansion, where `%|` marks where the cursor lands. Edits apply immediately. Unlike
aliases, the full command shows on screen and in history.

- **Enter** expands every abbreviation that starts a command (at the start of the line, or
  after `;`, `|` or `&`) and runs the result: `ll src` runs `ls -GplAh src`. Words elsewhere
  are left alone, so `echo ll` prints `ll`.
- **Tab** expands the abbreviation just before the cursor without running it. A yellow
  `⇥ …` line previews it.
- **`%|`** — if nothing follows, Enter stops there so you can fill it in (`gc -m` gives
  `git commit -m "▌"`). If arguments follow, a trailing `%|` is dropped (`gpo main` runs
  `git push origin main`), and an abbreviation with a mid-line `%|` gives way to a shorter
  one (`gc -m "msg"` runs `git commit -m "msg"`).

| Abbreviation | Expands to |
| --- | --- |
| `gc`, `gca`, `gc -m` | `git commit`, `… --amend --no-edit`, `… -m "▌"` |
| `gcb` | `git checkout` with an fzf branch picker |
| `gco`, `gp`, `gpo`, `gst`, `gl` | `git checkout`, `git push`, `git push origin ▌`, `git status`, `git log --oneline --graph -20` |
| `l` / `lsa`, `ll` | `ls -Gplah`, `ls -GplAh` |
| `md`, `rd` | `mkdir -p`, `rmdir` |
| `-`, `1`…`9` | `cd -`, `cd -N` (directory stack) |
| `brewup` | `brew update; brew upgrade; brew cleanup; brew doctor` |

## Secrets and per-machine settings

- `~/.zsh_prompt/private_keys` (API keys, `PROMPT_HOSTNAME`) is sourced by `zshrc` and
  gitignored. Start from `private_keys.example`, and copy it between machines with a
  password manager.
- `~/.zshrc.local` holds machine-specific PATH entries and aliases, and is gitignored. It
  loads before the repo's prompt, aliases and tcomp abbreviations, so the repo's definitions
  win if a name is defined in both.

## Claude Code worktrees

Claude Code creates worktrees for `claude --worktree`, `EnterWorktree` and subagents with
worktree isolation. With the hooks installed, each one is made by `git twig new`, so
unchanged files share disk blocks with the main checkout on APFS. Layout is Claude Code's
default: `<repo>/.claude/worktrees/<name>` on branch `worktree-<name>`.

- **Settings honored** — `worktree.baseRef` (`fresh` branches from `origin`'s default
  branch, `head` from your current commit), `worktree.sparsePaths` (sparse checkouts use
  plain Git) and `worktree.symlinkDirectories`, from user, project and local settings.
- **Copied files** — gitignored files matching the repo's `.worktreeinclude` or
  `~/.claude/worktreeinclude` (linked to `claude/worktreeinclude`: `node_modules/`) are
  cloned in copy-on-write, so they cost almost no space. Add `.env` to a repo's
  `.worktreeinclude` to bring it along.
- **Removal** — uncommitted and untracked work is saved with `git stash push -u` first
  (`git stash list` shows it, named after the worktree), then `git twig remove` runs. The
  `worktree-<name>` branch is deleted only if it's fully merged.
- If `git-twig` is missing, the hooks fall back to `git worktree`.

## Notes

- **Startup time** — the default Node goes straight on `PATH` and nvm loads the first time you
  run `nvm` (a default that isn't a version number, like `lts/*`, loads it at startup).
  conda's shell hook is cached in `~/.cache/zsh` and refreshed when conda or `.condarc`
  changes; delete that folder to force it. To cache a slow completion command in
  `~/.zshrc.local`: `cached_eval tool "$commands[tool]" -- tool completion zsh`.
- **Conda** — the prompt shows the active env itself. Run
  `conda config --set changeps1 false` once per machine so it doesn't appear twice.
- **Don't install zsh-autocomplete** — it rebinds the same widgets as tcomp.
- **Antigravity IDE** — its `settings.json` is a link to `antigravity/settings.json`, so
  changing a setting in the IDE edits the repo; commit it. To keep a new extension, add a
  `vscode "publisher.name"` line to `antigravity/Brewfile`.
- **Uninstall** — `./uninstall.sh` removes the links (including the IDE's `settings.json`
  and the `code` command, if it still points at Antigravity IDE)
  and `~/.local/bin/tcomp`, and takes the worktree hooks out of
  `~/.claude/settings.json`. The `CLAUDE.md` rule and the Twig skill stay.
  Homebrew packages, IDE extensions, Claude Code and tcomp
  history are kept.

## Layout

| Path | What it is |
| --- | --- |
| `zshrc` | PATH, completion, nvm, conda auto-detection, tcomp, syntax highlighting |
| `.zsh_prompt/zsh_theme` | Prompt: user@host, path, git dirty/ahead state; branch, SHA and status on the right |
| `.zsh_prompt/aliases` | `sync_dotfiles`, directory-stack options, `...` global aliases |
| `.zsh_prompt/plugins/git` | Reads the git state the prompt shows, with one `git status` |
| `.zsh_prompt/private_keys.example` | Template for secrets; copy to `private_keys` (gitignored) |
| `.zshrc.local.example` | Template for per-machine settings in `~/.zshrc.local` (gitignored) |
| `tmux.conf` | Prefix `Ctrl+Q`, mouse, vi copy mode, Solarized colors |
| `vimrc` | Basic vim settings |
| `tcomp/` | tcomp source, zsh script, abbreviations and tests ([details](tcomp/README.md)) |
| `Brewfile` | What the shell setup needs, dev tools, and 1Password, Notion Calendar and OrbStack |
| `antigravity/` | Antigravity IDE `settings.json` and a Brewfile of its extensions |
| `claude/` | Claude Code worktree hooks for Twig, and the global `worktreeinclude` |
| `install.sh` / `uninstall.sh` | Set up / remove everything above |
| `AGENTS.md` / `CLAUDE.md` | How agents install this repo and the rules for changing it |
| `docs/icon.svg` | The icon above |

tcomp is a fork of [rfig](https://github.com/tamia6/rfig) (MIT, see
[tcomp/LICENSE](tcomp/LICENSE)). Copyright 2026 Taj Shaik.
