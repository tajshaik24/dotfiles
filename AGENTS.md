# Agent guide

These dotfiles set up a Mac: zsh, prompt, tmux, vim, tcomp, Rex, Claude Code and Homebrew packages. The same install suits a personal Mac and a work laptop. The repo is public and is installed on work laptops, so it must never contain personal information or secrets.

## Installing on a machine

1. **Homebrew** must be installed first. Its installer needs the user's password, so if `brew` is missing, ask the user to install it from https://brew.sh.
2. **Clone** to `~/Developer/dotfiles` (the `sync_dotfiles` function assumes that path). HTTPS works without a GitHub key: `git clone https://github.com/tajshaik24/dotfiles.git ~/Developer/dotfiles`.
3. **Run it non-interactively:** `./install.sh < /dev/null`. It links config files, installs `Brewfile` (shell tools, dev tools, 1Password, Notion Calendar, OrbStack), sets up Antigravity IDE if it's installed, builds tcomp, installs Claude Code if missing, sets up Rex if it's installed, routes Claude Code worktrees through Twig (`git-twig` from the Brewfile), and makes Claude Code run Cargo through `cargo-gc` (also from the Brewfile). The hooks live in `claude/hooks/` and are merged into `~/.claude/settings.json`; a daily `SessionStart` hook keeps both tools and their skills current. Rex isn't in Homebrew; the user installs it from https://www.superlogical.com/rex. Without a terminal it skips the machine-name question. To set that name, put `export PROMPT_HOSTNAME=...` in `.zsh_prompt/private_keys` (gitignored, mode 600). It takes several minutes; allow a long timeout.
4. **Verify:**
   ```bash
   brew bundle check --file=Brewfile
   brew bundle check --file=antigravity/Brewfile   # only if Antigravity IDE is installed
   ls -l ~/.zshrc ~/.zsh_prompt ~/.tmux.conf ~/.vimrc   # links into this repo
   zsh -ic 'type _tcomp_complete && claude --version'
   git twig --version && ls -l ~/.claude/hooks/twig-worktree-*.sh ~/.claude/worktreeinclude
   jq -e '.hooks.WorktreeCreate and .hooks.WorktreeRemove' ~/.claude/settings.json
   cargo gc --version && ~/.claude/hooks/cargo-gc-rewrite.py --test && grep -q 'cargo gc' ~/.claude/CLAUDE.md
   ls ~/.claude/skills/git-twig/SKILL.md ~/.claude/skills/cargo-gc/SKILL.md
   jq -e '[.hooks.PreToolUse[].hooks[].command, .hooks.SessionStart[].hooks[].command] | map(test("cargo-gc-rewrite|refresh-agent-tools")) | map(select(.)) | length == 2' ~/.claude/settings.json
   ```

`install.sh` is safe to re-run and only adds things. If it fails, fix the cause and run it again.

- **`Bottle destination already exists`:** an earlier upgrade was interrupted and the formula may now be missing. Run `brew install <formula>`, then re-run `install.sh`.
- **A cask asks for a password:** stop and ask the user to run `install.sh` in their own terminal.
- **`It seems there is already an App at …`:** the user installed that app outside Homebrew. Don't remove it; ask whether to adopt it (`brew install --cask --adopt <cask>`) or skip it.

## Rules

- Never commit `.zsh_prompt/private_keys`, `*.local` files, keys, tokens, hostnames, employer or personal project names. The `*.example` files hold placeholders only.
- `Brewfile` is for every machine, including work laptops. Only add an app the user asks for; they install most apps themselves.
- Don't uninstall packages missing from the Brewfiles unless the user asks. The README shows how to list them.
- When `install.sh`, `uninstall.sh` or a Brewfile changes what gets set up, update the README's install steps to match.
- tcomp has its own docs and tests: [tcomp/README.md](tcomp/README.md).
